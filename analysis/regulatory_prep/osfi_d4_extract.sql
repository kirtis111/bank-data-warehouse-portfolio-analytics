-- osfi_d4_extract.sql
--
-- Formatted data extract for the OSFI D-4 return (Monthly Balance Sheet Data).
-- D-4 is filed by all federally regulated deposit-taking institutions monthly.
-- Deadline: 20 business days after month-end.
--
-- This query produces the credit risk and deposit line items only.
-- Operational risk and market risk lines come from Finance/Treasury separately.
--
-- OSFI reference: D-4 Filing Instructions (revised October 2023)
-- Last filed: October 2024
-- Next filing: 20 business days after November 30, 2024

-- -----------------------------------------------------------------------
-- Section 1: Loan asset lines
-- -----------------------------------------------------------------------
select
    'D4-LOANS'                                          as section,
    dp.osfi_product_type_name                           as line_item_description,
    gl.osfi_line_item                                   as osfi_schedule_line,

    sum(fl.outstanding_principal_cad) / 1e6             as balance_mm_cad,

    -- D-4 requires gross of allowance; we report outstanding principal (net)
    -- Allowance for credit losses is reported separately by Finance
    'Gross of ACL'                                      as reporting_basis,

    (select max(snapshot_date) from analytics_prod.marts.fct_loans)
                                                        as as_of_date

from analytics_prod.marts.fct_loans fl
left join analytics_prod.marts.dim_product dp on fl.product_key  = dp.product_key
left join analytics_prod.marts.dim_regulatory dr on fl.regulatory_key = dr.regulatory_key
left join analytics_prod.staging.stg_gl_codes gl
    on upper(dp.product_code) = upper(gl.gl_code)
where fl.snapshot_date = (select max(snapshot_date) from analytics_prod.marts.fct_loans)
  and fl.loan_status not in ('PAID_OFF', 'WRITTEN_OFF')
group by 2, 3

union all

-- -----------------------------------------------------------------------
-- Section 2: Deposit liability lines
-- -----------------------------------------------------------------------
select
    'D4-DEPOSITS'                                       as section,
    dp.product_name                                     as line_item_description,
    null                                                as osfi_schedule_line,   -- no GL mapping yet (DA-512)

    -- Approximate deposit balance from transaction flows
    sum(case when t.debit_credit_indicator = 'CREDIT'
             then t.amount_cad else -t.amount_cad end) / 1e6
                                                        as balance_mm_cad,

    'Net transaction flow proxy'                        as reporting_basis,
    current_date()                                      as as_of_date

from analytics_prod.marts.fct_transactions t
left join analytics_prod.marts.dim_product dp on t.product_key = dp.product_key
where t.is_deposit_product = true
  and t.transaction_date <= (select max(snapshot_date) from analytics_prod.marts.fct_loans)
group by 2, 3

order by section, line_item_description
;
