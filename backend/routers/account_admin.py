"""Scout onayı, admin, kurulum, yasal metin ve KVKK uçları."""
import logging
import os
import uuid

from fastapi import APIRouter, Depends, UploadFile, File, HTTPException
from sqlalchemy.orm import Session

import models
import models_multivideo
import email_service
from database import get_db
from deps import (
    ROLE_ADMIN,
    ROLE_PENDING_SCOUT,
    ROLE_SCOUT,
    get_current_user,
    require_setup_enabled,
)
from services import player_helpers as ph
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

# ===================== SCOUT ONAY SİSTEMİ =====================

SCOUT_DOCS_DIR = "static/scout_docs"
os.makedirs(SCOUT_DOCS_DIR, exist_ok=True)

# Cloudinary config
try:
    import cloudinary
    import cloudinary.uploader
    _cld_url = os.getenv("CLOUDINARY_URL", "")
    if _cld_url:
        cloudinary.config(cloudinary_url=_cld_url)
        _use_cloudinary = True
        print("[STORAGE] Cloudinary aktif")
    else:
        _use_cloudinary = False
        print("[STORAGE] Cloudinary URL yok, local storage kullanılıyor")
except ImportError:
    _use_cloudinary = False
    print("[STORAGE] cloudinary paketi yok, local storage kullanılıyor")


