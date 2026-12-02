"""Write docs/data-dictionary.md from the descriptions stored in the database.

The descriptions live on the views and columns themselves (see
sql/0011_data_dictionary.sql), so psql, BI tools and this document all read
the same definitions. Usage:

    python -m scripts.data_dictionary            write the file
    python -m scripts.data_dictionary --check    exit 1 if the file is out of date
"""
import os
import sys
from pathlib import Path

import psycopg
from psycopg.rows import dict_row

OUTPUT = Path(__file__).resolve().parent.parent / "docs" / "data-dictionary.md"

HEADER = """# Data dictionary

Every view the web app and analysts read, with its grain and the meaning of
each column. Generated from the descriptions stored in the database by
`python -m scripts.data_dictionary`; edit `sql/0011_data_dictionary.sql` (or
the migration that creates a view), not this file. CI fails if this file is
out of date or if a reporting view or column has no description.

Sign conventions differ by statement and are given on each `amount` column.
"""


def cell(text: str | None) -> str:
    return (text or "").replace("|", "\\|").replace("\n", " ")


def build(database_url: str) -> str:
    with psycopg.connect(database_url, row_factory=dict_row) as conn:
        views = conn.execute("""
            SELECT c.oid, c.relname AS name, obj_description(c.oid, 'pg_class') AS description
            FROM pg_class c
            WHERE c.relnamespace = 'reporting'::regnamespace AND c.relkind = 'v'
            ORDER BY c.relname""").fetchall()
        columns = conn.execute("""
            SELECT a.attrelid AS oid, a.attname AS name,
                   format_type(a.atttypid, a.atttypmod) AS type,
                   col_description(a.attrelid, a.attnum) AS description
            FROM pg_attribute a
            JOIN pg_class c ON c.oid = a.attrelid
            WHERE c.relnamespace = 'reporting'::regnamespace AND c.relkind = 'v'
              AND a.attnum > 0 AND NOT a.attisdropped
            ORDER BY a.attrelid, a.attnum""").fetchall()
        controls = conn.execute("""
            SELECT relname AS name, obj_description(oid, 'pg_class') AS description
            FROM pg_class
            WHERE relnamespace = 'controls'::regnamespace AND relkind = 'v'
            ORDER BY relname""").fetchall()

    out = [HEADER, "## Reporting views\n"]
    out += [f"- [`{v['name']}`](#{v['name']})" for v in views]
    for view in views:
        description, _, grain = (view["description"] or "").partition(" Grain: ")
        out += ["", f"### {view['name']}", "", cell(description), ""]
        if grain:
            out += [f"**Grain:** {cell(grain)}", ""]
        out += ["| Column | Type | Description |", "|---|---|---|"]
        out += [f"| `{c['name']}` | {c['type']} | {cell(c['description'])} |"
                for c in columns if c["oid"] == view["oid"]]
    out += ["", "## Controls", "",
            "Each control is a view in the `controls` schema that returns the rows breaking",
            "it, so it passes when empty. `reporting.close_checklist` reports them per month.",
            "", "| Control | What it checks |", "|---|---|"]
    out += [f"| `{c['name']}` | {cell(c['description'])} |" for c in controls]
    return "\n".join(out) + "\n"


def main() -> int:
    text = build(os.environ["DATABASE_URL"])
    if "--check" in sys.argv:
        if not OUTPUT.exists() or OUTPUT.read_text() != text:
            print("docs/data-dictionary.md is out of date: "
                  "run python -m scripts.data_dictionary and commit the result.")
            return 1
        print("Data dictionary is up to date.")
        return 0
    OUTPUT.write_text(text)
    print("Wrote docs/data-dictionary.md")
    return 0


if __name__ == "__main__":
    sys.exit(main())
