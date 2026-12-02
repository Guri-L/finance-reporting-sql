"""Month-end close checklist: reads reporting.close_checklist."""
from .base import Column, Kpi, ReportContext, ReportView, Table, month_label

SCOPE_LABELS = {"month": "This month", "ledger": "Whole ledger"}


def build(ctx: ReportContext) -> ReportView:
    checks = ctx.db.query(
        """SELECT check_name, description, scope, problems, result, period_status
           FROM reporting.close_checklist
           WHERE period_start = %(period)s
           ORDER BY check_order""", ctx.params)
    for row in checks:
        row["scope"] = SCOPE_LABELS[row["scope"]]

    months = ctx.db.query(
        """SELECT period_start, period_status,
                  count(*) FILTER (WHERE result = 'Pass') AS passed,
                  count(*) AS checks, sum(problems) AS problems
           FROM reporting.close_checklist
           WHERE period_start <= %(period)s
           GROUP BY period_start, period_status
           ORDER BY period_start DESC
           LIMIT 12""", ctx.params)
    for row in months:
        row["month"] = month_label(row["period_start"])
        row["period_status"] = row["period_status"].capitalize()
        row["ready"] = "Pass" if row["passed"] == row["checks"] else "Fail"

    passed = sum(1 for c in checks if c["result"] == "Pass")
    problems = sum(c["problems"] for c in checks)
    status = checks[0]["period_status"].capitalize() if checks else ""
    ready = passed == len(checks)
    return ReportView(
        kpis=[Kpi("Checks passed", f"{passed} of {len(checks)}", "text"),
              Kpi("Problems found", problems, "int"),
              Kpi("Period status", status, "text"),
              Kpi("Ready to sign off", "Yes" if ready else "No", "text",
                  detail="Every check passes" if ready else "Fix the failing checks first")],
        tables=[
            Table(f"Close checklist for {ctx.period_label}",
                  [Column("check_name", "Check"), Column("description", "What it checks", "longtext"),
                   Column("scope", "Scope"), Column("problems", "Problems", "int"),
                   Column("result", "Result", "status")], checks),
            Table("Last 12 months",
                  [Column("month", "Month"), Column("period_status", "Period"),
                   Column("passed", "Checks passed", "int"), Column("checks", "Checks", "int"),
                   Column("problems", "Problems", "int"),
                   Column("ready", "Ready to sign off", "status")], months),
        ],
        notes=["Whole-ledger checks have no date, so a problem there blocks every month.",
               "Run python -m scripts.run_checks to see the rows behind a failing check."],
    )
