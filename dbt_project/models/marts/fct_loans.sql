-- fct_loans
--
-- Loan performance fact table. Grain: one row per loan per month-end snapshot.
-- Each month-end run adds a new snapshot row — this is an accumulating snapshot fact.
-- Historical rows are never updated (use IFRS 9 stage changes for trend analysis).
--
-- The snapshot pattern means you can answer questions like:
--   "What was the NPL rate as of September 30?" by filtering on snapshot_date.
--
-- Outstanding principal is approximate (see note in int_loan_performance.sql).
-- Use the balance_snapshots source for precise balances once DE delivers it.

{{
    config(
        materialized        = 'incremental',
        unique_key          = ['loan_key', 'snapshot_date_key'],
        incremental_strategy = 'merge',
        cluster_by          = ['snapshot_date_key', 'product_code']
    )
}}

with loans as (

    select * from {{ ref('int_loan_performance') }}

),

dim_date as (

    select date_key, calendar_date from {{ ref('dim_date') }}
    where is_month_end = true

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

dim_regulatory as (

    select regulatory_key, product_code from {{ ref('dim_regulatory') }}

),

-- Snapshot date = last business day of the current month
-- The pipeline runs daily but the MERGE key includes snapshot_date_key,
-- so re-running mid-month overwrites the same snapshot row safely.
snapshot_date as (

    select
        max(calendar_date) as snap_date,
        max(date_key)      as snap_date_key
    from dim_date
    where calendar_date <= current_date()

),

final as (

    select
        -- keys
        l.loan_key,
        l.loan_id,
        snap.snap_date_key                          as snapshot_date_key,
        snap.snap_date                              as snapshot_date,

        -- dimension foreign keys
        c.customer_key,
        p.product_key,
        b.branch_key,
        r.regulatory_key,

        -- natural keys for debugging
        l.customer_id,
        l.product_code,
        l.branch_code,

        -- loan attributes (static)
        l.origination_date,
        l.maturity_date,
        l.original_principal_cad,
        l.interest_rate_pct,
        l.term_months,
        l.amortization_months,

        -- performance metrics (as of snapshot date)
        l.outstanding_principal_cad,
        l.total_payments_received_cad,
        l.total_principal_paid_cad,
        l.total_interest_paid_cad,
        l.missed_payment_count,
        l.days_past_due,

        -- derived status
        l.loan_status,
        l.ifrs9_stage,
        l.ifrs9_stage_name,
        l.is_credit_impaired,
        l.ecl_horizon,

        -- months since origination at snapshot date (for vintage analysis)
        datediff('month', l.origination_date, snap.snap_date)
                                                    as months_on_book,

        -- pipeline metadata
        l._loaded_at

    from loans l
    cross join snapshot_date snap
    left join dim_customer  c on l.customer_id  = c.customer_id
    left join dim_product   p on l.product_code = p.product_code
    left join dim_branch    b on l.branch_code  = b.branch_code
    left join dim_regulatory r on l.product_code = r.product_code

    -- only active loans in the snapshot — paid-off and written-off loans stop accumulating
    where l.loan_status not in ('PAID_OFF')

    {% if is_incremental() %}
    -- on incremental runs, only process loans that have changed since last run
    and l._loaded_at > (select max(_loaded_at) from {{ this }})
    {% endif %}

)

select * from final
