"""Oyuncu verisine erişim kuralları.

Oyuncuların çoğu reşit değil; bu yüzden kişisel veri (telefon) varsayılan
olarak hiçbir yanıtta yer almaz ve analiz oturumları yalnızca sahibine,
admine ve (Keşfet'te yayında olan oturumlar için) onaylı scout'lara açıktır.
"""
from __future__ import annotations

from datetime import datetime, timezone
from typing import Optional

from fastapi import HTTPException
from sqlalchemy.orm import Session

import models
import models_multivideo
import models_product

ROLE_ADMIN = "admin"
ROLE_SCOUT = "scout"


def role_of(user: Optional[models.User]) -> str:
    return ((user.role if user else "") or "").strip().lower()


def is_admin(user: Optional[models.User]) -> bool:
    return role_of(user) == ROLE_ADMIN


def is_scout(user: Optional[models.User]) -> bool:
    return role_of(user) == ROLE_SCOUT


def user_age(user: Optional[models.User]) -> Optional[int]:
    if user is None:
        return None
    if user.birth_date is not None:
        birth = user.birth_date
        today = datetime.now(birth.tzinfo or timezone.utc)
        years = today.year - birth.year
        if (today.month, today.day) < (birth.month, birth.day):
            years -= 1
        return years
    return user.age


def is_minor(user: Optional[models.User]) -> bool:
    """Yaş bilinmiyorsa temkinli davran: reşit değil say."""
    age = user_age(user)
    return age is None or age < 18


def ensure_can_view_session(
    user: models.User, player: models_multivideo.PlayerMultiVideo
) -> None:
    """Analiz oturumunu görme yetkisi; yoksa 404 (varlığını sızdırma)."""
    if player.user_id == user.id or is_admin(user):
        return
    if is_scout(user) and bool(getattr(player, "discover_visible", False)):
        return
    raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")


def ensure_owner_or_admin(
    user: models.User, player: models_multivideo.PlayerMultiVideo
) -> None:
    if player.user_id == user.id or is_admin(user):
        return
    raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")


def contact_statuses_for(
    db: Session, viewer: Optional[models.User], player_user_ids: list[int]
) -> dict[int, str]:
    """Scout'un bu oyunculara gönderdiği isteklerin durumu."""
    if not viewer or not is_scout(viewer) or not player_user_ids:
        return {}
    rows = (
        db.query(
            models_product.ContactRequest.player_user_id,
            models_product.ContactRequest.status,
        )
        .filter(models_product.ContactRequest.scout_id == viewer.id)
        .filter(models_product.ContactRequest.player_user_id.in_(set(player_user_ids)))
        .all()
    )
    return {uid: status for uid, status in rows}


def apply_contact_privacy(
    payload: dict,
    *,
    viewer: Optional[models.User],
    owner: Optional[models.User],
    status: Optional[str],
) -> dict:
    """Telefonu yalnızca sahibine, admine ve onaylı isteği olan scout'a göster."""
    owner_id = payload.get("user_id")
    can_see = bool(
        owner
        and viewer
        and (
            viewer.id == owner_id
            or is_admin(viewer)
            or (is_scout(viewer) and status == "approved")
        )
    )
    payload["phone_number"] = owner.phone_number if can_see else None
    if is_scout(viewer) and viewer.id != owner_id:
        payload["contact_status"] = status or "none"
    return payload
