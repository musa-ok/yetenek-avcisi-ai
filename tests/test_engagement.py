"""İletişim isteği, telefon gizliliği, profil görüntülenme, kayıtlı arama, sıralama."""
from datetime import datetime, timezone

import pytest


@pytest.fixture
def publish(db, make_user):
    """Keşfet'te yayında, analizi bitmiş bir oyuncu oluşturur."""
    import models_multivideo

    def _publish(*, age=16, position="Forvet", ovr=80, city="İzmir", **user_extra):
        owner = make_user(
            age=age,
            phone_number=user_extra.pop("phone_number", "+905551112233"),
            full_name=user_extra.pop("full_name", "Genç Oyuncu"),
            **user_extra,
        )
        session = models_multivideo.PlayerMultiVideo(
            user_id=owner.id,
            name=owner.full_name,
            age=age,
            position=position,
            city=city,
            overall_rating=ovr,
            skill_scores={},
            ai_summary_report="Rapor",
            analysis_status="completed",
            analysis_type="highlight_v1",
            discover_visible=True,
        )
        db.add(session)
        db.commit()
        db.refresh(session)
        return owner, session

    return _publish


def _notifications(db, user_id, kind):
    import models_product

    db.expire_all()
    return (
        db.query(models_product.AppNotification)
        .filter_by(user_id=user_id, kind=kind)
        .all()
    )


# ─────────────── Erişim ve telefon gizliliği ───────────────


def test_player_lists_require_login(client):
    for path in ("/players", "/players/discover", "/players/1", "/leaderboard"):
        assert client.get(path).status_code == 401, path


def test_phone_is_hidden_from_scouts_without_approval(
    client, publish, make_user, auth_headers
):
    owner, session = publish()
    scout = auth_headers(make_user(role="Scout"))

    listed = client.get("/players", headers=scout).json()
    row = next(p for p in listed if p["id"] == session.id)
    assert row["phone_number"] is None
    assert row["contact_status"] == "none"

    detail = client.get(f"/players/{session.id}", headers=scout).json()
    assert detail["phone_number"] is None


def test_owner_sees_own_phone(client, publish, auth_headers):
    owner, session = publish()
    detail = client.get(f"/players/{session.id}", headers=auth_headers(owner)).json()
    assert detail["phone_number"] == "+905551112233"
    assert "contact_status" not in detail


def test_unpublished_session_is_hidden_from_scouts(
    client, db, publish, make_user, auth_headers
):
    owner, session = publish()
    session.discover_visible = False
    db.commit()
    scout = auth_headers(make_user(role="Scout"))
    assert client.get(f"/players/{session.id}", headers=scout).status_code == 404


# ─────────────── İletişim isteği ───────────────


def test_contact_request_full_flow_for_minor(
    client, db, publish, make_user, auth_headers
):
    owner, session = publish(age=16)
    scout_user = make_user(role="Scout", full_name="Ali Scout")
    scout = auth_headers(scout_user)
    player = auth_headers(owner)

    sent = client.post(
        "/contact-requests",
        json={"player_id": session.id, "message": "Deneme maçına davet etmek isteriz."},
        headers=scout,
    )
    assert sent.status_code == 201, sent.text
    assert sent.json()["created"] is True
    assert sent.json()["player"]["phone_number"] is None
    assert len(_notifications(db, owner.id, "contact_request")) == 1

    again = client.post("/contact-requests", json={"player_id": session.id}, headers=scout)
    assert again.json()["created"] is False
    assert len(_notifications(db, owner.id, "contact_request")) == 1

    incoming = client.get("/contact-requests/incoming", headers=player).json()
    assert incoming["pending"] == 1
    req = incoming["requests"][0]
    assert req["scout"]["name"] == "Ali Scout"
    assert req["requires_guardian"] is True
    assert req["message"].startswith("Deneme")

    no_guardian = client.post(
        f"/contact-requests/{req['id']}/respond", json={"approve": True}, headers=player
    )
    assert no_guardian.status_code == 400

    ok = client.post(
        f"/contact-requests/{req['id']}/respond",
        json={"approve": True, "guardian_confirmed": True},
        headers=player,
    )
    assert ok.status_code == 200, ok.text
    assert ok.json()["status"] == "approved"
    assert len(_notifications(db, scout_user.id, "contact_approved")) == 1

    outgoing = client.get("/contact-requests/outgoing", headers=scout).json()["requests"]
    assert outgoing[0]["player"]["phone_number"] == "+905551112233"
    detail = client.get(f"/players/{session.id}", headers=scout).json()
    assert detail["contact_status"] == "approved"
    assert detail["phone_number"] == "+905551112233"

    other_scout = auth_headers(make_user(role="Scout"))
    assert client.get(f"/players/{session.id}", headers=other_scout).json()["phone_number"] is None

    twice = client.post(
        f"/contact-requests/{req['id']}/respond",
        json={"approve": False},
        headers=player,
    )
    assert twice.status_code == 409


