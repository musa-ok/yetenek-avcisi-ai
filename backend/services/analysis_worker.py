"""Multivideo AI analizi — slot bazlı (v1) + arka plan görevi."""
from __future__ import annotations

import logging
import os
import shutil
import urllib.request
import uuid as _uuid

from sqlalchemy.orm import Session
from sqlalchemy.orm.attributes import flag_modified

import models
import models_multivideo
import vision
from database import SessionLocal
from services import slot_scoring
from services.notification_helpers import notify_shortlist_watchers_analysis
from services.sprint_timing import apply_sprint_timing_to_slot
from services.multivideo_slots import (
    apply_slot_analysis_result,
    ordered_analysis_items,
)


logger = logging.getLogger(__name__)

# İstisna metni kullanıcıya gösterilmez; ayrıntı loglara yazılır.
GENERIC_ANALYSIS_ERROR = (
    "Analiz sırasında beklenmeyen bir sorun oluştu. Lütfen tekrar deneyin."
)

AI_UNAVAILABLE_MESSAGES = {
    "quota": (
        "Yapay zekâ servisi şu an yoğun (kullanım kotası doldu). Videon kaydedildi; "
        "analizi biraz sonra tekrar başlatabilirsin. Günlük hakkından düşülmedi."
    ),
    "config": (
        "Yapay zekâ servisi şu an kullanılamıyor. Videon kaydedildi; sorun giderilince "
        "analizi tekrar başlatabilirsin. Günlük hakkından düşülmedi."
    ),
    "unavailable": (
        "Yapay zekâ servisine şu an ulaşılamadı. Videon kaydedildi; birkaç dakika sonra "
        "tekrar dene. Günlük hakkından düşülmedi."
    ),
}


def _refund_daily_quota(db, user_id) -> None:
    """Teknik hatada kullanıcının günlük analiz hakkını geri ver."""
    user = db.query(models.User).filter(models.User.id == user_id).first()
    if user and (user.daily_analyses_count or 0) > 0:
        user.daily_analyses_count -= 1


def _download_item_to_tmp(player_id: int, idx: int, url: str) -> str | None:
    tmp = f"/tmp/fin_{player_id}_{idx}_{_uuid.uuid4()}.mp4"
    try:
        if url.startswith("/static/"):
            candidates = [
                # StorageService ile aynı dizin (LOCAL_STORAGE_PATH ayarlıysa).
                os.path.join(
                    os.getenv("LOCAL_STORAGE_PATH", "static/videos"),
                    os.path.basename(url),
                ),
                os.path.join(os.path.dirname(__file__), "..", url.lstrip("/")),
                os.path.join(os.getcwd(), url.lstrip("/")),
            ]
            for c in candidates:
                if os.path.exists(c):
                    shutil.copy(c, tmp)
                    return tmp
        elif url.startswith("http"):
            urllib.request.urlretrieve(url, tmp)
            return tmp
        elif os.path.exists(url):
            shutil.copy(url, tmp)
            return tmp
    except Exception:
        logger.exception("Video indirilemedi (player_id=%s, idx=%s)", player_id, idx)
    return None


def _notify_player_analysis_failed(
    db: Session, player: models_multivideo.PlayerMultiVideo, error_message: str
) -> None:
    if not player.user_id:
        return
    from services.notifications import notify_analysis_failed

    notify_analysis_failed(
        db,
        player.user_id,
        player.id,
        player.name or "Oyuncun",
        error_message,
    )


def _notify_player_analysis_success(
    db: Session,
    player: models_multivideo.PlayerMultiVideo,
    *,
    old_ovr: int,
) -> None:
    if not player.user_id:
        return
    from services.notifications import (
        notify_ovr_changed,
        notify_player_owner_analysis_done,
    )

    new_ovr = int(player.overall_rating or 0)
    notify_player_owner_analysis_done(
        db, player.user_id, player.name or "Oyuncun", player.id
    )
    if old_ovr > 0 and new_ovr > 0 and old_ovr != new_ovr:
        notify_ovr_changed(
            db,
            player.user_id,
            player.id,
            player.name or "Oyuncun",
            old_ovr,
            new_ovr,
        )
    notify_shortlist_watchers_analysis(
        db,
        player_id=player.id,
        player_name=player.name or "Oyuncu",
        player_user_id=player.user_id,
    )


