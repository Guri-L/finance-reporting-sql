-- =========================================================================
-- DATA DICTIONARY: a description on every reporting view and column, kept
-- in the database so that anyone querying it (psql, a BI tool, the
-- generated docs/data-dictionary.md) reads the same definitions.
--
-- Columns that appear in several views get one shared definition, applied
-- to every reporting view that has the column. Columns whose meaning
-- depends on the view (amount, for example, has a different sign
-- convention on each statement) are then set view by view.
--
-- tests/test_data_dictionary.py fails if a reporting view or column has no
-- description, so a new view cannot ship undocumented.
-- =========================================================================

-- ------------------------------------------------------------------ views
COMMENT ON VIEW reporting.periods IS
    'Reportable months and whether each is open or closed. Grain: one row per month (the opening period is excluded).';
COMMENT ON VIEW reporting.cost_centres IS
    'Cost centres and their managers. Grain: one row per cost centre.';
COMMENT ON VIEW reporting.pnl_monthly IS
    'Profit and loss by account and cost centre, with year-to-date and prior-year figures. Grain: one row per month x cost centre x P&L account; dense, so every pair ever posted to has a row in every month.';
COMMENT ON VIEW reporting.pnl_statement IS
    'Profit and loss statement: four sections and three subtotals down to net profit. Grain: one row per month x cost centre x statement line; additive across cost centres.';
COMMENT ON VIEW reporting.budget_vs_actual IS
    'Actual against budget by account and cost centre, for the month and year to date. Grain: one row per month x cost centre x P&L account.';
COMMENT ON VIEW reporting.budget_vs_actual_cost_centre IS
    'Operating expenses against budget per cost centre, the part a cost centre owner controls. Grain: one row per month x cost centre.';
COMMENT ON VIEW reporting.balance_sheet IS
    'Balance sheet by account at each month end, plus a derived line (3900) for profit accumulated since the opening balance. Grain: one row per month end x balance sheet line.';
COMMENT ON VIEW reporting.balance_sheet_totals IS
    'Balance sheet totals and the balance check at each month end. Grain: one row per month end.';
COMMENT ON VIEW reporting.cash_flow IS
    'Cash flow statement, indirect method, with opening and closing cash. Grain: one row per month x cash flow line; lines that never move are left out.';
COMMENT ON VIEW reporting.aged_receivables_invoices IS
    'Every invoice still open at a month end, with its age and age bucket. Grain: one row per month end (as-of date) x open invoice.';
COMMENT ON VIEW reporting.aged_receivables IS
    'Open receivables per customer split into age buckets. Grain: one row per month end (as-of date) x customer with an open balance.';
COMMENT ON VIEW reporting.key_ratios IS
    'Margins, days sales outstanding and current ratio for the whole company. Grain: one row per month.';
COMMENT ON VIEW reporting.trial_balance IS
    'Every account at every month end: opening balance, debits, credits and closing balance; debits equal credits. Grain: one row per month end x account, plus line 3900 for profit of earlier fiscal years.';
COMMENT ON VIEW reporting.close_checklist IS
    'Every control for every month, with the number of problems and Pass or Fail, to show whether a month is ready to sign off. Grain: one row per month x control.';

-- ------------------------------------------------- shared column meanings
DO $$
DECLARE
    d record;