@router.post("/upload-document", tags=["Scout Approval"])
def upload_scout_document(
    file: UploadFile = File(...),
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Scout belgesi yükle (TFF lisansı, PFSA sertifikası vb.)"""
    if current_user.role not in (ROLE_PENDING_SCOUT, ROLE_SCOUT):
        raise HTTPException(status_code=403, detail="Sadece scout kullanıcıları belge yükleyebilir.")

    file_bytes = file.file.read()
    from services.file_validation import validate_scout_document

    ext = validate_scout_document(
        filename=file.filename or "",
        content_type=file.content_type,
        data=file_bytes,
    )
    filename = f"{uuid.uuid4()}.{ext}"

    if _use_cloudinary:
        import cloudinary.uploader, io
        resource_type = "raw" if ext == "pdf" else "image"
        result = cloudinary.uploader.upload(
            io.BytesIO(file_bytes),
            public_id=f"scout_docs/{filename}",
            resource_type=resource_type,
        )
        doc_url = result["secure_url"]
    else:
        dest = os.path.join(SCOUT_DOCS_DIR, filename)
        with open(dest, "wb") as f:
            f.write(file_bytes)
        doc_url = f"/static/scout_docs/{filename}"
    db.query(models.User).filter(models.User.id == current_user.id).update(
        {"scout_document_url": doc_url},
        synchronize_session=False,
    )
    db.commit()

    email_service.send_pending_notification_to_admin(
        user_name=current_user.full_name or current_user.email,
        user_email=current_user.email
    )

    from services.notification_helpers import admin_user_ids
    from services.notifications import (
        notify_admin_pending_scout,
        notify_scout_document_received,
    )

    notify_scout_document_received(db, current_user.id)
    scout_name = current_user.full_name or current_user.email or "Scout"
    for admin_id in admin_user_ids(db):
        notify_admin_pending_scout(db, admin_id, scout_name, current_user.email)

    return {"message": "Belge yüklendi, inceleme bekliyor. Onaylandığında mail alacaksınız.", "document_url": doc_url}


@router.get("/admin/pending-scouts", tags=["Admin"])
def list_pending_scouts(
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Bekleyen scout listesi (sadece admin)."""
    if (current_user.role or "").lower() != ROLE_ADMIN:
        raise HTTPException(status_code=403, detail="Sadece adminler erişebilir.")

    from sqlalchemy.orm import aliased

    Referrer = aliased(models.User)
    rows = (
        db.query(models.User, Referrer)
        .outerjoin(Referrer, models.User.referred_by_user_id == Referrer.id)
        .filter(
            models.User.role == ROLE_PENDING_SCOUT,
            models.User.scout_document_url.isnot(None),
        )
        .order_by(models.User.created_at.desc())
        .all()
    )
    result = []
    for u, referrer in rows:
        referrer_name = None
        referrer_email = None
        referrer_code = None
        if referrer is not None:
            referrer_name = (referrer.full_name or "").strip() or None
            referrer_email = referrer.email
            referrer_code = referrer.referral_code
        result.append(
            {
                "id": u.id,
                "full_name": u.full_name,
                "email": u.email,
                "phone_number": u.phone_number,
                "scout_document_url": u.scout_document_url,
                "created_at": u.created_at.isoformat() if u.created_at else None,
                "referred_by_user_id": u.referred_by_user_id,
                "referrer_name": referrer_name,
                "referrer_email": referrer_email,
                "referrer_code": referrer_code,
            }
        )
    return result


@router.put("/admin/approve-scout/{user_id}", tags=["Admin"])
def approve_scout(
    user_id: int,
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Belirtilen kullanıcıyı scout olarak onayla (sadece admin)."""
    if (current_user.role or "").lower() != ROLE_ADMIN:
        raise HTTPException(status_code=403, detail="Sadece adminler erişebilir.")

    target = db.query(models.User).filter(models.User.id == user_id).first()
    if not target:
        raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı.")
    if target.role != ROLE_PENDING_SCOUT:
        raise HTTPException(status_code=400, detail="Bu kullanıcı zaten onaylı veya farklı bir roldedir.")

    target.role = ROLE_SCOUT
    db.commit()

    from services.notifications import notify_scout_approved

    notify_scout_approved(db, target.id)

    # Send approval email to the scout
    email_sent = email_service.send_approval_email(
        user_email=target.email,
        user_name=target.full_name or target.email
    )

    return {
        "message": f"{target.full_name} başarıyla scout olarak onaylandı." + 
                  (" Onay maili gönderildi." if email_sent else " Mail gönderilemedi."),
        "user_id": user_id,
        "email_sent": email_sent
    }


@router.put("/admin/reject-scout/{user_id}", tags=["Admin"])
def reject_scout(
    user_id: int,
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Bekleyen scout başvurusunu reddet (sadece admin). Kullanıcı kaydı silinir."""
    if (current_user.role or "").lower() != ROLE_ADMIN:
        raise HTTPException(status_code=403, detail="Sadece adminler erişebilir.")

    target = db.query(models.User).filter(models.User.id == user_id).first()
    if not target:
        raise HTTPException(status_code=404, detail="Kullanıcı bulunamadı.")
    if target.role != ROLE_PENDING_SCOUT:
        raise HTTPException(
            status_code=400,
            detail="Yalnızca onay bekleyen scout başvuruları reddedilebilir.",
        )

    name = target.full_name or target.email
    user_email = target.email

    from services.notifications import notify_scout_rejected

    notify_scout_rejected(db, target.id, name)

    db.delete(target)
    db.commit()

    email_sent = False
    if user_email:
        email_sent = email_service.send_rejection_email(
            user_email=user_email,
            user_name=name or user_email,
        )

    return {
        "message": f"{name} başvurusu reddedildi."
        + (" Red bildirim e-postası gönderildi." if email_sent else " E-posta gönderilemedi.")
        + " Push bildirimi gönderildi (cihazda kayıtlıysa).",
        "user_id": user_id,
        "email_sent": email_sent,
    }


# ── SETUP: Admin kullanıcı oluştur (bir kez çalıştır) ─────────────────────────
@router.post("/setup/create-admin")
def create_admin(
    db: Session = Depends(get_db),
    _: None = Depends(require_setup_enabled),
):
    from auth import get_password_hash
    existing = db.query(models.User).filter(models.User.email == "info.yetenekavcisi@gmail.com").first()
    if existing:
        existing.role = "admin"
        existing.is_verified = True
        db.commit()
        return {"message": "Mevcut kullanici admin yapildi", "email": existing.email}
    admin = models.User(
        email="info.yetenekavcisi@gmail.com",
        hashed_password=get_password_hash("Admin123!"),
        role="admin",
        full_name="Admin",
        is_verified=True,
    )
    db.add(admin)
    db.commit()
    return {"message": "Admin olusturuldu", "email": "info.yetenekavcisi@gmail.com"}


@router.post("/setup/create-test-users")
def create_test_users(
    db: Session = Depends(get_db),
    _: None = Depends(require_setup_enabled),
):
    from auth import get_password_hash
    results = []

    users_to_create = [
        {"email": "info@yetenekavcisi.com", "full_name": "Admin", "role": "Scout", "phone": "5000000001"},
        {"email": "test@yetenekavcisi.com", "full_name": "Tester", "role": "Futbolcu", "phone": "5000000002"},
    ]

    for u in users_to_create:
        user = db.query(models.User).filter(models.User.email == u["email"]).first()
        if user:
            user.is_verified = True
            user.is_profile_complete = True
            user.role = u["role"]
            user.hashed_password = get_password_hash("Admin123!")
            db.commit()
            db.refresh(user)
            results.append({"email": u["email"], "status": "updated", "role": user.role})
        else:
            new_user = models.User(
                email=u["email"],
                full_name=u["full_name"],
                hashed_password=get_password_hash("Admin123!"),
                role=u["role"],
                phone_number=u["phone"],
                is_verified=True,
                is_profile_complete=True,
                is_active=True,
            )
            db.add(new_user)
            db.commit()
            db.refresh(new_user)
            results.append({"email": u["email"], "status": "created", "role": new_user.role})

    return {"message": "Test kullanicilari hazir", "users": results}


@router.post("/setup/clean-duplicate-players")
def clean_duplicate_players(
    db: Session = Depends(get_db),
    _: None = Depends(require_setup_enabled),
):
    deleted = 0
    for model in [models.Player, models_multivideo.PlayerMultiVideo]:
        all_players = db.query(model).order_by(model.user_id, model.id).all()
        seen = {}
        for p in all_players:
            if p.user_id in seen:
                db.delete(p)
                deleted += 1
            else:
                seen[p.user_id] = p.id
    db.commit()
    return {"message": f"{deleted} duplicate temizlendi"}


@router.post("/admin/reset-analysis-quota", tags=["Admin"])
def reset_analysis_quota(
    payload: dict,
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Belirtilen kullanıcıların günlük analiz limitini sıfırla (sadece admin)."""
    if (current_user.role or "").lower() != ROLE_ADMIN:
        raise HTTPException(status_code=403, detail="Sadece adminler erişebilir.")
    
    emails = payload.get("emails", [])
    if not emails:
        raise HTTPException(status_code=400, detail="E-posta adresleri gereklidir.")
    
    results = []
    for email in emails:
        user = db.query(models.User).filter(models.User.email == email.strip().lower()).first()
        if user:
            user.daily_analyses_count = 0
            user.last_analysis_date = None
            db.commit()
            results.append({"email": email, "status": "reset", "daily_count": 0})
        else:
            results.append({"email": email, "status": "not_found"})
    
    return {"message": "Analiz limitleri sıfırlandı", "results": results}


@router.get("/privacy-policy", tags=["Legal"])
def privacy_policy_metadata():
    """Mobil privacy ekranı ile uyumlu politika özeti."""
    return {
        "version": "2025-05-30",
        "app": "Yetenek Avcısı",
        "kvkk_contact": "info@yetenekavcisi.com",
        "rights": [
            "hesap_silme",
            "veri_export",
            "bilgi_talep",
        ],
        "endpoints": {
            "delete_account": "DELETE /users/me",
            "export_data": "GET /users/me/export",
        },
    }


@router.get("/users/me/export", tags=["User"])
def export_my_data(
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """KVKK veri taşınabilirliği — JSON export."""
    from services.user_export import export_user_data

    return export_user_data(db, current_user)


@router.delete("/users/me", tags=["User"])
def delete_my_account(
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Kendi hesabını kalıcı olarak sil (GDPR/Apple 5.1.1(v) uyumluluk)."""
    from services.token_service import revoke_all_user_refresh_tokens

    user_id = current_user.id
    email = current_user.email

    import traceback

    try:
        revoke_all_user_refresh_tokens(db, user_id)
        print(f"[DELETE ACCOUNT] Starting deletion for user {user_id} ({email})")
        
        # 1. Önce kullanıcının verdiği tüm rating'leri sil (FK constraint)
        print(f"[DELETE ACCOUNT] Step 1: Deleting MultiVideoRating...")
        mv_ratings = db.query(models.MultiVideoRating).filter(
            models.MultiVideoRating.reviewer_id == user_id
        ).all()
        print(f"[DELETE ACCOUNT] Found {len(mv_ratings)} MultiVideoRating records")
        for r in mv_ratings:
            db.delete(r)
        db.commit()
        print(f"[DELETE ACCOUNT] MultiVideoRating deleted")
        
        # 2. Legacy ratings sil
        print(f"[DELETE ACCOUNT] Step 2: Deleting legacy Rating...")
        legacy_ratings = db.query(models.Rating).filter(
            models.Rating.reviewer_id == user_id
        ).all()
        print(f"[DELETE ACCOUNT] Found {len(legacy_ratings)} legacy Rating records")
        for r in legacy_ratings:
            db.delete(r)
        db.commit()
        print(f"[DELETE ACCOUNT] Legacy Rating deleted")
        
        # 3. Kullanıcının tüm multi-video player kayıtlarını sil
        print(f"[DELETE ACCOUNT] Step 3: Deleting PlayerMultiVideo...")
        mv_players = db.query(models_multivideo.PlayerMultiVideo).filter(
            models_multivideo.PlayerMultiVideo.user_id == user_id
        ).all()
        print(f"[DELETE ACCOUNT] Found {len(mv_players)} PlayerMultiVideo records")
        for p in mv_players:
            db.delete(p)
        db.commit()
        print(f"[DELETE ACCOUNT] PlayerMultiVideo deleted")
        
        # 4. Kullanıcının tüm legacy player kayıtlarını sil
        print(f"[DELETE ACCOUNT] Step 4: Deleting legacy Player...")
        legacy_players = db.query(models.Player).filter(
            models.Player.user_id == user_id
        ).all()
        print(f"[DELETE ACCOUNT] Found {len(legacy_players)} legacy Player records")
        for p in legacy_players:
            db.delete(p)
        db.commit()
        print(f"[DELETE ACCOUNT] Legacy Player deleted")
        
        # 5. Son olarak kullanıcıyı sil
        print(f"[DELETE ACCOUNT] Step 5: Deleting user {user_id}...")
        db.delete(current_user)
        db.commit()
        print(f"[DELETE ACCOUNT] ✅ User {user_id} successfully deleted")
        
        return {"message": "Hesabınız ve tüm verileriniz kalıcı olarak silindi"}
        
    except Exception as e:
        db.rollback()
        error_detail = f"{str(e)}\n{traceback.format_exc()}"
        print(f"[DELETE ACCOUNT] ❌ ERROR: {error_detail}")
        raise HTTPException(status_code=500, detail=f"Hesap silinirken hata: {str(e)}")
