-- int_transaction_enriched
--
-- Enriches the base transaction record with customer, branch, and product attributes
-- needed by fct_transactions. Also derives fiscal period columns so every downstream
-- consumer uses the same fiscal year convention.
--
-- This model intentionally joins to int_customer_current (not dim_customer directly)
-- so that transaction history always reflects the customer's *current* attributes.
-- If you need the customer's attributes *at the time of the transaction*, join to
-- dim_customer using a date-range filter on dbt_valid_from/dbt_valid_to instead.

with transactions as (

    select * from {{ ref('stg_transactions') }}

),

customers as (

    -- Current customer record only — see note above on point-in-time vs current
    select * from {{ ref('int_customer_current') }}

),

branches as (

    select * from {{ ref('stg_branches') }}

),

products as (

    select * from {{ ref('stg_products') }}

),

enriched as (

    select
        -- transaction identifiers
        t.transaction_id,
        t.transaction_key,
        t.account_id,

        -- foreign keys for fact table — these join to dimension surrogate keys
        t.customer_id,
        t.branch_code,
        t.product_code,

        -- dates
        t.transaction_date,
        t.transaction_month,

        -- fiscal period — uses the November year-end convention
        -- see docs/decisions/dec_003_fiscal_year_convention.md
        {{ fiscal_year('t.transaction_date') }}         as fiscal_year,
        {{ fiscal_quarter('t.transaction_date') }}      as fiscal_quarter,

        -- monetary
        t.amount_cad,
        t.debit_credit_indicator,

        -- transaction attributes
        t.transaction_type_code,
        t.channel_code,
        t.is_internal_transfer,
        t.is_large_cash_transaction,

        -- customer attributes at join time
        c.province_code                                 as customer_province_code,
        c.income_band,
        c.credit_score_band,

        -- branch attributes
        b.province_code                                 as branch_province_code,
        b.region                                        as branch_region,
        b.cma_name                                      as branch_cma,
        b.branch_type,
        b.is_active                                     as branch_is_active,

        -- product attributes
        p.product_name,
        p.product_category,
        p.is_loan_product,
        p.is_deposit_product,
        p.rwa_category,

        -- pipeline metadata
        t._loaded_at

    from transactions t
    left join customers c
        on t.customer_id = c.customer_id
    left join branches b
        on t.branch_code = b.branch_code
    left join products p
        on t.product_code = p.product_code

)

select * from enriched
