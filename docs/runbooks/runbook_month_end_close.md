# Runbook — Month-end close

Use this runbook on the 1st and 2nd business days of each month to finalize prior-month data and confirm sign-off before the management pack is distributed on the 3rd business day.

---

## Day 1 — Verify pipeline and data quality

- [ ] Confirm the prior month-end date is the `max(snapshot_date)` in `fct_loans`
- [ ] Confirm transactions through the last day of the prior month are in `fct_transactions`
- [ ] Check GE validation log — all five suites must have passed for the prior month-end run. If any failed, follow `runbook_data_freshness_alert.md` before proceeding.
- [ ] Run the OSFI BCAR checklist if this is a fiscal quarter-end month (Q1 ends Feb, Q2 ends May, Q3 ends Aug, Q4 ends Nov)

## Day 1 — Spot-check metrics

Run the following in Snowflake and compare to the prior month. Flag anything that moves more than 15% MoM without a known business reason:

```sql
with prior_month as (
    select
        date_trunc('month', current_date() - 1) as report_month
)
select
    pm.report_month,
    count(*)                                as txn_count,
    round(sum(abs(t.amount_cad)) / 1e9, 3) as volume_billions,
    count(distinct t.customer_id)           as transacting_customers,
    sum(case when t.is_large_cash_transaction then 1 end)
                                            as large_cash_count
from analytics_prod.marts.fct_transactions t
cross join prior_month pm
where date_trunc('month', t.transaction_date) = pm.report_month
  and t.is_internal_transfer = false
group by 1;
```

## Day 2 — Produce management pack

- [ ] Run `analyses/monthly_portfolio_summary.sql` with `run_date` = last day of prior month
- [ ] Open Power BI, set slicer to prior month, verify KPI cards match the SQL output (within rounding)
- [ ] Export Portfolio Summary + Customer Analytics + Loan Portfolio pages to PDF
- [ ] Upload PDF to SharePoint: `Finance > Management Packs > [YYYY-MM]`
- [ ] Email the CFO's office: "Management pack for [Month Year] is available in SharePoint."

## Day 2 — Supporting analyses

- [ ] Run `analyses/branch_performance_scorecard.sql` — send to VP Retail Banking
- [ ] Run `analysis/credit_risk/watch_list_candidates.sql` — send to Risk Management
- [ ] Run `analyses/fintrac_lar_prep.sql` for the prior calendar month — send to AML Compliance

## Late-posted transactions

Occasionally transactions post to accounts after month-end (e.g. a wire that settled on the 1st but is back-dated to the last business day of the prior month). These will appear in the next day's incremental load with a prior-month `transaction_date`.

The fct_transactions model has a 3-day lookback window on incremental runs to catch these. If a material late-posted batch arrives after the management pack has already been distributed, note it in the next month's pack as a prior-period adjustment. Do not re-issue the management pack for individually immaterial adjustments.

**Materiality threshold:** A single late-posted batch > $500M warrants notifying the CFO's office before the next management pack. Below that threshold, note it in the current pack.

## Sign-off record

| Month | Analyst | Analytics lead | Date signed off |
|---|---|---|---|
| | | | |

Keep this table updated — it is the audit trail that month-end was completed.
