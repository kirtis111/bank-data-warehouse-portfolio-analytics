-- Singular test: test_large_cash_flag_completeness
--
-- Every cash transaction (CASH_DEP or CASH_WD) with an absolute amount >= $10,000 CAD
-- must have is_large_cash_transaction = TRUE.
--
-- This is a regulatory correctness test. A failure here means FINTRAC reporting inputs
-- would be incomplete. Treat failures as P1 — escalate to the compliance team immediately.
--
-- Threshold source: ref_fintrac_thresholds.threshold_cad where threshold_type = 'large_cash_report'
-- PCMLTFA reference: s.9(1) — single transaction or series within 24 hours
--
-- Returns rows that are incorrectly unflagged. Zero rows = test passes.

select
    transaction_id,
    transaction_date,
    transaction_type_code,
    amount_cad,
    is_large_cash_transaction

from {{ ref('fct_transactions') }}

where
    transaction_type_code in ('CASH_DEP', 'CASH_WD')
    and abs(amount_cad) >= 10000.00
    and is_large_cash_transaction = false
