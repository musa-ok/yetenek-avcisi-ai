"""Çoklu video / highlight oturumları: oluşturma, yükleme, analiz."""
import logging

from fastapi import APIRouter, Depends, UploadFile, File, Form, HTTPException, BackgroundTasks
from sqlalchemy.orm import Session

import models
import models_multivideo
from database import get_db
from deps import (
    get_current_user,
)
from services import player_helpers as ph
from services.analysis_state import expire_stale_analysis
from services.analysis_worker import run_multivideo_finalize, run_highlight_finalize
from services.job_queue import enqueue_analysis
from services.smart_summary import build_smart_summary
from storage import StorageService

logger = logging.getLogger(__name__)

router = APIRouter()
storage_service = StorageService()

player_to_dict = ph.player_to_dict
build_community_rating_summary = ph.build_community_rating_summary
build_community_rating_summary_mv = ph.build_community_rating_summary_mv
calculate_overall_from_position = ph.calculate_overall_from_position
multivideo_to_public_dict = ph.multivideo_to_public_dict
scout_ratings_for_multivideo = ph.scout_ratings_for_multivideo
scout_ratings_for_legacy = ph.scout_ratings_for_legacy
resolve_player_detail = ph.resolve_player_detail

@router.get("/position-skills/{position}")
def get_position_skills(position: str):
    from position_skills_config import get_skills_for_position, get_position_code
    skills = get_skills_for_position(position)
    if not skills:
        raise HTTPException(status_code=404, detail=f"Mevki bulunamadı: {position}")
    return {"position": position, "position_code": get_position_code(position), "total_skills": len(skills), "skills": skills}


@router.post("/players/multivideo/create")
def create_multivideo_player(user_id: int, name: str, birth_date: str, position: str, db: Session = Depends(get_db)):
    from position_skills_config import get_position_code
    from datetime import datetime
    position_code = get_position_code(position)
    try:
        parsed_birth_date = datetime.fromisoformat(birth_date.replace('Z', '+00:00'))
    except ValueError:
        parsed_birth_date = datetime.strptime(birth_date, "%Y-%m-%d")
    today = datetime.now()
    age = today.year - parsed_birth_date.year
    if (today.month, today.day) < (parsed_birth_date.month, parsed_birth_date.day):
        age -= 1
    
    player = models_multivideo.PlayerMultiVideo(user_id=user_id, name=name, birth_date=parsed_birth_date, age=age, position=position, position_code=position_code, overall_rating=0, skill_scores={}, ai_strengths=[], ai_improvements=[])
    db.add(player)
    db.commit()
    db.refresh(player)
    from position_skills_config import get_required_video_count
    n = get_required_video_count(position)
    return {
        "message": f"Oyuncu kaydı oluşturuldu ({age} yaş). Şimdi {n} video yükleyin.",
        "player": player.to_dict(),
    }


@router.post("/players/multivideo/create-from-auth")
def create_multivideo_player_from_auth(position: str = Form(...), db: Session = Depends(get_db), current_user: models.User = Depends(get_current_user)):
    from position_skills_config import get_position_code, get_required_video_count

    position_code = get_position_code(position)
    name = current_user.full_name or current_user.email.split('@')[0]
    age = current_user.age or 18
    n = get_required_video_count(position)

    # Her yükleme oturumu ayrı kayıt; Keşfet'te mevki başına en güncel analiz kalır.
    player = models_multivideo.PlayerMultiVideo(
        user_id=current_user.id,
        name=name,
        age=age,
        position=position,
        position_code=position_code,
        overall_rating=0,
        skill_scores={},
        ai_strengths=[],
        ai_improvements=[],
        discover_visible=False,
    )
    db.add(player)
    db.commit()
    db.refresh(player)
    return {
        "message": f"{name} için yeni analiz oturumu ({position}). Şimdi {n} video yükleyin.",
        "player": player.to_dict(),
        "reused": False,
    }


