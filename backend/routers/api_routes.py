"""Tüm REST endpoint'leri — main.py'den taşındı (router)."""
import logging
import os
from typing import Optional

from fastapi import APIRouter, Depends, UploadFile, File, Form, HTTPException, Request, Response, status
from fastapi.responses import FileResponse
from fastapi.security import OAuth2PasswordRequestForm
from sqlalchemy.orm import Session

import auth
import models
import models_multivideo
import schemas
import otp_service
import vision
from database import get_db
from deps import (
    create_user_token,
    get_current_user,
    get_optional_user,
    require_scout,
)
from services import player_helpers as ph
from services import rating_helpers as rating_h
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

@router.get(
    "/",
    tags=["Health Check"],
    summary="API Health Check",
    description="API'nin çalıştığını doğrulamak için basit health check endpoint'i",
)
def read_root():
    return {"mesaj": "Yetenek Avcısı API Başarıyla Çalışıyor! ⚽🚀"}


# ESKİ /register ENDPOINTİ - YENİ /auth/register KULLANILIYOR (routers/auth.py)
# @router.post("/register", tags=["Authentication"])
# def register_user(user: schemas.UserCreate, db: Session = Depends(get_db)):
#     ...


# ESKİ /auth/send-otp - YENİ /auth/resend-otp KULLANILIYOR (routers/auth.py - DB tabanlı)
# @router.post("/auth/send-otp", tags=["Authentication"])
# def send_otp(payload: dict, db: Session = Depends(get_db)):
#     ...eski in-memory otp_service tabanlı endpoint - kapatıldı...


# ESKİ /auth/verify-otp - YENİ routers/auth.py KULLANILIYOR (otp_store ile)
# @router.post("/auth/verify-otp", tags=["Authentication"])
# def verify_otp(payload: dict, db: Session = Depends(get_db)):
#     ...eski otp_service tabanlı endpoint - ÇAKIŞIYORDU, kapatıldı...


# ESKİ /login ENDPOINTİ - YENİ /auth/login KULLANILIYOR (routers/auth.py)
# @router.post("/login", response_model=schemas.LoginResponse)
# def login_user(payload: schemas.LoginRequest, db: Session = Depends(get_db)):
#     ...


@router.post("/token", response_model=schemas.Token)
def token_login(
    request: Request,
    form_data: OAuth2PasswordRequestForm = Depends(),
    db: Session = Depends(get_db),
):
    db_user = db.query(models.User).filter(models.User.email == form_data.username.strip().lower()).first()
    try:
        password_ok = db_user and auth.verify_password(form_data.password, db_user.hashed_password)
    except Exception:
        password_ok = False
    if not password_ok:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Gecersiz kullanici adi veya sifre.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    
    # SECURITY: Check if user is verified
    if not db_user.is_verified:
        raise HTTPException(status_code=403, detail="Lutfen once e-posta adresinizi dogrulayin.")

    from services.notification_helpers import record_login_and_notify_if_new_device

    record_login_and_notify_if_new_device(db, db_user, request)

    return {"access_token": create_user_token(db_user), "token_type": "bearer"}


# ===================== SOSYAL MEDYA AUTH =====================
# ESKİ /auth/social ve /auth/social/register → YENİ routers/auth.py KULLANILIYOR
# ESKİ /auth/send-otp → YENİ /auth/resend-otp KULLANILIYOR (routers/auth.py - DB tabanlı)


# ESKİ /auth/verify-otp ENDPOINTİ - YENİ /auth/verify-otp KULLANILIYOR (routers/auth.py)
# @router.post("/auth/verify-otp")
# def verify_otp(payload: dict, db: Session = Depends(get_db)):
#     email = payload.get("email", "").strip().lower()
#     code = payload.get("code", "").strip()
#     if not email or not code:
#         raise HTTPException(status_code=400, detail="Email ve kod gereklidir.")
    
#     success, error_message = otp_service.verify_otp(email, code)
#     if not success:
#         raise HTTPException(status_code=400, detail=error_message)
    
#     db_user = db.query(models.User).filter(models.User.email == email).first()
#     if not db_user:
#         raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı.")
    
#     # Mark user as verified
#     db_user.is_verified = True
#     db.commit()
#     db.refresh(db_user)
    
