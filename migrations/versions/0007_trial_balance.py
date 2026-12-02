"""Trial balance view and its ledger tie-out control

Revision ID: 0007
Revises: 0006
"""
from alembic import op

from migrations.sqlfile import run_sql_file

revision = "0007"
down_revision = "0006"


def upgrade() -> None:
    run_sql_file("0007_trial_balance.sql")


def downgrade() -> None:
    op.execute("""
        DROP VIEW controls.trial_balance_not_tied_to_ledger;
        DROP VIEW reporting.trial_balance;
    """)