@router.post("/players/multivideo/create-highlight")
def create_highlight_player_from_auth(
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    """Tek maç özeti videosu — mevki zorunlu değil (AI önerecek)."""
    name = current_user.full_name or current_user.email.split("@")[0]
    age = current_user.age or 18
    player = models_multivideo.PlayerMultiVideo(
        user_id=current_user.id,
        name=name,
        age=age,
        position=None,
        position_code=None,
        overall_rating=0,
        skill_scores={},
        ai_strengths=[],
        ai_improvements=[],
        discover_visible=False,
        analysis_type="highlight_v1",
    )
    from services.profile_completion import copy_profile_into

    copy_profile_into(db, current_user.id, player)
    db.add(player)
    db.commit()
    db.refresh(player)
    return {
        "message": f"{name} için highlight analiz oturumu oluşturuldu. Maç özet videosunu yükleyin.",
        "player": player.to_dict(),
    }


@router.post("/players/multivideo/{player_id}/upload-highlight")
async def upload_highlight_video(
    player_id: int,
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    import os
    import uuid as _uuid

    player = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.id == player_id)
        .first()
    )
    if not player:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")
    if player.user_id != current_user.id:
        raise HTTPException(status_code=403, detail="Bu oturuma video yükleme yetkiniz yok.")
    analysis_type = getattr(player, "analysis_type", None) or "slot_v1"
    if not str(analysis_type).startswith("highlight"):
        raise HTTPException(
            status_code=400,
            detail="Bu oturum eski analiz formatında; yeni highlight oturumu başlatın.",
        )

    from services.file_validation import read_video_upload

    file_content = await read_video_upload(file)
    ext = os.path.splitext(file.filename or "")[1].lower() or ".mp4"
    try:
        video_url = storage_service.upload_video_bytes(
            file_content, f"{player_id}_highlight_{_uuid.uuid4()}{ext}"
        )
    except HTTPException:
        raise
    except Exception as exc:
        logger.exception("Highlight videosu depolanamadı (player_id=%s)", player_id)
        raise HTTPException(
            status_code=500,
            detail="Video yüklenemedi. Lütfen tekrar deneyin.",
        ) from exc

    player.highlight_video_url = video_url
    player.analysis_status = None
    player.analysis_error = None
    db.commit()
    db.refresh(player)
    return {
        "message": "Highlight videosu yüklendi. Analizi başlatabilirsiniz.",
        "player": player.to_dict(),
    }


def _owned_highlight_session(
    db: Session, player_id: int, user: models.User
) -> models_multivideo.PlayerMultiVideo:
    player = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.id == player_id)
        .first()
    )
    if not player:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")
    if player.user_id != user.id:
        raise HTTPException(status_code=403, detail="Bu oturuma video yükleme yetkiniz yok.")
    if not str(getattr(player, "analysis_type", None) or "slot_v1").startswith("highlight"):
        raise HTTPException(
            status_code=400,
            detail="Bu oturum eski analiz formatında; yeni highlight oturumu başlatın.",
        )
    return player


_DIRECT_UPLOAD_TTL_SEC = 3600


def _direct_upload_token(player_id: int, public_id: str, issued_at: int) -> str:
    import hashlib
    import hmac

    from config import get_secret_key

    message = f"{player_id}:{public_id}:{issued_at}".encode()
    digest = hmac.new(get_secret_key().encode(), message, hashlib.sha256).hexdigest()
    return f"{issued_at}.{digest}"


def _verify_direct_upload_token(player_id: int, public_id: str, token: str) -> bool:
    import hmac
    import time as _time

    try:
        issued_at = int(token.split(".", 1)[0])
    except (ValueError, AttributeError):
        return False
    if _time.time() - issued_at > _DIRECT_UPLOAD_TTL_SEC:
        return False
    expected = _direct_upload_token(player_id, public_id, issued_at)
    return hmac.compare_digest(expected, token)


