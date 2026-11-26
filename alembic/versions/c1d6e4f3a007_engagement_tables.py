"""İletişim isteği, profil görüntülenme ve kayıtlı arama tabloları

Revision ID: c1d6e4f3a007
Revises: b9c5d3e2f006
Create Date: 2026-11-15

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "c1d6e4f3a007"
down_revision: Union[str, None] = "b9c5d3e2f006"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _users_fk(name: str) -> sa.Column:
    return sa.Column(
        name,
        sa.Integer(),
        sa.ForeignKey("users.id", ondelete="CASCADE"),
        nullable=False,
    )


def upgrade() -> None:
    existing = set(sa.inspect(op.get_bind()).get_table_names())

    if "contact_requests" not in existing:
        op.create_table(
            "contact_requests",
            sa.Column("id", sa.Integer(), primary_key=True),
            _users_fk("scout_id"),
            _users_fk("player_user_id"),
            sa.Column("player_id", sa.Integer(), nullable=True),
            sa.Column("message", sa.Text(), nullable=True),
            sa.Column("status", sa.String(length=20), nullable=False, server_default="pending"),
            sa.Column("guardian_confirmed", sa.Boolean(), nullable=False, server_default=sa.false()),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.Column("responded_at", sa.DateTime(timezone=True), nullable=True),
            sa.UniqueConstraint("scout_id", "player_user_id", name="uq_contact_request_pair"),
        )
        op.create_index("ix_contact_requests_id", "contact_requests", ["id"])
        op.create_index("ix_contact_requests_scout_id", "contact_requests", ["scout_id"])
        op.create_index("ix_contact_requests_player_user_id", "contact_requests", ["player_user_id"])
        op.create_index("ix_contact_requests_status", "contact_requests", ["status"])

    if "profile_views" not in existing:
        op.create_table(
            "profile_views",
            sa.Column("id", sa.Integer(), primary_key=True),
            _users_fk("viewer_id"),
            _users_fk("player_user_id"),
            sa.Column("player_id", sa.Integer(), nullable=True),
            sa.Column("view_date", sa.String(length=10), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("viewer_id", "player_user_id", "view_date", name="uq_profile_view_day"),
        )
        op.create_index("ix_profile_views_id", "profile_views", ["id"])
        op.create_index("ix_profile_views_viewer_id", "profile_views", ["viewer_id"])
        op.create_index("ix_profile_views_player_user_id", "profile_views", ["player_user_id"])

    if "saved_searches" not in existing:
        op.create_table(
            "saved_searches",
            sa.Column("id", sa.Integer(), primary_key=True),
            _users_fk("user_id"),
            sa.Column("name", sa.String(length=80), nullable=False),
            sa.Column("filters_json", sa.Text(), nullable=False, server_default="{}"),
            sa.Column("notify", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
        )
        op.create_index("ix_saved_searches_id", "saved_searches", ["id"])
        op.create_index("ix_saved_searches_user_id", "saved_searches", ["user_id"])

    if "saved_search_hits" not in existing:
        op.create_table(
            "saved_search_hits",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column(
                "search_id",
                sa.Integer(),
                sa.ForeignKey("saved_searches.id", ondelete="CASCADE"),
                nullable=False,
            ),
            _users_fk("player_user_id"),
            sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now()),
            sa.UniqueConstraint("search_id", "player_user_id", name="uq_saved_search_hit"),
        )
        op.create_index("ix_saved_search_hits_id", "saved_search_hits", ["id"])
        op.create_index("ix_saved_search_hits_search_id", "saved_search_hits", ["search_id"])


def downgrade() -> None:
    for table in ("saved_search_hits", "saved_searches", "profile_views", "contact_requests"):
        op.drop_table(table)
