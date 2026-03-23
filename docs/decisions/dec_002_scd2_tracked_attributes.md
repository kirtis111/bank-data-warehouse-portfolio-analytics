# DEC-002 — SCD Type 2 tracked attributes for dim_customer

**Status:** Ratified  
**Date:** September 2023  
**Ratified by:** Analytics team lead, Chief Data Officer's analyst  
**Implemented in:** `dim_customer.sql`, `macros/scd2_upsert.sql`

## Decision

The following attributes are tracked in SCD Type 2 for `dim_customer`. A change to any of these creates a new row and expires the old one:

- `street_address`, `city`, `province_code`, `postal_code_fsa` — address group
- `income_band` — credit risk segmentation
- `credit_score_band` — credit risk segmentation
- `relationship_manager_id` — client relationship

The following attributes are **not** tracked (overwrite in place):

- `email_address`, `phone_area_code` — contact details; no analytical use case requires knowing what email address a customer had two years ago
- `is_deleted` — a deletion flag; tracking its history adds no analytical value

## Rationale

Address history and income band history are required for two purposes: (1) regulatory audit trail — if a customer disputes a transaction from two years ago, we need to know their province at the time for PIPEDA jurisdiction determination; (2) vintage analysis — understanding whether customers in higher income bands were lower risk at origination requires knowing their income band at origination, not their current one.

Credit score band history is valuable for credit risk analysis: tracking how credit scores evolved before and after loan origination informs the PD model.

RM assignment history is useful for relationship performance attribution — if a customer's portfolio deteriorated, was it before or after the RM assignment changed?

## Review

Revisit if a regulatory requirement emerges for tracking additional attributes historically (e.g. if OSFI requires point-in-time income verification records). Next scheduled review: September 2025.
