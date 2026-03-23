-- watch_list_candidates.sql
--
-- Identifies loans showing early signs of credit deterioration for the monthly
-- watch list review with the credit risk team.
--
-- A loan appears on this list if it meets ANY of the following criteria:
--   1. Current DPD > 0 (any days past due)
--   2. DPD has increased vs. the prior two monthly snapshots (deteriorating trend)
--   3. Three or more missed payments in the trailing 6-month window
--   4. Moved from IFRS 9 Stage 1 to Stage 2 in the current month
--
-- This is a screening tool — credit risk team reviews each flagged loan individually.
-- Not all flagged loans will be added to the formal watch list.
--
-- Run monthly after the month-end snapshot closes.

with latest_snapshot as (

    select max(snapshot_date) as snap_date
    from analytics_prod.marts.fct_loans

),

current_period as (

    select
        fl.*,
        dc.full_name        as customer_name,
        dc.income_band,
        dc.credit_score_band,
        dp.product_name,
        dp.product_category,
        db.branch_name,
        db.province_code

    from analytics_prod.marts.fct_loans fl
    left join analytics_prod.marts.dim_customer dc
        on fl.customer_key = dc.customer_key
    left join analytics_prod.marts.dim_product dp
        on fl.product_key = dp.product_key
    left join analytics_prod.marts.dim_branch db
        on fl.branch_key = db.branch_key
    cross join latest_snapshot ls
    where fl.snapshot_date = ls.snap_date

),

-- Prior two snapshots for trend analysis
prior_snapshots as (

    select
        fl.loan_id,
        fl.snapshot_date,
        fl.days_past_due,
        fl.ifrs9_stage,
        row_number() over (
            partition by fl.loan_id
            order by fl.snapshot_date desc
        ) as recency_rank

    from analytics_prod.marts.fct_loans fl
    cross join latest_snapshot ls
    where fl.snapshot_date < ls.snap_date

),

prior_2 as (
    select loan_id, snapshot_date, days_past_due as dpd_2mo_ago, ifrs9_stage as stage_2mo_ago
    from prior_snapshots where recency_rank = 2
),

prior_1 as (
    select loan_id, snapshot_date, days_past_due as dpd_1mo_ago, ifrs9_stage as stage_1mo_ago
    from prior_snapshots where recency_rank = 1
),

flags as (

    select
        c.loan_id,
        c.customer_id,
        c.customer_name,
        c.product_name,
        c.product_category,
        c.branch_name,
        c.province_code,
        c.origination_date,
        c.original_principal_cad,
        c.outstanding_principal_cad,
        c.interest_rate_pct,
        c.days_past_due,
        c.loan_status,
        c.ifrs9_stage,
        c.missed_payment_count,
        c.income_band,
        c.credit_score_band,

        -- Flag reasons
        c.days_past_due > 0                             as flag_any_dpd,

        (c.days_past_due > coalesce(p1.dpd_1mo_ago, 0)
         and coalesce(p1.dpd_1mo_ago, 0) > coalesce(p2.dpd_2mo_ago, 0))
                                                        as flag_deteriorating_dpd_trend,

        c.missed_payment_count >= 3                     as flag_missed_payment_count,

        (c.ifrs9_stage = 2 and coalesce(p1.stage_1mo_ago, 1) = 1)
                                                        as flag_stage_migration_to_2

    from current_period c
    left join prior_1 p1 on c.loan_id = p1.loan_id
    left join prior_2 p2 on c.loan_id = p2.loan_id

    where c.loan_status not in ('PAID_OFF', 'WRITTEN_OFF')

)

select
    loan_id,
    customer_id,
    customer_name,
    product_name,
    product_category,
    branch_name,
    province_code,
    origination_date,
    original_principal_cad,
    outstanding_principal_cad,
    interest_rate_pct,
    days_past_due,
    loan_status,
    ifrs9_stage,
    missed_payment_count,
    income_band,
    credit_score_band,

    flag_any_dpd,
    flag_deteriorating_dpd_trend,
    flag_missed_payment_count,
    flag_stage_migration_to_2,

    -- Count of flags triggered (for sorting)
    (flag_any_dpd::integer
     + flag_deteriorating_dpd_trend::integer
     + flag_missed_payment_count::integer
     + flag_stage_migration_to_2::integer)              as flag_count

from flags
where (flag_any_dpd
    or flag_deteriorating_dpd_trend
    or flag_missed_payment_count
    or flag_stage_migration_to_2)

order by flag_count desc, outstanding_principal_cad desc
;
