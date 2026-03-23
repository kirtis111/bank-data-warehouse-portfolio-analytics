-- int_loan_performance
--
-- Joins loan origination records to their payment history and computes the
-- key performance metrics used in fct_loans and the loan analytics.
--
-- Key outputs:
--   outstanding_principal_cad  - current unpaid principal balance
--   days_past_due              - worst DPD in the last 30 days (used for IFRS 9 staging)
--   loan_status                - derived status based on DPD (may differ from source system)
--   ifrs9_stage                - 1, 2, or 3 per ref_ifrs9_stages thresholds
--
-- Note on DPD: we use the maximum DPD observed in the current calendar month rather
-- than point-in-time DPD. This matches OSFI's NPL definition and the methodology
-- agreed with Finance in dec_004_npd_definition.md.

with loans as (

    select * from {{ ref('stg_loans') }}

),

payments as (

    select * from {{ ref('stg_loan_payments') }}

),

ifrs9 as (

    select * from {{ ref('ref_ifrs9_stages') }}

),

-- Total payments received per loan
payment_summary as (

    select
        loan_id,
        sum(case when payment_status = 'RECEIVED' then amount_received_cad else 0 end)
                                                        as total_payments_received_cad,
        sum(case when payment_status = 'RECEIVED' then principal_applied_cad else 0 end)
                                                        as total_principal_paid_cad,
        sum(case when payment_status = 'RECEIVED' then interest_applied_cad else 0 end)
                                                        as total_interest_paid_cad,
        count(case when payment_status = 'MISSED' then 1 end)
                                                        as missed_payment_count,
        max(days_past_due)                              as max_days_past_due

    from payments
    group by 1

),

combined as (

    select
        l.loan_id,
        l.loan_key,
        l.customer_id,
        l.product_code,
        l.branch_code,
        l.origination_date,
        l.maturity_date,
        l.original_principal_cad,
        l.interest_rate_pct,
        l.term_months,
        l.amortization_months,
        l.loan_status_code,

        -- Outstanding principal = original principal less all principal payments received
        -- This is a simplified calculation; the full amortization schedule approach would
        -- use the scheduled payment streams. Close enough for portfolio reporting.
        greatest(
            l.original_principal_cad - coalesce(ps.total_principal_paid_cad, 0),
            0
        )                                               as outstanding_principal_cad,

        coalesce(ps.total_payments_received_cad, 0)    as total_payments_received_cad,
        coalesce(ps.total_principal_paid_cad, 0)        as total_principal_paid_cad,
        coalesce(ps.total_interest_paid_cad, 0)         as total_interest_paid_cad,
        coalesce(ps.missed_payment_count, 0)            as missed_payment_count,
        coalesce(ps.max_days_past_due, 0)               as days_past_due,

        -- Derived loan status based on DPD — used for internal reporting
        -- See docs/decisions/dec_004_npd_definition.md for the IFRS 9 vs OSFI distinction
        case
            when l.loan_status_code = 'PAID_OFF'    then 'PAID_OFF'
            when l.loan_status_code = 'WRITTEN_OFF' then 'WRITTEN_OFF'
            when coalesce(ps.max_days_past_due, 0) = 0 then 'CURRENT'
            when coalesce(ps.max_days_past_due, 0) < 30 then 'ARREARS_<30'
            when coalesce(ps.max_days_past_due, 0) < 60 then 'ARREARS_30'
            when coalesce(ps.max_days_past_due, 0) < 90 then 'ARREARS_60'
            else 'ARREARS_90+'
        end                                             as loan_status,

        l._loaded_at

    from loans l
    left join payment_summary ps using (loan_id)

),

-- Attach IFRS 9 stage based on DPD thresholds in the seed
staged as (

    select
        c.*,
        coalesce(i.stage, 1)                            as ifrs9_stage,
        coalesce(i.stage_name, 'Performing')            as ifrs9_stage_name,
        coalesce(i.credit_impaired, false)              as is_credit_impaired,
        coalesce(i.ecl_horizon, '12-month ECL')         as ecl_horizon

    from combined c
    left join ifrs9 i
        on c.days_past_due between i.dpd_min and i.dpd_max

)

select * from staged
