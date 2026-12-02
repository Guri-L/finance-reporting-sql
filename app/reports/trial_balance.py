"""Trial balance: reads reporting.trial_balance."""
from .base import Column, Kpi, ReportContext, ReportView, Table

SECTION_ORDER = ["Current assets", "Non-current assets", "Current liabilities",
                 "Non-current liabilities", "Equity", "Revenue", "Cost of sales",
                 "Operating expenses", "Finance costs"]
TOTALLED = ["period_debit", "period_credit", "closing_debit", "closing_credit"]


def build(ctx: ReportContext) -> ReportView:
    lines = ctx.db.query(
        """SELECT statement_section, account_code, account_name, opening_balance,
                  period_debit, period_credit, closing_debit, closing_credit
           FROM reporting.trial_balance
           WHERE period_start = %(period)s
             AND (opening_balance <> 0 OR period_debit <> 0 OR period_credit <> 0)
           ORDER BY section_order, account_code""", ctx.params)

    table_rows: list[dict] = []
    for section in SECTION_ORDER:
        section_lines = [r for r in lines if r["statement_section"] == section]
        if section_lines:
            table_rows.append({"account_name": section, "_class": "section"})
            table_rows += section_lines
    totals = {key: sum(r[key] for r in lines) for key in TOTALLED}
    table_rows.append({"account_code": "", "account_name": "Total", "_class": "total", **totals})

    difference = totals["closing_debit"] - totals["closing_credit"]
    return ReportView(
        kpis=[Kpi("Total debits", totals["closing_debit"]),
              Kpi("Total credits", totals["closing_credit"]),
              Kpi("Difference", difference,
                  detail="Balanced" if difference == 0 else "Out of balance"),
              Kpi("Accounts with a balance", sum(1 for r in lines
                                                 if r["closing_debit"] or r["closing_credit"]),
                  "int")],
        tables=[Table(f"Trial balance at end of {ctx.period_label}",
                      [Column("account_code", "Account"), Column("account_name", "Name"),
                       Column("opening_balance", "Opening balance", "money"),
                       Column("period_debit", "Debits in month", "money"),
                       Column("period_credit", "Credits in month", "money"),
                       Column("closing_debit", "Closing debit", "money"),
                       Column("closing_credit", "Closing credit", "money")], table_rows)],
        notes=["Opening balances are debit-positive: a credit balance shows as a negative figure.",
               "P&L accounts show the fiscal year to date. Profit of earlier years, which the "
               "ledger never closes to an account, is on line 3900."],
    )
