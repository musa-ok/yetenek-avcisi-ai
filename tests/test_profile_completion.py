"""Profil tamamlama yüzdesi ve profil alanlarının oturumlar arası korunması."""
from datetime import datetime, timezone

from services.profile_completion import ITEMS


def _completion(client, headers):
    res = client.get("/me/profile-completion", headers=headers)
    assert res.status_code == 200, res.text
    return res.json()


def test_points_add_up_to_hundred():
    assert sum(points for _, _, points, _ in ITEMS) == 100


def test_empty_profile_lists_every_missing_item(client, make_user, auth_headers):
    user = make_user(phone_number=None)
    body = _completion(client, auth_headers(user))
    assert body["percent"] == 0
    assert body["badge"] is False
    assert all(not item["done"] for item in body["items"])
    assert body["next"]["key"] == "analysis"
    assert body["headline"]


def test_filling_profile_raises_percent_and_reaches_badge(
    client, db, make_user, auth_headers
):
    import models_multivideo

    user = make_user(
        phone_number="+905551112233",
        birth_date=datetime(2009, 5, 1, tzinfo=timezone.utc),
        profile_image_url="https://cdn.example/p.jpg",
    )
    headers = auth_headers(user)
    start = _completion(client, headers)["percent"]
    assert start == 10 + 10 + 15  # telefon + doğum tarihi + fotoğraf

    res = client.patch(
        "/me/multivideo-profile",
        json={
            "city": "İzmir",
            "club_name": "Altay U17",
            "preferred_foot": "Sol",
            "height_cm": 176,
            "weight_kg": 68,
        },
        headers=headers,
    )
    assert res.status_code == 200, res.text
    assert _completion(client, headers)["percent"] == 80

    db.add(
        models_multivideo.PlayerMultiVideo(
            user_id=user.id,
            name=user.full_name,
            age=16,
            position="Forvet",
            overall_rating=70,
            analysis_status="completed",
            analysis_type="highlight_v1",
        )
    )
    db.commit()
    done = _completion(client, headers)
    assert done["percent"] == 100
    assert done["badge"] is True
    assert done["next"] is None


def test_profile_survives_a_new_analysis_session(client, make_user, auth_headers):
    headers = auth_headers(make_user())
    client.patch(
        "/me/multivideo-profile",
        json={"city": "Bursa", "club_name": "Bursaspor U19", "height_cm": 181},
        headers=headers,
    )
    created = client.post("/players/multivideo/create-highlight", headers=headers).json()
    new_session = created["player"]
    profile = client.get("/me/multivideo-profile", headers=headers).json()

    assert profile["player_id"] == new_session["id"]
    assert profile["city"] == "Bursa"
    assert profile["club_name"] == "Bursaspor U19"
    assert profile["height_cm"] == 181


def test_profile_edit_updates_every_session(client, db, make_user, auth_headers):
    import models_multivideo

    user = make_user()
    headers = auth_headers(user)
    client.post("/players/multivideo/create-highlight", headers=headers)
    client.post("/players/multivideo/create-highlight", headers=headers)
    client.patch("/me/multivideo-profile", json={"club_name": "Göztepe"}, headers=headers)
    db.expire_all()
    clubs = {
        s.club_name
        for s in db.query(models_multivideo.PlayerMultiVideo).filter_by(user_id=user.id)
    }
    assert clubs == {"Göztepe"}


def test_discover_breaks_ties_by_profile_completion(
    client, db, make_user, auth_headers
):
    import models_multivideo

    city = "Eşitlikköy"

    def publish(**profile):
        owner = make_user()
        session = models_multivideo.PlayerMultiVideo(
            user_id=owner.id,
            name=owner.full_name,
            age=17,
            position="Kanat",
            overall_rating=77,
            ai_summary_report="Rapor",
            analysis_status="completed",
            analysis_type="highlight_v1",
            discover_visible=True,
            city=city,
            **profile,
        )
        db.add(session)
        db.commit()
        return session

    bare = publish()
    full = publish(club_name="Kulüp", preferred_foot="Sağ", height_cm=180, weight_kg=72)
    scout = auth_headers(make_user(role="Scout"))
    rows = client.get("/players", params={"city": city}, headers=scout).json()
    ids = [r["id"] for r in rows]
    assert ids.index(full.id) < ids.index(bare.id)
    by_id = {r["id"]: r for r in rows}
    assert by_id[full.id]["profile_completion"] > by_id[bare.id]["profile_completion"]


def test_completion_requires_login(client):
    assert client.get("/me/profile-completion").status_code == 401
