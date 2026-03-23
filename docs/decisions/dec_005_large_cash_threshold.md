# DEC-005 — FINTRAC large cash transaction definition

**Status:** Ratified  
**Date:** September 2023  
**Ratified by:** Analytics team lead, Compliance  
**Implemented in:** `stg_transactions.sql`, `tests/singular/test_large_cash_flag_completeness.sql`, `docs/regulatory/fintrac_large_cash_procedure.md`

## Decision

A transaction is flagged `is_large_cash_transaction = TRUE` if and only if:

1. The transaction type is `CASH_DEP` or `CASH_WD` (cash deposit or cash withdrawal)
2. The absolute value of the transaction amount is ≥ $10,000 CAD

EFT, wire, and other non-cash transaction types are **not** flagged even if the amount exceeds $10,000. This matches the FINTRAC PCMLTFA s.9(1) definition which explicitly applies to "cash" (physical currency), not electronic transfers.

## FINTRAC reference

PCMLTFA s.9(1): "Every person or entity that is required to report under this Act shall submit a report to the Centre in respect of a large cash transaction that occurs in the course of its activities."

FINTRAC guideline definition of "large cash transaction": "The receipt of an amount of $10,000 or more in cash in a single transaction, or two or more cash transactions of less than $10,000 each that together total $10,000 or more, if the reporting entity knows, suspects, or has reason to suspect that the transactions are related and have taken place within 24 consecutive hours."

## Structuring detection

The single-transaction flag (`is_large_cash_transaction`) does not capture structuring (multiple sub-threshold transactions within 24 hours). Structuring detection is implemented separately in `analyses/fintrac_lar_prep.sql` using a 24-hour aggregation window. The structuring output is reviewed by the compliance team manually and is not automatically filed.

## Testing

`tests/singular/test_large_cash_flag_completeness.sql` verifies that no cash transaction ≥ $10,000 has `is_large_cash_transaction = FALSE`. This test is treated as a P1 — a failure must be escalated to the compliance team immediately, not silently resolved.

## Review

This definition is tied directly to PCMLTFA. Any change to the Act or the FINTRAC guidelines triggers a mandatory review. Next scheduled review: September 2025.
