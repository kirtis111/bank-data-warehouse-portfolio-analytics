# Metric glossary

Single source of truth for all analytical metrics used in reports, dashboards, and analyses. Every metric has exactly one definition. If a report uses a different definition, it must document the deviation here or in the relevant business requirements document.

**How to use this glossary:** When building a new report, look up the metric here before writing SQL. If the metric you need is not here, define it, get sign-off from the analytics lead, and add it. Do not invent a private definition in your report.

**How to change a definition:** Changes to established metrics (marked with a review date) require a PR, a review from the analytics lead, and an entry in `docs/decisions/`. If the metric feeds a regulatory output, compliance team sign-off is also required.

Last updated: November 2024

---

## Active customer

**Definition:** A customer who has made at least one non-internal transaction in the trailing 90 calendar days, OR who has at least one active loan as of the reporting date.

**SQL:**
```sql
count(distinct customer_id) from fct_transactions
where transaction_date >= current_date() - 90
  and is_internal_transfer = false

union (distinct)

count(distinct customer_id) from fct_loans
where snapshot_date = [report_date]
  and loan_status not in ('PAID_OFF', 'WRITTEN_OFF')
```

**Source model:** `fct_transactions`, `fct_loans`

**Decision document:** `docs/decisions/dec_001_active_customer_definition.md`

**Ratified:** July 2024

**Known limitation:** The Power BI measure currently implements only the 90-day transaction component due to a composite model constraint. The loan component adds ~3–5%. See the DAX measures document for the backlog item.

**Do not confuse with:** "Account holder" (anyone with an open account, regardless of activity — this is a higher number and is the Finance definition). "CRM contact" (anyone in the CRM including prospects — much higher).

---

## Transaction volume

**Definition:** Sum of the absolute value of all non-internal transaction amounts for a given period. Includes both debits and credits. Excludes internal transfers between accounts of the same customer. Excludes FX revaluation journal entries.

**SQL:**
```sql
sum(abs(amount_cad))
from fct_transactions
where is_internal_transfer = false
```

**Unit:** Canadian dollars

**Source model:** `fct_transactions`

**Do not confuse with:** "Finance total GL movements" — Finance's version includes FX revaluations. See `notebooks/investigations/inv_001_q3_revenue_discrepancy.ipynb` for the full reconciliation. The gap between the two definitions is documented as approximately $110M per quarter for the current portfolio size.

---

## Net deposit flow

**Definition:** Sum of signed transaction amounts for deposit products only. Positive = net inflow. Negative = net outflow.

**SQL:**
```sql
sum(amount_cad)
from fct_transactions
where is_deposit_product = true
  and is_internal_transfer = false
```

**Unit:** Canadian dollars (signed)

**Source model:** `fct_transactions`

---

## Loan book size

**Definition:** Sum of outstanding principal across all active loans at a given snapshot date. Excludes paid-off and written-off loans.

**SQL:**
```sql
sum(outstanding_principal_cad)
from fct_loans
where snapshot_date = [snapshot_date]
  and loan_status not in ('PAID_OFF', 'WRITTEN_OFF')
```

**Unit:** Canadian dollars

**Source model:** `fct_loans`

**Note:** Outstanding principal is an approximation derived from cumulative payments. For exact balances, use the balance_snapshots source when available (DA-398).

---

## NPL rate (non-performing loan rate)

**Definition:** Outstanding principal of IFRS 9 Stage 3 (credit-impaired) loans, divided by total outstanding principal of active loans. Expressed as a percentage.

**SQL:**
```sql
div0(
    sum(case when is_credit_impaired then outstanding_principal_cad end),
    sum(outstanding_principal_cad)
) * 100
from fct_loans
where snapshot_date = [snapshot_date]
  and loan_status not in ('PAID_OFF', 'WRITTEN_OFF')
```

**Unit:** Percentage (e.g. 1.23 means 1.23%)

**Source model:** `fct_loans`

**Decision document:** `docs/decisions/dec_004_npd_definition.md`

**OSFI distinction:** OSFI uses a 90-DPD definition for NPL classification in regulatory filings. Our internal NPL rate uses IFRS 9 Stage 3 (also 90+ DPD, but with some differences in how credit-impaired is determined). The two measures are very close but not identical. Regulatory filings use the OSFI definition explicitly.

