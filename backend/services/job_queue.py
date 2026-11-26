"""Analiz işlerini kuyruğa alma.

`ANALYSIS_QUEUE=redis` ve `REDIS_URL` ayarlıysa işler Redis'teki `analysis`
kuyruğuna (RQ) gider ve ayrı bir worker süreci çalıştırır:

    cd backend && rq worker analysis --url "$REDIS_URL"

Böylece API yeniden başlasa da iş kaybolmaz ve birden çok API örneği aynı
kuyruğu paylaşır. Ayar yoksa (yerel geliştirme) FastAPI `BackgroundTasks`
ile aynı süreçte çalışır.
"""
from __future__ import annotations

import logging
import os
from typing import Callable, Optional

from fastapi import BackgroundTasks

logger = logging.getLogger(__name__)

QUEUE_NAME = "analysis"
# Uzun maç özetleri için Gemini yüklemesi + analiz (sn).
JOB_TIMEOUT_SEC = int(os.getenv("ANALYSIS_JOB_TIMEOUT_SEC", "1200"))

_queue = None


def queue_enabled() -> bool:
    return (
        os.getenv("ANALYSIS_QUEUE", "").strip().lower() == "redis"
        and bool(os.getenv("REDIS_URL", "").strip())
    )


def get_queue():
    """RQ kuyruğu (yapılandırılmamışsa None)."""
    global _queue
    if _queue is not None:
        return _queue
    if not queue_enabled():
        return None
    try:
        from redis import Redis
        from rq import Queue
    except ImportError:
        logger.warning("ANALYSIS_QUEUE=redis ama rq/redis kurulu değil; BackgroundTasks kullanılıyor.")
        return None
    _queue = Queue(QUEUE_NAME, connection=Redis.from_url(os.environ["REDIS_URL"]))
    return _queue


def set_queue(queue) -> None:
    """Testler için kuyruğu değiştir (None: varsayılan davranış)."""
    global _queue
    _queue = queue


def enqueue_analysis(
    func: Callable[[int], dict],
    player_id: int,
    background_tasks: Optional[BackgroundTasks],
) -> str:
    """İşi kuyruğa al. Dönüş: "queue" veya "background"."""
    queue = get_queue()
    if queue is not None:
        try:
            queue.enqueue(
                f"{func.__module__}.{func.__name__}",
                player_id,
                job_timeout=JOB_TIMEOUT_SEC,
                result_ttl=3600,
                failure_ttl=7 * 24 * 3600,
                description=f"{func.__name__}(player_id={player_id})",
            )
            return "queue"
        except Exception:
            # Redis erişilemezse analizi kaybetmektense süreç içinde çalıştır.
            logger.exception("Analiz kuyruğa alınamadı (player_id=%s); süreç içinde çalışacak.", player_id)
    if background_tasks is None:
        func(player_id)
    else:
        background_tasks.add_task(func, player_id)
    return "background"