def test_adult_can_approve_without_guardian(client, publish, make_user, auth_headers):
    owner, session = publish(age=19)
    scout = auth_headers(make_user(role="Scout"))
    req_id = client.post(
        "/contact-requests", json={"player_id": session.id}, headers=scout
    ).json()["id"]
    res = client.post(
        f"/contact-requests/{req_id}/respond",
        json={"approve": True},
        headers=auth_headers(owner),
    )
    assert res.status_code == 200
    assert res.json()["requires_guardian"] is False


def test_declined_request_cannot_be_resent(client, db, publish, make_user, auth_headers):
    owner, session = publish()
    scout_user = make_user(role="Scout")
    scout = auth_headers(scout_user)
    req_id = client.post(
        "/contact-requests", json={"player_id": session.id}, headers=scout
    ).json()["id"]
    client.post(
        f"/contact-requests/{req_id}/respond",
        json={"approve": False},
        headers=auth_headers(owner),
    )
    assert len(_notifications(db, scout_user.id, "contact_declined")) == 1

    again = client.post("/contact-requests", json={"player_id": session.id}, headers=scout)
    assert again.json()["created"] is False
    assert again.json()["status"] == "declined"
    assert len(_notifications(db, owner.id, "contact_request")) == 1


def test_only_scouts_send_and_only_owner_responds(
    client, publish, make_user, auth_headers
):
    owner, session = publish()
    player_headers = auth_headers(make_user())
    assert (
        client.post(
            "/contact-requests", json={"player_id": session.id}, headers=player_headers
        ).status_code
        == 403
    )
    scout = auth_headers(make_user(role="Scout"))
    req_id = client.post(
        "/contact-requests", json={"player_id": session.id}, headers=scout
    ).json()["id"]
    stranger = client.post(
        f"/contact-requests/{req_id}/respond",
        json={"approve": True, "guardian_confirmed": True},
        headers=player_headers,
    )
    assert stranger.status_code == 404


def test_contact_message_length_is_limited(client, publish, make_user, auth_headers):
    _, session = publish()
    scout = auth_headers(make_user(role="Scout"))
    res = client.post(
        "/contact-requests",
        json={"player_id": session.id, "message": "x" * 301},
        headers=scout,
    )
    assert res.status_code == 422


# ─────────────── Profil görüntülenme ───────────────


def test_profile_views_count_unique_scouts_per_day(
    client, publish, make_user, auth_headers
):
    owner, session = publish()
    first = auth_headers(make_user(role="Scout"))
    second = auth_headers(make_user(role="Scout"))
    player = auth_headers(owner)

    for headers in (first, first, second, player):
        assert client.get(f"/players/{session.id}", headers=headers).status_code == 200

    summary = client.get("/me/profile-views", headers=player).json()
    assert summary["unique_scouts"] == 2
    assert summary["all_time_unique_scouts"] == 2
    assert len(summary["daily"]) == 7
    assert summary["daily"][-1] == {
        "date": datetime.now(timezone.utc).date().isoformat(),
        "count": 2,
    }


# ─────────────── Kayıtlı arama ───────────────


