"""players_multivideo highlight_v1 kolonları

Daha önce yalnızca `backend/migrations/add_highlight_columns.sql` ile elle
uygulanıyordu. Kolonlar zaten varsa (SQL elle çalıştırıldıysa) atlanır.

Revision ID: b9c5d3e2f006
Revises: a8b4c2d1e005
Create Date: 2026-11-13

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "b9c5d3e2f006"
down_revision: Union[str, None] = "a8b4c2d1e005"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None

_TABLE = "players_multivideo"


def _columns() -> list[sa.Column]:
    return [
        sa.Column(
            "analysis_type",
            sa.String(length=32),
            nullable=False,
            server_default="slot_v1",
        ),
        sa.Column("highlight_video_url", sa.String(), nullable=True),
        sa.Column("recommended_position", sa.String(), nullable=True),
        sa.Column("recommended_position_confidence", sa.Integer(), nullable=True),
        sa.Column("position_rationale", sa.Text(), nullable=True),
        sa.Column("position_source", sa.String(length=32), nullable=True),
    ]


def upgrade() -> None:
    bind = op.get_bind()
    insp = sa.inspect(bind)
    existing = {c["name"] for c in insp.get_columns(_TABLE)}
    missing = [c for c in _columns() if c.name not in existing]

    if missing:
        with op.batch_alter_table(_TABLE, schema=None) as batch_op:
            for column in missing:
                batch_op.add_column(column)

    # Elle uygulanan SQL kolonu NULL bırakmış olabilir.
    op.execute(
        sa.text(
            f"UPDATE {_TABLE} SET analysis_type = 'slot_v1' "
            "WHERE analysis_type IS NULL"
        )
    )

    indexes = {ix["name"] for ix in sa.inspect(bind).get_indexes(_TABLE)}
    if "ix_players_multivideo_analysis_type" not in indexes:
        op.create_index(
            "ix_players_multivideo_analysis_type",
            _TABLE,
            ["analysis_type"],
            unique=False,
        )


def downgrade() -> None:
    bind = op.get_bind()
    insp = sa.inspect(bind)
    indexes = {ix["name"] for ix in insp.get_indexes(_TABLE)}
    existing = {c["name"] for c in insp.get_columns(_TABLE)}
    with op.batch_alter_table(_TABLE, schema=None) as batch_op:
        if "ix_players_multivideo_analysis_type" in indexes:
            batch_op.drop_index("ix_players_multivideo_analysis_type")
        for column in reversed(_columns()):
            if column.name in existing:
                batch_op.drop_column(column.name)
