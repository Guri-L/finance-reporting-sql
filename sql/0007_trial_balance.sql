-- =========================================================================
-- TRIAL BALANCE: every account's balance at every month end, the first
-- report an accountant checks when closing a month.
--
-- Balance sheet accounts carry their balance since the opening balance.
-- P&L accounts show the fiscal year to date, as on a trial balance taken
-- before the year-end close. The ledger never closes profit into an equity
-- account, so the profit of earlier fiscal years appears on its own equity
-- line (code 3900, as on the balance sheet). With it, debits equal credits
-- at every month end.
--
-- Sign convention: balances are debit-positive (debit minus credit), and
-- each closing balance is also split into a debit and a credit column, as a
-- printed trial balance shows it.
-- =========================================================================

-- Grain: one row per month end x account, plus one row per month end for
-- profit brought forward from earlier fiscal years. Dense: every account
-- gets a row in every month, including accounts with a zero balance.
CREATE VIEW reporting.trial_balance AS
WITH movements AS (
    SELECT jl.period_start, p.fiscal_year, jl.account_code,
           sum(jl.debit) AS debit, sum(jl.credit) AS credit
    FROM clean.journal_lines jl
    JOIN clean.periods p USING (period_start)
    GROUP BY 1, 2, 3
),
account_rows AS (
    SELECT p.period_start, p.period_end, p.fiscal_year,
           a.account_code, a.account_name, a.account_type,
           a.statement_section, a.section_order,
           coalesce(sum(m.debit - m.credit)
                    FILTER (WHERE m.period_start < p.period_start), 0) AS opening_balance,
           coalesce(sum(m.debit)  FILTER (WHERE m.period_start = p.period_start), 0) AS period_debit,
           coalesce(sum(m.credit) FILTER (WHERE m.period_start = p.period_start), 0) AS period_credit
    FROM reporting.periods p
    CROSS JOIN clean.accounts a
    LEFT JOIN movements m
           ON m.account_code = a.account_code
          AND m.period_start <= p.period_start
          AND (a.is_balance_sheet OR m.fiscal_year = p.fiscal_year)
    GROUP BY p.period_start, p.period_end, p.fiscal_year, a.account_code,
             a.account_name, a.account_type, a.statement_section, a.section_order
),
profit_brought_forward AS (
    SELECT p.period_start, p.period_end, p.fiscal_year,
           '3900'::text AS account_code,
           'Profit brought forward from earlier years'::text AS account_name,
           'equity'::text AS account_type, 'Equity'::text AS statement_section,
           310 AS section_order,
           coalesce(sum(m.debit - m.credit), 0) AS opening_balance,
           0::numeric AS period_debit, 0::numeric AS period_credit
    FROM reporting.periods p
    LEFT JOIN (movements m JOIN clean.accounts a
               ON a.account_code = m.account_code AND a.is_pnl)
           ON m.fiscal_year < p.fiscal_year
    GROUP BY p.period_start, p.period_end, p.fiscal_year
),
all_rows AS (
    SELECT * FROM account_rows
    UNION ALL
    SELECT * FROM profit_brought_forward
)
SELECT period_start, period_end, fiscal_year,
       account_code, account_name, account_type, statement_section, section_order,
       opening_balance, period_debit, period_credit,
       opening_balance + period_debit - period_credit                AS closing_balance,
       greatest(opening_balance + period_debit - period_credit, 0)   AS closing_debit,
       greatest(-(opening_balance + period_debit - period_credit), 0) AS closing_credit
FROM all_rows;

GRANT SELECT ON reporting.trial_balance TO finance_reporting_reader;

-- Recomputes every closing balance from the raw tables and compares it with
-- the view, account by account and month by month; also fails any month end
-- where the trial balance's debits and credits differ.
CREATE VIEW controls.trial_balance_not_tied_to_ledger AS
WITH month_ends AS (
    SELECT period_start, (period_start + interval '1 month - 1 day')::date AS period_end,
           fiscal_year
    FROM raw.fiscal_periods
    WHERE NOT is_opening_period
),
ledger AS (
    SELECT me.period_start,
           CASE WHEN a.account_type IN ('revenue', 'expense') AND fp.fiscal_year < me.fiscal_year
                THEN '3900' ELSE l.account_code END AS account_code,
           sum(l.debit - l.credit) AS balance
    FROM month_ends me
    JOIN raw.journal_entries e ON e.entry_date <= me.period_end
    JOIN raw.journal_lines l USING (entry_id)
    JOIN raw.chart_of_accounts a USING (account_code)
    JOIN raw.fiscal_periods fp ON fp.period_start = date_trunc('month', e.entry_date)::date
    GROUP BY 1, 2
),
report AS (
    SELECT period_start, account_code, closing_balance
    FROM reporting.trial_balance
),
totals AS (
    SELECT period_start, sum(closing_debit) AS total_debit, sum(closing_credit) AS total_credit
    FROM reporting.trial_balance
    GROUP BY 1
)
SELECT period_start, account_code,
       coalesce(l.balance, 0) AS ledger_balance,
       coalesce(r.closing_balance, 0) AS trial_balance_balance,
       'balance does not tie to the ledger' AS problem
FROM ledger l
FULL JOIN report r USING (period_start, account_code)
WHERE coalesce(l.balance, 0) <> coalesce(r.closing_balance, 0)
UNION ALL
SELECT period_start, NULL, total_debit, total_credit, 'debits do not equal credits'
FROM totals
WHERE total_debit <> total_credit;
COMMENT ON VIEW controls.trial_balance_not_tied_to_ledger IS
    'Every trial balance line ties to the raw ledger, and debits equal credits at every month end.';
