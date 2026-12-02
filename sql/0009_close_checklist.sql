-- =========================================================================
-- MONTH-END CLOSE CHECKLIST: every control, month by month, so the finance
-- team can see whether a month is ready to sign off.
--
-- Each control in the controls schema returns the rows that break it. This
-- view counts those rows per month. Controls about a month's figures (the
-- statements, the trial balance) count against that month. Controls about
-- single journal entries count against the month the entry is dated in.
-- Controls with no date (orphaned keys, overpaid invoices, entries dated
-- outside every fiscal period) are ledger-wide: a problem there blocks
-- every month, because no month can be signed off on a ledger with it.
--
-- The view is read through the reporting schema, so the web app sees the
-- results without any access to the controls, raw or clean schemas.
-- =========================================================================

-- Grain: one row per month (excluding the opening period) x control.
CREATE VIEW reporting.close_checklist AS
WITH checks (check_order, control_name, check_name, scope) AS (
    VALUES
        (10, 'unbalanced_journal_entries',     'Journal entries balance',                'month'),
        (20, 'invalid_journal_lines',          'Journal lines are valid',                'month'),
        (30, 'postings_in_closed_periods',     'No postings into closed months',         'month'),
        (40, 'entries_outside_fiscal_periods', 'Every entry is in a fiscal period',      'ledger'),
        (50, 'orphaned_keys',                  'No references to missing records',       'ledger'),
        (60, 'trial_balance_not_tied_to_ledger', 'Trial balance ties to the ledger',     'month'),
        (70, 'pnl_not_tied_to_ledger',         'P&L ties to the ledger',                 'month'),
        (80, 'balance_sheet_out_of_balance',   'Balance sheet balances',                 'month'),
        (90, 'cash_flow_not_tied_to_cash',     'Cash flow ties to the cash account',     'month'),
        (100, 'receivables_not_tied_to_ledger', 'Aged receivables tie to the ledger',    'month'),
        (110, 'overpaid_invoices',             'No invoice is paid more than its amount', 'ledger')
),
entry_months AS (
    SELECT entry_id, date_trunc('month', entry_date)::date AS period_start
    FROM raw.journal_entries
),
problems AS (
    SELECT 'unbalanced_journal_entries' AS control_name,
           date_trunc('month', entry_date)::date AS period_start, count(*) AS n
    FROM controls.unbalanced_journal_entries GROUP BY 2
    UNION ALL
    SELECT 'invalid_journal_lines', em.period_start, count(*)
    FROM controls.invalid_journal_lines v
    LEFT JOIN entry_months em USING (entry_id) GROUP BY 2
    UNION ALL
    SELECT 'postings_in_closed_periods', date_trunc('month', entry_date)::date, count(*)
    FROM controls.postings_in_closed_periods GROUP BY 2
    UNION ALL
    SELECT 'entries_outside_fiscal_periods', NULL, count(*)
    FROM controls.entries_outside_fiscal_periods
    UNION ALL
    SELECT 'orphaned_keys', NULL, count(*) FROM controls.orphaned_keys
    UNION ALL
    SELECT 'trial_balance_not_tied_to_ledger', period_start, count(*)
    FROM controls.trial_balance_not_tied_to_ledger GROUP BY 2
    UNION ALL
    SELECT 'pnl_not_tied_to_ledger', period_start, count(*)
    FROM controls.pnl_not_tied_to_ledger GROUP BY 2
    UNION ALL
    SELECT 'balance_sheet_out_of_balance', date_trunc('month', period_end)::date, count(*)
    FROM controls.balance_sheet_out_of_balance GROUP BY 2
    UNION ALL
    SELECT 'cash_flow_not_tied_to_cash', period_start, count(*)
    FROM controls.cash_flow_not_tied_to_cash GROUP BY 2
    UNION ALL
    SELECT 'receivables_not_tied_to_ledger', period_start, count(*)
    FROM controls.receivables_not_tied_to_ledger GROUP BY 2
    UNION ALL
    SELECT 'overpaid_invoices', NULL, count(*) FROM controls.overpaid_invoices
)
SELECT p.period_start, p.period_end, p.fiscal_year, p.status AS period_status,
       c.check_order, c.control_name, c.check_name,
       obj_description(cls.oid, 'pg_class') AS description,
       c.scope,
       coalesce(sum(pr.n), 0)::int AS problems,
       CASE WHEN coalesce(sum(pr.n), 0) = 0 THEN 'Pass' ELSE 'Fail' END AS result
FROM reporting.periods p
CROSS JOIN checks c
JOIN pg_class cls
  ON cls.relname = c.control_name
 AND cls.relnamespace = 'controls'::regnamespace
LEFT JOIN problems pr
       ON pr.control_name = c.control_name
      AND (c.scope = 'ledger' OR pr.period_start = p.period_start)
GROUP BY p.period_start, p.period_end, p.fiscal_year, p.status,
         c.check_order, c.control_name, c.check_name, c.scope, cls.oid;

GRANT SELECT ON reporting.close_checklist TO finance_reporting_reader;
