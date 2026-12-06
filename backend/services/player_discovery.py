"""Keşfet: filtreli oyuncu listesi."""
from datetime import datetime, timedelta, timezone
from typing import Optional

from sqlalchemy import and_, or_
from sqlalchemy.orm import Session

import models_multivideo
from services.discover_visibility import is_rising_7d
from services.access import contact_statuses_for
from services.player_helpers import multivideo_to_public_dict
from services.profile_completion import session_completion_percent


def query_discoverable_players(
    db: Session,
    *,
    position: Optional[str] = None,
    min_age: Optional[int] = None,
    max_age: Optional[int] = None,
    min_ovr: Optional[int] = None,
    max_ovr: Optional[int] = None,
    city: Optional[str] = None,
    rising_7d: bool = False,
):
    q = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.discover_visible.is_(True))
        .filter(models_multivideo.PlayerMultiVideo.ai_summary_report.isnot(None))
        .filter(models_multivideo.PlayerMultiVideo.overall_rating > 35)
    )
    if position and position.strip().lower() not in ("tum", "tüm", "all", ""):
        q = q.filter(models_multivideo.PlayerMultiVideo.position == position.strip())
    if min_age is not None:
        q = q.filter(models_multivideo.PlayerMultiVideo.age >= min_age)
    if max_age is not None:
        q = q.filter(models_multivideo.PlayerMultiVideo.age <= max_age)
    if min_ovr is not None:
        q = q.filter(models_multivideo.PlayerMultiVideo.overall_rating >= min_ovr)
    if max_ovr is not None:
        q = q.filter(models_multivideo.PlayerMultiVideo.overall_rating <= max_ovr)
    if rising_7d:
        since = datetime.now(timezone.utc) - timedelta(days=7)
        q = q.filter(
            and_(
                models_multivideo.PlayerMultiVideo.updated_at.isnot(None),
                models_multivideo.PlayerMultiVideo.updated_at >= since,
                models_multivideo.PlayerMultiVideo.previous_overall_rating.isnot(None),
                models_multivideo.PlayerMultiVideo.overall_rating
                > models_multivideo.PlayerMultiVideo.previous_overall_rating,
            )
        )
    players = q.all()
    if city and city.strip():
        # SQL ILIKE Türkçe İ/ı harflerini doğru eşlemiyor ("izmir" ≠ "İzmir").
        from services.engagement import tr_casefold

        needle = tr_casefold(city)
        players = [p for p in players if needle in tr_casefold(p.city or "")]
    return players


def discover_players_as_dicts(db: Session, viewer=None, **filters):
    players = query_discoverable_players(db, **filters)
    statuses = contact_statuses_for(db, viewer, [p.user_id for p in players])
    out = []
    for p in players:
        d = multivideo_to_public_dict(
            p,
            db,
            current_user_id=viewer.id if viewer else None,
            viewer=viewer,
            contact_status=statuses.get(p.user_id),
        )
        prev = p.previous_overall_rating
        cur = d.get("overall_rating") or p.overall_rating or 0
        d["rising_7d"] = is_rising_7d(p)
        d["profile_completion"] = session_completion_percent(p, getattr(p, "owner", None))
        d["ovr_delta"] = (cur - prev) if prev is not None else None
        out.append(d)

    min_ovr = filters.get("min_ovr")
    max_ovr = filters.get("max_ovr")
    if min_ovr is not None:
        out = [x for x in out if (x.get("overall_rating") or 0) >= min_ovr]
    if max_ovr is not None:
        out = [x for x in out if (x.get("overall_rating") or 0) <= max_ovr]

    # Aynı puanda profili daha dolu oyuncu önce gelir.
    out.sort(
        key=lambda x: (x.get("overall_rating") or 0, x.get("profile_completion") or 0),
        reverse=True,
    )
    return out
