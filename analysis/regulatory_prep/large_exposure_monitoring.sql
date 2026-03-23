-- large_exposure_monitoring.sql
--
-- Monitors single-borrower exposures against the OSFI large exposure limit.
-- Per OSFI CAR Guideline: no single counterparty exposure should exceed 25% of
-- Tier 1 capital. Internal limit is 10% (more conservative than regulatory minimum).
--
-- Tier 1 capital is not in the DW — it's sourced from Finance quarterly.
-- Update the tier1_capital_cad variable below each quarter after Finance confirms it.
--
-- Run: Monthly, within 5 business days of month-end.
-- Flag: Any borrower exceeding 10% requires immediate notification to Risk Management.

set tier1_capital_cad = 8500000000;   -- $8.5B — update each quarter from Finance

with borrower_exposure as (

    select
        fl.customer_id,
        dc.full_name                                    as customer_name,
        dc.income_band,
        dc.province_code,

        count(distinct fl.loan_id)                      as loan_count,
        sum(fl.outstanding_principal_cad)               as total_exposure_cad,

        -- Exposure as % of Tier 1 capital
        round(
            sum(fl.outstanding_principal_cad) / $tier1_capital_cad * 100,
        4)                                              as pct_of_tier1_capital,

        -- Regulatory limit (25%) and internal limit (10%)
        sum(fl.outstanding_principal_cad) / $tier1_capital_cad > 0.10
                                                        as breaches_internal_limit,
        sum(fl.outstanding_principal_cad) / $tier1_capital_cad > 0.25
                                                        as breaches_regulatory_limit

    from analytics_prod.marts.fct_loans fl
    left join analytics_prod.marts.dim_customer dc
        on fl.customer_key = dc.customer_key and dc.dbt_is_current = true

    where fl.snapshot_date = (select max(snapshot_date) from analytics_prod.marts.fct_loans)
      and fl.loan_status not in ('PAID_OFF', 'WRITTEN_OFF')

    group by 1, 2, 3, 4

)

select
    (select max(snapshot_date) from analytics_prod.marts.fct_loans)
                                                        as as_of_date,
    $tier1_capital_cad / 1e9                            as tier1_capital_billions,
    customer_id,
    customer_name,
    income_band,
    province_code,
    loan_count,
    round(total_exposure_cad / 1e6, 2)                  as exposure_mm_cad,
    pct_of_tier1_capital,
    breaches_internal_limit,
    breaches_regulatory_limit

from borrower_exposure
where total_exposure_cad > $tier1_capital_cad * 0.05   -- show anything over 5% of T1
order by total_exposure_cad desc
;
