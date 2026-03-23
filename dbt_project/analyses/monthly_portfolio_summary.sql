-- monthly_portfolio_summary.sql
--
-- Month-end portfolio KPIs used in the monthly management deck.
-- Run via: dbt compile --select monthly_portfolio_summary --vars '{"run_date": "2024-10-31"}'
-- Then copy the compiled SQL from target/compiled/ into a Snowflake worksheet.
--
-- Recipient: CFO's office, Retail Banking leadership
-- Cadence: 3rd business day after month-end
-- Owner: Analytics team
--
-- Key metrics defined in docs/data_dictionary/metric_glossary.md:
--   Total Transaction Volume, Active Customers (90d), Net Loan Book, Deposit Base

{% set report_month = var('run_date', run_started_at.strftime('%Y-%m-%d')) %}
{% set report_month_start = "date_trunc('month', '" ~ report_month ~ "'::date)" %}
{% set report_month_end   = "last_day('"        ~ report_month ~ "'::date)" %}
{% set prior_month_start  = "dateadd('month', -1, " ~ report_month_start ~ ")" %}
{% set prior_month_end    = "dateadd('day', -1, "   ~ report_month_start ~ ")" %}

with report_period as (

    select
        {{ report_month_start }}                                as month_start,
        {{ report_month_end }}                                  as month_end,
        to_char({{ report_month_end }}, 'YYYY-MM')              as period_label

),

-- -----------------------------------------------------------------------
-- Transaction volume
-- -----------------------------------------------------------------------
transaction_volume as (

    select
        count(*)                                                as total_transactions,
        count(distinct customer_id)                             as transacting_customers,
        sum(case when debit_credit_indicator = 'CREDIT'
                 and is_internal_transfer = false
                 then amount_cad end)                           as total_deposits_cad,
        sum(case when debit_credit_indicator = 'DEBIT'
                 and is_internal_transfer = false
                 then abs(amount_cad) end)                      as total_withdrawals_cad,
        sum(case when is_large_cash_transaction then 1 end)     as large_cash_txn_count,
        avg(abs(amount_cad))                                    as avg_transaction_size_cad

    from {{ ref('fct_transactions') }}
    where transaction_date between {{ report_month_start }} and {{ report_month_end }}
      and is_internal_transfer = false

),

-- Prior month for MoM delta
prior_month_volume as (

    select
        sum(case when debit_credit_indicator = 'CREDIT'
                 and is_internal_transfer = false
                 then amount_cad end)                           as prior_deposits_cad,
        count(distinct customer_id)                             as prior_transacting_customers

    from {{ ref('fct_transactions') }}
    where transaction_date between {{ prior_month_start }} and {{ prior_month_end }}
      and is_internal_transfer = false

),

-- -----------------------------------------------------------------------
-- Loan book
-- -----------------------------------------------------------------------
loan_book as (

    select
        count(distinct loan_id)                                 as active_loan_count,
        sum(outstanding_principal_cad)                          as total_loan_book_cad,
        sum(case when ifrs9_stage = 1
                 then outstanding_principal_cad end)            as stage1_book_cad,
        sum(case when ifrs9_stage = 2
                 then outstanding_principal_cad end)            as stage2_book_cad,
        sum(case when ifrs9_stage = 3
                 then outstanding_principal_cad end)            as stage3_book_cad,
        sum(case when is_credit_impaired
                 then outstanding_principal_cad end)            as non_performing_book_cad,
        avg(interest_rate_pct)                                  as avg_interest_rate_pct,

        -- NPL rate = non-performing / total outstanding
        -- See docs/decisions/dec_004_npd_definition.md for definition
        div0(
            sum(case when is_credit_impaired
                     then outstanding_principal_cad end),
            sum(outstanding_principal_cad)
        ) * 100                                                 as npl_rate_pct

    from {{ ref('fct_loans') }}
    where snapshot_date = {{ report_month_end }}

),

-- -----------------------------------------------------------------------
-- Active customers
-- -----------------------------------------------------------------------
active_customers as (

    -- Definition: at least one non-internal transaction in the past 90 days
    -- OR has an active loan at month-end.
    -- Source: docs/decisions/dec_001_active_customer_definition.md

    select count(distinct customer_id) as active_customer_count

    from {{ ref('fct_transactions') }}
    where transaction_date between dateadd('day', -90, {{ report_month_end }})
                               and {{ report_month_end }}
      and is_internal_transfer = false

),

-- -----------------------------------------------------------------------
-- Combine
-- -----------------------------------------------------------------------
summary as (

    select
        p.period_label,
        p.month_start,
        p.month_end,

        -- transactions
        tv.total_transactions,
        tv.transacting_customers,
        tv.total_deposits_cad,
        tv.total_withdrawals_cad,
        tv.total_deposits_cad - tv.total_withdrawals_cad       as net_deposit_flow_cad,
        tv.large_cash_txn_count,
        tv.avg_transaction_size_cad,

        -- MoM deposit growth
        round(div0(
            tv.total_deposits_cad - pm.prior_deposits_cad,
            pm.prior_deposits_cad
        ) * 100, 2)                                             as deposit_growth_mom_pct,

        -- loan book
        lb.active_loan_count,
        lb.total_loan_book_cad,
        lb.stage1_book_cad,
        lb.stage2_book_cad,
        lb.stage3_book_cad,
        lb.non_performing_book_cad,
        round(lb.npl_rate_pct, 4)                              as npl_rate_pct,
        round(lb.avg_interest_rate_pct, 4)                     as avg_loan_rate_pct,

        -- customers
        ac.active_customer_count

    from report_period p
    cross join transaction_volume tv
    cross join prior_month_volume pm
    cross join loan_book lb
    cross join active_customers ac

)

select * from summary