@router.post("/players/multivideo/{player_id}/upload-highlight/sign")
def sign_highlight_upload(
    player_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    """İstemci videoyu doğrudan Cloudinary'ye yükleyebilsin diye imza üretir.

    Cloudinary yapılandırılmamışsa `mode: "server"` döner; istemci eski
    `upload-highlight` ucunu kullanır.
    """
    import time as _time
    import uuid as _uuid

    from services.file_validation import VIDEO_MAX_BYTES
    from storage import cloudinary_enabled, sign_direct_video_upload

    _owned_highlight_session(db, player_id, current_user)
    if not cloudinary_enabled():
        return {"mode": "server", "max_bytes": VIDEO_MAX_BYTES}

    public_id = f"videos/{player_id}_highlight_{_uuid.uuid4().hex}"
    signed = sign_direct_video_upload(public_id)
    return {
        "mode": "direct",
        "max_bytes": VIDEO_MAX_BYTES,
        "public_id": public_id,
        "upload_token": _direct_upload_token(player_id, public_id, int(_time.time())),
        **signed,
    }


@router.post("/players/multivideo/{player_id}/upload-highlight/complete")
def complete_highlight_upload(
    player_id: int,
    public_id: str = Form(...),
    upload_token: str = Form(...),
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    """Doğrudan yüklemeyi Cloudinary'den doğrulayıp oturuma bağlar."""
    from services.file_validation import VIDEO_MAX_BYTES
    from storage import delete_video_resource, fetch_video_resource

    player = _owned_highlight_session(db, player_id, current_user)
    if not _verify_direct_upload_token(player_id, public_id, upload_token):
        raise HTTPException(status_code=403, detail="Yükleme bağlantısının süresi dolmuş.")

    resource = fetch_video_resource(public_id)
    if not resource or not resource.get("secure_url"):
        raise HTTPException(status_code=400, detail="Video bulunamadı. Lütfen tekrar yükleyin.")
    if int(resource.get("bytes") or 0) > VIDEO_MAX_BYTES:
        delete_video_resource(public_id)
        raise HTTPException(
            status_code=413,
            detail=f"Video en fazla {VIDEO_MAX_BYTES // (1024 * 1024)} MB olabilir.",
        )

    player.highlight_video_url = resource["secure_url"]
    player.analysis_status = None
    player.analysis_error = None
    db.commit()
    db.refresh(player)
    return {
        "message": "Highlight videosu yüklendi. Analizi başlatabilirsiniz.",
        "player": player.to_dict(),
    }


@router.post("/players/multivideo/{player_id}/finalize-highlight")
def finalize_highlight_player(
    player_id: int,
    background_tasks: BackgroundTasks,
    sync: bool = False,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    from services.daily_quota import reserve_daily_analysis_quota

    player = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.id == player_id)
        .first()
    )
    if not player:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")
    if player.user_id != current_user.id:
        raise HTTPException(status_code=403, detail="Bu analizi başlatma yetkiniz yok.")
    if not player.is_complete:
        raise HTTPException(status_code=400, detail="Önce maç özeti videosunu yükleyin.")
    expire_stale_analysis(db, player)
    if player.analysis_status == "processing":
        return {
            "message": "Analiz zaten devam ediyor.",
            "analysis_status": "processing",
            "player_id": player_id,
        }

    reserve_daily_analysis_quota(
        db, current_user, player_analysis_status=player.analysis_status
    )

    if sync:
        result = run_highlight_finalize(player_id)
        if not result.get("ok"):
            return {
                "message": result.get("error", "Analiz başarısız."),
                "analysis_status": "failed",
                "retryable": result.get("retryable", False),
                "player": result.get("player"),
            }
        return {
            "message": "Analiz tamamlandı!",
            "analysis_status": "completed",
            "player": result.get("player"),
        }

    player.analysis_status = "pending"
    player.analysis_error = None
    db.commit()
    enqueue_analysis(run_highlight_finalize, player_id, background_tasks)
    return {
        "message": "Analiz kuyruğa alındı. Birkaç dakika içinde tamamlanacak.",
        "analysis_status": "processing",
        "player_id": player_id,
    }


@router.patch("/players/multivideo/{player_id}/confirm-position")
def confirm_highlight_position(
    player_id: int,
    position: str = Form(...),
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    from position_skills_config import get_position_code, POSITIONS

    if position not in POSITIONS:
        raise HTTPException(status_code=400, detail="Geçersiz mevki.")
    player = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.id == player_id)
        .first()
    )
    if not player:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")
    if player.user_id != current_user.id:
        raise HTTPException(status_code=403, detail="Yetkisiz.")

    from services import slot_scoring
    from sqlalchemy.orm.attributes import flag_modified

    player.position = position
    player.position_code = get_position_code(position)
    player.position_source = "user_confirmed"
    if player.skill_scores and player.analysis_status == "completed":
        ss = dict(player.skill_scores)
        new_ovr = slot_scoring.compute_unified_ovr(ss, position)
        ss = slot_scoring.ensure_fifa_six_in_skill_scores(ss, new_ovr)
        player.skill_scores = ss
        player.overall_rating = max(1, min(100, new_ovr))
        flag_modified(player, "skill_scores")
    db.commit()
    db.refresh(player)
    return {"ok": True, "player": player.to_dict()}


