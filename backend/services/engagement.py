"""Scout–oyuncu etkileşimi: iletişim isteği, profil görüntülenme,
kayıtlı arama ve sıralama tablosu."""
from __future__ import annotations

import json
import logging
from datetime import datetime, timedelta, timezone
from typing import Any, Optional

from fastapi import HTTPException
from sqlalchemy import func
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

import models
import models_multivideo
import models_product
from services.access import is_minor, is_scout, user_age

logger = logging.getLogger(__name__)

CONTACT_MESSAGE_MAX = 300
SAVED_SEARCH_LIMIT = 20
AGE_GROUPS = {"U15": 15, "U17": 17, "U19": 19, "U21": 21}
SEARCH_FILTER_KEYS = ("position", "min_age", "max_age", "min_ovr", "max_ovr", "city")


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


def _iso(value: Optional[datetime]) -> Optional[str]:
    return value.isoformat() if value is not None else None


def _display_name(user: Optional[models.User]) -> str:
    if user is None:
        return "Kullanıcı"
    return (user.full_name or "").strip() or (user.email or "").split("@")[0] or "Kullanıcı"


# ─────────────────────────────── Profil görüntülenme ───────────────────────────────


def record_profile_view(
    db: Session,
    *,
    viewer: Optional[models.User],
    player_user_id: Optional[int],
    player_id: Optional[int] = None,
) -> bool:
    """Scout başka birinin profilini açtığında günde bir kez kaydeder."""
    if not viewer or not player_user_id or not is_scout(viewer):
        return False
    if viewer.id == player_user_id:
        return False
    row = models_product.ProfileView(
        viewer_id=viewer.id,
        player_user_id=player_user_id,
        player_id=player_id,
        view_date=_utcnow().date().isoformat(),
    )
    db.add(row)
    try:
        db.commit()
        return True
    except IntegrityError:
        db.rollback()  # bugün zaten kaydedildi
        return False


def profile_views_summary(db: Session, user_id: int, *, days: int = 7) -> dict[str, Any]:
    """Son N günde profile bakan (anonim) scout sayısı ve günlük dağılım."""
    today = _utcnow().date()
    since = (today - timedelta(days=days - 1)).isoformat()
    rows = (
        db.query(models_product.ProfileView.view_date, models_product.ProfileView.viewer_id)
        .filter(models_product.ProfileView.player_user_id == user_id)
        .filter(models_product.ProfileView.view_date >= since)
        .all()
    )
    per_day: dict[str, set[int]] = {}
    for day, viewer_id in rows:
        per_day.setdefault(day, set()).add(viewer_id)
    daily = [
        {
            "date": (today - timedelta(days=offset)).isoformat(),
            "count": len(per_day.get((today - timedelta(days=offset)).isoformat(), ())),
        }
        for offset in range(days - 1, -1, -1)
    ]
    total = (
        db.query(func.count(func.distinct(models_product.ProfileView.viewer_id)))
        .filter(models_product.ProfileView.player_user_id == user_id)
        .scalar()
    )
    return {
        "days": days,
        "unique_scouts": len({v for _, v in rows}),
        "daily": daily,
        "all_time_unique_scouts": int(total or 0),
    }


# ─────────────────────────────── İletişim isteği ───────────────────────────────


def _contact_to_dict(
    req: models_product.ContactRequest, *, perspective: str
) -> dict[str, Any]:
    scout = req.scout
    player_user = req.player_user
    data: dict[str, Any] = {
        "id": req.id,
        "status": req.status,
        "message": req.message,
        "player_id": req.player_id,
        "created_at": _iso(req.created_at),
        "responded_at": _iso(req.responded_at),
    }
    if perspective == "player":
        data["scout"] = {
            "id": scout.id if scout else None,
            "name": _display_name(scout),
            "city": scout.city if scout else None,
            "profile_image_url": scout.profile_image_url if scout else None,
        }
        data["requires_guardian"] = is_minor(player_user)
    else:
        data["player"] = {
            "user_id": player_user.id if player_user else None,
            "name": _display_name(player_user),
            "age": user_age(player_user),
            "profile_image_url": player_user.profile_image_url if player_user else None,
            # Numara yalnızca onaydan sonra.
            "phone_number": (
                player_user.phone_number
                if player_user is not None and req.status == "approved"
                else None
            ),
        }
    return data


