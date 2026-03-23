-- deposit_beta_estimation.sql
--
-- Estimates deposit beta by product type.
--
-- Deposit beta measures how much of a central bank rate change passes through
-- to deposit rates. Beta = 0 means deposit rates don't move at all; beta = 1 means
-- full pass-through. Retail savings accounts typically have betas of 0.3-0.6.
--
-- This query uses deposit volumes as a proxy for rate sensitivity rather than
-- actual rate data (which lives in the treasury system and is not yet in the DW).
-- The methodology: if deposit volumes decrease materially after a rate hike,
-- we infer depositors are moving money to higher-yield alternatives — proxy for
-- high beta. Stable volumes suggest low beta.
--
-- This is a behavioural proxy, NOT an econometric beta. Finance uses a proper
-- regression model for the NII sensitivity filing. Use this for internal discussion only.
--
-- TODO: Replace with actual deposit rate data once DA-398 is delivered by DE.

with boc_rate_events as (

    -- Bank of Canada overnight rate change dates — hardcoded from public record
    -- Update this table as new decisions occur (next decision: 2025-01-29)
    select * from values
        ('2022-03-02'::date, 0.25,  0.50, 25),
        ('2022-04-13'::date, 0.50,  1.00, 50),
        ('2022-06-01'::date, 1.00,  1.50, 50),
        ('2022-07-13'::date, 1.50,  2.50, 100),
        ('2022-09-07'::date, 2.50,  3.25, 75),
        ('2022-10-26'::date, 3.25,  3.75, 50),
        ('2022-12-07'::date, 3.75,  4.25, 50),
        ('2023-01-25'::date, 4.25,  4.50, 25),
        ('2023-03-08'::date, 4.50,  4.50, 0),
        ('2023-06-07'::date, 4.50,  5.00, 50),
        ('2023-07-12'::date, 5.00,  5.00, 0),
        ('2024-06-05'::date, 5.00,  4.75, -25),
        ('2024-07-24'::date, 4.75,  4.50, -25),
        ('2024-09-04'::date, 4.50,  4.25, -25),
        ('2024-10-23'::date, 4.25,  3.75, -50)
    as t (decision_date, rate_before_pct, rate_after_pct, change_bps)

),

monthly_deposits as (

    select
        transaction_month,
        product_category,
        sum(case when debit_credit_indicator = 'CREDIT'
                 and is_internal_transfer = false
                 then amount_cad end)           as deposit_volume_cad,
        count(distinct customer_id)             as depositor_count

    from analytics_prod.marts.fct_transactions
    where is_deposit_product = true
    group by 1, 2

),

-- Flag months following a rate hike vs months following a rate cut
with_rate_context as (

    select
        md.*,
        -- Most recent BoC decision before this month
        (
            select rate_after_pct
            from boc_rate_events
            where decision_date <= last_day(md.transaction_month)
            order by decision_date desc
            limit 1
        )                                       as prevailing_rate_pct,

        -- Net rate change in the 3 months prior to this month
        (
            select coalesce(sum(change_bps), 0)
            from boc_rate_events
            where decision_date between
                dateadd('month', -3, md.transaction_month)
                and last_day(md.transaction_month)
        )                                       as rate_change_3m_bps

    from monthly_deposits md

)

select
    product_category,
    case
        when rate_change_3m_bps > 0   then 'Rate hike environment'
        when rate_change_3m_bps < 0   then 'Rate cut environment'
        else 'Stable rate environment'
    end                                         as rate_environment,

    count(distinct transaction_month)           as months_in_period,
    round(avg(prevailing_rate_pct), 2)          as avg_overnight_rate_pct,
    sum(deposit_volume_cad)                     as total_deposit_volume_cad,
    round(avg(deposit_volume_cad), 0)           as avg_monthly_deposit_cad,
    round(avg(depositor_count), 0)              as avg_monthly_depositors

from with_rate_context
where transaction_month >= '2022-01-01'   -- rate cycle starts March 2022
group by 1, 2
order by product_category, rate_environment
;
