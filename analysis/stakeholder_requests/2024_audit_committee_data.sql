-- 2024_audit_committee_data.sql
--
-- Annual audit committee data package — FY2024.
-- Requested by: Chief Audit Executive's office
-- Delivery: 2024-11-08 (10 business days before November audit committee meeting)
--
-- The audit committee specifically requested:
--   1. Data quality SLA hit rate for all gold-layer tables
--   2. Model change log (new or modified dbt models in FY2024)
--   3. Row count trend for key fact tables (stability indicator)
--   4. PIPEDA classification coverage (% of columns with a classification)
--
-- Items 2 and 4 are produced manually from git log and _marts_schema.yml.
-- Items 1 and 3 are produced by this query from the DW control tables.

-- -----------------------------------------------------------------------
-- Section 1: Data quality SLA hit rate
-- Requires: a control table populated by the GE checkpoint after each run.
-- If that table doesn't exist yet, ask DE to create it (see docs/specifications/).
-- -----------------------------------------------------------------------
select
    '1 - Data quality SLA hit rate'             as section,
    table_name,
    count(*)                                    as total_validation_runs,
    sum(case when validation_success then 1 end) as successful_runs,
    round(
        sum(case when validation_success then 1 end)::float
        / count(*) * 100, 2
    )                                           as sla_hit_rate_pct,
    min(run_date)                               as first_run_date,
    max(run_date)                               as last_run_date,
    max(case when not validation_success
             then run_date end)                 as last_failure_date

from analytics_prod.marts.ge_validation_log    -- ask DE to create this control table
where run_date between '2023-11-01' and '2024-10-31'  -- FY2024
group by 1, 2
order by table_name

;

-- -----------------------------------------------------------------------
-- Section 3: Row count trend for key fact tables
-- -----------------------------------------------------------------------
select
    '3 - Row count trend'                       as section,
    'fct_transactions'                          as table_name,
    date_trunc('month', transaction_date)::date as month,
    count(*)                                    as row_count,
    count(distinct customer_id)                 as distinct_customers

from analytics_prod.marts.fct_transactions
where transaction_date between '2023-11-01' and '2024-10-31'
group by 1, 2, 3
order by month

union all

select
    '3 - Row count trend'                       as section,
    'fct_loans'                                 as table_name,
    snapshot_date                               as month,
    count(*)                                    as row_count,
    count(distinct customer_id)                 as distinct_customers

from analytics_prod.marts.fct_loans
where snapshot_date between '2023-11-01' and '2024-10-31'
group by 1, 2, 3
order by month
;