def test_saved_search_crud_and_validation(client, make_user, auth_headers):
    scout = auth_headers(make_user(role="Scout"))
    created = client.post(
        "/saved-searches",
        json={
            "name": "U17 forvet",
            "filters": {"position": "Forvet", "max_age": "17", "min_ovr": 75, "city": " ", "x": 1},
        },
        headers=scout,
    )
    assert created.status_code == 201, created.text
    body = created.json()
    assert body["filters"] == {"position": "Forvet", "max_age": 17, "min_ovr": 75}

    listed = client.get("/saved-searches", headers=scout).json()["searches"]
    assert [s["id"] for s in listed] == [body["id"]]

    bad = client.post(
        "/saved-searches",
        json={"name": "bozuk", "filters": {"min_ovr": "yüksek"}},
        headers=scout,
    )
    assert bad.status_code == 400

    other = auth_headers(make_user(role="Scout"))
    assert client.delete(f"/saved-searches/{body['id']}", headers=other).status_code == 404
    assert client.delete(f"/saved-searches/{body['id']}", headers=scout).status_code == 204
    assert client.get("/saved-searches", headers=scout).json()["searches"] == []

    player = auth_headers(make_user())
    assert client.get("/saved-searches", headers=player).status_code == 403


def test_saved_search_notifies_once_per_player(db, client, publish, make_user, auth_headers):
    from services.engagement import notify_saved_search_matches

    scout_user = make_user(role="Scout")
    scout = auth_headers(scout_user)
    client.post(
        "/saved-searches",
        json={"name": "İzmir forvet", "filters": {"position": "Forvet", "min_ovr": 70, "city": "izmir"}},
        headers=scout,
    )
    _, match = publish(position="Forvet", ovr=82, city="İzmir")
    _, weak = publish(position="Forvet", ovr=60, city="İzmir")
    _, wrong_pos = publish(position="Kaleci", ovr=90, city="İzmir")

    assert notify_saved_search_matches(db, match) == 1
    assert notify_saved_search_matches(db, match) == 0, "aynı oyuncu ikinci kez bildirilmez"
    assert notify_saved_search_matches(db, weak) == 0
    assert notify_saved_search_matches(db, wrong_pos) == 0
    notes = _notifications(db, scout_user.id, "saved_search_match")
    assert len(notes) == 1
    assert "İzmir forvet" in notes[0].title


def test_player_matches_filters_edges():
    from types import SimpleNamespace

    from services.engagement import player_matches_filters

    p = SimpleNamespace(overall_rating=75, age=16, position="Forvet", city="İstanbul")
    assert player_matches_filters(p, {})
    assert player_matches_filters(p, {"min_age": 16, "max_age": 16, "min_ovr": 75, "max_ovr": 75})
    assert not player_matches_filters(p, {"max_age": 15})
    assert not player_matches_filters(p, {"min_ovr": 76})
    assert not player_matches_filters(p, {"city": "Ankara"})
    assert player_matches_filters(p, {"city": "istanbul"})
    assert player_matches_filters(SimpleNamespace(**{**vars(p), "city": "İzmir"}), {"city": "İZMİR"})
    assert not player_matches_filters(SimpleNamespace(**{**vars(p), "age": None}), {"min_age": 10})


# ─────────────── Sıralama ───────────────


def test_leaderboard_ranks_and_filters(client, publish, make_user, auth_headers):
    city = "Sıralamaköy"
    me, _ = publish(age=16, ovr=70, position="Kanat", city=city)
    publish(age=15, ovr=88, position="Kanat", city=city)
    publish(age=20, ovr=95, position="Kanat", city=city)
    publish(age=16, ovr=99, position="Kaleci", city=city)
    viewer = auth_headers(me)

    board = client.get(
        "/leaderboard",
        params={"age_group": "U17", "position": "Kanat", "city": city},
        headers=viewer,
    ).json()
    assert [e["overall_rating"] for e in board["entries"]] == [88, 70]
    assert [e["rank"] for e in board["entries"]] == [1, 2]
    assert all(e["age"] <= 17 for e in board["entries"])
    assert any(e["is_me"] for e in board["entries"])
    assert all("phone_number" not in e for e in board["entries"])

    assert client.get("/leaderboard", params={"age_group": "U99"}, headers=viewer).status_code == 400


def test_discover_city_filter_is_turkish_case_insensitive(
    client, publish, make_user, auth_headers
):
    _, session = publish(city="İzmir")
    scout = auth_headers(make_user(role="Scout"))
    for query in ("izmir", "İZMİR", "İzmir"):
        ids = [p["id"] for p in client.get("/players", params={"city": query}, headers=scout).json()]
        assert session.id in ids, query
