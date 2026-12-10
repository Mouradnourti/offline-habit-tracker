"""habit stacking: after_habit_id

Revision ID: 0003
Revises: 0002
"""
import sqlalchemy as sa
from alembic import op

revision = "0003"
down_revision = "0002"
branch_labels = None
depends_on = None


def upgrade() -> None:
    with op.batch_alter_table("habits") as b:
        b.add_column(sa.Column("after_habit_id", sa.String(36), nullable=True))


def downgrade() -> None:
    with op.batch_alter_table("habits") as b:
        b.drop_column("after_habit_id")
