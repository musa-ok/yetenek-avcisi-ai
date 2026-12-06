"""Ortak test kurulumu.

Uygulama modülleri `backend/` kökünden (`import models`) yüklenir; bu yüzden
ortam değişkenleri ve `sys.path`, uygulama içe aktarılmadan önce ayarlanır.
Testler geçici bir SQLite dosyası kullanır; dış servislere (Gemini, e-posta)
istek atılmaz.
"""
import os
import sys
import tempfile
import uuid
from pathlib import Path

import pytest

_BACKEND = Path(__file__).resolve().parents[1] / "backend"
if str(_BACKEND) not in sys.path:
    sys.path.insert(0, str(_BACKEND))

_TMP_DIR = tempfile.mkdtemp(prefix="scoutiq-tests-")
os.environ["DATABASE_URL"] = f"sqlite:///{_TMP_DIR}/test.db"
os.environ["ENVIRONMENT"] = "development"
os.environ["AUTO_CREATE_TABLES"] = "true"
os.environ["SECRET_KEY"] = "test-secret"
os.environ["LOCAL_STORAGE_PATH"] = f"{_TMP_DIR}/videos"
# `.env` içindeki gerçek anahtarlar testlere sızmasın.
for _key in ("BREVO_SMTP_KEY", "CLOUDINARY_URL", "SENTRY_DSN", "REDIS_URL"):
    os.environ[_key] = ""
os.environ["FCM_ENABLED"] = "false"
os.environ["SEED_DEMO_DATA"] = "false"


@pytest.fixture(scope="session")
def app():
    from app_factory import app as fastapi_app

    return fastapi_app


@pytest.fixture(autouse=True)
def _no_external_calls(monkeypatch):
    """Gemini ve e-posta çağrılarını kapat."""
    import email_service
    import vision

    monkeypatch.setattr(vision, "_model", None)
    monkeypatch.setattr(email_service, "_send_via_brevo", lambda *a, **k: True)


@pytest.fixture
def client(app):
    from fastapi.testclient import TestClient

    with TestClient(app) as test_client:
        yield test_client


@pytest.fixture
def db(app):
    from database import SessionLocal

    session = SessionLocal()
    try:
        yield session
    finally:
        session.close()


@pytest.fixture
def make_user(db):
    """Doğrulanmış kullanıcı oluşturur: `make_user(role="Scout")`."""
    import auth
    import models

    def _make(role: str = "Futbolcu", password: str = "sifre123", **extra):
        user = models.User(
            full_name=extra.pop("full_name", "Test Oyuncu"),
            email=extra.pop("email", f"u{uuid.uuid4().hex[:10]}@example.com"),
            hashed_password=auth.get_password_hash(password),
            role=role,
            is_verified=extra.pop("is_verified", True),
            is_active=True,
            **extra,
        )
        db.add(user)
        db.commit()
        db.refresh(user)
        return user

    return _make


@pytest.fixture
def auth_headers(client):
    """Kullanıcı için Bearer başlığı döner (gerçek /auth/login üzerinden)."""

    def _headers(user, password: str = "sifre123") -> dict[str, str]:
        res = client.post(
            "/auth/login", json={"email": user.email, "password": password}
        )
        assert res.status_code == 200, res.text
        return {"Authorization": f"Bearer {res.json()['access_token']}"}

    return _headers
