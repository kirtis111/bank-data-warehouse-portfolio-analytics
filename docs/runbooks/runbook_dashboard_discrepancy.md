# Runbook — Dashboard discrepancy investigation

Use when two reports show different numbers for what appears to be the same metric. This is the most common analytical support request. The process below is a structured debugging checklist that covers every root cause observed in the past three years.

See also: `notebooks/investigations/inv_001_q3_revenue_discrepancy.ipynb` (FX revaluation) and `notebooks/investigations/inv_002_active_customer_definition.ipynb` (metric definition) as documented examples of this process in practice.

**Start a new investigation notebook** in `notebooks/investigations/` using the template at `notebooks/investigations/template_data_investigation.ipynb` before writing a single query. Documenting as you go prevents you from losing your reasoning when the investigation takes longer than expected.

---

## Checklist

Work through these in order. Stop when you find the root cause — do not assume there is only one cause.

### 1. Are the date ranges actually the same?

This is the most common cause. "Q3 2024" means different things to different teams.

```sql
-- What date range does the other report use?
-- Ask the report owner. Then compare:
select distinct
    fiscal_year,
    fiscal_quarter,
    min(calendar_date) as quarter_start,
    max(calendar_date) as quarter_end
from analytics_prod.marts.dim_date
where fiscal_year = 2024 and fiscal_quarter = 'Q3';
```

If the other report uses calendar Q3 (Jul–Sep) and you are using fiscal Q3 (Jun–Aug), that explains most gaps. This has happened in INV-001 and in at least two other undocumented cases.

**Resolution:** Agree on an explicit date range (calendar dates, not quarter labels) with the other report owner going forward.

### 2. Is the metric definition the same?

Pull the exact SQL or DAX formula behind the other number. Common differences:

- Include/exclude internal transfers (`is_internal_transfer`)
- Include/exclude FX revaluations (transaction_type_code filter)
- Active customer: 30-day vs 90-day vs open account (see INV-002)
- NPL: IFRS 9 Stage 3 vs 90+ DPD (see DEC-004)
- Loan book: written-off loans included or excluded

Compare to `docs/data_dictionary/metric_glossary.md`. If the other report uses a non-standard definition, that is the finding. Resolution is a definition alignment conversation, not a data fix.

### 3. Is the filter context the same?

In Power BI, a number on the "Ontario" page may filter on branch_province_code (branch where the transaction occurred) vs customer_province_code (where the customer lives). These differ for customers who bank at a branch outside their home province.

```sql
-- Quantify the difference
select
    sum(case when branch_province_code = 'ON' then abs(amount_cad) end) as branch_in_on,
    sum(case when customer_province_code_placeholder = 'ON' then abs(amount_cad) end) as customer_in_on
from analytics_prod.marts.fct_transactions
where transaction_date between '2024-01-01' and '2024-09-30';
```

### 4. Is one report fresher than the other?

If one report pulls live from Snowflake (DirectQuery) and another uses a cached extract or yesterday's Excel, the gap may be timing only.

```sql
select max(transaction_date) from analytics_prod.marts.fct_transactions;
```

### 5. Is there a currency or unit issue?

Check whether one report shows thousands, millions, or billions differently. A reported $4.1B vs $4,100M is not a discrepancy — it is a formatting difference. Confirm by asking: does the discrepancy scale with the magnitude of the number?

### 6. Are there duplicate rows?

```sql
-- Check for duplicate transaction_key (should never happen)
select transaction_key, count(*)
from analytics_prod.marts.fct_transactions
group by 1
having count(*) > 1
limit 10;
```

A non-empty result here is a pipeline bug — escalate to DE and the Analytics lead immediately.

### 7. Is there a join fan-out?

If a query joins `fct_transactions` to `dim_customer` without filtering on `dbt_is_current = TRUE`, customers with multiple SCD2 records will multiply the transaction rows. This inflates totals.

