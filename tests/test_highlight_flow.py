"""Highlight v1 completion and analysis type helpers."""
from types import SimpleNamespace

from services.multivideo_slots import player_is_complete, _analysis_type, completion_percentage


def test_highlight_complete_when_url_set():
    p = SimpleNamespace(
        analysis_type="highlight_v1",
        highlight_video_url="https://cdn.example/hl.mp4",
        position="",
    )
    assert _analysis_type(p) == "highlight_v1"
    assert player_is_complete(p) is True
    assert completion_percentage(p) == 100.0


def test_highlight_incomplete_without_url():
    p = SimpleNamespace(
        analysis_type="highlight_v1",
        highlight_video_url=None,
        position="",
    )
    assert player_is_complete(p) is False
    assert completion_percentage(p) == 0.0


def test_normalize_highlight_shooting_drill_only_finishing():
    from vision import _normalize_highlight_result

    raw = {
        "footage_type": "skill_drill",
        "primary_focus": "şut antrenmanı",
        "recommended_position": "Forvet",
        "position_confidence": 55,
        "measured_stats": {"finishing": 78},
        "overall_rating": 65,
        "pace": 70,
        "passing": 65,
        "defending": 30,
    }
    out = _normalize_highlight_result(raw)
    assert out["finishing"] == 78
    assert out["pace"] is None
    assert out["passing"] is None
    assert out["defending"] is None
    assert out["overall_rating"] == 78
    assert len(out["slot_breakdown"]) == 1
    assert out["slot_breakdown"][0]["observation"] == ""


def test_legacy_slot_without_analysis_type():
    p = SimpleNamespace(
        analysis_type=None,
        highlight_video_url=None,
        position="Forvet",
    )
    assert _analysis_type(p) == "slot_v1"