BEGIN
    FOR d IN
        SELECT c.relname AS view_name, s.column_name, s.description
        FROM (VALUES
            ('period_start', 'First day of the reporting month. The join key between reporting views.'),
            ('period_end', 'Last day of the reporting month; balances are taken at this date.'),
            ('fiscal_year', 'Fiscal year the month belongs to.'),
            ('cost_centre_code', 'Cost centre code, e.g. CC500. The web app filters on this column to limit each user to their own cost centres.'),
            ('cost_centre_name', 'Cost centre name.'),
            ('account_code', 'General ledger account code from the chart of accounts.'),
            ('account_name', 'Account name from the chart of accounts.'),
            ('account_type', 'asset, liability, equity, revenue or expense.'),
            ('statement_section', 'Section of the financial statement the account is reported in, e.g. Current assets, Revenue, Operating expenses.'),
            ('section_order', 'Sort order of the statement section.'),
            ('line_name', 'Line name as shown in the report.'),
            ('line_order', 'Sort order of the line within the statement.'),
            ('is_subtotal', 'True on subtotal and total lines, which are sums of other lines; do not add them to the detail lines.'),
            ('ytd_amount', 'Fiscal year to date: amount summed from the first month of the fiscal year to this month.'),
            ('prior_year_amount', 'amount for the same month one year earlier; NULL when the data has no prior year.'),
            ('prior_year_ytd_amount', 'ytd_amount for the same month one year earlier; NULL when the data has no prior year.'),
            ('actual_amount', 'Actual for the month in natural sign: revenue and costs both positive.'),
            ('budget_amount', 'Budget for the month in natural sign: revenue and costs both positive.'),
            ('variance_amount', 'actual_amount minus budget_amount.'),
            ('variance_pct', 'variance_amount as a percentage of budget_amount, one decimal; NULL when the budget is zero.'),
            ('ytd_actual_amount', 'actual_amount summed over the fiscal year to date.'),
            ('ytd_budget_amount', 'budget_amount summed over the fiscal year to date.'),
            ('ytd_variance_amount', 'ytd_actual_amount minus ytd_budget_amount.'),
            ('ytd_variance_pct', 'ytd_variance_amount as a percentage of ytd_budget_amount, one decimal; NULL when the budget is zero.'),
            ('as_of_date', 'Month end at which open balances are measured (the period_end of the month).'),
            ('customer_id', 'Customer identifier.'),
            ('customer_name', 'Customer name.'),
            ('current_assets', 'Total of the Current assets section at the month end.'),
            ('current_liabilities', 'Total of the Current liabilities section at the month end.')
        ) AS s (column_name, description)
        JOIN pg_attribute a ON a.attname = s.column_name AND a.attnum > 0 AND NOT a.attisdropped
        JOIN pg_class c ON c.oid = a.attrelid AND c.relkind = 'v'
        WHERE c.relnamespace = 'reporting'::regnamespace
    LOOP
        EXECUTE format('COMMENT ON COLUMN reporting.%I.%I IS %L',
                       d.view_name, d.column_name, d.description);
    END LOOP;
END $$;

-- --------------------------------------------- columns specific to a view
COMMENT ON COLUMN reporting.periods.status IS 'open or closed. No journal entry may be posted into a closed month (controls.postings_in_closed_periods).';
COMMENT ON COLUMN reporting.periods.period_key IS 'Month as YYYY-MM, used in web app URLs.';
COMMENT ON COLUMN reporting.periods.period_label IS 'Month as shown in reports, e.g. Dec 2025.';

COMMENT ON COLUMN reporting.cost_centres.manager_name IS 'Manager responsible for the cost centre.';

COMMENT ON COLUMN reporting.pnl_monthly.amount IS 'Profit impact for the month: revenue positive, costs negative, so accounts add up to net profit.';
COMMENT ON COLUMN reporting.pnl_statement.amount IS 'Profit impact for the month: revenue positive, costs negative. Subtotal lines are the sum of the sections above them.';

COMMENT ON COLUMN reporting.budget_vs_actual.is_favourable IS 'True when revenue is at or above budget, or a cost is at or below budget.';
COMMENT ON COLUMN reporting.budget_vs_actual_cost_centre.is_overspent IS 'True when year-to-date operating expenses are more than 5% over budget; smaller timing differences are not flagged.';

COMMENT ON COLUMN reporting.balance_sheet.line_code IS 'Account code of the line, or 3900 for the derived accumulated-profit line.';
COMMENT ON COLUMN reporting.balance_sheet.account_code IS 'General ledger account code; NULL on the derived accumulated-profit line (3900).';
COMMENT ON COLUMN reporting.balance_sheet.amount IS 'Balance at the month end in natural direction: assets, liabilities and equity positive; accumulated depreciation negative.';

COMMENT ON COLUMN reporting.balance_sheet_totals.total_assets IS 'Sum of all asset lines.';
COMMENT ON COLUMN reporting.balance_sheet_totals.total_liabilities IS 'Sum of all liability lines.';
COMMENT ON COLUMN reporting.balance_sheet_totals.total_equity IS 'Sum of all equity lines, including accumulated profit.';
COMMENT ON COLUMN reporting.balance_sheet_totals.difference IS 'Total assets minus liabilities and equity. Zero when the balance sheet balances (controls.balance_sheet_out_of_balance).';

COMMENT ON COLUMN reporting.cash_flow.category IS 'Operating, Investing or Financing; Cash for net change in cash, opening cash and closing cash.';
COMMENT ON COLUMN reporting.cash_flow.amount IS 'Cash effect for the month: cash in positive, cash out negative. On Opening cash and Closing cash, the cash balance itself.';
COMMENT ON COLUMN reporting.cash_flow.ytd_amount IS 'Fiscal year to date. On Opening cash, the balance at the start of the fiscal year; on Closing cash, the balance at the month end.';