```sql
-- Quick check: does your query return more transaction_ids than exist in fct_transactions?
-- If so, you have a join fan-out.
```

---

## Building the reconciliation

Once the root cause is found, build a formal reconciliation table showing the gap is fully explained:

| Item | Amount (CAD) |
|---|---|
| Their number | $X |
| Less: [adjustment 1 — e.g. FX revaluations] | ($A) |
| Less: [adjustment 2 — e.g. internal transfers] | ($B) |
| Equals: Our number | $Y |
| Unexplained residual | $0 |

If the residual is not zero, the investigation is not complete. Do not close the notebook until the residual is zero or explicitly explained.

---

## Communication

Once the root cause is confirmed:

1. Share the reconciliation with both parties (you and the other report owner)
2. Agree on which definition should be used going forward
3. If the agreed definition differs from the current glossary, update `docs/data_dictionary/metric_glossary.md` via PR
4. Document the decision in `docs/decisions/` if it involves a metric definition change
5. Close the investigation notebook with a clear resolution summary

---

# Runbook — Month-end close

Use this runbook on the 1st and 2nd business days of each month to finalize the prior month's data and sign off before the management pack is distributed.

**Management pack distribution:** 3rd business day of each month to CFO, VP Retail Banking, and Board Risk Committee chair.

---

## Day 1 — Verify pipeline completion

- [ ] Confirm the prior month-end is the max `snapshot_date` in `fct_loans`
- [ ] Confirm the prior month's transactions are loaded in `fct_transactions` (check max `transaction_date`)
- [ ] Check GE validation log — all suites must have passed for the prior month-end run
- [ ] If any GE suite failed, follow `runbook_data_freshness_alert.md` before proceeding

## Day 1 — Spot-check key metrics

Run these directly in Snowflake and compare to prior month:

```sql
-- Prior month summary
select
    date_trunc('month', transaction_date)   as month,
    count(*)                                as txn_count,
    sum(abs(amount_cad)) / 1e9              as volume_billions,
    count(distinct customer_id)             as customers
from analytics_prod.marts.fct_transactions
where date_trunc('month', transaction_date) = date_trunc('month', current_date() - 1)
group by 1;
```

Flag anything that looks unusual (volume down > 15% MoM, customer count drop > 5%). Investigate before signing off.

## Day 2 — Run monthly analyses

- [ ] Run `analyses/monthly_portfolio_summary.sql` with `run_date` set to last day of prior month
- [ ] Run `analyses/branch_performance_scorecard.sql` for the prior month
- [ ] Run `analysis/credit_risk/watch_list_candidates.sql` — send output to Risk Management
- [ ] If this is a quarter-end month, run `analyses/regulatory_capital_adequacy.sql`

## Day 2 — Prepare management pack inputs

- [ ] Open the Power BI report and set the date slicer to the prior month
- [ ] Verify all four KPI cards show reasonable numbers (cross-check against the monthly_portfolio_summary SQL output)
- [ ] Export Portfolio Summary, Customer Analytics, Loan Portfolio pages to PDF
- [ ] Upload PDF to SharePoint: `Finance > Management Packs > [YYYY-MM]`
- [ ] Notify the CFO's office that the pack is ready

## Day 2 — Large cash report

- [ ] Run `analyses/fintrac_lar_prep.sql` for the prior calendar month
- [ ] Review structuring candidates section manually
- [ ] Send LCTR CSV and structuring candidates to AML Compliance
- [ ] Note the filing in the compliance log

## Sign-off

The month-end close is complete when:
- [ ] All GE suites passed for the prior month-end
- [ ] Monthly portfolio summary matches Power BI within rounding
- [ ] Management pack PDF uploaded to SharePoint
- [ ] FINTRAC LCTR output sent to AML Compliance
- [ ] Watch list candidates sent to Risk Management

**Sign-off:** [Analyst name] + [Analytics lead sign-off if a quarter-end]
