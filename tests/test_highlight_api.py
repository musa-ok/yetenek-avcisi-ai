"""Highlight v1 — oturum, yükleme, analiz ve hata kurtarma (uçtan uca)."""
from datetime import datetime, timedelta, timezone

import pytest

FAKE_VIDEO = b"\x00\x00\x00\x18ftypmp42" + b"0" * 2048

GOOD_RESULT = {
    "compatible": True,
    "overall_rating": 78,
    "recommended_position": "Forvet",
    "position_confidence": 82,
    "position_rationale": "Ceza sahası içinde bitirici.",
    "pace": 84,
    "finishing": 80,
    "passing": 70,
    "dribbling": 78,
    "defending": None,
    "strength": None,
    "ai_scout_report": "Hızlı ve bitirici bir forvet.",
    "ai_strengths": ["Bitiricilik"],
    "ai_improvements": ["Savunma katkısı"],
    "slot_breakdown": [
        {"slot": 1, "label": "Hız", "attribute": "pace", "score": 84, "observed": True},
        {"slot": 1, "label": "Şut", "attribute": "finishing", "score": 80, "observed": True},
        {"slot": 1, "label": "Pas", "attribute": "passing", "score": 70, "observed": True},
        {"slot": 1, "label": "Dripling", "attribute": "dribbling", "score": 78, "observed": True},
    ],
}


@pytest.fixture
def player_session(client, make_user, auth_headers):
    """Video yüklenmiş, analize hazır highlight oturumu."""
    user = make_user()
    headers = auth_headers(user)
    created = client.post("/players/multivideo/create-highlight", headers=headers)
    assert created.status_code == 200, created.text
    player_id = created.json()["player"]["id"]
    uploaded = client.post(
        f"/players/multivideo/{player_id}/upload-highlight",
        headers=headers,
        files={"file": ("mac.mp4", FAKE_VIDEO, "video/mp4")},
    )
    assert uploaded.status_code == 200, uploaded.text
    assert uploaded.json()["player"]["is_complete"] is True
    return player_id, headers


def _status(client, player_id, headers):
    res = client.get(f"/players/multivideo/{player_id}/analysis-status", headers=headers)
    assert res.status_code == 200, res.text
    return res.json()


def test_requires_authentication(client):
    assert client.post("/players/multivideo/create-highlight").status_code == 401


def test_finalize_requires_uploaded_video(client, make_user, auth_headers):
    headers = auth_headers(make_user())
    player_id = client.post(
        "/players/multivideo/create-highlight", headers=headers
    ).json()["player"]["id"]
    res = client.post(
        f"/players/multivideo/{player_id}/finalize-highlight", headers=headers
    )
    assert res.status_code == 400


def test_other_user_cannot_upload_or_finalize(
    client, player_session, make_user, auth_headers
):
    player_id, _ = player_session
    stranger = auth_headers(make_user())
    upload = client.post(
        f"/players/multivideo/{player_id}/upload-highlight",
        headers=stranger,
        files={"file": ("x.mp4", FAKE_VIDEO, "video/mp4")},
    )
    assert upload.status_code == 403
    finalize = client.post(
        f"/players/multivideo/{player_id}/finalize-highlight", headers=stranger
    )
    assert finalize.status_code == 403


def test_upload_rejects_oversized_video(client, make_user, auth_headers, monkeypatch):
    from services import file_validation

    monkeypatch.setattr(file_validation, "VIDEO_MAX_BYTES", 1024)
    headers = auth_headers(make_user())
    player_id = client.post(
        "/players/multivideo/create-highlight", headers=headers
    ).json()["player"]["id"]
    res = client.post(
        f"/players/multivideo/{player_id}/upload-highlight",
        headers=headers,
        files={"file": ("buyuk.mp4", b"0" * 4096, "video/mp4")},
    )
    assert res.status_code == 413
    assert _status(client, player_id, headers)["is_complete"] is False


def test_upload_rejects_empty_file(client, make_user, auth_headers):
    headers = auth_headers(make_user())
    player_id = client.post(
        "/players/multivideo/create-highlight", headers=headers
    ).json()["player"]["id"]
    res = client.post(
        f"/players/multivideo/{player_id}/upload-highlight",
        headers=headers,
        files={"file": ("bos.mp4", b"", "video/mp4")},
    )
    assert res.status_code == 400


def test_successful_analysis_sets_position_and_scores(
    client, player_session, monkeypatch
):
    import vision

    player_id, headers = player_session
    monkeypatch.setattr(vision, "analyze_highlight_video", lambda path: dict(GOOD_RESULT))

    res = client.post(
        f"/players/multivideo/{player_id}/finalize-highlight?sync=true",
        headers=headers,
    )
    assert res.status_code == 200, res.text
    body = res.json()
    assert body["analysis_status"] == "completed"
    player = body["player"]
    assert player["position"] == "Forvet"
    assert player["recommended_position_confidence"] == 82
    assert 1 <= player["overall_rating"] <= 100
    assert player["skill_scores"]["pace"] == 84
    assert _status(client, player_id, headers)["analysis_status"] == "completed"


