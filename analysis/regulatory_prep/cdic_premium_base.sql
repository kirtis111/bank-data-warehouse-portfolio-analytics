-- cdic_premium_base.sql
--
-- Deposit base eligible for CDIC deposit insurance coverage.
-- Used for the CDIC annual premium calculation filed by Finance.
--
-- CDIC coverage (as of 2024): $100,000 per deposit category per depositor.
-- Categories: deposits, TFSA, RRSP, RRIF, FHSA, trust deposits.
--
-- This query approximates the insured base from transaction history.
-- Finance confirms the actual balance from GL before filing.
-- Note: joint account and trust deposit splits are not in the DW — Finance
-- applies those adjustments to this output manually.

select
    (select max(snapshot_date) from analytics_prod.marts.fct_loans) as as_of_date,
    dr.cdic_deposit_category,
    dp.product_code,
    dp.product_name,
    dp.is_regulated_deposit,

    count(distinct t.customer_id)                   as depositor_count,

    -- Approximate balance (net transaction flow proxy)
    sum(case
        when t.debit_credit_indicator = 'CREDIT' then t.amount_cad
        else -t.amount_cad
    end)                                            as approx_balance_cad,

    -- CDIC per-depositor cap applied to get insured base
    -- $100K per category per depositor (simplified — ignores joint accounts)
    least(
        sum(case
            when t.debit_credit_indicator = 'CREDIT' then t.amount_cad
            else -t.amount_cad
        end),
        count(distinct t.customer_id) * 100000
    )                                               as approx_insured_base_cad,

    -- Uninsured excess
    greatest(
        sum(case
            when t.debit_credit_indicator = 'CREDIT' then t.amount_cad
            else -t.amount_cad
        end)
        - count(distinct t.customer_id) * 100000,
        0
    )                                               as approx_uninsured_excess_cad

from analytics_prod.marts.fct_transactions t
left join analytics_prod.marts.dim_product dp
    on t.product_key = dp.product_key
left join analytics_prod.marts.dim_regulatory dr
    on dp.product_code = dr.product_code

where t.is_deposit_product = true
  and dp.is_regulated_deposit = true

group by 1, 2, 3, 4, 5
order by approx_balance_cad desc
;
