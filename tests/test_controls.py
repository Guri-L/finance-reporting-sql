"""The controls pass on the loaded data, and fail loudly when data is broken."""


from scripts.run_checks import run_checks
from tests.conftest import OWNER_URL


def test_all_controls_pass_on_loaded_data():
    results = run_checks(OWNER_URL)
    assert len(results) >= 10
    assert [r["name"] for r in results if r["violations"]] == []


def violations(conn, control):
    return conn.execute(f"SELECT count(*) AS n FROM controls.{control}").fetchone()["n"]


def new_entry(conn, entry_date="2025-06-15", posted_at="2025-06-15 10:00"):
    entry_id = conn.execute("SELECT max(entry_id) + 1 AS id FROM raw.journal_entries").fetchone()["id"]
    conn.execute("""INSERT INTO raw.journal_entries VALUES
                    (%s, 'TEST', %s, %s, 'test entry', 'GL', NULL)""",
                 (entry_id, entry_date, posted_at))
    return entry_id


def add_line(conn, entry_id, account, debit, credit, cc=None):
    line_id = conn.execute("SELECT max(line_id) + 1 AS id FROM raw.journal_lines").fetchone()["id"]
    conn.execute("""INSERT INTO raw.journal_lines VALUES (%s, %s, 1, %s, %s, NULL, %s, %s)""",
                 (line_id, entry_id, account, cc, debit, credit))


def test_unbalanced_entry_is_caught(owner):
    entry = new_entry(owner)
    add_line(owner, entry, "6900", 100, 0, "CC500")
    add_line(owner, entry, "1000", 0, 99.99)
    assert violations(owner, "unbalanced_journal_entries") == 1
    assert violations(owner, "balance_sheet_out_of_balance") > 0


def test_posting_into_closed_period_is_caught(owner):
    entry = new_entry(owner, entry_date="2025-03-31", posted_at="2025-05-02 09:00")
    add_line(owner, entry, "6900", 100, 0, "CC500")
    add_line(owner, entry, "1000", 0, 100)
    assert violations(owner, "postings_in_closed_periods") == 1


def test_orphaned_keys_are_caught(owner):
    entry = new_entry(owner)
    add_line(owner, entry, "9999", 100, 0, "CC999")
    add_line(owner, entry, "1000", 0, 100)
    assert violations(owner, "orphaned_keys") == 2   # unknown account and cost centre


def test_pnl_line_without_cost_centre_is_caught(owner):
    entry = new_entry(owner)
    add_line(owner, entry, "6900", 100, 0, None)
    add_line(owner, entry, "1000", 0, 100)
    assert violations(owner, "invalid_journal_lines") == 1


def test_runner_exits_non_zero_on_failure(owner, monkeypatch):
    """The runner reads committed data, so break it in a committed way and undo it."""
    import psycopg

    from scripts import run_checks as runner
    with psycopg.connect(OWNER_URL, autocommit=True) as conn:
        conn.execute("UPDATE raw.journal_lines SET credit = credit + 0.01 WHERE line_id = 2")
        try:
            assert runner.main() == 1
        finally:
            conn.execute("UPDATE raw.journal_lines SET credit = credit - 0.01 WHERE line_id = 2")
    assert runner.main() == 0


def test_trial_balance_out_of_balance_is_caught(owner):
    assert violations(owner, "trial_balance_not_tied_to_ledger") == 0
    entry = new_entry(owner)
    add_line(owner, entry, "6900", 100, 0, "CC500")
    add_line(owner, entry, "1000", 0, 99.99)
    problems = owner.execute("""SELECT DISTINCT problem FROM controls.trial_balance_not_tied_to_ledger
                                WHERE period_start = '2025-12-01'""").fetchall()
    assert [p["problem"] for p in problems] == ["debits do not equal credits"]


# ------------------------------------------------------- close checklist
def checklist(conn, month):
    rows = conn.execute("""SELECT control_name, problems, result FROM reporting.close_checklist
                           WHERE period_start = %s""", (month,)).fetchall()
    return {r["control_name"]: r for r in rows}


def test_close_checklist_covers_every_control(owner):
    controls = {r["relname"] for r in owner.execute(
        """SELECT c.relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
           WHERE n.nspname = 'controls' AND c.relkind = 'v'""")}
    listed = {r["control_name"] for r in owner.execute(
        "SELECT DISTINCT control_name FROM reporting.close_checklist")}
    assert listed == controls


def test_close_checklist_passes_every_month_on_loaded_data(owner):
    row = owner.execute("""SELECT count(DISTINCT period_start) AS months,
                                  count(*) FILTER (WHERE result = 'Fail') AS failed
                           FROM reporting.close_checklist""").fetchone()
    assert row["months"] == 24 and row["failed"] == 0


def test_close_checklist_fails_only_the_month_of_a_bad_entry(owner):
    entry = new_entry(owner, entry_date="2025-06-15")
    add_line(owner, entry, "6900", 100, 0, "CC500")
    add_line(owner, entry, "1000", 0, 99.99)
    june, may = checklist(owner, "2025-06-01"), checklist(owner, "2025-05-01")
    assert june["unbalanced_journal_entries"]["problems"] == 1
    assert june["trial_balance_not_tied_to_ledger"]["result"] == "Fail"
    assert all(r["result"] == "Pass" for r in may.values())


def test_close_checklist_ledger_wide_problem_blocks_every_month(owner):
    owner.execute("""UPDATE raw.journal_lines SET account_code = '9999'
                     WHERE line_id = (SELECT min(line_id) FROM raw.journal_lines)""")
    failing = owner.execute("""SELECT count(DISTINCT period_start) AS n FROM reporting.close_checklist
                               WHERE control_name = 'orphaned_keys' AND result = 'Fail'""").fetchone()
    assert failing["n"] == 24
