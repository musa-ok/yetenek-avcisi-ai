"""Uygulama açılışında (AUTO_CREATE_TABLES) çalışan seed.

Sunum verisini kurar; ayrıntılar ve hesaplar için bkz. demo_seed.py.
SEED_DEMO_DATA=false ile kapatılır. Canlı veritabanında yalnızca
DEMO_SEED_PASSWORD tanımlıysa çalışır.
"""
import os

from database import SessionLocal
import models_multivideo  # noqa: F401 — SQLAlchemy mapper (User.multivideo_players)
import demo_seed


def seed() -> None:
    if os.getenv("SEED_DEMO_DATA", "true").strip().lower() in {"0", "false", "no"}:
        return
    db = SessionLocal()
    try:
        if demo_seed.seed_demo(db):
            print("[seed] Sunum verisi kuruldu:", ", ".join(e for _, e in demo_seed.ACCOUNTS))
    except Exception as exc:
        db.rollback()
        print(f"[seed] Sunum verisi kurulamadı: {exc}")
    finally:
        db.close()


if __name__ == "__main__":
    seed()
