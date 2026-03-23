-- nii_rate_sensitivity.sql
--
-- Net interest income (NII) sensitivity to a parallel rate shock.
-- Estimates the change in NII for a +100bps and -100bps instantaneous shift
-- in the Bank of Canada overnight rate.
--
-- Methodology (simplified — for internal discussion and board reporting):
--
--   NII = Interest income (loan side) - Interest expense (deposit side)
--
--   Loan repricing: fixed-rate loans don't reprice; variable-rate loans reprice
--   fully within 3 months. Ratio comes from product_category.
--
--   Deposit repricing: uses the deposit beta proxy from deposit_beta_estimation.sql.
--   Retail deposits (chequing, savings) have lower beta; GIC/term have higher beta
--   as they are re-priced at maturity.
--
-- This is NOT a full ALM (asset-liability management) model. It does not capture:
--   - Prepayment optionality on mortgages
--   - Non-maturity deposit duration assumptions
--   - Basis risk between prime and overnight rate
-- Treasury's ALM model handles those. Use this for board-level directional discussion only.

with loan_book as (

    select
        dp.product_category,
        dp.product_code,

        -- Is this product variable rate (reprices with BoC)?
        -- Fixed-rate mortgages and GICs are not variable
        case
            when dp.product_code in ('MORT_INSURED', 'MORT_CONV') then false
            when dp.product_category = 'CREDIT_CARD'              then true
            when dp.product_category = 'LINE_OF_CREDIT'           then true
            else false
        end                                             as is_variable_rate,

        sum(fl.outstanding_principal_cad)               as outstanding_cad,
        avg(fl.interest_rate_pct)                       as avg_current_rate_pct

    from analytics_prod.marts.fct_loans fl
    left join analytics_prod.marts.dim_product dp on fl.product_key = dp.product_key
    where fl.snapshot_date = (select max(snapshot_date) from analytics_prod.marts.fct_loans)
      and fl.loan_status not in ('PAID_OFF', 'WRITTEN_OFF')
    group by 1, 2, 3

),

deposit_book as (

    select
        dp.product_category,
        dp.product_code,

        -- Deposit beta assumption by product type
        -- Source: deposit_beta_estimation.sql + Finance team input
        case
            when dp.product_code = 'CHQA'       then 0.15   -- chequing: low beta, sticky
            when dp.product_code = 'SVGA'       then 0.35   -- savings: moderate beta
            when dp.product_code = 'TFSA'       then 0.30   -- TFSA: moderate
            when dp.product_code = 'RRSP'       then 0.25   -- RRSP: lower (locked in)
            when dp.product_code like '%GIC%'   then 0.85   -- GIC: high beta at renewal
            else 0.30
        end                                             as deposit_beta,

        -- Approximate deposit balance from transaction net flows
        -- TODO: replace with balance_snapshots when DE delivers DA-398
        sum(case when t.debit_credit_indicator = 'CREDIT'
                 then t.amount_cad else 0 end)
        - sum(case when t.debit_credit_indicator = 'DEBIT'
                   then abs(t.amount_cad) else 0 end)   as approx_balance_cad

    from analytics_prod.marts.fct_transactions t
    left join analytics_prod.marts.dim_product dp on t.product_key = dp.product_key
    where t.is_deposit_product = true
    group by 1, 2, 3

),

-- NII sensitivity calculation
rate_sensitivity as (

    select
        'Loans (variable rate only)'                    as component,
        'Interest income'                               as nii_side,
        sum(case when is_variable_rate
                 then outstanding_cad * (1.00 / 100) end)   as impact_plus_100bps_cad,
        sum(case when is_variable_rate
                 then outstanding_cad * (-1.00 / 100) end)  as impact_minus_100bps_cad
    from loan_book

    union all

    select
        'Deposits'                                      as component,
        'Interest expense'                              as nii_side,
        -- Rate rise increases deposit expense by beta × rate change × balance
        -- Negative impact on NII (expense increases)
        -1 * sum(approx_balance_cad * deposit_beta * (1.00 / 100))
                                                        as impact_plus_100bps_cad,
        -1 * sum(approx_balance_cad * deposit_beta * (-1.00 / 100))
                                                        as impact_minus_100bps_cad
    from deposit_book
    where approx_balance_cad > 0

)

select
    component,
    nii_side,
    round(impact_plus_100bps_cad / 1e6, 2)             as impact_plus_100bps_mm,
    round(impact_minus_100bps_cad / 1e6, 2)            as impact_minus_100bps_mm

from rate_sensitivity

union all

select
    'NET NII IMPACT'                                    as component,
    'Total'                                             as nii_side,
    round(sum(impact_plus_100bps_cad) / 1e6, 2)        as impact_plus_100bps_mm,
    round(sum(impact_minus_100bps_cad) / 1e6, 2)       as impact_minus_100bps_mm

from rate_sensitivity

order by component
;
