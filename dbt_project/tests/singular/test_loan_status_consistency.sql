-- Singular test: test_loan_status_consistency
--
-- Loans with days_past_due = 0 must never carry a status of ARREARS_30, ARREARS_60,
-- or ARREARS_90+. The DPD and status are derived independently in int_loan_performance
-- so this test catches any divergence in the logic.
--
-- A failure here typically means the loan_status CASE statement and the DPD calculation
-- used different input columns or applied different window logic.
--
-- Returns inconsistent rows. Zero rows = test passes.

select
    loan_id,
    loan_key,
    snapshot_date,
    days_past_due,
    loan_status

from {{ ref('fct_loans') }}

where
    days_past_due = 0
    and loan_status in ('ARREARS_<30', 'ARREARS_30', 'ARREARS_60', 'ARREARS_90+')