@router.get("/players/multivideo/mine")
def list_my_multivideo_analyses(
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    """Oyuncunun tüm analiz oturumları (Keşfet'ten gizlenenler dahil), en yeni önce."""
    players = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.user_id == current_user.id)
        .order_by(
            models_multivideo.PlayerMultiVideo.created_at.desc(),
            models_multivideo.PlayerMultiVideo.id.desc(),
        )
        .all()
    )
    return {
        "total": len(players),
        "players": [p.to_dict() for p in players],
    }

# ── UPLOAD SLOT: uyumluluk kontrolü + video kaydet ───────────────────────────
@router.post("/players/multivideo/{player_id}/upload-slot-{slot}")
async def upload_video_to_slot(
    player_id: int,
    slot: int,
    skill_name: str = Form(...),
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
):
    import os
    import tempfile
    import uuid as _uuid

    import vision
    from position_skills_config import is_kosu_slot_for
    from services.multivideo_slots import set_url_for_logical_slot

    if slot not in (1, 2, 3):
        raise HTTPException(status_code=400, detail="Slot 1, 2 veya 3 olmalıdır.")
    player = db.query(models_multivideo.PlayerMultiVideo).filter(models_multivideo.PlayerMultiVideo.id == player_id).first()
    if not player:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")

    at = getattr(player, "analysis_type", None) or "slot_v1"
    if str(at).startswith("highlight"):
        raise HTTPException(
            status_code=410,
            detail="3-slot yükleme kaldırıldı. Highlight oturumu kullanın.",
        )

    was_complete = player.is_complete

    if is_kosu_slot_for(player.position or "", slot):
        raise HTTPException(
            status_code=400,
            detail="Bu slot Hız testi. Önce 20 metre düz, sonra 10 metre yokuş yukarı yükleyin.",
        )

    temp_path = None
    try:
        file_content = await file.read()
        suffix = os.path.splitext(file.filename or "")[1] or ".mp4"
        temp_path = os.path.join(
            tempfile.gettempdir(), f"slot_{player_id}_{slot}_{_uuid.uuid4()}{suffix}"
        )
        with open(temp_path, "wb") as tmp:
            tmp.write(file_content)

        check = vision.validate_slot_video(
            temp_path, player.position or "", skill_name
        )
        if not check.get("compatible", True):
            raise HTTPException(
                status_code=400,
                detail=check.get("message", "Uyumsuz video"),
            )

        ext = suffix or ".mp4"
        video_url = storage_service.upload_video_bytes(
            file_content, f"{player_id}_slot{slot}_{_uuid.uuid4()}{ext}"
        )
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Video yükleme hatası: {exc}")
    finally:
        if temp_path and os.path.exists(temp_path):
            try:
                os.remove(temp_path)
            except OSError:
                pass

    try:
        set_url_for_logical_slot(player, slot, video_url, skill_name)
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc

    db.commit()
    db.refresh(player)
    from services.notification_helpers import maybe_notify_videos_ready

    maybe_notify_videos_ready(db, player, was_complete=was_complete)
    return {
        "message": f"Slot {slot} yüklendi: {skill_name}",
        "completion": player.completion_percentage,
        "player": player.to_dict(),
    }


