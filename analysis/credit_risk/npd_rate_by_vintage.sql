-- npd_rate_by_vintage.sql
--
-- NPL rate for each loan origination cohort tracked by months on book.
-- "NPL" here means IFRS 9 Stage 3 (credit-impaired, 90+ DPD).
-- For OSFI 90-DPD definition, replace is_credit_impaired with days_past_due >= 90.
-- See docs/decisions/dec_004_npd_definition.md.
--
-- Pivot the output in Excel or Power BI on months_on_book to get the vintage heat map.
-- Run as-is in a Snowflake worksheet — no dbt compile needed.

select
    to_char(fl.origination_date, 'YYYY-Q"Q"' )     as origination_quarter,
    dp.product_category,
    fl.months_on_book,
    fl.snapshot_date,

    count(distinct fl.loan_id)                      as loan_count,
    sum(fl.original_principal_cad)                  as original_book_cad,
    sum(fl.outstanding_principal_cad)               as outstanding_book_cad,

    sum(case when fl.is_credit_impaired
             then fl.outstanding_principal_cad end)  as npl_book_cad,

    round(
        div0(
            sum(case when fl.is_credit_impaired
                     then fl.outstanding_principal_cad end),
            sum(fl.outstanding_principal_cad)
        ) * 100,
    4)                                              as npl_rate_pct,

    round(
        div0(
            count(case when fl.is_credit_impaired then 1 end),
            count(*)
        ) * 100,
    4)                                              as npl_count_rate_pct

from analytics_prod.marts.fct_loans fl
left join analytics_prod.marts.dim_product dp
    on fl.product_key = dp.product_key

where fl.loan_status not in ('WRITTEN_OFF', 'PAID_OFF')
  and fl.months_on_book between 0 and 120    -- 10 years max; adjust as needed

group by 1, 2, 3, 4
order by origination_quarter, product_category, months_on_book
;
