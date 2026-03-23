-- regulatory_capital_adequacy.sql
--
-- BCAR (Basel Capital Adequacy Ratio) schedule input calculation.
-- Computes risk-weighted assets by portfolio segment for the quarterly OSFI submission.
--
-- This query produces the inputs to the BCAR Schedule 1 — Credit Risk.
-- It is NOT the final BCAR submission — Finance applies operational risk and market
-- risk add-ons before filing. This covers the credit risk component only.
--
-- Validated against: notebooks/regulatory/osfi_bcar_validation.ipynb
-- OSFI reference: Capital Adequacy Requirements (CAR) Guideline, Chapter 4
-- Last filed: Q3 2024
-- Reviewer: [Analytics Lead] + [Compliance]
--
-- Run for a specific quarter-end:
--   dbt compile --select regulatory_capital_adequacy --vars '{"run_date": "2024-10-31"}'

{% set snapshot_date = var('run_date', run_started_at.strftime('%Y-%m-%d')) %}

with loan_exposures as (

    select
        fl.loan_id,
        fl.outstanding_principal_cad                                as ead_cad,
        dp.product_code,
        dp.product_category,
        dp.rwa_weight_pct,
        dp.rwa_category,
        dp.basel_asset_class,
        dp.is_retail_exposure,
        db.province_code,

        -- Risk-weighted asset = EAD × RWA weight
        fl.outstanding_principal_cad * coalesce(dp.rwa_weight_pct, 100) / 100
                                                                    as rwa_cad

    from {{ ref('fct_loans') }} fl
    left join {{ ref('dim_product') }} dp
        on fl.product_key = dp.product_key
    left join {{ ref('dim_branch') }} db
        on fl.branch_key = db.branch_key

    where fl.snapshot_date = '{{ snapshot_date }}'::date
      and fl.loan_status not in ('PAID_OFF', 'WRITTEN_OFF')

),

by_segment as (

    select
        '{{ snapshot_date }}'                                       as snapshot_date,
        rwa_category,
        basel_asset_class,
        is_retail_exposure,

        count(distinct loan_id)                                     as loan_count,
        sum(ead_cad)                                                as total_ead_cad,
        sum(rwa_cad)                                                as total_rwa_cad,
        avg(rwa_weight_pct)                                         as avg_rwa_weight_pct,

        -- Average RWA density (RWA / EAD) — sanity check metric
        round(div0(sum(rwa_cad), sum(ead_cad)) * 100, 2)           as rwa_density_pct

    from loan_exposures
    group by 1, 2, 3, 4

),

totals as (

    select
        '{{ snapshot_date }}'                                       as snapshot_date,
        'TOTAL'                                                     as rwa_category,
        'TOTAL'                                                     as basel_asset_class,
        null                                                        as is_retail_exposure,
        sum(loan_count)                                             as loan_count,
        sum(total_ead_cad)                                          as total_ead_cad,
        sum(total_rwa_cad)                                          as total_rwa_cad,
        round(div0(sum(total_rwa_cad), sum(total_ead_cad)) * 100, 2)
                                                                    as avg_rwa_weight_pct,
        round(div0(sum(total_rwa_cad), sum(total_ead_cad)) * 100, 2)
                                                                    as rwa_density_pct

    from by_segment

)

select * from by_segment
union all
select * from totals
order by rwa_category, basel_asset_class
