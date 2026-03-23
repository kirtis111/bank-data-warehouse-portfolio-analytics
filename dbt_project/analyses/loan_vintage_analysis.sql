-- loan_vintage_analysis.sql
--
-- Cohort analysis of loan originations by fiscal quarter.
-- Tracks how each vintage's NPL rate evolves as months on book increases.
--
-- Output shape: one row per (origination_quarter, months_on_book).
-- Pivot this in Excel or Power BI to produce the standard vintage heat map.
--
-- Used in: Q4 Board Risk Committee deck, stress test baseline, OSFI BCAR support
-- Owner: Analytics team
-- Cadence: Quarterly, run after month-end close

with snapshots as (

    select
        fl.loan_id,
        fl.snapshot_date,
        fl.months_on_book,
        fl.outstanding_principal_cad,
        fl.original_principal_cad,
        fl.is_credit_impaired,
        fl.ifrs9_stage,
        fl.loan_status,

        -- origination cohort — fiscal quarter of origination
        {{ fiscal_year('fl.origination_date') }}
            || '-' || {{ fiscal_quarter('fl.origination_date') }}   as origination_cohort,

        dp.product_category,
        dp.rwa_category

    from {{ ref('fct_loans') }} fl
    left join {{ ref('dim_product') }} dp
        on fl.product_key = dp.product_key

    -- exclude written-off loans from denominator to avoid distorting the NPL rate
    where fl.loan_status != 'WRITTEN_OFF'

),

vintage_performance as (

    select
        origination_cohort,
        months_on_book,
        product_category,

        count(distinct loan_id)                                     as loan_count,
        sum(original_principal_cad)                                 as original_book_cad,
        sum(outstanding_principal_cad)                              as outstanding_book_cad,
        sum(case when is_credit_impaired
                 then outstanding_principal_cad end)                as npl_book_cad,

        -- NPL rate for this vintage at this months-on-book point
        round(div0(
            sum(case when is_credit_impaired
                     then outstanding_principal_cad end),
            sum(outstanding_principal_cad)
        ) * 100, 4)                                                 as npl_rate_pct,

        -- Stage distribution
        round(div0(
            count(case when ifrs9_stage = 1 then 1 end),
            count(*)
        ) * 100, 2)                                                 as pct_stage1,
        round(div0(
            count(case when ifrs9_stage = 2 then 1 end),
            count(*)
        ) * 100, 2)                                                 as pct_stage2,
        round(div0(
            count(case when ifrs9_stage = 3 then 1 end),
            count(*)
        ) * 100, 2)                                                 as pct_stage3

    from snapshots
    group by 1, 2, 3

)

select *
from vintage_performance
order by origination_cohort, months_on_book, product_category
