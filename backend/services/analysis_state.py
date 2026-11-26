"""Yarıda kalan (takılı) analizleri tespit et ve yeniden denenebilir yap.

Analiz `BackgroundTasks` ile aynı süreçte çalışır; süreç yeniden başlarsa iş
kaybolur ve kayıt `pending` / `processing` durumunda kalır. Durum yazıldığında
`updated_at` güncellendiği için, eşikten eski kayıtlar terk edilmiş sayılır.
"""
from __future__ import annotations

import os
from datetime import datetime, timedelta, timezone

from sqlalchemy.orm import Session

ACTIVE_STATUSES = ("pending", "processing")
STALE_AFTER = timedelta(minutes=float(os.getenv("ANALYSIS_STALE_MINUTES", "20")))
STALE_MESSAGE = "Analiz yarıda kesildi. Lütfen tekrar başlatın."


def _as_utc(value: datetime | None) -> datetime | None:
    if value is None:
        return None
    if value.tzinfo is None:
        return value.replace(tzinfo=timezone.utc)
    return value.astimezone(timezone.utc)


def is_analysis_stale(player, *, now: datetime | None = None) -> bool:
    status = (getattr(player, "analysis_status", None) or "").strip().lower()
    if status not in ACTIVE_STATUSES:
        return False
    started = _as_utc(
        getattr(player, "updated_at", None) or getattr(player, "created_at", None)
    )
    if started is None:
        return False
    current = _as_utc(now) or datetime.now(timezone.utc)
    return current - started > STALE_AFTER


def expire_stale_analysis(db: Session, player) -> bool:
    """Takılı analizi `failed` yapar. Değişiklik olduysa True döner."""
    if not is_analysis_stale(player):
        return False
    player.analysis_status = "failed"
    player.analysis_error = STALE_MESSAGE
    db.commit()
    return True
