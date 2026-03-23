-- liquidity_coverage_ratio.sql
--
-- Liquidity Coverage Ratio (LCR) data extract.
-- LCR = HQLA / Total net cash outflows over 30-day stress period >= 100%
--
-- OSFI reference: Liquidity Adequacy Requirements (LAR) Guideline, Chapter 2
-- Note: This is an approximation using transaction data. The actual LCR filing
-- uses a dedicated treasury liquidity system. This query is for internal tracking
-- and directional monitoring only — it is NOT the filed figure.
--
-- Key simplifications made here:
--   - HQLA estimated from deposit base (no securities portfolio data in DW yet)
--   - Cash outflows estimated from historical 30-day withdrawal patterns
--   - Run-off rates applied at 100% for simplicity (actual rates vary by depositor type)

with thirty_day_outflows as (

    -- Historical 30-day average outflows — proxy for stressed outflow assumption
    -- Actual LCR uses prescribed run-off rates by depositor category
    select
        dp.product_category,

        -- Prescribed OSFI run-off rates per LAR Chapter 2 (simplified)
        case
            when dp.product_code = 'CHQA' then 0.10   -- insured retail demand: 10%
            when dp.product_code = 'SVGA' then 0.10   -- insured retail savings: 10%
            when dp.product_code like '%GIC%' then 0.05  -- term: lower run-off
            else 0.25
        end                                             as runoff_rate,

        avg(case
            when t.debit_credit_indicator = 'DEBIT'
            and t.is_internal_transfer = false
            then abs(t.amount_cad)
            else 0
        end)                                            as avg_daily_outflow_cad

    from analytics_prod.marts.fct_transactions t
    left join analytics_prod.marts.dim_product dp on t.product_key = dp.product_key
    where t.is_deposit_product = true
      and t.transaction_date >= current_date() - 365  -- trailing 12 months
    group by 1, 2, 3

),

-- Approximate HQLA: cash and liquid deposits held (proxy: large cash inflows)
hqla_proxy as (

    select
        sum(case
            when debit_credit_indicator = 'CREDIT'
            and transaction_type_code in ('WIRE_IN', 'EFT_IN')
            and amount_cad > 1000000
            then amount_cad
            else 0
        end) / 30                                       as avg_daily_large_inflow_cad

    from analytics_prod.marts.fct_transactions
    where transaction_date >= current_date() - 30

),

lcr_components as (

    select
        'HQLA (proxy)'                                  as component,
        h.avg_daily_large_inflow_cad * 30               as amount_cad
    from hqla_proxy h

    union all

    select
        'Net 30-day stressed outflows (proxy)'           as component,
        sum(avg_daily_outflow_cad * 30 * runoff_rate)   as amount_cad
    from thirty_day_outflows

)

select
    current_date()                                      as as_of_date,
    component,
    round(amount_cad / 1e9, 3)                         as amount_cad_billions,
    case
        when component = 'HQLA (proxy)'
        then round(
            amount_cad / (
                select amount_cad from lcr_components
                where component = 'Net 30-day stressed outflows (proxy)'
            ) * 100, 1
        )
        else null
    end                                                 as lcr_ratio_pct

from lcr_components
;
