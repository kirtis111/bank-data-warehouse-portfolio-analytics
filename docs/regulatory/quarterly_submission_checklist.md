# Quarterly OSFI submission checklist

Step-by-step checklist for preparing and delivering the credit risk component of the quarterly OSFI BCAR filing. Finance handles the final submission — analytics delivers the credit risk inputs by the internal deadline.

**Filing frequency:** Quarterly  
**OSFI external deadline:** 30 calendar days after quarter-end  
**Internal deadline (analytics → Finance):** T+8 business days after quarter-end  
**Owner:** Analytics team  
**Finance contact:** Financial Reporting lead  
**Compliance contact:** Regulatory Affairs  

---

## Timeline

| Day | Task | Owner |
|---|---|---|
| T+1 | Confirm month-end snapshot has loaded in `fct_loans` | Analytics |
| T+2 | Run BCAR validation notebook; check QoQ movement | Analytics |
| T+3 | Resolve any validation failures or unusual movements | Analytics + DE |
| T+4 | Second analyst spot-checks 5 individual loans | Analytics |
| T+5 | Compliance sign-off on BCAR inputs | Compliance |
| T+6 | Deliver inputs to Finance with validation notebook | Analytics |
| T+8 | Buffer for Finance questions and revisions | Analytics on standby |
| T+30 | OSFI filing deadline (Finance responsibility) | Finance |

---

## Pre-work (before T+1)

- [ ] Confirm the quarter-end date with Finance — this is usually the last calendar day of the fiscal quarter but confirm if it falls on a weekend or holiday
- [ ] Confirm the `fct_loans` snapshot for the quarter-end date exists: `select max(snapshot_date) from analytics_prod.marts.fct_loans`
- [ ] If the snapshot is missing, escalate to DE immediately — they need to run the pipeline for that date manually

---

## T+2 — Run BCAR validation

- [ ] Open `notebooks/regulatory/osfi_bcar_validation.ipynb`
- [ ] Update `SNAPSHOT_DATE` to the quarter-end date
- [ ] Update `PRIOR_QUARTER` to the prior quarter-end date
- [ ] Run all cells in order
- [ ] Review all assertion results — all must pass (green)
- [ ] Review QoQ movement table — document any change > 5% with an explanation
- [ ] Check that the NPL 150% RWA override is applied for 90+ DPD loans
- [ ] Check the insured mortgage (MORT_INSURED) 0% weight spot check passes
- [ ] Save the notebook with outputs (do not strip outputs for this regulatory notebook)

---

## T+3 — Resolve failures

If any validation assertion failed:

- [ ] Determine whether it is a data issue (model bug, late-arriving loan data) or an expectation issue (threshold needs updating)
- [ ] Data issues: raise with DE, re-run after fix, do not proceed to compliance sign-off until clean
- [ ] Expectation issues: document the reason, get analytics lead sign-off before changing the threshold
- [ ] Document all failures and resolutions in the notebook before sign-off

---

## T+4 — Second analyst spot-check

A second analyst independently verifies 5 individual loans from the BCAR output against the OSFI guideline:

- [ ] Pick one loan from each major asset class (insured mortgage, conventional mortgage, credit card, personal loan, commercial)
- [ ] For each: confirm the `outstanding_principal_cad` matches the origination system (check FIS Profile or Finastra for one record each)
- [ ] For each: confirm the `rwa_weight_pct` matches the CAR Guideline Chapter 4 table for that asset class
- [ ] For each: confirm the `rwa_cad = outstanding_principal_cad × rwa_weight_pct / 100` (or 150% if 90+ DPD)
- [ ] Record spot-check results in the sign-off table at the end of the validation notebook
- [ ] Second analyst signs the notebook

---

## T+5 — Compliance sign-off

- [ ] Send the completed validation notebook to Regulatory Affairs
- [ ] Regulatory Affairs reviews and signs the notebook sign-off table
- [ ] If Regulatory Affairs has questions, resolve before proceeding

---

## T+6 — Deliver to Finance

- [ ] Export the final BCAR inputs from `analyses/regulatory_capital_adequacy.sql` to Excel
- [ ] Attach the signed validation notebook PDF
- [ ] Email to Financial Reporting with subject: `BCAR Credit Risk Inputs — [Quarter] [Fiscal Year]`
- [ ] CC: Analytics team lead, Regulatory Affairs

Email body must include:
- Total EAD by asset class (top-line table from the query output)
- Total credit RWA
- QoQ RWA change and brief explanation
- Confirmation that the validation notebook passed and was signed off

---

## T+8 — Finance review period

- [ ] Be available to answer Finance questions about specific line items or calculation methodology
- [ ] If Finance requests a restatement of any line item, document the reason and re-run
- [ ] All revisions must go through the same spot-check and sign-off process before re-delivery

---

## Post-filing

- [ ] Archive the signed validation notebook and final inputs in SharePoint: `Compliance > OSFI > BCAR > [YYYY-QN]`
- [ ] Update the filing log in the Regulatory Affairs Confluence page
- [ ] Note any issues from this cycle in the "lessons learned" section at the bottom of the validation notebook for the next quarter

---

## Emergency contacts

If a critical data issue is discovered after the inputs have been delivered to Finance and before the OSFI filing deadline:

1. Notify Finance and Regulatory Affairs immediately — do not wait
2. Determine the magnitude of the correction
3. If immaterial (< 0.5% of total RWA): note in the filing and proceed
4. If material: Finance and Legal determine whether an amended filing is required
5. Document everything — OSFI may ask for the correction trail

The analytics team does not make this materiality call. That is a Finance and Legal decision.
