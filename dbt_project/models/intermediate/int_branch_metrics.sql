-- int_branch_metrics
--
-- Pre-aggregates transaction volumes and counts by branch and calendar month.
-- Feeds fct_transactions as a denormalized aggregate and drives the
-- branch performance scorecard in analyses/branch_performance_scorecard.sql.

with transactions as (

    select *
    from {{ ref('stg_transactions') }}
    where is_internal_transfer = false

),

branches as (

    select * from {{ ref('stg_branches') }}

),

monthly as (

    select
        t.branch_code,
        t.transaction_month,

        count(*)                                        as transaction_count,
        count(distinct t.customer_id)                   as unique_customers,
        sum(t.amount_cad)                               as net_volume_cad,
        sum(abs(t.amount_cad))                          as gross_volume_cad,

        sum(case
            when t.debit_credit_indicator = 'CREDIT'
            then t.amount_cad else 0
        end)                                            as deposit_volume_cad,

        sum(case
            when t.debit_credit_indicator = 'DEBIT'
            then abs(t.amount_cad) else 0
        end)                                            as withdrawal_volume_cad,

        sum(case when t.is_large_cash_transaction then 1 else 0 end)
                                                        as large_cash_transaction_count,

        -- channel mix for branch analytics
        count(case when t.channel_code = 'BRANCH' then 1 end)  as branch_channel_count,
        count(case when t.channel_code = 'ATM'    then 1 end)  as atm_channel_count,
        count(case when t.channel_code = 'ONLINE' then 1 end)  as online_channel_count,
        count(case when t.channel_code = 'MOBILE' then 1 end)  as mobile_channel_count

    from transactions t
    group by 1, 2

),

enriched as (

    select
        m.*,
        b.province_code,
        b.region,
        b.cma_name,
        b.branch_type,
        b.is_active

    from monthly m
    left join branches b using (branch_code)

)

select * from enriched
