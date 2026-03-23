-- concentration_by_industry.sql
--
-- Loan concentration by product category as a proxy for industry exposure.
-- Flags if any single segment exceeds 15% of total credit exposure — threshold
-- used in the annual risk appetite statement review.
--
-- Note: we use product_category as a proxy for industry because the source system
-- does not capture NAICS codes for retail customers. Commercial loans (SME_TERM,
-- COMM_MORT, COMM_LOAN) have NAICS available in a separate CRM field — request
-- from DE is pending (Jira DA-512). Update this query when that data arrives.

select
    dp.product_category,
    dp.rwa_category,
    dp.is_retail_exposure,

    count(distinct fl.loan_id)                          as loan_count,
    sum(fl.outstanding_principal_cad)                   as exposure_cad,

    -- Share of total performing loan book
    round(
        div0(
            sum(fl.outstanding_principal_cad),
            sum(sum(fl.outstanding_principal_cad)) over ()
        ) * 100,
    2)                                                  as pct_of_total_book,

    -- Flag if this segment exceeds the 15% concentration limit
    div0(
        sum(fl.outstanding_principal_cad),
        sum(sum(fl.outstanding_principal_cad)) over ()
    ) > 0.15                                            as exceeds_concentration_limit,

    -- NPL rate within this segment
    round(
        div0(
            sum(case when fl.is_credit_impaired
                     then fl.outstanding_principal_cad end),
            sum(fl.outstanding_principal_cad)
        ) * 100,
    4)                                                  as segment_npl_rate_pct

from analytics_prod.marts.fct_loans fl
left join analytics_prod.marts.dim_product dp
    on fl.product_key = dp.product_key

where fl.snapshot_date = (select max(snapshot_date) from analytics_prod.marts.fct_loans)
  and fl.loan_status not in ('PAID_OFF', 'WRITTEN_OFF')

group by 1, 2, 3
order by exposure_cad desc
;
