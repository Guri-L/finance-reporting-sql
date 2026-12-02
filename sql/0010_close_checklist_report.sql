-- Adds the month-end close checklist to the web app's report list. Who may
-- open it is decided by app.group_report_access, like every other report.
INSERT INTO app.reports (report_key, title, description, scope, sort_order) VALUES
    ('close_checklist', 'Close checklist',
     'Every control for the month, Pass or Fail, to show whether the month is ready to sign off.',
     'company', 90);
