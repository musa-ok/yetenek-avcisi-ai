"""Analiz kuyruğu (RQ) ve doğrudan Cloudinary yükleme."""
import pytest

from tests.test_highlight_api import FAKE_VIDEO, GOOD_RESULT


@pytest.fixture
def highlight_session(client, make_user, auth_headers):
    headers = auth_headers(make_user())
    player_id = client.post(
        "/players/multivideo/create-highlight", headers=headers
    ).json()["player"]["id"]
    return player_id, headers


@pytest.fixture
def sync_queue(monkeypatch):
    """Gerçek Redis yerine fakeredis; işler anında (senkron) çalışır."""
    import fakeredis
    from rq import Queue

    from services import job_queue

    queue = Queue(job_queue.QUEUE_NAME, connection=fakeredis.FakeStrictRedis(), is_async=False)
    calls = []
    original = queue.enqueue

    def spy(*args, **kwargs):
        calls.append(args)
        return original(*args, **kwargs)

    monkeypatch.setattr(queue, "enqueue", spy)
    job_queue.set_queue(queue)
    yield calls
    job_queue.set_queue(None)


def test_analysis_runs_through_queue(client, highlight_session, sync_queue, monkeypatch):
    import vision

    player_id, headers = highlight_session
    client.post(
        f"/players/multivideo/{player_id}/upload-highlight",
        headers=headers,
        files={"file": ("mac.mp4", FAKE_VIDEO, "video/mp4")},
    )
    monkeypatch.setattr(vision, "analyze_highlight_video", lambda path: dict(GOOD_RESULT))

    res = client.post(f"/players/multivideo/{player_id}/finalize-highlight", headers=headers)
    assert res.json()["analysis_status"] == "processing"
    assert sync_queue == [("services.analysis_worker.run_highlight_finalize", player_id)]
    status = client.get(
        f"/players/multivideo/{player_id}/analysis-status", headers=headers
    ).json()
    assert status["analysis_status"] == "completed"


def test_queue_failure_falls_back_to_background(monkeypatch):
    from services import job_queue

    class _BrokenQueue:
        def enqueue(self, *args, **kwargs):
            raise ConnectionError("redis down")

    ran = []
    job_queue.set_queue(_BrokenQueue())
    try:
        mode = job_queue.enqueue_analysis(ran.append, 7, background_tasks=None)
    finally:
        job_queue.set_queue(None)
    assert mode == "background"
    assert ran == [7]


def test_queue_disabled_without_env(monkeypatch):
    from services import job_queue

    monkeypatch.delenv("ANALYSIS_QUEUE", raising=False)
    job_queue.set_queue(None)
    assert job_queue.get_queue() is None


def test_sign_falls_back_to_server_upload_without_cloudinary(client, highlight_session):
    player_id, headers = highlight_session
    res = client.post(f"/players/multivideo/{player_id}/upload-highlight/sign", headers=headers)
    assert res.status_code == 200
    assert res.json()["mode"] == "server"


@pytest.fixture
def fake_cloudinary(monkeypatch):
    import storage

    state = {"resource": None, "deleted": []}
    monkeypatch.setattr(storage, "cloudinary_enabled", lambda: True)
    monkeypatch.setattr(
        storage,
        "sign_direct_video_upload",
        lambda public_id: {
            "upload_url": "https://api.cloudinary.com/v1_1/demo/video/upload",
            "fields": {"public_id": public_id, "signature": "sig"},
        },
    )
    monkeypatch.setattr(storage, "fetch_video_resource", lambda public_id: state["resource"])
    monkeypatch.setattr(storage, "delete_video_resource", state["deleted"].append)
    return state


def test_direct_upload_round_trip(client, highlight_session, fake_cloudinary):
    player_id, headers = highlight_session
    signed = client.post(
        f"/players/multivideo/{player_id}/upload-highlight/sign", headers=headers
    ).json()
    assert signed["mode"] == "direct"
    assert signed["public_id"].startswith(f"videos/{player_id}_highlight_")

    fake_cloudinary["resource"] = {
        "secure_url": "https://res.cloudinary.com/demo/video/upload/v1/x.mp4",
        "bytes": 5_000_000,
    }
    res = client.post(
        f"/players/multivideo/{player_id}/upload-highlight/complete",
        headers=headers,
        data={"public_id": signed["public_id"], "upload_token": signed["upload_token"]},
    )
    assert res.status_code == 200, res.text
    player = res.json()["player"]
    assert player["highlight_video_url"].endswith("x.mp4")
    assert player["is_complete"] is True


def test_direct_upload_rejects_forged_token_and_oversize(
    client, highlight_session, fake_cloudinary, make_user, auth_headers
):
    player_id, headers = highlight_session
    signed = client.post(
        f"/players/multivideo/{player_id}/upload-highlight/sign", headers=headers
    ).json()
    complete = f"/players/multivideo/{player_id}/upload-highlight/complete"

    forged = client.post(
        complete,
        headers=headers,
        data={"public_id": "videos/baskasinin_videosu", "upload_token": signed["upload_token"]},
    )
    assert forged.status_code == 403

    stranger = client.post(
        complete,
        headers=auth_headers(make_user()),
        data={"public_id": signed["public_id"], "upload_token": signed["upload_token"]},
    )
    assert stranger.status_code == 403

    fake_cloudinary["resource"] = {"secure_url": "https://x/y.mp4", "bytes": 10**10}
    too_big = client.post(
        complete,
        headers=headers,
        data={"public_id": signed["public_id"], "upload_token": signed["upload_token"]},
    )
    assert too_big.status_code == 413
    assert fake_cloudinary["deleted"] == [signed["public_id"]]


def test_moments_are_saved_with_analysis(client, highlight_session, monkeypatch):
    import vision

    player_id, headers = highlight_session
    client.post(
        f"/players/multivideo/{player_id}/upload-highlight",
        headers=headers,
        files={"file": ("mac.mp4", FAKE_VIDEO, "video/mp4")},
    )
    moments = [{"time_sec": 42, "label": "Sol ayakla şut", "attribute": "finishing"}]
    monkeypatch.setattr(
        vision,
        "analyze_highlight_video",
        lambda path: {**GOOD_RESULT, "key_moments": moments},
    )
    body = client.post(
        f"/players/multivideo/{player_id}/finalize-highlight?sync=true", headers=headers
    ).json()
    assert body["player"]["skill_scores"]["moments"] == moments


def test_finished_analysis_triggers_saved_search(
    client, db, highlight_session, make_user, auth_headers, monkeypatch
):
    import models_product
    import vision

    scout_user = make_user(role="Scout")
    client.post(
        "/saved-searches",
        json={"name": "Forvetler", "filters": {"position": "Forvet"}},
        headers=auth_headers(scout_user),
    )
    player_id, headers = highlight_session
    client.post(
        f"/players/multivideo/{player_id}/upload-highlight",
        headers=headers,
        files={"file": ("mac.mp4", FAKE_VIDEO, "video/mp4")},
    )
    monkeypatch.setattr(vision, "analyze_highlight_video", lambda path: dict(GOOD_RESULT))
    client.post(
        f"/players/multivideo/{player_id}/finalize-highlight?sync=true", headers=headers
    )
    db.expire_all()
    hits = (
        db.query(models_product.AppNotification)
        .filter_by(user_id=scout_user.id, kind="saved_search_match")
        .all()
    )
    assert len(hits) == 1
