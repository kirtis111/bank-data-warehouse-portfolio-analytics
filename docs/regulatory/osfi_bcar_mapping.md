# OSFI BCAR mapping

Maps gold-layer columns to OSFI Basel Capital Adequacy Ratio (BCAR) Schedule 1 line items. Used by the analytics team to prepare the credit risk component of the quarterly BCAR filing, which Finance then combines with operational risk and market risk RWA before submission.

**OSFI reference:** Capital Adequacy Requirements (CAR) Guideline, Chapter 4 — Credit Risk, Standardized Approach  
**Filing frequency:** Quarterly, due 30 calendar days after quarter-end  
**Analytics team responsibility:** Credit risk RWA inputs only  
**Finance team responsibility:** Operational risk RWA, market risk RWA, Tier 1 and Tier 2 capital calculation, final ratio computation and filing  

Last updated: October 2024  
Validated against: OSFI CAR Guideline (November 2023 revision)

---

## Column-to-BCAR line mapping

### Schedule 1 — Credit Risk (Standardized Approach)

| BCAR Schedule Line | Line Description | DW Source | Column(s) | Transformation |
|---|---|---|---|---|
| B4L100 | Residential mortgages — insured | `fct_loans` + `dim_product` | `outstanding_principal_cad` where `product_code = 'MORT_INSURED'` | Direct sum; RWA weight = 0% |
| B4L110 | Residential mortgages — conventional | `fct_loans` + `dim_product` | `outstanding_principal_cad` where `product_code = 'MORT_CONV'` | Direct sum; RWA weight = 35% |
| B4L120 | HELOC | `fct_loans` + `dim_product` | `outstanding_principal_cad` where `product_code = 'MORT_HELOC'` | Direct sum; RWA weight = 75% |
| B4L200 | Consumer credit — revolving | `fct_loans` + `dim_product` | `outstanding_principal_cad` where `product_category = 'CREDIT_CARD'` | Direct sum; RWA weight = 75% |
| B4L210 | Consumer credit — other retail | `fct_loans` + `dim_product` | `outstanding_principal_cad` where `product_category IN ('PERSONAL_LOAN', 'LINE_OF_CREDIT')` | Direct sum; RWA weight = 75% |
| B4L220 | Auto finance | `fct_loans` + `dim_product` | `outstanding_principal_cad` where `product_code IN ('AUTO_LOAN', 'AUTO_LEASE')` | Direct sum; RWA weight = 75% |
| B4L300 | SME retail | `fct_loans` + `dim_product` | `outstanding_principal_cad` where `product_code = 'SME_LOC'` | Direct sum; RWA weight = 75% |
| B4L310 | SME corporate | `fct_loans` + `dim_product` | `outstanding_principal_cad` where `product_code = 'SME_TERM'` | Direct sum; RWA weight = 100% |
| B4L400 | Commercial real estate | `fct_loans` + `dim_product` | `outstanding_principal_cad` where `product_code = 'COMM_MORT'` | Direct sum; RWA weight = 100% |
| B4L410 | Other corporate | `fct_loans` + `dim_product` | `outstanding_principal_cad` where `product_code = 'COMM_LOAN'` | Direct sum; RWA weight = 100% |
| B4L500 | Total credit RWA | Derived | Sum of all RWA columns | `sum(outstanding_principal_cad * rwa_weight_pct / 100)` |

---

## Transformation notes

### Gross vs net of allowances

The BCAR Schedule 1 requires exposure **gross of** Allowance for Credit Losses (ACL). Our DW stores `outstanding_principal_cad` which is the gross outstanding balance before ACL. The ACL is calculated and held by Finance in the general ledger; it does not flow through the analytical DW. This means the DW output matches the "before ACL" requirement directly — no adjustment needed.

### Off-balance-sheet items

Credit commitments (undrawn portions of credit card limits and lines of credit) carry an off-balance-sheet RWA treatment per CAR Chapter 4, Table 4. The DW does not currently capture undrawn commitment amounts — only outstanding drawn balances. Finance applies a credit conversion factor (CCF) adjustment to the BCAR filing using GL data. This gap is tracked in Jira DA-602. Until resolved, the DW provides the on-balance-sheet component only.

### Non-performing loan RWA treatment

Under the OSFI standardized approach, loans that are 90+ days past due carry a 150% RWA weight (CAR Chapter 4, para 4.1.31), higher than the standard weight for that asset class. The DW query must apply this override:

```sql
case
    when fl.days_past_due >= 90 and dp.rwa_weight_pct < 150
    then fl.outstanding_principal_cad * 1.50
    else fl.outstanding_principal_cad * coalesce(dp.rwa_weight_pct, 100) / 100
end as rwa_cad
```

This override is implemented in `analyses/regulatory_capital_adequacy.sql` and validated in `notebooks/regulatory/osfi_bcar_validation.ipynb`.

---

## Dependency chain

```
raw.loan_originations
    → stg_loans
        → int_loan_performance
            → fct_loans ─────────┐
                                  ├─→ analyses/regulatory_capital_adequacy.sql
dim_product (from stg_products    │       │
  + ref_osfi_product_weights) ───┘       │
                                          ↓
                              notebooks/regulatory/osfi_bcar_validation.ipynb
                                          │
                                          ↓
                              Finance: BCAR Schedule 1 filing
```

---

## Validation checklist (run before each filing)

- [ ] Confirm snapshot_date matches the quarter-end date Finance is filing for
- [ ] Confirm `ref_osfi_product_weights` seed reflects the current OSFI guideline (check for any guideline revisions since last filing)
- [ ] Run `analyses/regulatory_capital_adequacy.sql` and compare total RWA to prior quarter — document any change > 5%
- [ ] Spot-check 5 individual loans against the OSFI weight table manually
- [ ] Confirm NPL override (150% weight for 90+ DPD loans) is applied
- [ ] Sign off in `notebooks/regulatory/osfi_bcar_validation.ipynb`
- [ ] Send output to Finance with the validation notebook attached
