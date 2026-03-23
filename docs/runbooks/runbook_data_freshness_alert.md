# Runbook — Data freshness alert

Use this runbook when you receive a GE freshness SLA failure notification in Slack (`#data-platform`), when a Power BI user reports stale data, or when the Data Quality page in Streamlit shows a red status for any table.

**SLA definition:** Data in gold-layer tables must be no more than 24 hours old by 07:30 ET on business days. See `data_quality/data_quality_slas.md`.

---

## Step 1 — Confirm the failure

Before escalating, confirm you are actually looking at a freshness failure and not a display glitch.

```sql
-- Check actual data age for each gold table
select
    'fct_transactions'              as table_name,
    max(transaction_date)           as latest_date,
    datediff('hour', max(transaction_date), current_timestamp()) as hours_old
from analytics_prod.marts.fct_transactions

union all

select
    'fct_loans',
    max(snapshot_date),
    datediff('hour', max(snapshot_date), current_timestamp())
from analytics_prod.marts.fct_loans
;
```

If hours_old < 25 for all tables: the GE alert may have fired on a timing edge. Note it and monitor. No immediate action required.

If hours_old >= 25 for any table: proceed to Step 2.

---

## Step 2 — Check the Airflow DAG

Go to the Airflow dashboard (link in team Confluence). Look for the `bank_dwh_daily` DAG.

**Scenario A — DAG is currently running (green spinner):** The pipeline is still in progress. This is normal if it is before ~07:30 ET. Wait for it to complete. If it is past 09:00 ET and the DAG is still running, the pipeline is stuck — escalate to DE (`#data-platform`).

**Scenario B — DAG failed (red X on a task):** Click the failed task to see the error. Common failures:

| Failed task | Likely cause | Action |
|---|---|---|
| `extract_*` (any ingestion task) | Source system connectivity or schema change | Escalate to DE |
| `load_bronze` | Snowflake stage or COPY INTO error | Escalate to DE |
| `dbt_run_staging` | dbt model error | Check the dbt logs in the task output; often a SQL syntax error after a model was changed |
| `dbt_run_marts` | dbt model error or dependency failure | Same as above |
| `dbt_test` | Data test failure | Check which test failed — may be a genuine data quality issue, not a pipeline bug |
| `ge_validate` | GE expectation failure | Check the GE data docs for which expectation failed |

**Scenario C — DAG did not run at all:** The scheduler may have been down. Escalate to DE to trigger a manual run.

---

## Step 3 — Assess downstream impact

While waiting for the pipeline fix, determine whether any downstream consumers are affected.

- **Power BI report:** DirectQuery tables (fct_transactions, fct_loans) will show stale data. Import tables (dims) will not reflect today's changes until the next refresh. Notify the management pack distribution list if it is a reporting day.
- **Streamlit Customer 360:** Queries hit Snowflake directly; customers will see stale data.
- **Regulatory queries:** If the failure date is a month-end or quarter-end, this is urgent — notify the Analytics team lead immediately.

---

## Step 4 — Notify stakeholders

If the pipeline has not recovered by 09:00 ET:

1. Post in `#analytics-engineering`: "Pipeline delay — gold layer data is stale as of [time]. DE is investigating. We will update by [time +2h]."
2. If it is a management pack day (3rd business day of the month): notify the CFO's office assistant directly that the report data may not be current.
3. Do NOT attempt to manually patch data or run ad hoc loads without DE guidance.

---

## Step 5 — After the pipeline recovers

Once DE confirms the pipeline has completed successfully:

```sql
-- Verify freshness is restored
select
    'fct_transactions' as table_name,
    max(transaction_date) as latest_date
from analytics_prod.marts.fct_transactions

union all

select 'fct_loans', max(snapshot_date)
from analytics_prod.marts.fct_loans;
```

- [ ] Confirm latest_date = today (or yesterday for fct_loans which is month-end only)
- [ ] Trigger a manual Power BI refresh from the Power BI service
- [ ] Post resolution message in `#analytics-engineering`
- [ ] If the outage lasted > 4 hours, write a brief incident note: date, root cause, resolution time, and whether any downstream filings or reports were impacted

---

## When to escalate beyond DE

If DE cannot restore the pipeline within 4 hours and the failure date is:
- A month-end or quarter-end: notify Analytics lead and Finance immediately
- A regulatory filing deadline: notify Legal and Regulatory Affairs
- Any weekday where the management pack goes to the board: notify CFO's office
