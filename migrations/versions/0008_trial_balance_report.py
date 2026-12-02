"""Trial balance page in the web app

Revision ID: 0008
Revises: 0007
"""
from alembic import op

from migrations.sqlfile import run_sql_file

revision = "0008"
down_revision = "0007"


def upgrade() -> None:
    run_sql_file("0008_trial_balance_report.sql")


def downgrade() -> None:
    op.execute("DELETE FROM app.reports WHERE report_key = 'trial_balance'")