def test_background_analysis_completes(client, player_session, monkeypatch):
    import vision

    player_id, headers = player_session
    monkeypatch.setattr(vision, "analyze_highlight_video", lambda path: dict(GOOD_RESULT))

    res = client.post(
        f"/players/multivideo/{player_id}/finalize-highlight", headers=headers
    )
    assert res.status_code == 200
    assert res.json()["analysis_status"] == "processing"
    # TestClient arka plan görevini yanıt döndükten sonra çalıştırır.
    assert _status(client, player_id, headers)["analysis_status"] == "completed"


def test_incompatible_video_fails_and_is_retryable(
    client, player_session, monkeypatch
):
    import vision

    player_id, headers = player_session
    monkeypatch.setattr(
        vision,
        "analyze_highlight_video",
        lambda path: {"compatible": False, "ai_scout_report": "Futbol videosu değil."},
    )
    body = client.post(
        f"/players/multivideo/{player_id}/finalize-highlight?sync=true",
        headers=headers,
    ).json()
    assert body["analysis_status"] == "failed"
    assert body["retryable"] is True
    assert "Futbol videosu değil" in body["message"]


def test_crash_does_not_leak_exception_text(client, player_session, monkeypatch):
    import vision

    player_id, headers = player_session

    def boom(path):
        raise RuntimeError("psycopg2 connection string postgres://user:pw@host")

    monkeypatch.setattr(vision, "analyze_highlight_video", boom)
    body = client.post(
        f"/players/multivideo/{player_id}/finalize-highlight?sync=true",
        headers=headers,
    ).json()
    status = _status(client, player_id, headers)

    assert body["analysis_status"] == "failed"
    assert status["analysis_status"] == "failed"
    for text in (body["message"], status["analysis_error"]):
        assert "postgres" not in text
        assert "RuntimeError" not in text


def _force_status(db, player_id, status, age):
    import models_multivideo

    stamp = datetime.now(timezone.utc) - age
    db.query(models_multivideo.PlayerMultiVideo).filter(
        models_multivideo.PlayerMultiVideo.id == player_id
    ).update(
        {"analysis_status": status, "updated_at": stamp},
        synchronize_session=False,
    )
    db.commit()


@pytest.mark.parametrize("stuck_status", ["processing", "pending"])
def test_stale_analysis_is_reported_failed(client, db, player_session, stuck_status):
    player_id, headers = player_session
    _force_status(db, player_id, stuck_status, timedelta(hours=2))

    status = _status(client, player_id, headers)
    assert status["analysis_status"] == "failed"
    assert "tekrar" in status["analysis_error"].lower()


def test_recent_processing_is_left_alone(client, db, player_session):
    player_id, headers = player_session
    _force_status(db, player_id, "processing", timedelta(minutes=1))

    assert _status(client, player_id, headers)["analysis_status"] == "processing"
    res = client.post(
        f"/players/multivideo/{player_id}/finalize-highlight", headers=headers
    )
    assert res.json()["message"] == "Analiz zaten devam ediyor."


def test_stale_analysis_can_be_restarted(client, db, player_session, monkeypatch):
    import vision

    player_id, headers = player_session
    _force_status(db, player_id, "processing", timedelta(hours=2))
    monkeypatch.setattr(vision, "analyze_highlight_video", lambda path: dict(GOOD_RESULT))

    body = client.post(
        f"/players/multivideo/{player_id}/finalize-highlight?sync=true",
        headers=headers,
    ).json()
    assert body["analysis_status"] == "completed"


def test_status_and_detail_require_owner(client, player_session, make_user, auth_headers):
    player_id, _ = player_session
    assert client.get(f"/players/multivideo/{player_id}/analysis-status").status_code == 401
    assert client.get(f"/players/multivideo/{player_id}").status_code == 401

    stranger = auth_headers(make_user())
    scout = auth_headers(make_user(role="Scout"))
    for headers in (stranger, scout):
        res = client.get(
            f"/players/multivideo/{player_id}/analysis-status", headers=headers
        )
        assert res.status_code == 404
    # Keşfet'te olmayan (analizi bitmemiş) oturum scout'a da kapalı.
    assert client.get(f"/players/multivideo/{player_id}", headers=scout).status_code == 404


@pytest.mark.parametrize("kind", ["quota", "config", "unavailable"])
def test_ai_outage_is_not_blamed_on_video_and_refunds_quota(
    client, db, player_session, monkeypatch, kind
):
    """Gemini kota/anahtar/bağlantı hatası 'Uyumsuz video' değildir; günlük hak geri verilir."""
    import models
    import models_multivideo
    import vision

    player_id, headers = player_session
    monkeypatch.setattr(
        vision,
        "analyze_highlight_video",
        lambda path: {**vision._ERROR_RESULT, vision.TECHNICAL_ERROR_KEY: kind},
    )
    body = client.post(
        f"/players/multivideo/{player_id}/finalize-highlight?sync=true",
        headers=headers,
    ).json()

    assert body["analysis_status"] == "failed"
    assert body["retryable"] is True
    assert "Uyumsuz" not in body["message"]
    assert "Yapay zekâ" in body["message"]
    owner_id = db.get(models_multivideo.PlayerMultiVideo, player_id).user_id
    db.expire_all()
    assert (db.get(models.User, owner_id).daily_analyses_count or 0) == 0
