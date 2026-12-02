"""Every reporting view and column carries a description in the database."""


def test_every_reporting_view_has_a_description_with_its_grain(owner):
    missing = owner.execute("""
        SELECT relname FROM pg_class
        WHERE relnamespace = 'reporting'::regnamespace AND relkind = 'v'
          AND coalesce(obj_description(oid, 'pg_class'), '') NOT LIKE '%Grain: %'""").fetchall()
    assert [r["relname"] for r in missing] == []


def test_every_reporting_column_has_a_description(owner):
    missing = owner.execute("""
        SELECT c.relname || '.' || a.attname AS col
        FROM pg_attribute a JOIN pg_class c ON c.oid = a.attrelid
        WHERE c.relnamespace = 'reporting'::regnamespace AND c.relkind = 'v'
          AND a.attnum > 0 AND NOT a.attisdropped
          AND col_description(a.attrelid, a.attnum) IS NULL""").fetchall()
    assert [r["col"] for r in missing] == []


def test_every_control_has_a_description(owner):
    missing = owner.execute("""
        SELECT relname FROM pg_class
        WHERE relnamespace = 'controls'::regnamespace AND relkind = 'v'
          AND obj_description(oid, 'pg_class') IS NULL""").fetchall()
    assert [r["relname"] for r in missing] == []