---

## Fiscal year / Fiscal quarter

**Definition:** The bank's fiscal year ends in November. Dates in November and December belong to the following fiscal year (e.g. November 1, 2024 = FY2025 Q1).

**Fiscal quarter mapping (Nov year-end):**
- Q1: December, January, February
- Q2: March, April, May
- Q3: June, July, August
- Q4: September, October, November

**Source:** `dim_date.fiscal_year`, `dim_date.fiscal_quarter`

**Decision document:** `docs/decisions/dec_003_fiscal_year_convention.md`

**Warning:** Finance uses the same fiscal year convention but sometimes labels quarters differently in presentation materials. Confirm the quarter label with Finance before using "Q3" or similar labels in a shared report.

---

## Days past due (DPD)

**Definition:** The number of calendar days elapsed since the most recent missed or partially missed scheduled payment. Zero for loans that are current on payments.

**Source:** `fct_loans.days_past_due` (derived in `int_loan_performance.sql`)

**Note:** DPD is calculated relative to the date the dbt model runs, not the snapshot date. For historical snapshot analysis, use the DPD recorded at each snapshot rather than recalculating.

---

## IFRS 9 stage

**Definition:** Expected credit loss (ECL) staging classification per IFRS 9:

| Stage | Name | DPD threshold | ECL horizon |
|---|---|---|---|
| 1 | Performing | 0–29 DPD | 12-month ECL |
| 2 | Underperforming | 30–89 DPD | Lifetime ECL |
| 3 | Non-performing | 90+ DPD | Lifetime ECL |

**Source:** `fct_loans.ifrs9_stage`, thresholds from `ref_ifrs9_stages` seed

**Decision document:** `docs/decisions/dec_004_npd_definition.md`

---

## Large cash transaction

**Definition:** A cash transaction (type CASH_DEP or CASH_WD) with an absolute value of $10,000 CAD or more. Required to be reported to FINTRAC per PCMLTFA s.9(1).

**Source:** `fct_transactions.is_large_cash_transaction`

**Regulatory reference:** `docs/regulatory/fintrac_large_cash_procedure.md`

**Important:** This flag identifies transactions that must be reported. It is set in the staging model and tested by `tests/singular/test_large_cash_flag_completeness.sql`. Do not filter this field out of any analytical query without understanding the compliance implications.

---

## Risk-weighted assets (RWA)

**Definition:** Loan exposure at default (EAD) multiplied by the applicable Basel III risk weight. Used as the denominator input for capital adequacy ratio calculations.

**SQL:**
```sql
outstanding_principal_cad * rwa_weight_pct / 100
```

**RWA weights source:** `ref_osfi_product_weights` seed, per OSFI CAR Guideline Chapter 4

**Source model:** `dim_product.rwa_weight_pct`, applied in `analyses/regulatory_capital_adequacy.sql`

---

## Deposit beta

**Definition:** The proportion of a Bank of Canada overnight rate change that passes through to deposit rates. Beta = 0 means deposit rates are fully sticky; beta = 1 means full pass-through.

**Current estimates (internal proxies — not filed values):**
- Chequing accounts: 0.15
- Savings accounts: 0.35
- GIC/term deposits: 0.85

**Source:** `analysis/deposit_analytics/deposit_beta_estimation.sql` (behavioural proxy)

**Note:** These are approximations based on deposit volume behaviour. Finance uses an econometric regression model for NII sensitivity filings. Use the beta estimates in this glossary for board-level directional reporting only.

---

## PIPEDA sensitivity levels

| Level | Definition | Examples |
|---|---|---|
| Public | No restrictions on disclosure | Province code, branch name, product name |
| Internal | For internal use only, no client exposure | Transaction amounts, loan balances |
| Confidential | Restricted to authorized staff; masked in some contexts | Name, address, email, income, credit score |
| Restricted | Highest sensitivity; access logged; masked in all non-compliance contexts | SIN (stored as hash only), date of birth |

**Source:** `ref_pipeda_classification` seed, reviewed by CDO's office

**Regulatory reference:** `docs/regulatory/pipeda_field_classification.md`
