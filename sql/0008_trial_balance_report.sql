-- Adds the trial balance to the web app's report list. Who may open it is
-- decided by app.group_report_access, like every other report.
INSERT INTO app.reports (report_key, title, description, scope, sort_order) VALUES
    ('trial_balance', 'Trial balance',
     'Every account at the month end: opening balance, debits, credits and closing balance.',
     'company', 80);
