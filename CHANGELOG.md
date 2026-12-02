# Changelog

All notable changes to this project. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html). Each release has a
database migration range, so a server can be upgraded with `python -m scripts.setup`.

## [1.2.0] - 2026-12-02

Documentation and maintenance. Migration 0011.

### Added
- Data dictionary: every reporting view carries its purpose and grain, and
  every column its meaning, as PostgreSQL comments.
  [docs/data-dictionary.md](docs/data-dictionary.md) is generated from them
  (`make docs`); tests fail on an undocumented view or column, and CI fails
  if the dictionary is out of date.
- Dependabot: weekly update pull requests for Python packages, GitHub
  Actions and the Docker base image, each gated by CI.
- README badges for CI status, PostgreSQL, Python and the license.

### Changed
- `httpx` replaced by `httpx2`, which the test client and the Google sign-in
  library now expect. Test runs are warning-free.

### Fixed
- README quick start cloned a placeholder instead of the repository URL.

## [1.1.0] - 2026-12-02

Month-end close. Migrations 0007 to 0010.

### Added
- `reporting.trial_balance`: every account at every month end with opening
  balance, debits, credits and closing balance. P&L accounts restart each
  fiscal year; profit of earlier years sits on line 3900, so debits equal
  credits.
- Control `trial_balance_not_tied_to_ledger`: recomputes every trial balance
  line from the raw ledger and fails any month that does not balance.
- `reporting.close_checklist`: every control for every month with problems
  found and Pass or Fail. Entry-level problems count against their own
  month; undated, ledger-wide problems block every month.
- Trial balance and close checklist pages in the web app, with Excel and
  CSV export, for the finance team and executives.
- A wrapping `longtext` column type for report tables.

## [1.0.0] - 2026-11-17

First release. Migrations 0001 to 0006.

### Added
- Seeded synthetic general ledger for Halden Supply Co. (two years of
  journals, invoices, receipts and budget), including deliberate
  imperfections for the clean layer to handle.
- PostgreSQL model in three layers: `raw` landing tables, `clean` views and
  a `reporting` layer with one definition of every number: P&L, budget vs
  actual, balance sheet, cash flow, aged receivables and key ratios.
- Ten accounting controls, run on every load (`python -m scripts.run_checks`).
- Web reporting app with Google Workspace sign-in (demo sign-in for local
  use) and permissions enforced on the server: by report and by cost
  centre, through a read-only database login.
- Excel and CSV export, management summary with written commentary, audit
  log of sign-ins, views and exports.
- Docker Compose for local use, CI against PostgreSQL 16, Alembic
  migrations that can be rolled back, and 78 tests.

[1.2.0]: https://github.com/Guri-L/finance-reporting-sql/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/Guri-L/finance-reporting-sql/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/Guri-L/finance-reporting-sql/releases/tag/v1.0.0
