"""Futbolcu profil tamamlama yüzdesi.

Profil alanları (şehir, kulüp, boy…) analiz oturumlarında tutulur. Oyuncu
kişi bazında tek profile sahip olduğu için alanlar tüm oturumlarda aynı
tutulur; eski kayıtlarda dağınık kalmış değerler için en güncel dolu değer
kullanılır.
"""
from __future__ import annotations

from typing import Any, Optional

from sqlalchemy.orm import Session

import models
import models_multivideo

PROFILE_FIELDS = (
    "profile_image_url",
    "city",
    "club_name",
    "club_history",
    "preferred_foot",
    "height_cm",
    "weight_kg",
)

# (anahtar, etiket, puan, neden önemli) — puanların toplamı 100.
ITEMS: tuple[tuple[str, str, int, str], ...] = (
    ("analysis", "Video analizi", 20, "Keşfet'te görünmek için en az bir analizin olmalı."),
    ("photo", "Profil fotoğrafı", 15, "Fotoğraflı profiller scout'un aklında kalır."),
    ("city", "Şehir", 15, "Şehre göre arayan scout'lar seni bulsun."),
    ("birth_date", "Doğum tarihi", 10, "Doğru yaş grubunun sıralamasında yer al."),
    ("phone", "Telefon numarası", 10, "İletişim isteğini onaylayınca scout sana ulaşabilsin."),
    ("club", "Kulüp", 10, "Scout'lar şu an hangi takımda oynadığını görsün."),
    ("foot", "Kullandığın ayak", 8, "Sağ, sol ya da iki ayak: scout'ların ilk baktığı bilgi."),
    ("height", "Boy", 7, "Mevki değerlendirmesinde boy önemli."),
    ("weight", "Kilo", 5, "Fiziksel profilini tamamlar."),
)
assert sum(points for _, _, points, _ in ITEMS) == 100

COMPLETE_BADGE_THRESHOLD = 100


def _filled(value: Any) -> bool:
    if value is None:
        return False
    if isinstance(value, str):
        return bool(value.strip())
    return True


def merged_profile_fields(db: Session, user_id: int) -> dict[str, Any]:
    """Kullanıcının tüm oturumlarından alan başına en güncel dolu değer."""
    sessions = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.user_id == user_id)
        .order_by(models_multivideo.PlayerMultiVideo.id.desc())
        .all()
    )
    merged: dict[str, Any] = {field: None for field in PROFILE_FIELDS}
    for session in sessions:
        for field in PROFILE_FIELDS:
            if merged[field] is None and _filled(getattr(session, field, None)):
                merged[field] = getattr(session, field)
    return merged


def apply_profile_to_all_sessions(
    db: Session, user_id: int, values: dict[str, Any]
) -> None:
    """Profil değişikliği oyuncunun bütün analiz oturumlarına yazılır."""
    if not values:
        return
    sessions = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.user_id == user_id)
        .all()
    )
    for session in sessions:
        for field, value in values.items():
            if field in PROFILE_FIELDS:
                setattr(session, field, value)


def copy_profile_into(
    db: Session, user_id: int, session: models_multivideo.PlayerMultiVideo
) -> None:
    """Yeni analiz oturumu, oyuncunun mevcut profil bilgileriyle başlar."""
    for field, value in merged_profile_fields(db, user_id).items():
        if value is not None and not _filled(getattr(session, field, None)):
            setattr(session, field, value)


def _done_flags(
    *,
    user: Optional[models.User],
    profile: dict[str, Any],
    has_analysis: bool,
) -> dict[str, bool]:
    photo = _filled(profile.get("profile_image_url")) or _filled(
        getattr(user, "profile_image_url", None)
    )
    city = _filled(profile.get("city")) or _filled(getattr(user, "city", None))
    return {
        "analysis": has_analysis,
        "photo": photo,
        "city": city,
        "birth_date": getattr(user, "birth_date", None) is not None,
        "phone": _filled(getattr(user, "phone_number", None)),
        "club": _filled(profile.get("club_name")),
        "foot": _filled(profile.get("preferred_foot")),
        "height": _filled(profile.get("height_cm")),
        "weight": _filled(profile.get("weight_kg")),
    }


def completion_percent(
    *,
    user: Optional[models.User],
    profile: dict[str, Any],
    has_analysis: bool,
) -> int:
    done = _done_flags(user=user, profile=profile, has_analysis=has_analysis)
    return sum(points for key, _, points, _ in ITEMS if done[key])


def session_completion_percent(
    session: models_multivideo.PlayerMultiVideo, owner: Optional[models.User]
) -> int:
    """Keşfet listesi için (ek sorgu yok): oturumdaki profil + sahibi."""
    profile = {field: getattr(session, field, None) for field in PROFILE_FIELDS}
    has_analysis = (session.analysis_status or "") == "completed" or bool(
        session.ai_summary_report
    )
    return completion_percent(user=owner, profile=profile, has_analysis=has_analysis)


def _headline(percent: int) -> str:
    if percent >= 100:
        return "Profilin tam! Keşfet'te “Profili tam” rozetiyle görünüyorsun."
    if percent >= 75:
        return "Az kaldı! Profilini tamamla, Keşfet'te öne çık."
    if percent >= 40:
        return "Profilini doldurdukça scout'lar seni daha kolay bulur."
    return "Profilini tamamla, scout'lar seni tanısın."


def profile_completion(db: Session, user: models.User) -> dict[str, Any]:
    profile = merged_profile_fields(db, user.id)
    has_analysis = (
        db.query(models_multivideo.PlayerMultiVideo.id)
        .filter(models_multivideo.PlayerMultiVideo.user_id == user.id)
        .filter(models_multivideo.PlayerMultiVideo.analysis_status == "completed")
        .first()
        is not None
    )
    done = _done_flags(user=user, profile=profile, has_analysis=has_analysis)
    items = [
        {"key": key, "label": label, "points": points, "hint": hint, "done": done[key]}
        for key, label, points, hint in ITEMS
    ]
    percent = sum(i["points"] for i in items if i["done"])
    missing = [i for i in items if not i["done"]]
    return {
        "percent": percent,
        "headline": _headline(percent),
        "badge": percent >= COMPLETE_BADGE_THRESHOLD,
        "items": items,
        "next": missing[0] if missing else None,
    }
