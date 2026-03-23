-- stress_test_baseline_extract.sql
--
-- Extracts baseline credit metrics for the annual stress test model.
-- Outputs feed the Finance team's stress test spreadsheet (OSFI DCAT submission).
--
-- Metrics required by Finance:
--   PD proxy:  NPL rate by product and province (used as through-the-cycle PD estimate)
--   LGD proxy: 1 - (recovery rate) where recovery rate = total payments received
--               on NPL loans as % of original principal
--   EAD:       Current outstanding principal by product and province
--
-- Note: These are simplified proxies. A full IRB model would require dedicated
-- PD/LGD estimation from a longer time series and statistical modelling not done here.
-- This output is for the standardized approach stress test only.
--
-- Run for: Annual stress test (typically September for December year-end submission)
-- Requester: Finance / Treasury
-- Last run: September 2024

with baseline_date as (

    -- Use the most recent complete quarter-end
    select max(snapshot_date) as snap_date
    from analytics_prod.marts.fct_loans
    where day(snapshot_date) = day(last_day(snapshot_date))  -- month-end only

),

performance as (

    select
        dp.product_code,
        dp.product_category,
        dp.rwa_weight_pct,
        dp.rwa_category,
        db.province_code,

        count(distinct fl.loan_id)                          as loan_count,
        sum(fl.outstanding_principal_cad)                   as ead_cad,
        sum(fl.original_principal_cad)                      as original_book_cad,

        -- PD proxy: proportion of loans that are credit-impaired
        round(div0(
            count(case when fl.is_credit_impaired then 1 end),
            count(*)
        ) * 100, 4)                                         as pd_proxy_pct,

        -- NPL balance rate (value-weighted PD proxy)
        round(div0(
            sum(case when fl.is_credit_impaired
                     then fl.outstanding_principal_cad end),
            sum(fl.outstanding_principal_cad)
        ) * 100, 4)                                         as npd_rate_pct,

        -- LGD proxy: for impaired loans, how much principal remains vs original
        -- (rough approximation — assumes non-recovered principal = loss)
        round(div0(
            sum(case when fl.is_credit_impaired
                     then fl.outstanding_principal_cad end),
            sum(case when fl.is_credit_impaired
                     then fl.original_principal_cad end)
        ) * 100, 4)                                         as lgd_proxy_pct,

        -- Stage distribution for scenario planning
        round(div0(count(case when fl.ifrs9_stage=1 then 1 end), count(*)) * 100, 2)
                                                            as pct_stage1,
        round(div0(count(case when fl.ifrs9_stage=2 then 1 end), count(*)) * 100, 2)
                                                            as pct_stage2,
        round(div0(count(case when fl.ifrs9_stage=3 then 1 end), count(*)) * 100, 2)
                                                            as pct_stage3

    from analytics_prod.marts.fct_loans fl
    left join analytics_prod.marts.dim_product dp on fl.product_key = dp.product_key
    left join analytics_prod.marts.dim_branch db  on fl.branch_key  = db.branch_key
    cross join baseline_date bd
    where fl.snapshot_date = bd.snap_date
      and fl.loan_status not in ('PAID_OFF', 'WRITTEN_OFF')

    group by 1, 2, 3, 4, 5

)

select
    current_date()  as extraction_date,
    snap_date       as baseline_date,
    p.*
from performance p
cross join baseline_date
order by product_category, province_code
;