@router.post("/players/multivideo/{player_id}/upload-slot-{slot}/kosu")
async def upload_kosu_slot_video(
    player_id: int,
    slot: int,
    phase: str = Form(...),
    skill_name: str = Form(...),
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
):
    """Koşu/hız slotu: phase=flat (20m düz) veya phase=uphill (10m yokuş)."""
    import os
    import tempfile
    import uuid as _uuid

    import vision
    from position_skills_config import (
        KOSU_FLAT_LABEL,
        KOSU_UPHILL_LABEL,
        is_kosu_slot_for,
    )
    from services.multivideo_slots import _kosu_entry, set_kosu_video

    phase_norm = (phase or "").strip().lower()
    if phase_norm not in ("flat", "uphill"):
        raise HTTPException(status_code=400, detail="phase=flat veya phase=uphill olmalı.")

    if slot not in (1, 2, 3):
        raise HTTPException(status_code=400, detail="Slot 1, 2 veya 3 olmalıdır.")

    player = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.id == player_id)
        .first()
    )
    if not player:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")

    was_complete = player.is_complete

    if not is_kosu_slot_for(player.position or "", slot):
        raise HTTPException(status_code=400, detail="Bu slot çift video (Hız) testi değil.")

    if phase_norm == "uphill" and not _kosu_entry(player, slot).get("flat_url"):
        raise HTTPException(
            status_code=400,
            detail="Önce 20 metre düz koşu videosunu yükleyin.",
        )

    test_label = KOSU_FLAT_LABEL if phase_norm == "flat" else KOSU_UPHILL_LABEL
    dist = 20.0 if phase_norm == "flat" else 10.0
    quality: dict = {}
    temp_path = None
    try:
        file_content = await file.read()
        suffix = os.path.splitext(file.filename or "")[1] or ".mp4"
        temp_path = os.path.join(
            tempfile.gettempdir(),
            f"kosu_{player_id}_{slot}_{phase_norm}_{_uuid.uuid4()}{suffix}",
        )
        with open(temp_path, "wb") as tmp:
            tmp.write(file_content)

        check = vision.validate_slot_video(
            temp_path, player.position or "", test_label
        )
        if not check.get("compatible", True):
            raise HTTPException(
                status_code=400,
                detail=check.get("message", "Uyumsuz video"),
            )

        from services.sprint_quality import assess_kosu_upload

        quality = assess_kosu_upload(temp_path, distance_m=dist, strict_block=True)
        if quality.get("block_upload"):
            reason = quality.get("user_message") or (
                (quality.get("tips") or ["Çekimi iyileştirip tekrar deneyin."])[0]
            )
            raise HTTPException(
                status_code=400,
                detail=f"Video kabul edilmedi. {reason}",
            )

        video_url = storage_service.upload_video_bytes(
            file_content,
            f"{player_id}_kosu_{phase_norm}_{_uuid.uuid4()}{suffix or '.mp4'}",
        )
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Video yükleme hatası: {exc}") from exc
    finally:
        if temp_path and os.path.exists(temp_path):
            try:
                os.remove(temp_path)
            except OSError:
                pass

    set_kosu_video(
        player,
        slot,
        phase=phase_norm,
        url=video_url,
        skill_name=skill_name,
    )

    db.commit()
    db.refresh(player)
    from services.notification_helpers import maybe_notify_videos_ready

    maybe_notify_videos_ready(db, player, was_complete=was_complete)
    step = "20m düz koşu" if phase_norm == "flat" else "10m yokuş koşu"
    return {
        "message": f"{step} yüklendi.",
        "completion": player.completion_percentage,
        "player": player.to_dict(),
        "kosu_quality": quality,
    }