COMMENT ON COLUMN reporting.aged_receivables_invoices.invoice_id IS 'Invoice identifier.';
COMMENT ON COLUMN reporting.aged_receivables_invoices.invoice_number IS 'Invoice number as printed on the invoice.';
COMMENT ON COLUMN reporting.aged_receivables_invoices.invoice_date IS 'Date the invoice was issued.';
COMMENT ON COLUMN reporting.aged_receivables_invoices.due_date IS 'Date payment is due under the customer''s terms.';
COMMENT ON COLUMN reporting.aged_receivables_invoices.invoice_amount IS 'Full amount of the invoice.';
COMMENT ON COLUMN reporting.aged_receivables_invoices.open_amount IS 'Invoice amount less receipts dated on or before the as-of date.';
COMMENT ON COLUMN reporting.aged_receivables_invoices.age_days IS 'Days from the invoice date to the as-of date.';
COMMENT ON COLUMN reporting.aged_receivables_invoices.age_bucket IS '0-30, 31-60, 61-90 or 90+, from age_days.';
COMMENT ON COLUMN reporting.aged_receivables_invoices.is_overdue IS 'True when the as-of date is after the due date.';

COMMENT ON COLUMN reporting.aged_receivables.bucket_0_30 IS 'Open amount on invoices 0 to 30 days old.';
COMMENT ON COLUMN reporting.aged_receivables.bucket_31_60 IS 'Open amount on invoices 31 to 60 days old.';
COMMENT ON COLUMN reporting.aged_receivables.bucket_61_90 IS 'Open amount on invoices 61 to 90 days old.';
COMMENT ON COLUMN reporting.aged_receivables.bucket_over_90 IS 'Open amount on invoices more than 90 days old.';
COMMENT ON COLUMN reporting.aged_receivables.total_open IS 'Open amount across all buckets. Summed over customers it equals trade receivables (controls.receivables_not_tied_to_ledger).';
COMMENT ON COLUMN reporting.aged_receivables.open_invoices IS 'Number of open invoices.';

COMMENT ON COLUMN reporting.key_ratios.revenue IS 'Revenue for the month, whole company.';
COMMENT ON COLUMN reporting.key_ratios.gross_profit IS 'Revenue less cost of sales for the month.';
COMMENT ON COLUMN reporting.key_ratios.operating_profit IS 'Gross profit less operating expenses for the month.';
COMMENT ON COLUMN reporting.key_ratios.net_profit IS 'Operating profit less finance costs for the month.';
COMMENT ON COLUMN reporting.key_ratios.gross_margin_pct IS 'Gross profit / revenue, as a percentage with one decimal; NULL when revenue is zero.';
COMMENT ON COLUMN reporting.key_ratios.operating_margin_pct IS 'Operating profit / revenue, as a percentage with one decimal; NULL when revenue is zero.';
COMMENT ON COLUMN reporting.key_ratios.trade_receivables IS 'Trade receivables balance at the month end.';
COMMENT ON COLUMN reporting.key_ratios.dso_days IS 'Days sales outstanding: trade receivables / revenue of the last three months (fewer at the start) x days in those months.';
COMMENT ON COLUMN reporting.key_ratios.current_ratio IS 'Current assets / current liabilities, two decimals.';

COMMENT ON COLUMN reporting.trial_balance.opening_balance IS 'Balance before the month, debit-positive. P&L accounts restart at the start of each fiscal year.';
COMMENT ON COLUMN reporting.trial_balance.period_debit IS 'Debits posted in the month.';
COMMENT ON COLUMN reporting.trial_balance.period_credit IS 'Credits posted in the month.';
COMMENT ON COLUMN reporting.trial_balance.closing_balance IS 'opening_balance + period_debit - period_credit, debit-positive.';
COMMENT ON COLUMN reporting.trial_balance.closing_debit IS 'closing_balance when it is a debit, otherwise 0.';
COMMENT ON COLUMN reporting.trial_balance.closing_credit IS 'closing_balance as a positive figure when it is a credit, otherwise 0.';

COMMENT ON COLUMN reporting.close_checklist.period_status IS 'open or closed, from reporting.periods.';
COMMENT ON COLUMN reporting.close_checklist.check_order IS 'Sort order of the check on the checklist.';
COMMENT ON COLUMN reporting.close_checklist.control_name IS 'Name of the view in the controls schema that runs the check.';
COMMENT ON COLUMN reporting.close_checklist.check_name IS 'Short name of the check as shown on the checklist.';
COMMENT ON COLUMN reporting.close_checklist.description IS 'What the control checks, taken from the control view''s own description.';
COMMENT ON COLUMN reporting.close_checklist.scope IS 'month: problems count against the month they are dated in. ledger: the control has no date, so a problem blocks every month.';
COMMENT ON COLUMN reporting.close_checklist.problems IS 'Number of rows the control returned for this month.';
COMMENT ON COLUMN reporting.close_checklist.result IS 'Pass when problems is 0, otherwise Fail.';