def create_contact_request(
    db: Session,
    *,
    scout: models.User,
    player_id: int,
    message: Optional[str],
) -> dict[str, Any]:
    session = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.id == player_id)
        .first()
    )
    if session is None or not session.discover_visible:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")
    if session.user_id == scout.id:
        raise HTTPException(status_code=400, detail="Kendinize istek gönderemezsiniz.")

    text = (message or "").strip()
    if len(text) > CONTACT_MESSAGE_MAX:
        raise HTTPException(
            status_code=400,
            detail=f"Mesaj en fazla {CONTACT_MESSAGE_MAX} karakter olabilir.",
        )

    existing = (
        db.query(models_product.ContactRequest)
        .filter(models_product.ContactRequest.scout_id == scout.id)
        .filter(models_product.ContactRequest.player_user_id == session.user_id)
        .first()
    )
    if existing is not None and existing.status in ("pending", "approved", "declined"):
        # Reddedilen isteği tekrar göndermek oyuncuyu taciz etmek olur.
        return _contact_to_dict(existing, perspective="scout") | {"created": False}

    if existing is None:
        existing = models_product.ContactRequest(
            scout_id=scout.id, player_user_id=session.user_id
        )
        db.add(existing)
    existing.player_id = session.id
    existing.message = text or None
    existing.status = "pending"
    existing.guardian_confirmed = False
    existing.responded_at = None
    db.commit()
    db.refresh(existing)

    from services.notifications import create_notification

    create_notification(
        db,
        user_id=session.user_id,
        kind="contact_request",
        title="Yeni iletişim isteği",
        body=f"{_display_name(scout)} seninle iletişime geçmek istiyor.",
        payload={"contact_request_id": existing.id},
    )
    return _contact_to_dict(existing, perspective="scout") | {"created": True}


def list_contact_requests(
    db: Session, user: models.User, *, direction: str
) -> list[dict[str, Any]]:
    column = (
        models_product.ContactRequest.player_user_id
        if direction == "incoming"
        else models_product.ContactRequest.scout_id
    )
    rows = (
        db.query(models_product.ContactRequest)
        .filter(column == user.id)
        .filter(models_product.ContactRequest.status != "withdrawn")
        .order_by(models_product.ContactRequest.created_at.desc())
        .all()
    )
    perspective = "player" if direction == "incoming" else "scout"
    # Bekleyenler önce.
    rows.sort(key=lambda r: 0 if r.status == "pending" else 1)
    return [_contact_to_dict(r, perspective=perspective) for r in rows]


def respond_contact_request(
    db: Session,
    *,
    user: models.User,
    request_id: int,
    approve: bool,
    guardian_confirmed: bool,
) -> dict[str, Any]:
    req = (
        db.query(models_product.ContactRequest)
        .filter(models_product.ContactRequest.id == request_id)
        .first()
    )
    if req is None or req.player_user_id != user.id:
        raise HTTPException(status_code=404, detail="İstek bulunamadı.")
    if req.status != "pending":
        raise HTTPException(status_code=409, detail="Bu isteğe zaten yanıt verildi.")
    if approve and is_minor(user) and not guardian_confirmed:
        raise HTTPException(
            status_code=400,
            detail="18 yaşından küçüksen velinin onayı gerekiyor.",
        )

    req.status = "approved" if approve else "declined"
    req.guardian_confirmed = bool(approve and guardian_confirmed)
    req.responded_at = _utcnow()
    db.commit()
    db.refresh(req)

    from services.notifications import create_notification

    name = _display_name(user)
    if approve:
        create_notification(
            db,
            user_id=req.scout_id,
            kind="contact_approved",
            title="İletişim isteğin kabul edildi",
            body=f"{name} iletişim bilgilerini seninle paylaştı.",
            payload={"contact_request_id": req.id, "player_id": req.player_id},
        )
    else:
        create_notification(
            db,
            user_id=req.scout_id,
            kind="contact_declined",
            title="İletişim isteğin yanıtlandı",
            body=f"{name} şu an iletişim bilgilerini paylaşmak istemiyor.",
            payload={"contact_request_id": req.id},
        )
    return _contact_to_dict(req, perspective="player")


def pending_contact_count(db: Session, user_id: int) -> int:
    return int(
        db.query(func.count(models_product.ContactRequest.id))
        .filter(models_product.ContactRequest.player_user_id == user_id)
        .filter(models_product.ContactRequest.status == "pending")
        .scalar()
        or 0
    )


# ─────────────────────────────── Kayıtlı arama ───────────────────────────────


def clean_search_filters(raw: dict[str, Any]) -> dict[str, Any]:
    out: dict[str, Any] = {}
    position = str(raw.get("position") or "").strip()
    if position and position.lower() not in ("tum", "tüm", "all"):
        out["position"] = position
    city = str(raw.get("city") or "").strip()
    if city:
        out["city"] = city
    for key, lo, hi in (
        ("min_age", 10, 50),
        ("max_age", 10, 50),
        ("min_ovr", 1, 99),
        ("max_ovr", 1, 99),
    ):
        value = raw.get(key)
        if value is None or value == "":
            continue
        try:
            out[key] = max(lo, min(hi, int(value)))
        except (TypeError, ValueError):
            raise HTTPException(status_code=400, detail=f"Geçersiz filtre: {key}")
    return out


def _search_to_dict(row: models_product.SavedSearch) -> dict[str, Any]:
    try:
        filters = json.loads(row.filters_json or "{}")
    except ValueError:
        filters = {}
    return {
        "id": row.id,
        "name": row.name,
        "filters": filters,
        "notify": bool(row.notify),
        "created_at": _iso(row.created_at),
    }


def list_saved_searches(db: Session, user: models.User) -> list[dict[str, Any]]:
    rows = (
        db.query(models_product.SavedSearch)
        .filter(models_product.SavedSearch.user_id == user.id)
        .order_by(models_product.SavedSearch.created_at.desc())
        .all()
    )
    return [_search_to_dict(r) for r in rows]


