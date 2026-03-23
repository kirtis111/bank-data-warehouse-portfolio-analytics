# BR-003 — Loan performance tracking (fct_loans + loan portfolio page)

**Status:** Delivered  
**Request date:** July 20, 2023  
**Delivery date:** October 10, 2023  
**Requested by:** Chief Risk Officer  
**Analytics owner:** Analytics team  
**Sign-off:** CRO ✓, Compliance ✓ (October 10, 2023)

---

## Business problem

Risk Management had no automated way to track loan performance at the portfolio level between formal quarterly filings. They were manually pulling loan data from the origination system monthly, which was error-prone and inconsistent with what Finance reported.

## Key requirements

1. Monthly snapshot of outstanding principal, DPD distribution, and IFRS 9 stage for all active loans
2. Vintage analysis capability — track each origination cohort's NPL rate over time
3. NPL rate trend visible across the past 8 quarter-end snapshots
4. Product-level and province-level breakdown

## Metric definitions agreed

- **NPL rate:** IFRS 9 Stage 3 for internal reporting; 90+ DPD for OSFI filings (DEC-004)
- **Outstanding principal:** Cumulative payment approach (approximation) — Finance acknowledged this is a proxy pending the balance_snapshots source (DA-398)
- **Active loan:** loan_status not in ('PAID_OFF', 'WRITTEN_OFF')

## Acceptance criteria

- [x] `fct_loans` populates on month-end runs with one row per active loan per snapshot
- [x] IFRS 9 stage derived from DPD using `ref_ifrs9_stages` seed thresholds
- [x] Vintage analysis query (`analyses/loan_vintage_analysis.sql`) produces cohort × months-on-book output
- [x] Power BI Loan Portfolio page shows NPL rate trend (8 quarters), product mix, stage breakdown
- [x] Watch list candidates query (`analysis/credit_risk/watch_list_candidates.sql`) flags deteriorating loans

---

# BR-004 — Regulatory data mart

**Status:** Delivered  
**Request date:** September 5, 2023  
**Delivery date:** December 1, 2023  
**Requested by:** Regulatory Affairs (on behalf of Finance)  
**Analytics owner:** Analytics team  
**Sign-off:** Regulatory Affairs ✓, Finance ✓, Legal (PIPEDA review) ✓ (December 1, 2023)

---

## Business problem

The quarterly BCAR credit risk RWA calculation was done manually in a spreadsheet by a Finance analyst using a pivot of the loan origination system export. This was time-consuming, difficult to audit, and not traceable back to the DW. Regulatory Affairs wanted the RWA inputs to come from the same DW that feeds all other management reporting — one source of truth.

## Key requirements

1. `dim_regulatory` maps products to OSFI CAR Chapter 4 risk weights
2. `analyses/regulatory_capital_adequacy.sql` produces BCAR Schedule 1 inputs
3. Validation notebook documents and signs off the quarterly calculation
4. OSFI mapping document (`docs/regulatory/osfi_bcar_mapping.md`) provides the human-readable audit trail

## Acceptance criteria

- [x] `ref_osfi_product_weights` seed contains all product types with correct CAR Chapter 4 weights, reviewed by Regulatory Affairs
- [x] `dim_regulatory` joins products to OSFI line items and CDIC categories
- [x] `analyses/regulatory_capital_adequacy.sql` produces EAD and RWA by BCAR Schedule 1 segment
- [x] NPL 150% RWA override applied for 90+ DPD loans per CAR para 4.1.31
- [x] Quarterly submission checklist documented in `docs/regulatory/quarterly_submission_checklist.md`
- [x] OSFI BCAR mapping document reviewed and signed by Regulatory Affairs

---

# BR-template — Business requirements template

Use this template for all new analytical deliverables. A completed BR document is required before development begins for any deliverable that: (a) will be used in management reporting, (b) involves regulatory data, or (c) requires compliance review.

Fill in all sections. If a section is not applicable, write "N/A" with a brief explanation — do not leave sections blank.

---

**Status:** Draft / In Review / Approved / Delivered  
**Request date:**  
**Target delivery date:**  
**Requested by:**  
**Business owner:**  
**Analytics owner:**  
**Sign-off required from:**

---

## Business problem

Describe the problem or opportunity in business terms. What is the user currently doing manually? What decision is this analysis informing? What happens if this is not built?

## Use cases

List specific use cases — who will use this, in what context, to answer what question.

## Stakeholders

| Name | Role | Access level |
|---|---|---|
| | | |

## Metric definitions

List all metrics this deliverable will surface. For each metric, confirm it is in `docs/data_dictionary/metric_glossary.md` or document the definition here and flag it for glossary addition.

## PIPEDA considerations

List any Confidential or Restricted fields that will be displayed or processed. Document the access decision for each field. Get Compliance sign-off if Restricted fields are involved.

## Acceptance criteria

Checkbox list. The deliverable is not considered done until all boxes are checked by the business owner.

- [ ] 
- [ ] 

## Out of scope

List anything that was explicitly discussed and decided not to include in this version.

## Open questions

Date-stamped list of unresolved questions. Close each before sign-off.

| Date | Question | Resolved by | Resolution |
|---|---|---|---|
| | | | |
