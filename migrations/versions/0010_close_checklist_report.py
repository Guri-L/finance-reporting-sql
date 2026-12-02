"""Close checklist page in the web app

Revision ID: 0010
Revises: 0009
"""
from alembic import op

from migrations.sqlfile import run_sql_file

revision = "0010"
down_revision = "0009"


def upgrade() -> None:
    run_sql_file("0010_close_checklist_report.sql")


def downgrade() -> None:
    op.execute("DELETE FROM app.reports WHERE report_key = 'close_checklist'")
