"""habit kinds/targets/categories, log values, goals

Revision ID: 0002
Revises: 0001
"""
import sqlalchemy as sa
from alembic import op

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None


def upgrade() -> None:
    with op.batch_alter_table("habits") as b:
        b.add_column(sa.Column("kind", sa.String(16), nullable=False, server_default="check"))
        b.add_column(sa.Column("target", sa.Integer(), nullable=False, server_default="1"))
        b.add_column(sa.Column("unit", sa.String(32), nullable=False, server_default=""))
        b.add_column(sa.Column("category", sa.String(64), nullable=False, server_default=""))
        b.add_column(sa.Column("icon", sa.String(16), nullable=False, server_default=""))
        b.add_column(sa.Column("sort_order", sa.Integer(), nullable=False, server_default="0"))
        b.add_column(sa.Column("archived_at", sa.DateTime(), nullable=True))
    with op.batch_alter_table("habit_logs") as b:
        b.add_column(sa.Column("value", sa.Integer(), nullable=False, server_default="0"))
        b.add_column(sa.Column("skipped", sa.Boolean(), nullable=False, server_default=sa.false()))

    op.create_table(
        "goals",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("user_id", sa.Uuid(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("habit_id", sa.Uuid(), sa.ForeignKey("habits.id"), nullable=True),
        sa.Column("title", sa.String(200), nullable=False),
        sa.Column("unit", sa.String(32), nullable=False),
        sa.Column("target_value", sa.Integer(), nullable=False),
        sa.Column("deadline", sa.Date(), nullable=True),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.Column("updated_at", sa.DateTime(), nullable=False),
        sa.Column("deleted_at", sa.DateTime(), nullable=True),
        sa.Column("server_modified_at", sa.DateTime(), nullable=False),
    )
    op.create_index("ix_goals_user_id", "goals", ["user_id"])
    op.create_index("ix_goals_user_cursor", "goals", ["user_id", "server_modified_at"])


def downgrade() -> None:
    op.drop_table("goals")
    with op.batch_alter_table("habit_logs") as b:
        b.drop_column("skipped")
        b.drop_column("value")
    with op.batch_alter_table("habits") as b:
        for c in ("archived_at", "sort_order", "icon", "category", "unit", "target", "kind"):
            b.drop_column(c)
