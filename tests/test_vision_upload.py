"""Gemini dosya bekleme döngüsünün zaman aşımı."""
from types import SimpleNamespace

import pytest

import vision


class _FakeFiles:
    def __init__(self, states):
        self._states = list(states)
        self.deleted = []

    def upload(self, file, config=None):
        return SimpleNamespace(name="files/abc")

    def get(self, name):
        state = self._states.pop(0) if len(self._states) > 1 else self._states[0]
        return SimpleNamespace(state=SimpleNamespace(name=state))

    def delete(self, name):
        self.deleted.append(name)


def _fake_client(states):
    return SimpleNamespace(files=_FakeFiles(states))


@pytest.fixture
def video(tmp_path):
    path = tmp_path / "v.mp4"
    path.write_bytes(b"0" * 16)
    return str(path)


@pytest.fixture(autouse=True)
def _fast_poll(monkeypatch):
    monkeypatch.setattr(vision, "_FILE_POLL_INTERVAL_SEC", 0)


def test_returns_file_when_active(monkeypatch, video):
    fake = _fake_client(["PROCESSING", "ACTIVE"])
    monkeypatch.setattr(vision, "_client", fake)
    assert vision._upload_and_wait(video).name == "files/abc"
    assert fake.files.deleted == []


def test_times_out_when_stuck_processing(monkeypatch, video):
    fake = _fake_client(["PROCESSING"])
    monkeypatch.setattr(vision, "_client", fake)
    with pytest.raises(TimeoutError):
        vision._upload_and_wait(video, timeout_sec=0)
    assert fake.files.deleted == ["files/abc"], "zaman aşımında uzak dosya temizlenmeli"


def test_failed_state_raises(monkeypatch, video):
    fake = _fake_client(["FAILED"])
    monkeypatch.setattr(vision, "_client", fake)
    with pytest.raises(RuntimeError):
        vision._upload_and_wait(video)
    assert fake.files.deleted == ["files/abc"]


def test_model_wrapper_passes_timeout_in_milliseconds(monkeypatch):
    calls = {}

    class _Models:
        def generate_content(self, *, model, contents, config):
            calls.update(model=model, contents=contents, config=config)
            return SimpleNamespace(text="{}")

    wrapper = vision._GeminiModel(
        SimpleNamespace(models=_Models()), "gemini-test", {"temperature": 0.4}
    )
    wrapper.generate_content(["x"], request_options={"timeout": 120})

    assert calls["model"] == "gemini-test"
    assert calls["config"].http_options.timeout == 120_000
    assert calls["config"].temperature == 0.4


def test_key_moments_are_cleaned_sorted_and_capped():
    raw = [
        {"time_sec": 95, "label": "  Uzak köşeye   şut ", "attribute": "finishing"},
        {"time_sec": "12", "label": "Çalım", "attribute": "dribbling"},
        {"time_sec": 12, "label": "Aynı saniye", "attribute": "pace"},
        {"time_sec": -3, "label": "Geçersiz", "attribute": "pace"},
        {"time_sec": 40, "label": "", "attribute": "pace"},
        {"time_sec": 50, "label": "Bilinmeyen alan", "attribute": "uçmak"},
        "bozuk",
    ]
    moments = vision._normalize_key_moments(raw)
    assert [m["time_sec"] for m in moments] == [12, 50, 95]
    assert moments[0] == {"time_sec": 12, "label": "Çalım", "attribute": "dribbling"}
    assert moments[1]["attribute"] is None
    assert moments[2]["label"] == "Uzak köşeye şut"
    many = [{"time_sec": i, "label": f"an {i}"} for i in range(20)]
    assert len(vision._normalize_key_moments(many)) == vision._MAX_KEY_MOMENTS
    assert vision._normalize_key_moments(None) == []


def test_ai_errors_are_classified():
    from google.genai import errors

    import vision

    quota = errors.ClientError(429, {"error": {"code": 429, "status": "RESOURCE_EXHAUSTED", "message": "Quota exceeded"}})
    bad_key = errors.ClientError(400, {"error": {"code": 400, "status": "INVALID_ARGUMENT", "message": "API key not valid. API_KEY_INVALID"}})
    assert vision.classify_ai_error(quota) == "quota"
    assert vision.classify_ai_error(bad_key) == "config"
    assert vision.classify_ai_error(TimeoutError("yavaş")) == "unavailable"


def test_generation_config_has_no_deprecated_sampling_params():
    import vision

    assert not {"temperature", "top_p", "top_k"} & set(vision._GENERATION_CONFIG)
    assert vision.GEMINI_MODEL == "gemini-3.8-flash"


def test_missing_model_falls_back_once():
    from google.genai import errors

    import vision

    calls = []

    class FakeModels:
        def generate_content(self, model, contents, config):
            calls.append(model)
            if model == "yok-model":
                raise errors.ClientError(404, {"error": {"code": 404, "status": "NOT_FOUND", "message": "model not found"}})
            return "ok"

    class FakeClient:
        models = FakeModels()

    m = vision._GeminiModel(FakeClient(), "yok-model", vision._GENERATION_CONFIG, "yedek-model")
    assert m.generate_content(["x"]) == "ok"
    assert m.generate_content(["x"]) == "ok"
    assert calls == ["yok-model", "yedek-model", "yedek-model"]
    assert m.model_name == "yedek-model"


def test_quota_error_does_not_switch_model():
    from google.genai import errors

    import vision

    class FakeModels:
        def generate_content(self, model, contents, config):
            raise errors.ClientError(429, {"error": {"code": 429, "status": "RESOURCE_EXHAUSTED", "message": "quota"}})

    class FakeClient:
        models = FakeModels()

    m = vision._GeminiModel(FakeClient(), "gemini-3.8-flash", vision._GENERATION_CONFIG, "gemini-3.5-flash-lite")
    try:
        m.generate_content(["x"])
    except errors.ClientError as exc:
        assert vision.classify_ai_error(exc) == "quota"
    assert m.model_name == "gemini-3.8-flash"