def _notify_saved_searches(db: Session, player: models_multivideo.PlayerMultiVideo) -> None:
    """Bildirim hatası analiz sonucunu bozmasın."""
    try:
        from services.engagement import notify_saved_search_matches

        db.refresh(player)
        notify_saved_search_matches(db, player)
    except Exception:
        logger.exception("Kayıtlı arama bildirimi gönderilemedi (player_id=%s)", player.id)
        db.rollback()


def run_multivideo_finalize(player_id: int) -> dict:
    db = SessionLocal()
    temp_paths: list[str] = []
    try:
        player = (
            db.query(models_multivideo.PlayerMultiVideo)
            .filter(models_multivideo.PlayerMultiVideo.id == player_id)
            .first()
        )
        if not player:
            return {"ok": False, "error": "Oyuncu bulunamadı."}

        player.analysis_status = "processing"
        player.analysis_error = None
        db.commit()

        if not player.is_complete:
            player.analysis_status = "failed"
            player.analysis_error = "Tüm videolar yüklenmedi."
            db.commit()
            _notify_player_analysis_failed(db, player, player.analysis_error)
            return {"ok": False, "error": player.analysis_error}

        items = ordered_analysis_items(player)
        slot_results: list[dict] = []

        for idx, item in enumerate(items, 1):
            url = item.get("url")
            if not url:
                continue
            local = _download_item_to_tmp(player_id, idx, url)
            if not local:
                continue
            temp_paths.append(local)

            label = item.get("label") or item.get("skill") or ""
            result = vision.analyze_slot_video(
                local,
                player.position or "",
                label,
                slot=item.get("slot"),
                phase=item.get("phase"),
            )

            phase = item.get("phase")
            if phase == "flat":
                result = apply_sprint_timing_to_slot(
                    result, local, distance_m=20.0, age=player.age
                )
            elif phase == "uphill":
                result = apply_sprint_timing_to_slot(
                    result, local, distance_m=10.0, age=player.age
                )

            if not result.get("compatible", True):
                err_msg = vision._normalize_mismatch_message(
                    result.get("message") or result.get("observation") or ""
                )
                prev_ovr = player.previous_overall_rating
                player.analysis_status = "failed"
                player.analysis_error = err_msg
                player.ai_summary_report = None
                player.ai_strengths = []
                player.ai_improvements = []
                player.skill_scores = {}
                if prev_ovr and prev_ovr > 35:
                    player.overall_rating = prev_ovr
                else:
                    player.overall_rating = 0
                db.commit()
                _notify_player_analysis_failed(db, player, err_msg)
                return {
                    "ok": False,
                    "error": err_msg,
                    "mismatch": True,
                    "retryable": True,
                    "player": player.to_dict(),
                }

            score = int(result.get("score") or 40)
            obs = result.get("observation") or ""
            timing_sec = result.get("timing_sec")
            try:
                timing_sec = float(timing_sec) if timing_sec is not None else None
            except (TypeError, ValueError):
                timing_sec = None
            apply_slot_analysis_result(
                player,
                slot=int(item.get("slot") or 0),
                phase=item.get("phase"),
                is_kosu=bool(item.get("is_kosu")),
                score=score,
                analysis_text=obs,
                timing_sec=timing_sec,
                timing_source=result.get("timing_source"),
                timing_estimated=result.get("timing_estimated"),
            )
            slot_results.append({**result, **item})

        if not slot_results:
            player.analysis_status = "failed"
            player.analysis_error = "Videolar hazırlanamadı. Lütfen tekrar deneyin."
            db.commit()
            _notify_player_analysis_failed(db, player, player.analysis_error)
            return {"ok": False, "error": player.analysis_error, "retryable": True}

        session_scores = slot_scoring.aggregate_slot_results(slot_results)
        new_breakdown = session_scores.get("slot_breakdown") or []
        old_ss = player.skill_scores if isinstance(player.skill_scores, dict) else {}
        old_breakdown = old_ss.get("slot_breakdown") or []
        merged_breakdown = slot_scoring.merge_breakdown_lists(
            old_breakdown,
            new_breakdown,
            session_position=player.position or "",
        )
        skill_scores = slot_scoring.skill_scores_from_breakdown(merged_breakdown)
        new_ovr = slot_scoring.compute_unified_ovr(
            skill_scores, player.position or ""
        )
        skill_scores = slot_scoring.ensure_fifa_six_in_skill_scores(
            skill_scores, new_ovr
        )

        from services.discover_visibility import (
            prior_session_overall_rating_for_user,
            resolve_previous_overall_before_finalize,
        )

        old_ovr = int(player.overall_rating or 0)
        prior_session_ovr = prior_session_overall_rating_for_user(
            db,
            user_id=player.user_id,
            position=player.position or "",
            exclude_player_id=player.id,
        )
        prev_ref = resolve_previous_overall_before_finalize(
            player,
            prior_session_ovr=prior_session_ovr,
        )
        if prev_ref is not None:
            player.previous_overall_rating = prev_ref
        player.overall_rating = max(1, min(100, new_ovr))
        player.skill_scores = skill_scores
        player.ai_summary_report = slot_scoring.build_scout_report(
            player.name or "",
            player.position or "",
            player.overall_rating,
            merged_breakdown,
        )
        strengths, improvements = slot_scoring.strengths_and_improvements(merged_breakdown)
        player.ai_strengths = strengths
        player.ai_improvements = improvements
        player.analysis_status = "completed"
        player.analysis_error = None

        flag_modified(player, "skill_scores")
        flag_modified(player, "ai_strengths")
        flag_modified(player, "ai_improvements")
        db.commit()

        from services.discover_visibility import refresh_discover_visibility

        refresh_discover_visibility(
            db,
            user_id=player.user_id,
            position=player.position or "",
            winner_player_id=player.id,
        )

        _notify_player_analysis_success(db, player, old_ovr=old_ovr)
        _notify_saved_searches(db, player)

        return {"ok": True, "player": player.to_dict()}
    except Exception:
        logger.exception("Analiz başarısız (player_id=%s)", player_id)
        db.rollback()
        try:
            player = (
                db.query(models_multivideo.PlayerMultiVideo)
                .filter(models_multivideo.PlayerMultiVideo.id == player_id)
                .first()
            )
            if player:
                player.analysis_status = "failed"
                player.analysis_error = GENERIC_ANALYSIS_ERROR
                db.commit()
                _notify_player_analysis_failed(db, player, player.analysis_error)
        except Exception:
            logger.exception("Analiz hata durumu yazılamadı (player_id=%s)", player_id)
        return {"ok": False, "error": GENERIC_ANALYSIS_ERROR, "retryable": True}
    finally:
        for tmp in temp_paths:
            try:
                os.remove(tmp)
            except Exception:
                pass
        db.close()


