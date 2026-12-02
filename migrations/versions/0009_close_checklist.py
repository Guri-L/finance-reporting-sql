"""Month-end close checklist view

Revision ID: 0009
Revises: 0008
"""
from alembic import op

from migrations.sqlfile import run_sql_file

revision = "0009"
down_revision = "0008"


def upgrade() -> None:
    run_sql_file("0009_close_checklist.sql")


def downgrade() -> None:
    op.execute("DROP VIEW reporting.close_checklist")
