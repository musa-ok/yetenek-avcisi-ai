#!/usr/bin/env python3
"""Demo sürümünün gömülü verisini üretir: yetenek_avcisi/assets/demo/demo_data.json

Backend'i kendi içinde, geçici bir SQLite veritabanıyla çalıştırır; sunum
verisini (backend/demo_seed.py) kurar ve uygulamanın çağırdığı uçların gerçek
yanıtlarını kaydeder. Demo uygulama (DEMO_MODE=true) ağ isteklerini bu
kayıtlarla yanıtlar; sunucuya hiç bağlanmaz.

    backend venv'iyle: python scripts/build_demo_data.py
"""
from __future__ import annotations

import datetime as dt
import itertools
import json
import os
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "yetenek_avcisi" / "assets" / "demo" / "demo_data.json"

_tmp = tempfile.mkdtemp(prefix="demo-data-")
os.environ.update(
    {
        "DATABASE_URL": f"sqlite:///{_tmp}/demo.db",
        "ENVIRONMENT": "development",
        "AUTO_CREATE_TABLES": "true",
        "SECRET_KEY": "demo-only",
        "LOCAL_STORAGE_PATH": f"{_tmp}/videos",
        "CLOUDINARY_URL": "",
        "BREVO_SMTP_KEY": "",
        "SENTRY_DSN": "",
        "REDIS_URL": "",
        "FCM_ENABLED": "false",
        "SEED_DEMO_DATA": "false",
    }
)
sys.path.insert(0, str(ROOT / "backend"))

import email_service  # noqa: E402
import vision  # noqa: E402

vision._model = None
email_service._send_via_brevo = lambda *a, **k: True

from fastapi.testclient import TestClient  # noqa: E402

import demo_seed  # noqa: E402
from app_factory import app  # noqa: E402
from database import SessionLocal  # noqa: E402

PASSWORD = demo_seed.DEFAULT_PASSWORD
PLAYER_EMAIL = demo_seed.PLAYER_EMAIL
SCOUT_EMAIL = demo_seed.SCOUT_EMAIL
NOW = dt.datetime.now(dt.timezone.utc)


def seed(db) -> dict:
    # Fotoğraflar göreli yol: demo uygulama canlı sunucudan görsel bile çekmesin.
    return demo_seed.seed_demo(db, password=PASSWORD, now=NOW, media_base="")


def capture(client: TestClient, email: str, ids: dict, role: str) -> dict:
    login = client.post("/auth/login", json={"email": email, "password": PASSWORD})
    assert login.status_code == 200, login.text
    headers = {"Authorization": f"Bearer {login.json()['access_token']}"}
    out: dict[str, object] = {"POST /auth/login": login.json()}

    def get(path: str, params=None):
        res = client.get(path, headers=headers, params=params)
        if res.status_code == 200:
            out[f"GET {path}"] = res.json()
        return res

    paths = [
        "/me", "/notifications", "/notifications/device-status", "/auth/me/referral",
        "/players", "/leaderboard", "/me/profile-completion", "/me/profile-views",
        "/me/multivideo-profile",
    ]
    if role == "player":
        paths += ["/players/multivideo/mine", "/contact-requests/incoming"]
    else:
        paths += ["/contact-requests/outgoing", "/saved-searches", "/shortlists/mine"]
    for path in paths:
        get(path, params={"limit": 50} if path == "/leaderboard" else None)

    detail_ids = set(ids["visible"]) | (set(ids["player_sessions"]) if role == "player" else set())
    for pid in sorted(detail_ids):
        get(f"/players/{pid}")
        get(f"/players/{pid}/notes")
        get(f"/players/multivideo/{pid}/smart-summary")
        if role == "player" and pid in ids["player_sessions"]:
            get(f"/players/multivideo/{pid}")
            get(f"/players/multivideo/{pid}/analysis-status")
    for a, b in itertools.permutations(sorted(detail_ids), 2):
        res = client.get("/players/compare", headers=headers, params={"a": a, "b": b})
        if res.status_code == 200:
            out[f"GET /players/compare?a={a}&b={b}"] = res.json()
    return out


def main() -> None:
    db = SessionLocal()
    with TestClient(app) as client:
        ids = seed(db)
        data = {
            "captured_at": NOW.isoformat(),
            "accounts": {"player": PLAYER_EMAIL, "scout": SCOUT_EMAIL},
            "roles": {
                "player": capture(client, PLAYER_EMAIL, ids, "player"),
                "scout": capture(client, SCOUT_EMAIL, ids, "scout"),
            },
        }
    db.close()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    counts = {r: len(v) for r, v in data["roles"].items()}
    print(f"wrote {OUT.relative_to(ROOT)} ({OUT.stat().st_size // 1024} KB) {counts}")


if __name__ == "__main__":
    main()