#     # Return access token so user is automatically logged in
#     return {
#         "message": "Doğrulama başarılı",
#         "verified": True,
#         "access_token": create_user_token(db_user),
#         "token_type": "bearer",
#         "user": db_user,
#     }


@router.post("/auth/forgot-password", tags=["Authentication"])
def forgot_password(payload: dict, db: Session = Depends(get_db)):
    """Şifre sıfırlama kodu gönderir."""
    email = (payload.get("email") or "").strip().lower()
    if not email:
        raise HTTPException(status_code=400, detail="E-posta adresi gereklidir.")

    db_user = db.query(models.User).filter(models.User.email == email).first()
    if not db_user:
        raise HTTPException(status_code=404, detail="Bu e-posta adresiyle kayıtlı kullanıcı bulunamadı.")

    code = otp_service.store_otp(email, expires_in_minutes=10)
    sent = otp_service.send_password_reset_email(email, code)
    if not sent:
        raise HTTPException(status_code=500, detail="E-posta gönderilemedi.")

    return {"message": "Şifre sıfırlama kodu e-posta adresinize gönderildi."}


@router.post("/auth/reset-password", tags=["Authentication"])
def reset_password(payload: dict, db: Session = Depends(get_db)):
    """OTP koduyla şifreyi sıfırlar."""
    email = (payload.get("email") or "").strip().lower()
    code = (payload.get("code") or "").strip()
    new_password = (payload.get("new_password") or "").strip()

    if not email or not code or not new_password:
        raise HTTPException(status_code=400, detail="E-posta, kod ve yeni şifre gereklidir.")

    if len(new_password) < 6:
        raise HTTPException(status_code=400, detail="Şifre en az 6 karakter olmalıdır.")

    success, error_message = otp_service.verify_otp(email, code)
    if not success:
        raise HTTPException(status_code=400, detail=error_message)

    db_user = db.query(models.User).filter(models.User.email == email).first()
    if not db_user:
        raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı.")

    db_user.hashed_password = auth.get_password_hash(new_password)
    db.commit()

    from services.notifications import notify_security_password_changed

    notify_security_password_changed(db, db_user.id)

    return {"message": "Şifreniz başarıyla güncellendi."}


@router.get("/me", response_model=schemas.UserResponse)
def get_me(current_user: models.User = Depends(get_current_user)):
    return current_user


