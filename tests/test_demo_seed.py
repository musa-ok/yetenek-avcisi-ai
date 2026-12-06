"""Sunum verisi: hesaplar giriş yapabilmeli, ekranların ihtiyaç duyduğu veri dolu olmalı."""
import pytest

import demo_seed
import models

PASSWORD = "test-sunum"


@pytest.fixture
def seeded(client, db):
    assert demo_seed.seed_demo(db, password=PASSWORD, reset=True)
    yield
    demo_seed.reset_demo(db)


def _login(client, email):
    res = client.post("/auth/login", json={"email": email, "password": PASSWORD})
    assert res.status_code == 200, (email, res.text)
    return {"Authorization": f"Bearer {res.json()['access_token']}"}


def test_every_presentation_account_can_log_in(client, seeded):
    roles = {}
    for _, email in demo_seed.ACCOUNTS:
        roles[email] = client.get("/me", headers=_login(client, email)).json()["role"]
    assert roles == {
        demo_seed.PLAYER_EMAIL: "Futbolcu",
        demo_seed.ADULT_PLAYER_EMAIL: "Futbolcu",
        demo_seed.NEW_PLAYER_EMAIL: "Futbolcu",
        demo_seed.SCOUT_EMAIL: "Scout",
        demo_seed.PENDING_SCOUT_EMAIL: "pending_scout",
        demo_seed.ADMIN_EMAIL: "admin",
    }


def test_player_accounts_show_progress_and_requests(client, seeded):
    arda = _login(client, demo_seed.PLAYER_EMAIL)
    assert client.get("/me/profile-completion", headers=arda).json()["percent"] == 85
    assert client.get("/players/multivideo/mine", headers=arda).json()["total"] == 3
    incoming = client.get("/contact-requests/incoming", headers=arda).json()["requests"]
    pending = [r for r in incoming if r["status"] == "pending"]
    assert len(pending) == 1 and pending[0]["requires_guardian"] is True
    assert client.get("/me/profile-views", headers=arda).json()["unique_scouts"] == 3

    emre = _login(client, demo_seed.ADULT_PLAYER_EMAIL)
    assert client.get("/me/profile-completion", headers=emre).json()["percent"] == 100
    emre_pending = [
        r for r in client.get("/contact-requests/incoming", headers=emre).json()["requests"]
        if r["status"] == "pending"
    ]
    assert len(emre_pending) == 1 and emre_pending[0]["requires_guardian"] is False

    new = _login(client, demo_seed.NEW_PLAYER_EMAIL)
    assert client.get("/me/profile-completion", headers=new).json()["percent"] == 0


def test_scout_sees_discovery_tools_and_contact_privacy(client, seeded):
    scout = _login(client, demo_seed.SCOUT_EMAIL)
    players = client.get("/players", headers=scout).json()
    players = players if isinstance(players, list) else players["items"]
    assert len(players) == len(demo_seed.PLAYERS)
    ids = {p["name"]: p["id"] for p in players}

    emre = client.get(f"/players/{ids['Emre Karaca']}", headers=scout).json()
    arda = client.get(f"/players/{ids['Arda Yıldız']}", headers=scout).json()
    assert emre["contact_status"] == "approved" and emre.get("phone_number")
    assert arda.get("contact_status") in (None, "none") and not arda.get("phone_number")

    assert len(client.get("/saved-searches", headers=scout).json()["searches"]) == 2
    assert len(client.get("/contact-requests/outgoing", headers=scout).json()["requests"]) == 3
    board = client.get("/leaderboard", headers=scout, params={"age_group": "U17"}).json()
    assert board["entries"] and all(e["age"] <= 17 for e in board["entries"])

    admin = _login(client, demo_seed.ADMIN_EMAIL)
    pending = client.get("/admin/pending-scouts", headers=admin).json()
    assert [p["full_name"] for p in pending] == ["Hakan Er"]


def test_seed_is_idempotent_and_reset_removes_everything(client, db):
    assert demo_seed.seed_demo(db, password=PASSWORD, reset=True)
    assert demo_seed.seed_demo(db, password=PASSWORD) is None
    assert demo_seed.reset_demo(db) == len(demo_seed.demo_emails())
    assert db.query(models.User).filter(models.User.email.in_(demo_seed.demo_emails())).count() == 0
    for table in models.Base.metadata.sorted_tables:
        if table.name != "users":
            # Diğer testlerin satırları kalabilir; demo kullanıcılarına bağlı satır kalmamalı.
            for col in table.columns:
                if any(fk.column.table.name == "users" for fk in col.foreign_keys):
                    orphans = db.execute(
                        table.select().where(~col.in_(db.query(models.User.id)) & col.isnot(None))
                    ).fetchall()
                    assert not orphans, table.name


def test_live_database_needs_explicit_password(monkeypatch, db):
    monkeypatch.delenv("DEMO_SEED_PASSWORD", raising=False)
    monkeypatch.setattr(demo_seed, "DATABASE_URL", "postgresql://render/db")
    assert demo_seed.demo_password() is None
    assert demo_seed.seed_demo(db) is None
    assert not demo_seed.is_seeded(db)
    monkeypatch.setenv("DEMO_SEED_PASSWORD", "canli-sifre")
    assert demo_seed.demo_password() == "canli-sifre"


def test_live_startup_seeds_only_when_password_is_set(monkeypatch, db):
    """Render'da AUTO_CREATE_TABLES kapalı: seed yalnızca DEMO_SEED_PASSWORD ile çalışır."""
    import app_factory

    monkeypatch.setattr(app_factory, "AUTO_CREATE_TABLES", False)
    monkeypatch.setenv("SEED_DEMO_DATA", "true")
    monkeypatch.delenv("DEMO_SEED_PASSWORD", raising=False)
    demo_seed.reset_demo(db)
    app_factory.create_app()
    assert not demo_seed.is_seeded(db)

    monkeypatch.setenv("DEMO_SEED_PASSWORD", PASSWORD)
    app_factory.create_app()
    try:
        assert demo_seed.is_seeded(db)
    finally:
        demo_seed.reset_demo(db)
