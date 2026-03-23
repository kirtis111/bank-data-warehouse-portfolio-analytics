# DEC-004 — NPL definition: IFRS 9 vs OSFI 90-DPD

**Status:** Ratified  
**Date:** October 2023  
**Ratified by:** Analytics team lead, Risk Management, Compliance  
**Implemented in:** `int_loan_performance.sql`, `fct_loans.sql`, `docs/data_dictionary/metric_glossary.md`

## Decision

Two definitions of non-performing loans (NPL) are maintained, each used in specific contexts:

**Internal reporting (Power BI, Streamlit, ad hoc analysis):** IFRS 9 Stage 3 (`is_credit_impaired = TRUE`). This aligns with the financial statement presentation and is the definition Finance uses when discussing loan quality.

**OSFI regulatory filings:** 90+ days past due (`days_past_due >= 90`). OSFI's NPL definition in the Capital Adequacy Requirements Guideline and the BCAR schedule explicitly uses the 90-DPD threshold, not the IFRS 9 stage classification.

In practice the two definitions produce very similar numbers (within ~0.02%) because IFRS 9 Stage 3 is triggered at 90 DPD for most products. Minor differences arise from: (1) loans that are credit-impaired by assessment rather than DPD alone (rare); (2) loans that are 90+ DPD but have been restructured and reclassified (uncommon in the retail portfolio).

## Implementation

`fct_loans.sql` includes both `is_credit_impaired` (IFRS 9 basis) and `days_past_due` (OSFI basis) so either definition can be applied without model changes. The BCAR validation notebook (`notebooks/regulatory/osfi_bcar_validation.ipynb`) uses the `days_past_due >= 90` filter explicitly.

## Communication

When presenting NPL rates externally (e.g. to OSFI, in the annual report), use the OSFI definition and label it "90+ DPD." When presenting internally to Finance and leadership, use the IFRS 9 definition and label it "Stage 3 / credit-impaired." The numbers are close enough that the distinction rarely matters, but labelling correctly prevents confusion during external reviews.