@router.post("/me/upload-photo")
async def upload_profile_photo(
    file: UploadFile = File(...),
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    import cloudinary
    import cloudinary.uploader
    import os
    cloudinary.config(
        cloud_name=os.getenv("CLOUDINARY_CLOUD_NAME"),
        api_key=os.getenv("CLOUDINARY_API_KEY"),
        api_secret=os.getenv("CLOUDINARY_API_SECRET"),
    )
    contents = await file.read()
    result = cloudinary.uploader.upload(contents, folder="profile_photos", resource_type="image")
    url = result.get("secure_url")
    current_user.profile_image_url = url
    db.commit()
    db.refresh(current_user)
    return {"profile_image_url": url}


@router.put("/me", response_model=schemas.UserResponse)
def update_me(
    user_update: schemas.UserUpdate,
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    if user_update.full_name is not None:
        current_user.full_name = user_update.full_name.strip()
    if user_update.phone_number is not None:
        current_user.phone_number = user_update.phone_number.strip()
    if user_update.email is not None:
        new_email = user_update.email.strip().lower()
        if new_email != current_user.email:
            existing = db.query(models.User).filter(
                models.User.email == new_email,
                models.User.id != current_user.id
            ).first()
            if existing:
                raise HTTPException(status_code=400, detail="Bu email zaten kullanımda.")
            current_user.email = new_email
    if user_update.profile_image_url is not None:
        current_user.profile_image_url = user_update.profile_image_url.strip()
    if user_update.birth_date is not None:
        try:
            from datetime import date
            current_user.birth_date = date.fromisoformat(user_update.birth_date[:10])
        except Exception:
            pass
    
    db.commit()
    db.refresh(current_user)
    return current_user


@router.get("/players")
def get_players(
    position: Optional[str] = None,
    min_age: Optional[int] = None,
    max_age: Optional[int] = None,
    min_ovr: Optional[int] = None,
    max_ovr: Optional[int] = None,
    city: Optional[str] = None,
    rising_7d: bool = False,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    from services.player_discovery import discover_players_as_dicts

    return discover_players_as_dicts(
        db,
        viewer=current_user,
        position=position,
        min_age=min_age,
        max_age=max_age,
        min_ovr=min_ovr,
        max_ovr=max_ovr,
        city=city,
        rising_7d=rising_7d,
    )


@router.post("/players", response_model=schemas.PlayerResponse)
def create_player(
    player: schemas.PlayerCreate,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    existing = db.query(models.Player).filter(models.Player.user_id == current_user.id).first()
    if existing:
        return existing
    user_name = current_user.full_name.strip()
    user_age = current_user.age or 18
    new_player = models.Player(
        user_id=current_user.id, name=user_name, age=user_age, position=player.position.strip(),
        finishing=player.finishing, pace=player.pace, dribbling=player.dribbling,
        positioning=player.positioning, vision=player.vision, passing=player.passing,
        ball_control=player.ball_control, stamina=player.stamina, tackling=player.tackling,
        marking=player.marking, strength=player.strength, jumping=player.jumping,
        gk_reflexes=player.gk_reflexes, gk_diving=player.gk_diving, gk_handling=player.gk_handling,
        gk_positioning=player.gk_positioning, gk_kicking=player.gk_kicking,
    )
    new_player.overall_rating = calculate_overall_from_position(new_player)
    db.add(new_player)
    db.commit()
    db.refresh(new_player)
    return new_player


@router.post("/upload-video/")
async def upload_and_analyze_video(
    user_id: int = Form(...), name: str = Form(...), age: int = Form(...),
    position: str = Form(...), file: UploadFile = File(...), db: Session = Depends(get_db),
):
    try:
        video_url = await storage_service.upload_video(file)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Video upload failed: {str(e)}")

    import uuid
    temp_file_path = f"temp_{uuid.uuid4()}_{file.filename}"
    try:
        await file.seek(0)
        file_content = await file.read()
        with open(temp_file_path, "wb") as temp_file:
            temp_file.write(file_content)

        try:
            ai_data = vision.analyze_player_video_advanced(temp_file_path, position)
        except Exception:
            ai_data = {"ai_scout_report": "AI analizi su anda kullanilamiyor. Daha sonra tekrar deneyin."}

        new_player = models.Player(
            user_id=user_id, name=name, age=age, position=position,
            ai_scout_report=ai_data.get("ai_scout_report", "Rapor oluşturulamadı."),
        )
        
        for field in [
            "pace", "finishing", "dribbling", "positioning", "vision", "passing", "ball_control", 
            "stamina", "tackling", "marking", "strength", "jumping", "gk_reflexes", "gk_diving", 
            "gk_handling", "gk_positioning", "gk_kicking",
        ]:
            if field in ai_data:
                setattr(new_player, field, ai_data[field])
        
        new_player.overall_rating = calculate_overall_from_position(new_player)

        db.add(new_player)
        db.commit()
        db.refresh(new_player)

        return {
            "mesaj": "Video analizi tamamlandı ve oyuncu veritabanına kaydedildi! 🏆",
            "oyuncu_id": new_player.id, "genel_reyting": new_player.overall_rating,
            "scout_raporu": new_player.ai_scout_report, "video_url": video_url,
        }

    finally:
        if os.path.exists(temp_file_path):
            os.remove(temp_file_path)


@router.post("/players/multivideo/{player_id}/rate")
def rate_multivideo_player(
    player_id: int,
    rating: schemas.PlayerRatingCreate,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(require_scout),
):
    player = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.id == player_id)
        .first()
    )
    if not player:
        raise HTTPException(status_code=404, detail="Multi-video oyuncu bulunamadı.")

    rating_h.assert_can_rate_player(current_user, player_user_id=player.user_id)

    reviewer_id = current_user.id
    _, created = rating_h.upsert_rating_row(
        db,
        models.MultiVideoRating,
        reviewer_id=reviewer_id,
        player_id=player_id,
        rating=rating,
    )

    if player.user_id:
        scout_name = current_user.full_name or current_user.email or "Scout"
        from services.notifications import (
            notify_new_rating_on_player,
            notify_rating_updated_on_player,
        )

        if created:
            notify_new_rating_on_player(db, player.user_id, player_id, scout_name)
        else:
            notify_rating_updated_on_player(db, player.user_id, player_id, scout_name)

    summary = rating_h.build_community_rating_summary_mv(
        db, player_id, current_user_id=reviewer_id
    )
    return {
        "mesaj": "Puan güncellendi." if not created else "Multi-video community rating kaydedildi.",
        "player_id": player_id,
        "reviewer_id": reviewer_id,
        "created": created,
        "community_rating": summary,
        "scout_ratings": rating_h.scout_ratings_for_multivideo(
            db, player_id, current_user_id=reviewer_id
        ),
    }


@router.post("/players/{player_id}/rate")
def rate_player(
    player_id: int,
    rating: schemas.PlayerRatingCreate,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(require_scout),
):
    player = db.query(models.Player).filter(models.Player.id == player_id).first()
    if not player:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")

    rating_h.assert_can_rate_player(current_user, player_user_id=player.user_id)

    reviewer_id = current_user.id
    _, created = rating_h.upsert_rating_row(
        db,
        models.Rating,
        reviewer_id=reviewer_id,
        player_id=player_id,
        rating=rating,
    )

    if player.user_id:
        scout_name = current_user.full_name or current_user.email or "Scout"
        from services.notifications import (
            notify_new_rating_on_player,
            notify_rating_updated_on_player,
        )

        if created:
            notify_new_rating_on_player(
                db, player.user_id, player_id, scout_name, player_source="legacy"
            )
        else:
            notify_rating_updated_on_player(
                db, player.user_id, player_id, scout_name, player_source="legacy"
            )

    return {
        "mesaj": "Puan güncellendi." if not created else "Community rating kaydedildi.",
        "player_id": player_id,
        "reviewer_id": reviewer_id,
        "created": created,
        "community_rating": rating_h.build_community_rating_summary(
            db, player_id, current_user_id=reviewer_id
        ),
    }


@router.get("/players/detail/{player_id}")
def get_player_detail(
    player_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    """Eski yol — /players/{player_id} ile aynı."""
    return get_player_by_id(player_id, db=db, current_user=current_user)


@router.get("/players/{player_id}")
def get_player_by_id(
    player_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    """Oyuncu detayı. Scout görüntülemesi oyuncunun "profilini kim inceledi" sayacına yazılır."""
    from services.engagement import record_profile_view

    mv_player = (
        db.query(models_multivideo.PlayerMultiVideo)
        .filter(models_multivideo.PlayerMultiVideo.id == player_id)
        .first()
    )
    if mv_player is not None:
        from services.access import ensure_can_view_session

        ensure_can_view_session(current_user, mv_player)

    payload = resolve_player_detail(db, player_id, viewer=current_user)
    if not payload:
        raise HTTPException(status_code=404, detail="Oyuncu bulunamadı.")
    if payload.get("source") == "multivideo":
        payload["community_rating"] = build_community_rating_summary_mv(
            db, player_id, current_user_id=current_user.id
        )
    record_profile_view(
        db,
        viewer=current_user,
        player_user_id=payload.get("user_id"),
        player_id=player_id,
    )
    return payload

# Video dosyasını iOS ile uyumlu şekilde sunan endpoint
@router.get("/video/{filename}")
async def serve_video(filename: str, request: Request):
    video_path = os.path.join("static/videos", filename)
    
    if not os.path.exists(video_path):
        raise HTTPException(status_code=404, detail="Video bulunamadı")
    
    # Dosya boyutunu al
    file_size = os.path.getsize(video_path)
    
    # Range header'ı kontrol et
    range_header = request.headers.get("range")
    headers = {
        "Accept-Ranges": "bytes",
        "Content-Type": "video/mp4",
    }
    
    if range_header:
        # Range request (iOS video player bunu kullanır)
        start, end = range_header.replace("bytes=", "").split("-")
        start = int(start) if start else 0
        end = int(end) if end else file_size - 1
        
        # Content-Length ve Content-Range header'larını ayarla
        content_length = end - start + 1
        headers.update({
            "Content-Range": f"bytes {start}-{end}/{file_size}",
            "Content-Length": str(content_length),
        })
        
        # Dosyanın ilgili kısmını oku
        with open(video_path, "rb") as f:
            f.seek(start)
            data = f.read(content_length)
        
        return Response(
            content=data,
            status_code=206,  # Partial Content
            headers=headers
        )
    else:
        # Tam dosya
        headers["Content-Length"] = str(file_size)
        return FileResponse(
            video_path,
            headers=headers
        )
