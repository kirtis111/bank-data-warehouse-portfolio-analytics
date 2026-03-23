-- customer_concentration_risk.sql
--
-- Top-N customer deposit concentration analysis.
-- Flags if any single customer exceeds 5% of total deposit volume — a threshold
-- used in the annual risk appetite statement review.
--
-- Used in: Annual Report geographic and concentration risk disclosure
-- Owner: Analytics team + Risk Management

with customer_deposits as (

    select
        customer_id,
        sum(case when debit_credit_indicator = 'CREDIT'
                 and is_internal_transfer = false
                 then amount_cad end)                   as total_deposits_cad

    from {{ ref('fct_transactions') }}
    where fiscal_year = {{ fiscal_year('current_date()') }}
    group by 1

),

portfolio_total as (

    select sum(total_deposits_cad) as portfolio_deposits_cad
    from customer_deposits

),

ranked as (

    select
        cd.customer_id,
        c.full_name,
        c.income_band,
        c.province_code,
        cd.total_deposits_cad,
        pt.portfolio_deposits_cad,
        round(cd.total_deposits_cad / pt.portfolio_deposits_cad * 100, 4)
                                                        as pct_of_portfolio,
        rank() over (order by cd.total_deposits_cad desc)
                                                        as deposit_rank,

        -- Flag customers exceeding risk appetite threshold
        cd.total_deposits_cad / pt.portfolio_deposits_cad > 0.05
                                                        as exceeds_concentration_threshold

    from customer_deposits cd
    cross join portfolio_total pt
    left join {{ ref('dim_customer') }} c
        on cd.customer_id = c.customer_id
        and c.dbt_is_current = true

)

select *
from ranked
where deposit_rank <= 100   -- top 100 for the report; adjust as needed
order by deposit_rank