def run_highlight_finalize(player_id: int) -> dict:
    """Tek highlight videosu → AI mevki önerisi + OVR."""
    db = SessionLocal()
    temp_paths: list[str] = []
    try:
        player = (
            db.query(models_multivideo.PlayerMultiVideo)
            .filter(models_multivideo.PlayerMultiVideo.id == player_id)
            .first()
        )
        if not player:
            return {"ok": False, "error": "Oyuncu bulunamadı."}

        player.analysis_status = "processing"
        player.analysis_error = None
        db.commit()

        if not player.is_complete:
            player.analysis_status = "failed"
            player.analysis_error = "Highlight videosu yüklenmedi."
            db.commit()
            _notify_player_analysis_failed(db, player, player.analysis_error)
            return {"ok": False, "error": player.analysis_error}

        url = player.highlight_video_url
        if not url:
            player.analysis_status = "failed"
            player.analysis_error = "Highlight videosu bulunamadı."
            db.commit()
            return {"ok": False, "error": player.analysis_error}

        local = _download_item_to_tmp(player_id, 1, url)
        if not local:
            player.analysis_status = "failed"
            player.analysis_error = "Video hazırlanamadı."
            db.commit()
            return {"ok": False, "error": player.analysis_error, "retryable": True}
        temp_paths.append(local)

        result = vision.analyze_highlight_video(local)
        technical = result.get(vision.TECHNICAL_ERROR_KEY)
        if technical:
            # Yapay zekâ servisi cevap vermedi: video suçlanmaz, günlük hak iade edilir.
            err_msg = AI_UNAVAILABLE_MESSAGES.get(technical, AI_UNAVAILABLE_MESSAGES["unavailable"])
            logger.warning("Gemini analizi yapılamadı (player_id=%s, sebep=%s)", player_id, technical)
            player.analysis_status = "failed"
            player.analysis_error = err_msg
            _refund_daily_quota(db, player.user_id)
            db.commit()
            _notify_player_analysis_failed(db, player, err_msg)
            return {"ok": False, "error": err_msg, "retryable": True, "player": player.to_dict()}

        if not result.get("compatible", True) or int(result.get("overall_rating") or 0) <= 15:
            err_msg = vision._normalize_mismatch_message(
                result.get("ai_scout_report") or "Video analiz edilemedi."
            )
            player.analysis_status = "failed"
            player.analysis_error = err_msg
            db.commit()
            _notify_player_analysis_failed(db, player, err_msg)
            return {
                "ok": False,
                "error": err_msg,
                "retryable": True,
                "player": player.to_dict(),
            }

        from position_skills_config import get_position_code

        rec_pos = str(result.get("recommended_position") or "Orta Saha")
        player.recommended_position = rec_pos
        player.recommended_position_confidence = int(
            result.get("position_confidence") or 50
        )
        player.position_rationale = result.get("position_rationale")
        if not player.position or player.position_source != "user_confirmed":
            player.position = rec_pos
            player.position_code = get_position_code(rec_pos)
            player.position_source = "ai"

        breakdown = result.get("slot_breakdown") or []
        skill_scores: dict = {
            "slot_breakdown": breakdown,
            "analysis_version": "highlight_v1",
            "footage_type": result.get("footage_type"),
            "primary_focus": result.get("primary_focus"),
            "moments": result.get("key_moments") or [],
        }
        for key in (
            "pace",
            "finishing",
            "passing",
            "dribbling",
            "defending",
            "strength",
        ):
            val = result.get(key)
            if val is not None:
                skill_scores[key] = val
        new_ovr = slot_scoring.compute_unified_ovr(skill_scores, player.position or rec_pos)
        skill_scores = slot_scoring.ensure_fifa_six_in_skill_scores(skill_scores, new_ovr)

        from services.discover_visibility import (
            prior_session_overall_rating_for_user,
            resolve_previous_overall_before_finalize,
            refresh_discover_visibility,
        )

        old_ovr = int(player.overall_rating or 0)
        prior_session_ovr = prior_session_overall_rating_for_user(
            db,
            user_id=player.user_id,
            position=player.position or rec_pos,
            exclude_player_id=player.id,
        )
        prev_ref = resolve_previous_overall_before_finalize(
            player, prior_session_ovr=prior_session_ovr
        )
        if prev_ref is not None:
            player.previous_overall_rating = prev_ref

        player.overall_rating = max(1, min(100, new_ovr))
        player.skill_scores = skill_scores
        player.ai_summary_report = result.get("ai_scout_report")
        player.ai_strengths = result.get("ai_strengths") or []
        player.ai_improvements = result.get("ai_improvements") or []
        player.analysis_status = "completed"
        player.analysis_error = None

        flag_modified(player, "skill_scores")
        flag_modified(player, "ai_strengths")
        flag_modified(player, "ai_improvements")
        db.commit()

        refresh_discover_visibility(
            db,
            user_id=player.user_id,
            position=player.position or rec_pos,
            winner_player_id=player.id,
        )
        _notify_player_analysis_success(db, player, old_ovr=old_ovr)
        _notify_saved_searches(db, player)
        return {"ok": True, "player": player.to_dict()}
    except Exception:
        logger.exception("Analiz başarısız (player_id=%s)", player_id)
        db.rollback()
        try:
            player = (
                db.query(models_multivideo.PlayerMultiVideo)
                .filter(models_multivideo.PlayerMultiVideo.id == player_id)
                .first()
            )
            if player:
                player.analysis_status = "failed"
                player.analysis_error = GENERIC_ANALYSIS_ERROR
                db.commit()
                _notify_player_analysis_failed(db, player, player.analysis_error)
        except Exception:
            logger.exception("Analiz hata durumu yazılamadı (player_id=%s)", player_id)
        return {"ok": False, "error": GENERIC_ANALYSIS_ERROR, "retryable": True}
    finally:
        for tmp in temp_paths:
            try:
                os.remove(tmp)
            except Exception:
                pass
        db.close()
