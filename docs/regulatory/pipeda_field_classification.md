# PIPEDA field classification

Master list of all columns in the analytical mart layer with their PIPEDA sensitivity classification. This document is reviewed by the CDO's office each quarter and by Legal before any new external data sharing arrangement.

**Classification levels:**
- **Public** — No restrictions. Can be disclosed externally without consent.
- **Internal** — For internal use only. Not shared with clients or third parties without a specific business reason.
- **Confidential** — Restricted to authorized staff. Masked or aggregated in external-facing outputs. Requires a documented purpose for access.
- **Restricted** — Highest sensitivity. Access logged. Masked in all contexts except direct compliance and AML access. Applies to data elements covered by PIPEDA Principle 4 (Limiting Collection) and Principle 7 (Safeguards).

**PIPEDA principles referenced:** Accountability (1), Identifying Purposes (2), Consent (3), Limiting Collection (4), Limiting Use, Disclosure, and Retention (5), Accuracy (6), Safeguards (7), Openness (8), Individual Access (9), Challenging Compliance (10).

Last reviewed: September 2024  
Reviewed by: Analytics team lead, CDO's office  
Next review: March 2025

---

## fct_transactions

| Column | Classification | Justification | Masking applied |
|---|---|---|---|
| `transaction_key` | Internal | Surrogate key; no PII content | No |
| `transaction_id` | Internal | System identifier; no direct PII | No |
| `account_id` | Internal | Links to customer; treat as identifying | No |
| `date_key` | Public | Non-identifying date reference | No |
| `customer_key` | Internal | Surrogate key linked to PII | No |
| `customer_id` | Internal | Directly identifies a customer | No |
| `transaction_date` | Public | Date only; no PII | No |
| `amount_cad` | Internal | Financial data; individual amounts are sensitive | No |
| `debit_credit_indicator` | Internal | Financial data | No |
| `transaction_type_code` | Internal | Activity classification | No |
| `channel_code` | Internal | Activity classification | No |
| `is_internal_transfer` | Internal | Financial data | No |
| `is_large_cash_transaction` | Internal | Compliance flag; access for AML purposes | No |
| `branch_province_code` | Public | Geographic aggregate; not identifying alone | No |
| `branch_region` | Public | Geographic aggregate | No |
| `income_band` | Confidential | Derived financial attribute; PIPEDA Principle 4 | No (band, not raw value) |
| `fiscal_year` | Public | Derived date | No |
| `fiscal_quarter` | Public | Derived date | No |

---

## fct_loans

| Column | Classification | Justification | Masking applied |
|---|---|---|---|
| `loan_key` | Internal | Surrogate key | No |
| `loan_id` | Internal | System identifier | No |
| `customer_id` | Internal | Directly identifies a customer | No |
| `outstanding_principal_cad` | Confidential | Individual loan balance; financial data | No (internal use only) |
| `original_principal_cad` | Confidential | Individual loan amount | No |
| `interest_rate_pct` | Confidential | Individual rate; reveals creditworthiness | No |
| `days_past_due` | Confidential | Credit health indicator | No |
| `loan_status` | Confidential | Credit health indicator | No |
| `ifrs9_stage` | Internal | Classification; not directly identifying | No |
| `is_credit_impaired` | Confidential | Credit health; PIPEDA Principle 5 | No |
| `origination_date` | Internal | Date data; not identifying alone | No |
| `maturity_date` | Internal | Date data | No |
| `months_on_book` | Internal | Derived; not identifying | No |

---

## dim_customer

| Column | Classification | Justification | Masking applied |
|---|---|---|---|
| `customer_key` | Internal | Surrogate key | No |
| `customer_id` | Internal | CRM identifier; directly identifies | No |
| `first_name` | Confidential | Direct PII — PIPEDA Principle 4 | No (internal only) |
| `last_name` | Confidential | Direct PII | No (internal only) |
| `full_name` | Confidential | Direct PII | No (internal only) |
| `email_address` | Confidential | Contact PII — PIPEDA Principle 4 | No (internal only) |
| `phone_area_code` | Confidential | Partial PII; full number not stored | No (already truncated) |
| `date_of_birth` | Confidential | Sensitive PII — PIPEDA Principle 4 | Not shown in standard reports |
| `sin_hash` | Restricted | SIN is the most sensitive PII; only SHA-256 hash stored. Raw SIN is never in any analytical system. | Hash only (original never stored) |
| `street_address` | Confidential | PII address data | No (internal only) |
| `city` | Confidential | PII address component | No |
| `province_code` | Internal | Geographic; not identifying alone | No |
| `postal_code_fsa` | Internal | FSA only (3 chars); not a full postal code | No (already truncated) |
| `income_band` | Confidential | Financial PII; PIPEDA Principle 4 | No (band, not raw value) |
| `credit_score_band` | Confidential | Financial PII; creditworthiness | No (band, not raw value) |
| `relationship_manager_id` | Internal | Employee reference; not customer PII | No |
| `pipeda_classification` | Internal | Classification metadata | No |

---

## dim_branch, dim_product, dim_date, dim_regulatory

All columns in these dimensions are classified **Public** or **Internal**. No Confidential or Restricted data exists in the dimension reference tables. Branch addresses and names are Public. Product names and codes are Public. Date attributes are Public.

---

## Compliance notes

**SIN handling:** The Social Insurance Number is never stored in plaintext in any analytical system. The CRM applies SHA-256 hashing before writing to the raw layer. Analysts who need to match customers against a SIN-based source system must work through the compliance team's secure matching process — not through the DW.

**Data minimization:** The staging model for `crm_customers` stores only the forward sortation area (FSA — first 3 characters) of the postal code, not the full 6-character postal code. This is a deliberate data minimization decision — the FSA is sufficient for geographic analysis and branch assignment, and reduces the precision of location data held in the analytical layer.

**Access logging:** Any query against columns classified Restricted (currently only `sin_hash`) is subject to Snowflake's query history logging. The CDO's office reviews access logs quarterly. This is enforced at the Snowflake role level — the `REPORTER` role cannot query `sin_hash` at all.

**PIPEDA breach procedure:** If a data breach involving Confidential or Restricted data is suspected, notify the Chief Privacy Officer immediately. Do not attempt to investigate using DW access — that access will be logged and could complicate the breach response.
