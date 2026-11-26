"""Slot sonuçlarından özellik puanı ve OVR üretimi."""
from services import slot_scoring


def _row(attribute, score, **extra):
    return {"slot": 1, "skill": "t", "label": "t", "attribute": attribute, "score": score, **extra}


def test_aggregate_averages_same_attribute():
    scores = slot_scoring.aggregate_slot_results(
        [_row("pace", 80), _row("pace", 90), _row("passing", 70)]
    )
    assert scores["pace"] == 85
    assert scores["passing"] == 70
    assert len(scores["slot_breakdown"]) == 3


def test_aggregate_clamps_scores():
    scores = slot_scoring.aggregate_slot_results(
        [_row("pace", 250), _row("passing", -5)]
    )
    assert scores["pace"] == 100
    assert scores["passing"] == 1


def test_merge_keeps_history_and_tags_position():
    old = [_row("pace", 60)]
    merged = slot_scoring.merge_breakdown_lists(
        old, [_row("pace", 80)], session_position="Forvet"
    )
    assert [r["score"] for r in merged] == [60, 80]
    assert merged[1]["session_position"] == "Forvet"
    assert "session_position" not in old[0], "girdi listesi değişmemeli"


def test_skill_scores_from_breakdown_skips_missing_scores():
    scores = slot_scoring.skill_scores_from_breakdown(
        [_row("finishing", 70), _row("finishing", None), _row("finishing", 90)]
    )
    assert scores["finishing"] == 80
    assert len(scores["slot_breakdown"]) == 2


def _six(**values):
    return {"slot_breakdown": [_row(attr, score) for attr, score in values.items()]}


def test_unified_ovr_without_position_is_plain_average():
    ovr = slot_scoring.compute_unified_ovr(
        _six(pace=80, finishing=70, passing=60, dribbling=90, defending=50, strength=70)
    )
    assert ovr == 70


def test_unified_ovr_counts_only_measured_attributes():
    """Breakdown'da olmayan (ölçülmemiş) değerler ortalamaya girmez."""
    scores = _six(pace=80, finishing=60)
    scores["defending"] = 10  # eski kayıtlardan kalan, ölçülmemiş değer
    assert slot_scoring.compute_unified_ovr(scores) == 70
    assert "defending" not in slot_scoring.ensure_fifa_six_in_skill_scores(scores, 70)


def test_unified_ovr_defaults_when_nothing_measured():
    assert slot_scoring.compute_unified_ovr({}) == 50


def test_unified_ovr_stays_in_range_for_every_position():
    from position_skills_config import POSITIONS

    extreme = _six(pace=100, finishing=100, passing=100, dribbling=100, defending=100, strength=100)
    for position in POSITIONS:
        assert 1 <= slot_scoring.compute_unified_ovr(extreme, position) <= 100
        assert 1 <= slot_scoring.compute_unified_ovr({}, position) <= 100
