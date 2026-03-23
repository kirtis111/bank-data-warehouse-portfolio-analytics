-- board_risk_committee_q4.sql
--
-- Board Risk Committee data pack — Q4 FY2024.
-- Requested by: Chief Risk Officer's office
-- Delivery: 5 business days before the Board Risk Committee meeting
-- Meeting date: 2024-11-21
-- Delivery deadline: 2024-11-14
--
-- The BRC receives three data exhibits:
--   Exhibit A: Credit concentration metrics
--   Exhibit B: NPL trend (trailing 8 quarters)
--   Exhibit C: Liquidity metrics (from LCR query — run separately)
--
-- Run Exhibits A and B from this file. Exhibit C: use regulatory_prep/liquidity_coverage_ratio.sql
-- All three exhibits paste into the standard BRC deck template in SharePoint.

-- -----------------------------------------------------------------------
-- EXHIBIT A: Credit concentration
-- -----------------------------------------------------------------------
select
    'Exhibit A — Credit concentration'                  as exhibit,
    dp.product_category,
    db.region,

    sum(fl.outstanding_principal_cad) / 1e9             as exposure_billions_cad,

    round(div0(
        sum(fl.outstanding_principal_cad),
        sum(sum(fl.outstanding_principal_cad)) over ()
    ) * 100, 2)                                         as pct_of_total_book,

    round(div0(
        sum(case when fl.is_credit_impaired
                 then fl.outstanding_principal_cad end),
        sum(fl.outstanding_principal_cad)
    ) * 100, 4)                                         as npl_rate_pct,

    -- Flag segments that breach the 15% concentration appetite
    div0(
        sum(fl.outstanding_principal_cad),
        sum(sum(fl.outstanding_principal_cad)) over ()
    ) > 0.15                                            as exceeds_appetite

from analytics_prod.marts.fct_loans fl
left join analytics_prod.marts.dim_product dp on fl.product_key = dp.product_key
left join analytics_prod.marts.dim_branch  db on fl.branch_key  = db.branch_key
where fl.snapshot_date = '2024-10-31'
  and fl.loan_status not in ('PAID_OFF', 'WRITTEN_OFF')
group by 1, 2, 3
order by exposure_billions_cad desc

;

-- -----------------------------------------------------------------------
-- EXHIBIT B: NPL trend — trailing 8 quarters
-- -----------------------------------------------------------------------
select
    'Exhibit B — NPL trend'                             as exhibit,
    fl.snapshot_date,
    to_char(fl.snapshot_date, 'YYYY-Q"Q"')              as period_label,

    count(distinct fl.loan_id)                          as active_loan_count,
    round(sum(fl.outstanding_principal_cad) / 1e9, 3)   as book_billions_cad,

    round(div0(
        sum(case when fl.is_credit_impaired
                 then fl.outstanding_principal_cad end),
        sum(fl.outstanding_principal_cad)
    ) * 100, 4)                                         as npl_rate_pct,

    round(div0(
        sum(case when fl.ifrs9_stage = 2
                 then fl.outstanding_principal_cad end),
        sum(fl.outstanding_principal_cad)
    ) * 100, 4)                                         as stage2_rate_pct,

    -- Stage 2 is a leading indicator — watch for migration from S2 to S3
    count(case when fl.ifrs9_stage = 2 then 1 end)      as stage2_loan_count,
    count(case when fl.ifrs9_stage = 3 then 1 end)      as stage3_loan_count

from analytics_prod.marts.fct_loans fl
where fl.snapshot_date in (
    -- Last 8 quarter-end snapshots
    '2022-10-31', '2023-01-31', '2023-04-30', '2023-07-31',
    '2023-10-31', '2024-01-31', '2024-04-30', '2024-07-31'
)
and fl.loan_status not in ('WRITTEN_OFF')
group by 1, 2, 3
order by snapshot_date
;
