-- q4_2024_ceo_briefing.sql
--
-- Quarter-end KPIs for CEO briefing deck — Q4 FY2024 (August 2024 month-end).
-- Requested by: CFO's office
-- Requester contact: [CFO analyst name]
-- Request date: 2024-09-03
-- Delivery date: 2024-09-05 (T+3 business days)
--
-- Format: One row per KPI, value and YoY delta.
-- Finance pastes these into the deck template — keep the output shape stable.
-- If you need to add a metric, add a new row at the BOTTOM to preserve column positions.
--
-- IMPORTANT: Run against PROD after the month-end close is confirmed by DE.
-- Check the data freshness page in the Streamlit app before running.

with snapshot_date as (
    -- Q4 FY2024 ends July 31 (Nov year-end → Aug-Oct=Q4, Jul 31 = Q3 end)
    -- Correction: Q4 FY2024 = Aug, Sep, Oct → quarter-end = Oct 31, 2024
    -- Verify with dim_date if uncertain
    select '2024-10-31'::date as snap_date
),

prior_year_snap as (
    select '2023-10-31'::date as snap_date
),

loan_kpis as (

    select
        fl.snapshot_date,
        sum(fl.outstanding_principal_cad)                           as loan_book_cad,
        count(distinct fl.loan_id)                                  as active_loans,
        round(div0(
            sum(case when fl.is_credit_impaired
                     then fl.outstanding_principal_cad end),
            sum(fl.outstanding_principal_cad)
        ) * 100, 4)                                                 as npl_rate_pct,
        round(avg(fl.interest_rate_pct), 4)                         as avg_loan_rate_pct

    from analytics_prod.marts.fct_loans fl
    where fl.snapshot_date in (
        (select snap_date from snapshot_date),
        (select snap_date from prior_year_snap)
    )
    and fl.loan_status not in ('PAID_OFF', 'WRITTEN_OFF')
    group by 1

),

txn_kpis as (

    select
        date_trunc('month', transaction_date)::date                 as month_start,
        date_trunc('quarter', transaction_date)::date               as quarter_start,
        -- Q4 FY2024: Aug, Sep, Oct
        sum(case when debit_credit_indicator = 'CREDIT'
                 and is_internal_transfer = false
                 then amount_cad end)                               as deposit_volume_cad,
        count(distinct customer_id)                                 as transacting_customers,
        sum(case when is_large_cash_transaction then 1 end)         as large_cash_count

    from analytics_prod.marts.fct_transactions
    where fiscal_year = 2024 and fiscal_quarter = 'Q4'

    group by 1, 2

),

current_loans as (select * from loan_kpis cross join snapshot_date where snapshot_date = snap_date),
prior_loans   as (select * from loan_kpis cross join prior_year_snap where snapshot_date = snap_date)

select
    'Total loan book (CAD)'                             as metric,
    round(c.loan_book_cad / 1e9, 3)                    as current_value,
    'B'                                                 as unit,
    round((c.loan_book_cad - p.loan_book_cad)
          / p.loan_book_cad * 100, 2)                  as yoy_change_pct

from current_loans c, prior_loans p

union all select
    'NPL rate', round(c.npl_rate_pct, 4), '%',
    round(c.npl_rate_pct - p.npl_rate_pct, 4)
from current_loans c, prior_loans p

union all select
    'Average loan interest rate', round(c.avg_loan_rate_pct, 4), '%',
    round(c.avg_loan_rate_pct - p.avg_loan_rate_pct, 4)
from current_loans c, prior_loans p

union all select
    'Active loans', c.active_loans::varchar, 'count',
    round((c.active_loans - p.active_loans)::float / p.active_loans * 100, 2)
from current_loans c, prior_loans p

order by metric
;
