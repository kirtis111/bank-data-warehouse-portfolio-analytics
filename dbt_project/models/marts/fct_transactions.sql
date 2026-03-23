-- fct_transactions
--
-- Central transaction fact table. Grain: one row per transaction.
-- Incremental on transaction_date — daily pipeline appends new transactions
-- and merges updates (rare, but transaction reversals do happen).
--
-- Join pattern for downstream consumers:
--   fct_transactions t
--   left join dim_date d      on t.date_key         = d.date_key
--   left join dim_customer c  on t.customer_key      = c.customer_key
--   left join dim_product p   on t.product_key       = p.product_key
--   left join dim_branch b    on t.branch_key        = b.branch_key

{{
    config(
        materialized        = 'incremental',
        unique_key          = 'transaction_key',
        incremental_strategy = 'merge',
        cluster_by          = ['transaction_date', 'product_code']
    )
}}

with transactions as (

    select * from {{ ref('int_transaction_enriched') }}

    {% if is_incremental() %}
    -- only process transactions from the last 3 days to catch late-arriving records
    -- and same-day reversals. The -3 buffer was chosen after observing that reversals
    -- come through within 48 hours in roughly 99.8% of cases.
    where transaction_date >= current_date() - 3
    {% endif %}

),

dim_date as (

    select date_key, calendar_date from {{ ref('dim_date') }}

),

dim_customer as (

    select customer_key, customer_id from {{ ref('dim_customer') }}
    where dbt_is_current = true

),

dim_product as (

    select product_key, product_code from {{ ref('dim_product') }}

),

dim_branch as (

    select branch_key, branch_code from {{ ref('dim_branch') }}

),

final as (

    select
        -- surrogate and natural keys
        t.transaction_key,
        t.transaction_id,
        t.account_id,

        -- dimension foreign keys
        d.date_key,
        c.customer_key,
        p.product_key,
        b.branch_key,

        -- keep natural keys for debugging without having to join back
        t.customer_id,
        t.product_code,
        t.branch_code,

        -- dates
        t.transaction_date,
        t.transaction_month,
        t.fiscal_year,
        t.fiscal_quarter,

        -- measures
        t.amount_cad,
        t.debit_credit_indicator,

        -- transaction attributes
        t.transaction_type_code,
        t.channel_code,
        t.is_internal_transfer,
        t.is_large_cash_transaction,

        -- denormalized attributes for common filter patterns
        -- (avoids joins to dims in ad hoc queries)
        t.branch_province_code,
        t.branch_region,
        t.product_category,
        t.income_band,

        -- pipeline metadata
        t._loaded_at

    from transactions t
    left join dim_date     d on t.transaction_date = d.calendar_date
    left join dim_customer c on t.customer_id      = c.customer_id
    left join dim_product  p on t.product_code     = p.product_code
    left join dim_branch   b on t.branch_code      = b.branch_code

)

select * from final
