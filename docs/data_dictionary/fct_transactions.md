# fct_transactions — column reference

Grain: one row per transaction. Source: `raw.core_transactions` via `stg_transactions` and `int_transaction_enriched`.

| Column | Type | Description | PIPEDA | Source field |
|---|---|---|---|---|
| `transaction_key` | VARCHAR | Surrogate key (SHA-256 of transaction_id). | Public | Generated |
| `transaction_id` | VARCHAR | Natural key from FIS Profile core banking system. | Internal | `core_transactions.transaction_id` |
| `account_id` | VARCHAR | Account identifier. One customer may have multiple accounts. | Internal | `core_transactions.account_id` |
| `date_key` | INTEGER | FK to `dim_date.date_key` (YYYYMMDD format). | Public | Derived |
| `customer_key` | VARCHAR | FK to `dim_customer.customer_key` (current record). | Internal | Derived |
| `product_key` | VARCHAR | FK to `dim_product.product_key`. | Public | Derived |
| `branch_key` | VARCHAR | FK to `dim_branch.branch_key`. | Public | Derived |
| `customer_id` | VARCHAR | Natural customer key (denormalized for convenience). | Internal | `core_transactions.customer_id` |
| `product_code` | VARCHAR | Product type code (denormalized). | Public | `core_transactions.product_code` |
| `branch_code` | VARCHAR | Branch code (denormalized). | Public | `core_transactions.branch_code` |
| `transaction_date` | DATE | Date the transaction posted to the account. | Public | `core_transactions.transaction_date` |
| `transaction_month` | DATE | First day of the transaction's calendar month. | Public | Derived |
| `fiscal_year` | INTEGER | Fiscal year (November year-end). | Public | Derived via `fiscal_year` macro |
| `fiscal_quarter` | VARCHAR | Fiscal quarter (Q1–Q4, November year-end). | Public | Derived via `fiscal_quarter` macro |
| `amount_cad` | DECIMAL(18,2) | Transaction amount in CAD. Positive = credit, negative = debit. | Internal | `cents_to_dollars(core_transactions.amount_cents)` |
| `debit_credit_indicator` | VARCHAR | CREDIT or DEBIT. | Internal | Derived from `amount_cad` sign |
| `transaction_type_code` | VARCHAR | Transaction type from core system (CASH_DEP, EFT_IN, etc.). | Internal | `core_transactions.transaction_type` |
| `channel_code` | VARCHAR | Originating channel (BRANCH, ATM, ONLINE, MOBILE, etc.). | Internal | `core_transactions.channel_code` |
| `is_internal_transfer` | BOOLEAN | TRUE if between two accounts of the same customer within the bank. Exclude from volume metrics. | Internal | `core_transactions.is_internal_transfer` |
| `is_large_cash_transaction` | BOOLEAN | TRUE if cash transaction ≥ $10,000 CAD (FINTRAC PCMLTFA s.9(1)). | Internal | Derived in `stg_transactions` |
| `branch_province_code` | VARCHAR | Province code of the originating branch (denormalized). | Public | `stg_branches.province_code` |
| `branch_region` | VARCHAR | Regional grouping of originating branch. | Public | `ref_provinces.region` |
| `product_category` | VARCHAR | High-level product category (denormalized). | Public | `stg_products.product_category` |
| `income_band` | VARCHAR | Customer income band at time of reporting (current, not point-in-time). | Confidential | `dim_customer.income_band` |
| `_loaded_at` | TIMESTAMP_TZ | UTC timestamp of the DE pipeline run that loaded the source row. | Internal | `core_transactions._loaded_at` |

---

# fct_loans — column reference

Grain: one row per loan per month-end snapshot. Source: `raw.loan_originations` + `raw.loan_payments` via `int_loan_performance`.

| Column | Type | Description | PIPEDA | Source field |
|---|---|---|---|---|
| `loan_key` | VARCHAR | Surrogate key for the loan. Consistent across snapshots. | Internal | Generated from `loan_id` |
| `loan_id` | VARCHAR | Natural key from Finastra Fusion loan origination system. | Internal | `loan_originations.loan_id` |
| `snapshot_date_key` | INTEGER | FK to `dim_date.date_key` for the month-end snapshot date. | Public | Derived |
| `snapshot_date` | DATE | Month-end date of this snapshot. | Public | Derived |
| `customer_key` | VARCHAR | FK to `dim_customer.customer_key` (current record). | Internal | Derived |
| `product_key` | VARCHAR | FK to `dim_product.product_key`. | Public | Derived |
| `branch_key` | VARCHAR | FK to `dim_branch.branch_key`. | Public | Derived |
| `regulatory_key` | VARCHAR | FK to `dim_regulatory.regulatory_key`. | Public | Derived |
| `customer_id` | VARCHAR | Natural customer key (denormalized). | Internal | Derived |
| `product_code` | VARCHAR | Loan product code (denormalized). | Public | Derived |
| `origination_date` | DATE | Date the loan was funded. | Internal | `loan_originations.origination_date` |
| `maturity_date` | DATE | Scheduled maturity date. | Internal | `loan_originations.maturity_date` |
| `original_principal_cad` | DECIMAL(18,2) | Loan principal at origination. | Internal | `cents_to_dollars(loan_originations.original_principal_cents)` |
| `outstanding_principal_cad` | DECIMAL(18,2) | Approximate outstanding balance. See model note for methodology. | Internal | Derived |
| `interest_rate_pct` | DECIMAL(8,4) | Annual interest rate as percentage (e.g. 5.25 = 5.25%). | Internal | `loan_originations.interest_rate_bps / 100` |
| `term_months` | INTEGER | Original loan term in months. | Internal | Derived |
| `amortization_months` | INTEGER | Original amortization period in months. | Internal | `loan_originations.amortization_months` |
| `total_payments_received_cad` | DECIMAL(18,2) | Cumulative payments received to date. | Internal | Derived from `stg_loan_payments` |
| `missed_payment_count` | INTEGER | Count of missed scheduled payments to date. | Internal | Derived from `stg_loan_payments` |
| `days_past_due` | INTEGER | Maximum days past due at snapshot date. | Internal | Derived from `stg_loan_payments` |
| `loan_status` | VARCHAR | Derived status (CURRENT, ARREARS_<30, ARREARS_30, ARREARS_60, ARREARS_90+, WRITTEN_OFF, PAID_OFF). | Internal | Derived |
| `ifrs9_stage` | INTEGER | IFRS 9 stage (1, 2, or 3) per `ref_ifrs9_stages` thresholds. | Internal | Derived |
| `ifrs9_stage_name` | VARCHAR | Human-readable stage name (Performing, Underperforming, Non-performing). | Internal | Derived |
| `is_credit_impaired` | BOOLEAN | TRUE for Stage 3 loans (credit-impaired per IFRS 9). | Internal | Derived |
| `ecl_horizon` | VARCHAR | ECL measurement horizon (12-month ECL or Lifetime ECL). | Internal | Derived |
| `months_on_book` | INTEGER | Months since origination at the snapshot date. Used for vintage analysis. | Internal | Derived |
| `_loaded_at` | TIMESTAMP_TZ | UTC timestamp of DE pipeline run. | Internal | Derived |