def create_saved_search(
    db: Session, user: models.User, *, name: str, filters: dict[str, Any], notify: bool
) -> dict[str, Any]:
    clean_name = (name or "").strip()[:80]
    if not clean_name:
        raise HTTPException(status_code=400, detail="Aramaya bir ad verin.")
    count = (
        db.query(func.count(models_product.SavedSearch.id))
        .filter(models_product.SavedSearch.user_id == user.id)
        .scalar()
    )
    if (count or 0) >= SAVED_SEARCH_LIMIT:
        raise HTTPException(
            status_code=400,
            detail=f"En fazla {SAVED_SEARCH_LIMIT} kayıtlı arama tutabilirsiniz.",
        )
    row = models_product.SavedSearch(
        user_id=user.id,
        name=clean_name,
        filters_json=json.dumps(clean_search_filters(filters), ensure_ascii=False),
        notify=notify,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return _search_to_dict(row)


def delete_saved_search(db: Session, user: models.User, search_id: int) -> None:
    row = (
        db.query(models_product.SavedSearch)
        .filter(models_product.SavedSearch.id == search_id)
        .first()
    )
    if row is None or row.user_id != user.id:
        raise HTTPException(status_code=404, detail="Arama bulunamadı.")
    db.delete(row)
    db.commit()


def tr_casefold(text: str) -> str:
    """Türkçe büyük/küçük harf duyarsız karşılaştırma ("İzmir" == "izmir")."""
    return (text or "").replace("İ", "i").replace("I", "ı").lower().strip()


def player_matches_filters(
    player: models_multivideo.PlayerMultiVideo, filters: dict[str, Any]
) -> bool:
    ovr = int(player.overall_rating or 0)
    age = player.age
    if filters.get("position") and (player.position or "") != filters["position"]:
        return False
    if filters.get("city"):
        if tr_casefold(filters["city"]) not in tr_casefold(player.city or ""):
            return False
    if filters.get("min_age") is not None and (age is None or age < filters["min_age"]):
        return False
    if filters.get("max_age") is not None and (age is None or age > filters["max_age"]):
        return False
    if filters.get("min_ovr") is not None and ovr < filters["min_ovr"]:
        return False
    if filters.get("max_ovr") is not None and ovr > filters["max_ovr"]:
        return False
    return True


def notify_saved_search_matches(
    db: Session, player: models_multivideo.PlayerMultiVideo
) -> int:
    """Keşfet'e yeni giren / güncellenen oyuncu kayıtlı aramalara uyuyorsa haber ver."""
    if not player.discover_visible or not player.user_id:
        return 0
    from services.notifications import create_notification

    sent = 0
    searches = (
        db.query(models_product.SavedSearch)
        .filter(models_product.SavedSearch.notify.is_(True))
        .filter(models_product.SavedSearch.user_id != player.user_id)
        .all()
    )
    for search in searches:
        try:
            filters = json.loads(search.filters_json or "{}")
        except ValueError:
            continue
        if not player_matches_filters(player, filters):
            continue
        db.add(
            models_product.SavedSearchHit(
                search_id=search.id, player_user_id=player.user_id
            )
        )
        try:
            db.commit()
        except IntegrityError:
            db.rollback()  # bu oyuncu için zaten bildirildi
            continue
        create_notification(
            db,
            user_id=search.user_id,
            kind="saved_search_match",
            title=f"“{search.name}” aramana yeni oyuncu",
            body=f"{player.name} · {player.position or 'Mevki yok'} · OVR {player.overall_rating}",
            payload={"player_id": player.id, "saved_search_id": search.id},
        )
        sent += 1
    return sent


# ─────────────────────────────── Sıralama tablosu ───────────────────────────────


def leaderboard(
    db: Session,
    *,
    viewer: models.User,
    age_group: Optional[str],
    position: Optional[str],
    city: Optional[str],
    limit: int = 10,
) -> dict[str, Any]:
    from services.player_discovery import discover_players_as_dicts

    group = (age_group or "").strip().upper() or None
    max_age = AGE_GROUPS.get(group) if group else None
    if group and max_age is None:
        raise HTTPException(status_code=400, detail="Geçersiz yaş grubu.")

    players = discover_players_as_dicts(
        db,
        viewer=viewer,
        position=position,
        max_age=max_age,
        city=city,
    )
    top = players[: max(1, min(limit, 50))]
    entries = []
    for rank, p in enumerate(top, start=1):
        entries.append(
            {
                "rank": rank,
                "id": p["id"],
                "user_id": p["user_id"],
                "name": p["name"],
                "age": p["age"],
                "position": p["position"],
                "city": p.get("city"),
                "overall_rating": p.get("overall_rating"),
                "profile_image_url": p.get("profile_image_url"),
                "rising_7d": p.get("rising_7d", False),
                "is_me": p["user_id"] == viewer.id,
            }
        )
    return {
        "age_group": group,
        "position": position,
        "city": city,
        "total": len(players),
        "entries": entries,
    }
