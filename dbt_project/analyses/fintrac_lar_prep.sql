-- fintrac_lar_prep.sql
--
-- Large Cash Transaction Report (LCTR) preparation query.
-- Extracts all reportable cash transactions for a given date range and formats
-- them for the FINTRAC filing template.
--
-- PCMLTFA reference: s.9(1) — Large Cash Transaction Reports
-- See docs/regulatory/fintrac_large_cash_procedure.md for the full filing procedure.
--
-- IMPORTANT: This query identifies transactions that MUST be reported.
-- Do not filter out any rows without compliance team sign-off.
-- The output feeds the manual FINTRAC portal submission — analyst reviews
-- before filing.
--
-- Run for a specific date range:
--   dbt compile --select fintrac_lar_prep \
--     --vars '{"lar_start_date": "2024-10-01", "lar_end_date": "2024-10-31"}'

{% set lar_start = var('lar_start_date', (run_started_at - modules.datetime.timedelta(days=30)).strftime('%Y-%m-%d')) %}
{% set lar_end   = var('lar_end_date',   run_started_at.strftime('%Y-%m-%d')) %}

with large_cash as (

    select
        t.transaction_id,
        t.transaction_date,
        t.transaction_type_code,
        t.amount_cad,
        t.channel_code,
        t.customer_id,
        t.branch_code

    from {{ ref('fct_transactions') }} t
    where t.transaction_date between '{{ lar_start }}'::date and '{{ lar_end }}'::date
      and t.is_large_cash_transaction = true

),

-- Structuring detection: customers with multiple sub-threshold cash transactions
-- within a 24-hour window that together exceed $10,000 — PCMLTFA s.9(2)
-- This is flagged for human review, not automatically reported
structuring_candidates as (

    select
        customer_id,
        transaction_date,
        sum(abs(amount_cad))                                    as daily_cash_total_cad,
        count(*)                                                as same_day_cash_txn_count,
        listagg(transaction_id, ', ')
            within group (order by transaction_id)             as transaction_ids

    from {{ ref('fct_transactions') }}
    where transaction_date between '{{ lar_start }}'::date and '{{ lar_end }}'::date
      and transaction_type_code in ('CASH_DEP', 'CASH_WD')
      and abs(amount_cad) < 10000     -- sub-threshold individually
    group by 1, 2
    having sum(abs(amount_cad)) >= 10000

),

customer_details as (

    select
        c.customer_id,
        c.full_name,
        c.date_of_birth,
        c.street_address,
        c.city,
        c.province_code,
        c.postal_code_fsa

    from {{ ref('dim_customer') }} c
    where c.dbt_is_current = true

),

branch_details as (

    select branch_code, branch_name, branch_city, province_code as branch_province_code
    from {{ ref('dim_branch') }}

),

-- Final LCTR output
lctr_report as (

    select
        '{{ lar_start }}'                                       as report_period_start,
        '{{ lar_end }}'                                         as report_period_end,
        lc.transaction_date,
        lc.transaction_id,
        lc.transaction_type_code,
        lc.amount_cad,
        lc.channel_code,

        -- Customer identifiers for FINTRAC form fields
        cd.full_name                                            as customer_full_name,
        cd.date_of_birth,
        cd.street_address,
        cd.city,
        cd.province_code,
        cd.postal_code_fsa,

        -- Branch
        bd.branch_name,
        bd.branch_city,
        bd.branch_province_code,

        -- Structuring flag — analyst reviews these manually
        case when sc.customer_id is not null then true else false end
                                                                as has_same_day_structuring_pattern,

        -- Filing metadata
        current_timestamp()                                     as extracted_at,
        current_user()                                          as extracted_by

    from large_cash lc
    left join customer_details cd on lc.customer_id = cd.customer_id
    left join branch_details   bd on lc.branch_code = bd.branch_code
    left join structuring_candidates sc
        on lc.customer_id = sc.customer_id
        and lc.transaction_date = sc.transaction_date

)

select * from lctr_report
order by transaction_date, customer_id

;

-- -----------------------------------------------------------------------
-- Structuring candidates (append to review package, do not file as LCTR)
-- -----------------------------------------------------------------------
select
    '{{ lar_start }}'                                           as report_period_start,
    '{{ lar_end }}'                                             as report_period_end,
    sc.transaction_date,
    sc.customer_id,
    cd.full_name,
    sc.daily_cash_total_cad,
    sc.same_day_cash_txn_count,
    sc.transaction_ids,
    'STRUCTURING REVIEW'                                        as flag_type

from structuring_candidates sc
left join customer_details cd on sc.customer_id = cd.customer_id
order by daily_cash_total_cad desc
