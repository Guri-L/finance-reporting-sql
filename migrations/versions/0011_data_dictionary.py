"""Descriptions on every reporting view and column

Revision ID: 0011
Revises: 0010
"""
from alembic import op

from migrations.sqlfile import run_sql_file

revision = "0011"
down_revision = "0010"


def upgrade() -> None:
    run_sql_file("0011_data_dictionary.sql")


def downgrade() -> None:
    op.execute("""
        DO $$
        DECLARE r record;
        BEGIN
            FOR r IN SELECT c.relname AS view_name, a.attname AS column_name
                     FROM pg_class c
                     JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0
                     WHERE c.relnamespace = 'reporting'::regnamespace AND c.relkind = 'v'
            LOOP
                EXECUTE format('COMMENT ON COLUMN reporting.%I.%I IS NULL',
                               r.view_name, r.column_name);
            END LOOP;
            FOR r IN SELECT relname AS view_name FROM pg_class
                     WHERE relnamespace = 'reporting'::regnamespace AND relkind = 'v'
            LOOP
                EXECUTE format('COMMENT ON VIEW reporting.%I IS NULL', r.view_name);
            END LOOP;
        END $$;
    """)
