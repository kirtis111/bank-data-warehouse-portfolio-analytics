-- int_customer_balances
--
-- Aggregate transaction history per customer to derive balance and activity metrics.
-- Used in the Streamlit Customer 360 app and the customer analytics Power BI page.
--
-- Note: "net balance" here is a proxy calculated from transaction history.
-- It will not match account balance to the cent because the raw transaction table
-- does not include opening balances. For exact balances, use the balance_snapshots
-- source (requested from DE — see docs/specifications/dag_spec.md).

with transactions as (

    select *
    from {{ ref('stg_transactions') }}
    where is_internal_transfer = false  -- exclude internal transfers to avoid double-counting

),

balances as (

    select
        customer_id,

        -- deposit activity
        sum(case when debit_credit_indicator = 'CREDIT' then amount_cad else 0 end)
                                                as total_deposits_cad,

        -- withdrawal activity
        sum(case when debit_credit_indicator = 'DEBIT' then abs(amount_cad) else 0 end)
                                                as total_withdrawals_cad,

        -- net flow (positive = net depositor)
        sum(amount_cad)                         as net_balance_cad,

        -- activity counts
        count(*)                                as total_transaction_count,
        count(distinct transaction_date)        as active_days_count,
        min(transaction_date)                   as first_transaction_date,
        max(transaction_date)                   as last_transaction_date,

        -- last 30 days
        sum(case
            when transaction_date >= current_date() - 30
            and debit_credit_indicator = 'CREDIT'
            then amount_cad else 0
        end)                                    as deposits_last_30d_cad,

        count(case
            when transaction_date >= current_date() - 30
            then 1
        end)                                    as transactions_last_30d_count,

        -- last 90 days (used for "active customer" definition per dec_001)
        count(case
            when transaction_date >= current_date() - 90
            then 1
        end)                                    as transactions_last_90d_count,

        -- active customer flag — see docs/decisions/dec_001_active_customer_definition.md
        -- Definition: at least one transaction in the past 90 days OR has an open loan
        count(case
            when transaction_date >= current_date() - 90
            then 1
        end) > 0                                as is_active_90d

    from transactions
    group by 1

)

select * from balances
