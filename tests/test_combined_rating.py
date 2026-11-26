"""AI + scout topluluk puanı birleşimi."""
import pytest

from services.combined_rating import (
    apply_combined_to_player_payload,
    build_combined_rating,
)


def test_no_scouts_uses_ai_only():
    out = build_combined_rating(80, {"rating_count": 0, "OVR": None})
    assert out["display_ovr"] == 80
    assert out["community_ovr"] is None
    assert out["label"] == "ai_only"
    assert out["weights"] == {"ai": 1.0, "community": 0.0}


def test_no_ai_and_no_scouts_has_no_rating():
    out = build_combined_rating(0, {})
    assert out["display_ovr"] is None
    assert out["ai_ovr"] is None


@pytest.mark.parametrize("count", [1, 2])
def test_few_scouts_weight_ai_heavier(count):
    out = build_combined_rating(80, {"rating_count": count, "OVR": 60})
    assert out["label"] == "ai_heavy"
    assert out["combined_ovr"] == round(80 * 0.70 + 60 * 0.30)


def test_three_scouts_weight_community_heavier():
    out = build_combined_rating(80, {"rating_count": 3, "OVR": 60})
    assert out["label"] == "balanced"
    assert out["combined_ovr"] == round(80 * 0.45 + 60 * 0.55)


def test_community_only_when_ai_missing():
    out = build_combined_rating(0, {"rating_count": 2, "OVR": 73})
    assert out["combined_ovr"] == 73
    assert out["ai_ovr"] is None


def test_values_are_clamped():
    out = build_combined_rating(250, {"rating_count": 5, "OVR": 400})
    assert out["ai_ovr"] == 100
    assert out["community_ovr"] == 100
    assert out["combined_ovr"] == 100


def test_payload_keeps_ai_ovr_for_card_and_shows_combined():
    payload = apply_combined_to_player_payload(
        {"name": "x"}, ai_ovr=80, community={"rating_count": 3, "OVR": 60}
    )
    assert payload["overall_rating"] == 69
    assert payload["fifa_ovr"] == 80
    assert payload["community_ovr"] == 60