@router.get("/players/multivideo")
def list_multivideo_players(
    skip: int = 0,
    limit: int = 100,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    from services.player_discovery import discover_players_as_dicts

    players = discover_players_as_dicts(db, viewer=current_user)
    page = players[max(0, skip) : max(0, skip) + max(0, min(limit, 200))]
    return {"total": len(page), "players": page}


@router.get("/players/multivideo/{player_id}")
def get_multivideo_player_detail(
    player_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    from services.access import ensure_can_view_session

    player = db.query(models_multivideo.PlayerMultiVideo).filter(models_multivideo.PlayerMultiVideo.id == player_id).first()
    if not player:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı")
    ensure_can_view_session(current_user, player)
    return player.to_dict()


# ── FINALIZE: 3 videoyu AI ile analiz et (async kuyruk) ──────────
@router.post("/players/multivideo/{player_id}/finalize")
def finalize_multivideo_player(
    player_id: int,
    background_tasks: BackgroundTasks,
    sync: bool = False,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    from services.daily_quota import reserve_daily_analysis_quota

    player = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.id == player_id)
        .first()
    )
    if not player:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")
    if player.user_id != current_user.id:
        raise HTTPException(status_code=403, detail="Bu analizi başlatma yetkiniz yok.")
    if not player.is_complete:
        raise HTTPException(
            status_code=400,
            detail=f"Tüm videolar henüz yüklenmemiş. Tamamlanma: %{player.completion_percentage:.0f}",
        )
    expire_stale_analysis(db, player)
    if player.analysis_status == "processing":
        return {
            "message": "Analiz zaten devam ediyor.",
            "analysis_status": "processing",
            "player_id": player_id,
        }

    reserve_daily_analysis_quota(
        db, current_user, player_analysis_status=player.analysis_status
    )

    if sync:
        result = run_multivideo_finalize(player_id)
        if not result.get("ok"):
            return {
                "message": result.get("error", "Analiz başarısız."),
                "analysis_status": "failed",
                "retryable": result.get("retryable", False),
                "partial": result.get("partial", False),
                "player": result.get("player"),
            }
        return {
            "message": "Analiz tamamlandı! ✅",
            "analysis_status": "completed",
            "player": result.get("player"),
        }

    player.analysis_status = "pending"
    player.analysis_error = None
    db.commit()
    enqueue_analysis(run_multivideo_finalize, player_id, background_tasks)
    return {
        "message": "Analiz kuyruğa alındı. Birkaç dakika içinde tamamlanacak.",
        "analysis_status": "processing",
        "player_id": player_id,
    }


def _session_or_404(db: Session, player_id: int) -> models_multivideo.PlayerMultiVideo:
    player = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.id == player_id)
        .first()
    )
    if not player:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")
    return player


@router.get("/players/multivideo/{player_id}/smart-summary")
def get_smart_summary(
    player_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    from services.access import ensure_can_view_session

    ensure_can_view_session(current_user, _session_or_404(db, player_id))
    return build_smart_summary(db, player_id, source="multivideo")


@router.get("/players/multivideo/{player_id}/analysis-status")
def get_analysis_status(
    player_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    from services.access import ensure_owner_or_admin

    player = _session_or_404(db, player_id)
    ensure_owner_or_admin(current_user, player)
    expire_stale_analysis(db, player)
    return {
        "player_id": player_id,
        "analysis_status": player.analysis_status,
        "analysis_error": player.analysis_error,
        "overall_rating": player.overall_rating,
        "is_complete": player.is_complete,
    }
