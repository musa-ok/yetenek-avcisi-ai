"""Ürün özellikleri: scout notu, shortlist, bildirim."""
import secrets

from sqlalchemy import (
    Boolean,
    Column,
    DateTime,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
)
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func

from database import Base


def _share_token() -> str:
    return secrets.token_urlsafe(12)


class ScoutNote(Base):
    __tablename__ = "scout_notes"

    id = Column(Integer, primary_key=True, index=True)
    scout_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    player_id = Column(Integer, nullable=False, index=True)
    player_source = Column(String(20), nullable=False, default="multivideo")  # multivideo | legacy
    body = Column(Text, nullable=False)
    visibility = Column(String(20), nullable=False, default="private")  # private | public
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    scout = relationship("User", foreign_keys=[scout_id])


class Shortlist(Base):
    __tablename__ = "shortlists"

    id = Column(Integer, primary_key=True, index=True)
    owner_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    title = Column(String(120), nullable=False, default="Favorilerim")
    share_token = Column(String(32), unique=True, nullable=False, default=_share_token, index=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    owner = relationship("User", foreign_keys=[owner_id])
    items = relationship("ShortlistItem", back_populates="shortlist", cascade="all, delete-orphan")


class ShortlistItem(Base):
    __tablename__ = "shortlist_items"
    __table_args__ = (
        UniqueConstraint("shortlist_id", "player_id", "player_source", name="uq_shortlist_player"),
    )

    id = Column(Integer, primary_key=True, index=True)
    shortlist_id = Column(Integer, ForeignKey("shortlists.id", ondelete="CASCADE"), nullable=False, index=True)
    player_id = Column(Integer, nullable=False, index=True)
    player_source = Column(String(20), nullable=False, default="multivideo")
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    shortlist = relationship("Shortlist", back_populates="items")


class AppNotification(Base):
    __tablename__ = "app_notifications"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    kind = Column(String(40), nullable=False)  # rating | analysis_done | scout_approved | shortlist
    title = Column(String(200), nullable=False)
    body = Column(Text, nullable=True)
    payload_json = Column(Text, nullable=True)
    read_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    user = relationship("User", foreign_keys=[user_id])


class ContactRequest(Base):
    """Scout → oyuncu iletişim isteği. Telefon numarası yalnızca onaydan sonra açılır."""

    __tablename__ = "contact_requests"
    __table_args__ = (
        UniqueConstraint("scout_id", "player_user_id", name="uq_contact_request_pair"),
    )

    id = Column(Integer, primary_key=True, index=True)
    scout_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    player_user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    # İsteğin gönderildiği analiz oturumu (bilgi amaçlı).
    player_id = Column(Integer, nullable=True)
    message = Column(Text, nullable=True)
    status = Column(String(20), nullable=False, default="pending", index=True)  # pending | approved | declined | withdrawn
    # 18 yaş altı oyuncularda onay, velinin bilgisi dahilinde verildiğini beyan eder.
    guardian_confirmed = Column(Boolean, nullable=False, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    responded_at = Column(DateTime(timezone=True), nullable=True)

    scout = relationship("User", foreign_keys=[scout_id])
    player_user = relationship("User", foreign_keys=[player_user_id])


class ProfileView(Base):
    """Scout'un oyuncu profilini görüntülemesi (gün başına tek kayıt)."""

    __tablename__ = "profile_views"
    __table_args__ = (
        UniqueConstraint("viewer_id", "player_user_id", "view_date", name="uq_profile_view_day"),
    )

    id = Column(Integer, primary_key=True, index=True)
    viewer_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    player_user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    player_id = Column(Integer, nullable=True)
    view_date = Column(String(10), nullable=False)  # YYYY-MM-DD (UTC)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class SavedSearch(Base):
    """Scout'un kayıtlı keşif filtresi; uyan yeni oyuncuda bildirim gider."""

    __tablename__ = "saved_searches"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    name = Column(String(80), nullable=False)
    filters_json = Column(Text, nullable=False, default="{}")
    notify = Column(Boolean, nullable=False, default=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class SavedSearchHit(Base):
    """Aynı oyuncu için aynı aramadan ikinci bildirim gitmesin."""

    __tablename__ = "saved_search_hits"
    __table_args__ = (
        UniqueConstraint("search_id", "player_user_id", name="uq_saved_search_hit"),
    )

    id = Column(Integer, primary_key=True, index=True)
    search_id = Column(Integer, ForeignKey("saved_searches.id", ondelete="CASCADE"), nullable=False, index=True)
    player_user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
