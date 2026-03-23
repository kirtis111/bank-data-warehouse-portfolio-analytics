# Data quality SLAs

Documents the agreed thresholds for each expectation in the GE suites, with the business justification and the review history. If you change a threshold, note it here with the date and reason.

Reviewed by: Analytics team lead + DE lead  
Last reviewed: October 2024  
Next scheduled review: April 2025

---

## fct_transactions

### Freshness SLA: 24 hours

**Threshold:** Data in fct_transactions must be no more than 24 hours old by the time the GE checkpoint runs (approximately 07:30 ET on weekdays).

**Justification:** The pipeline runs at 06:00 ET. Allowing 1.5 hours of processing time, data loaded the previous business day should be available by 07:30 ET. A 24-hour threshold allows one full business day before alerting, which gives DE one business day to resolve ingestion issues before downstream consumers are affected.

**Why not 12 hours?** The pipeline is a single daily batch. Running a more frequent freshness check would generate false positives every afternoon (data is always stale from 08:00 until the next day's 06:00 run). The 24-hour window matches the pipeline cadence.

**Alerting:** GE Slack notification to `#data-platform` on warn (>25h). dbt test failure and Airflow task failure on error (>49h). See `docs/runbooks/runbook_data_freshness_alert.md`.

### Row count minimum: 50,000 (weekday runs)

**Threshold:** Minimum 50,000 rows in fct_transactions for any given weekday pipeline run.

**Justification:** Based on trailing 90-day average weekday row count (approximately 180,000) minus 3 standard deviations (~40,000). The 50,000 floor is conservative — a drop to this level would represent a ~72% reduction in expected volume and is almost certainly a pipeline failure, not a quiet business day.

**Why absolute rather than relative?** A relative check (e.g. ±20% from prior day) creates false positives on Mondays (lower volume than Friday) and before holidays. The absolute floor is simpler and catches the failure modes we actually care about: complete source system outages, truncated loads, schema mismatches that cause the staging model to return zero rows.

**Review trigger:** If the business grows significantly (acquisition, new product line) or contracts (branch closures), revisit this floor.

---

## fct_loans

### Row count minimum: 10,000

**Threshold:** Minimum 10,000 rows in fct_loans for any given month-end snapshot run.

**Justification:** The active loan count has never been below 12,000 in the past 3 years. 10,000 provides a floor that catches a catastrophic load failure (e.g. all loans returning zero rows) while accommodating normal seasonal variation at portfolio edges.

### Outstanding principal bounds: $0 – $50,000,000

**Threshold:** No single loan's outstanding principal should be negative or exceed $50M.

**Justification:** Negative principal would indicate a data error in the cents-to-dollars conversion or a refund scenario that the staging model does not handle. $50M is above the largest single commercial loan in the current portfolio — any loan above this threshold warrants manual review.

### Interest rate bounds: 0.01% – 35%

**Threshold:** Interest rates must be positive (a zero-rate loan does not exist in our product set) and must not exceed 35%.

**Justification:** The highest rate product in our current portfolio is unsecured credit card at 22.99%. 35% provides headroom for rate increases and edge cases without catching legitimate rates. A rate above 35% almost always indicates a unit error (basis points not divided by 100).

---

## dim_customer

### No null PIPEDA classification

**Threshold:** Zero tolerance — `pipeda_classification` must never be null.

**Justification:** The PIPEDA classification drives access control in Snowflake and masking in Power BI. A null classification means the column has no security treatment, which is a potential PIPEDA compliance violation. This expectation is treated as a hard blocker — pipeline will not proceed if this fails.

---

## dim_date

### Row count equals 9,497

**Threshold:** Exactly 9,497 rows (2010-01-01 through 2035-12-31 inclusive).

**Justification:** dim_date is a generated table with a known row count. Any deviation is a build error, not a data quality issue. If the project date range changes, update both the dbt variable and this threshold.

---

## dim_branch

### Row count: 400–2,000

**Threshold:** Between 400 and 2,000 rows.

**Justification:** Current branch count is approximately 800 including closed branches retained for historical joins. The floor (400) catches a severe load failure. The ceiling (2,000) catches duplicate rows from a bad full-refresh run. Neither bound should be hit in normal operation.

---

## Expectation change log

| Date | Suite | Expectation | Old value | New value | Reason |
|---|---|---|---|---|---|
| 2024-03-15 | fct_transactions | Row count min | 30,000 | 50,000 | Portfolio grew; old floor no longer meaningful |
| 2024-07-01 | fct_loans | Interest rate max | 30.0 | 35.0 | New product approval for higher-rate personal loans |
| 2024-10-01 | dim_branch | Row count max | 1,500 | 2,000 | Branch acquisition increased network size |
