# Data dictionary

Every view the web app and analysts read, with its grain and the meaning of
each column. Generated from the descriptions stored in the database by
`python -m scripts.data_dictionary`; edit `sql/0011_data_dictionary.sql` (or
the migration that creates a view), not this file. CI fails if this file is
out of date or if a reporting view or column has no description.

Sign conventions differ by statement and are given on each `amount` column.

## Reporting views

- [`aged_receivables`](#aged_receivables)
- [`aged_receivables_invoices`](#aged_receivables_invoices)
- [`balance_sheet`](#balance_sheet)
- [`balance_sheet_totals`](#balance_sheet_totals)
- [`budget_vs_actual`](#budget_vs_actual)
- [`budget_vs_actual_cost_centre`](#budget_vs_actual_cost_centre)
- [`cash_flow`](#cash_flow)
- [`close_checklist`](#close_checklist)
- [`cost_centres`](#cost_centres)
- [`key_ratios`](#key_ratios)
- [`periods`](#periods)
- [`pnl_monthly`](#pnl_monthly)
- [`pnl_statement`](#pnl_statement)
- [`trial_balance`](#trial_balance)

### aged_receivables

Open receivables per customer split into age buckets.

**Grain:** one row per month end (as-of date) x customer with an open balance.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `as_of_date` | date | Month end at which open balances are measured (the period_end of the month). |
| `customer_id` | text | Customer identifier. |
| `customer_name` | text | Customer name. |
| `bucket_0_30` | numeric | Open amount on invoices 0 to 30 days old. |
| `bucket_31_60` | numeric | Open amount on invoices 31 to 60 days old. |
| `bucket_61_90` | numeric | Open amount on invoices 61 to 90 days old. |
| `bucket_over_90` | numeric | Open amount on invoices more than 90 days old. |
| `total_open` | numeric | Open amount across all buckets. Summed over customers it equals trade receivables (controls.receivables_not_tied_to_ledger). |
| `open_invoices` | bigint | Number of open invoices. |

### aged_receivables_invoices

Every invoice still open at a month end, with its age and age bucket.

**Grain:** one row per month end (as-of date) x open invoice.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `as_of_date` | date | Month end at which open balances are measured (the period_end of the month). |
| `invoice_id` | bigint | Invoice identifier. |
| `invoice_number` | text | Invoice number as printed on the invoice. |
| `customer_id` | text | Customer identifier. |
| `customer_name` | text | Customer name. |
| `invoice_date` | date | Date the invoice was issued. |
| `due_date` | date | Date payment is due under the customer's terms. |
| `invoice_amount` | numeric(14,2) | Full amount of the invoice. |
| `open_amount` | numeric | Invoice amount less receipts dated on or before the as-of date. |
| `age_days` | integer | Days from the invoice date to the as-of date. |
| `age_bucket` | text | 0-30, 31-60, 61-90 or 90+, from age_days. |
| `is_overdue` | boolean | True when the as-of date is after the due date. |

### balance_sheet

Balance sheet by account at each month end, plus a derived line (3900) for profit accumulated since the opening balance.

**Grain:** one row per month end x balance sheet line.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `period_end` | date | Last day of the reporting month; balances are taken at this date. |
| `statement_section` | text | Section of the financial statement the account is reported in, e.g. Current assets, Revenue, Operating expenses. |
| `section_order` | integer | Sort order of the statement section. |
| `line_code` | text | Account code of the line, or 3900 for the derived accumulated-profit line. |
| `account_code` | text | General ledger account code; NULL on the derived accumulated-profit line (3900). |
| `line_name` | text | Line name as shown in the report. |
| `account_type` | text | asset, liability, equity, revenue or expense. |
| `amount` | numeric | Balance at the month end in natural direction: assets, liabilities and equity positive; accumulated depreciation negative. |

### balance_sheet_totals

Balance sheet totals and the balance check at each month end.

**Grain:** one row per month end.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `period_end` | date | Last day of the reporting month; balances are taken at this date. |
| `total_assets` | numeric | Sum of all asset lines. |
| `total_liabilities` | numeric | Sum of all liability lines. |
| `total_equity` | numeric | Sum of all equity lines, including accumulated profit. |
| `current_assets` | numeric | Total of the Current assets section at the month end. |
| `current_liabilities` | numeric | Total of the Current liabilities section at the month end. |
| `difference` | numeric | Total assets minus liabilities and equity. Zero when the balance sheet balances (controls.balance_sheet_out_of_balance). |

### budget_vs_actual

Actual against budget by account and cost centre, for the month and year to date.

**Grain:** one row per month x cost centre x P&L account.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `fiscal_year` | integer | Fiscal year the month belongs to. |
| `cost_centre_code` | text | Cost centre code, e.g. CC500. The web app filters on this column to limit each user to their own cost centres. |
| `account_code` | text | General ledger account code from the chart of accounts. |
| `account_name` | text | Account name from the chart of accounts. |
| `account_type` | text | asset, liability, equity, revenue or expense. |
| `statement_section` | text | Section of the financial statement the account is reported in, e.g. Current assets, Revenue, Operating expenses. |
| `section_order` | integer | Sort order of the statement section. |
| `actual_amount` | numeric | Actual for the month in natural sign: revenue and costs both positive. |
| `budget_amount` | numeric | Budget for the month in natural sign: revenue and costs both positive. |
| `variance_amount` | numeric | actual_amount minus budget_amount. |
| `variance_pct` | numeric | variance_amount as a percentage of budget_amount, one decimal; NULL when the budget is zero. |
| `ytd_actual_amount` | numeric | actual_amount summed over the fiscal year to date. |
| `ytd_budget_amount` | numeric | budget_amount summed over the fiscal year to date. |
| `ytd_variance_amount` | numeric | ytd_actual_amount minus ytd_budget_amount. |
| `ytd_variance_pct` | numeric | ytd_variance_amount as a percentage of ytd_budget_amount, one decimal; NULL when the budget is zero. |
| `is_favourable` | boolean | True when revenue is at or above budget, or a cost is at or below budget. |

### budget_vs_actual_cost_centre

Operating expenses against budget per cost centre, the part a cost centre owner controls.

**Grain:** one row per month x cost centre.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `fiscal_year` | integer | Fiscal year the month belongs to. |
| `cost_centre_code` | text | Cost centre code, e.g. CC500. The web app filters on this column to limit each user to their own cost centres. |
| `cost_centre_name` | text | Cost centre name. |
| `actual_amount` | numeric | Actual for the month in natural sign: revenue and costs both positive. |
| `budget_amount` | numeric | Budget for the month in natural sign: revenue and costs both positive. |
| `variance_amount` | numeric | actual_amount minus budget_amount. |
| `variance_pct` | numeric | variance_amount as a percentage of budget_amount, one decimal; NULL when the budget is zero. |
| `ytd_actual_amount` | numeric | actual_amount summed over the fiscal year to date. |
| `ytd_budget_amount` | numeric | budget_amount summed over the fiscal year to date. |
| `ytd_variance_amount` | numeric | ytd_actual_amount minus ytd_budget_amount. |
| `ytd_variance_pct` | numeric | ytd_variance_amount as a percentage of ytd_budget_amount, one decimal; NULL when the budget is zero. |
| `is_overspent` | boolean | True when year-to-date operating expenses are more than 5% over budget; smaller timing differences are not flagged. |

### cash_flow

Cash flow statement, indirect method, with opening and closing cash.

**Grain:** one row per month x cash flow line; lines that never move are left out.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `fiscal_year` | integer | Fiscal year the month belongs to. |
| `category` | text | Operating, Investing or Financing; Cash for net change in cash, opening cash and closing cash. |
| `line_order` | integer | Sort order of the line within the statement. |
| `line_name` | text | Line name as shown in the report. |
| `is_subtotal` | boolean | True on subtotal and total lines, which are sums of other lines; do not add them to the detail lines. |
| `amount` | numeric | Cash effect for the month: cash in positive, cash out negative. On Opening cash and Closing cash, the cash balance itself. |
| `ytd_amount` | numeric | Fiscal year to date. On Opening cash, the balance at the start of the fiscal year; on Closing cash, the balance at the month end. |

### close_checklist

Every control for every month, with the number of problems and Pass or Fail, to show whether a month is ready to sign off.

**Grain:** one row per month x control.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `period_end` | date | Last day of the reporting month; balances are taken at this date. |
| `fiscal_year` | integer | Fiscal year the month belongs to. |
| `period_status` | text | open or closed, from reporting.periods. |
| `check_order` | integer | Sort order of the check on the checklist. |
| `control_name` | text | Name of the view in the controls schema that runs the check. |
| `check_name` | text | Short name of the check as shown on the checklist. |
| `description` | text | What the control checks, taken from the control view's own description. |
| `scope` | text | month: problems count against the month they are dated in. ledger: the control has no date, so a problem blocks every month. |
| `problems` | integer | Number of rows the control returned for this month. |
| `result` | text | Pass when problems is 0, otherwise Fail. |

### cost_centres

Cost centres and their managers.

**Grain:** one row per cost centre.

| Column | Type | Description |
|---|---|---|
| `cost_centre_code` | text | Cost centre code, e.g. CC500. The web app filters on this column to limit each user to their own cost centres. |
| `cost_centre_name` | text | Cost centre name. |
| `manager_name` | text | Manager responsible for the cost centre. |

### key_ratios

Margins, days sales outstanding and current ratio for the whole company.

**Grain:** one row per month.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `period_end` | date | Last day of the reporting month; balances are taken at this date. |
| `fiscal_year` | integer | Fiscal year the month belongs to. |
| `revenue` | numeric | Revenue for the month, whole company. |
| `gross_profit` | numeric | Revenue less cost of sales for the month. |
| `operating_profit` | numeric | Gross profit less operating expenses for the month. |
| `net_profit` | numeric | Operating profit less finance costs for the month. |
| `gross_margin_pct` | numeric | Gross profit / revenue, as a percentage with one decimal; NULL when revenue is zero. |
| `operating_margin_pct` | numeric | Operating profit / revenue, as a percentage with one decimal; NULL when revenue is zero. |
| `trade_receivables` | numeric | Trade receivables balance at the month end. |
| `dso_days` | numeric | Days sales outstanding: trade receivables / revenue of the last three months (fewer at the start) x days in those months. |
| `current_assets` | numeric | Total of the Current assets section at the month end. |
| `current_liabilities` | numeric | Total of the Current liabilities section at the month end. |
| `current_ratio` | numeric | Current assets / current liabilities, two decimals. |

### periods

Reportable months and whether each is open or closed.

**Grain:** one row per month (the opening period is excluded).

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `period_end` | date | Last day of the reporting month; balances are taken at this date. |
| `fiscal_year` | integer | Fiscal year the month belongs to. |
| `status` | text | open or closed. No journal entry may be posted into a closed month (controls.postings_in_closed_periods). |
| `period_key` | text | Month as YYYY-MM, used in web app URLs. |
| `period_label` | text | Month as shown in reports, e.g. Dec 2025. |

### pnl_monthly

Profit and loss by account and cost centre, with year-to-date and prior-year figures.

**Grain:** one row per month x cost centre x P&L account; dense, so every pair ever posted to has a row in every month.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `fiscal_year` | integer | Fiscal year the month belongs to. |
| `cost_centre_code` | text | Cost centre code, e.g. CC500. The web app filters on this column to limit each user to their own cost centres. |
| `account_code` | text | General ledger account code from the chart of accounts. |
| `account_name` | text | Account name from the chart of accounts. |
| `account_type` | text | asset, liability, equity, revenue or expense. |
| `statement_section` | text | Section of the financial statement the account is reported in, e.g. Current assets, Revenue, Operating expenses. |
| `section_order` | integer | Sort order of the statement section. |
| `amount` | numeric | Profit impact for the month: revenue positive, costs negative, so accounts add up to net profit. |
| `ytd_amount` | numeric | Fiscal year to date: amount summed from the first month of the fiscal year to this month. |
| `prior_year_amount` | numeric | amount for the same month one year earlier; NULL when the data has no prior year. |
| `prior_year_ytd_amount` | numeric | ytd_amount for the same month one year earlier; NULL when the data has no prior year. |

### pnl_statement

Profit and loss statement: four sections and three subtotals down to net profit.

**Grain:** one row per month x cost centre x statement line; additive across cost centres.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `fiscal_year` | integer | Fiscal year the month belongs to. |
| `cost_centre_code` | text | Cost centre code, e.g. CC500. The web app filters on this column to limit each user to their own cost centres. |
| `line_order` | integer | Sort order of the line within the statement. |
| `line_name` | text | Line name as shown in the report. |
| `is_subtotal` | boolean | True on subtotal and total lines, which are sums of other lines; do not add them to the detail lines. |
| `amount` | numeric | Profit impact for the month: revenue positive, costs negative. Subtotal lines are the sum of the sections above them. |
| `ytd_amount` | numeric | Fiscal year to date: amount summed from the first month of the fiscal year to this month. |
| `prior_year_amount` | numeric | amount for the same month one year earlier; NULL when the data has no prior year. |
| `prior_year_ytd_amount` | numeric | ytd_amount for the same month one year earlier; NULL when the data has no prior year. |

### trial_balance

Every account at every month end: opening balance, debits, credits and closing balance; debits equal credits.

**Grain:** one row per month end x account, plus line 3900 for profit of earlier fiscal years.

| Column | Type | Description |
|---|---|---|
| `period_start` | date | First day of the reporting month. The join key between reporting views. |
| `period_end` | date | Last day of the reporting month; balances are taken at this date. |
| `fiscal_year` | integer | Fiscal year the month belongs to. |
| `account_code` | text | General ledger account code from the chart of accounts. |
| `account_name` | text | Account name from the chart of accounts. |
| `account_type` | text | asset, liability, equity, revenue or expense. |
| `statement_section` | text | Section of the financial statement the account is reported in, e.g. Current assets, Revenue, Operating expenses. |
| `section_order` | integer | Sort order of the statement section. |
| `opening_balance` | numeric | Balance before the month, debit-positive. P&L accounts restart at the start of each fiscal year. |
| `period_debit` | numeric | Debits posted in the month. |
| `period_credit` | numeric | Credits posted in the month. |
| `closing_balance` | numeric | opening_balance + period_debit - period_credit, debit-positive. |
| `closing_debit` | numeric | closing_balance when it is a debit, otherwise 0. |
| `closing_credit` | numeric | closing_balance as a positive figure when it is a credit, otherwise 0. |

## Controls

Each control is a view in the `controls` schema that returns the rows breaking
it, so it passes when empty. `reporting.close_checklist` reports them per month.

| Control | What it checks |
|---|---|
| `balance_sheet_out_of_balance` | Assets equal liabilities plus equity at every month end. |
| `cash_flow_not_tied_to_cash` | Net change in cash on the cash flow statement equals the movement on the cash account. |
| `entries_outside_fiscal_periods` | Every journal entry falls in a defined fiscal period. |
| `invalid_journal_lines` | Each line is one-sided, non-negative and non-zero; every P&L line carries a cost centre. |
| `orphaned_keys` | No orphaned keys: every reference between raw tables resolves. |
| `overpaid_invoices` | No invoice has receipts applied in excess of its amount. |
| `pnl_not_tied_to_ledger` | Monthly net profit in the P&L views ties to the raw ledger to the cent. |
| `postings_in_closed_periods` | No journal entry was posted into a period after that period was closed. |
| `receivables_not_tied_to_ledger` | Aged receivables total equals the trade receivables control account at every month end. |
| `trial_balance_not_tied_to_ledger` | Every trial balance line ties to the raw ledger, and debits equal credits at every month end. |
| `unbalanced_journal_entries` | Every journal entry balances: total debits equal total credits. |
