"""İletişim isteği, profil görüntülenme, kayıtlı arama ve sıralama uçları."""
from typing import Any, Optional

from fastapi import APIRouter, Depends, Query
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

import models
from database import get_db
from deps import get_current_user, require_scout
from services import engagement

router = APIRouter(tags=["Engagement"])


class ContactRequestIn(BaseModel):
    player_id: int
    message: Optional[str] = Field(default=None, max_length=engagement.CONTACT_MESSAGE_MAX)


class ContactResponseIn(BaseModel):
    approve: bool
    guardian_confirmed: bool = False


class SavedSearchIn(BaseModel):
    name: str = Field(min_length=1, max_length=80)
    filters: dict[str, Any] = Field(default_factory=dict)
    notify: bool = True


@router.post("/contact-requests", status_code=201)
def send_contact_request(
    body: ContactRequestIn,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(require_scout),
):
    return engagement.create_contact_request(
        db, scout=current_user, player_id=body.player_id, message=body.message
    )


@router.get("/contact-requests/incoming")
def incoming_contact_requests(
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    return {
        "requests": engagement.list_contact_requests(db, current_user, direction="incoming"),
        "pending": engagement.pending_contact_count(db, current_user.id),
    }


@router.get("/contact-requests/outgoing")
def outgoing_contact_requests(
    db: Session = Depends(get_db),
    current_user: models.User = Depends(require_scout),
):
    return {
        "requests": engagement.list_contact_requests(db, current_user, direction="outgoing")
    }


@router.post("/contact-requests/{request_id}/respond")
def respond_contact_request(
    request_id: int,
    body: ContactResponseIn,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    return engagement.respond_contact_request(
        db,
        user=current_user,
        request_id=request_id,
        approve=body.approve,
        guardian_confirmed=body.guardian_confirmed,
    )


@router.get("/me/profile-views")
def my_profile_views(
    days: int = Query(7, ge=1, le=90),
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    return engagement.profile_views_summary(db, current_user.id, days=days)


@router.get("/saved-searches")
def my_saved_searches(
    db: Session = Depends(get_db),
    current_user: models.User = Depends(require_scout),
):
    return {"searches": engagement.list_saved_searches(db, current_user)}


@router.post("/saved-searches", status_code=201)
def create_saved_search(
    body: SavedSearchIn,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(require_scout),
):
    return engagement.create_saved_search(
        db, current_user, name=body.name, filters=body.filters, notify=body.notify
    )


@router.delete("/saved-searches/{search_id}", status_code=204)
def delete_saved_search(
    search_id: int,
    db: Session = Depends(get_db),
    current_user: models.User = Depends(require_scout),
):
    engagement.delete_saved_search(db, current_user, search_id)


@router.get("/leaderboard")
def get_leaderboard(
    age_group: Optional[str] = Query(None, description="U15 | U17 | U19 | U21"),
    position: Optional[str] = Query(None),
    city: Optional[str] = Query(None),
    limit: int = Query(10, ge=1, le=50),
    db: Session = Depends(get_db),
    current_user: models.User = Depends(get_current_user),
):
    return engagement.leaderboard(
        db,
        viewer=current_user,
        age_group=age_group,
        position=position,
        city=city,
        limit=limit,
    )
