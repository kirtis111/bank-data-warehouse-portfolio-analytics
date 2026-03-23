# FINTRAC large cash transaction reporting procedure

End-to-end procedure for generating and filing Large Cash Transaction Reports (LCTRs) from the data warehouse. Read this before running the FINTRAC prep query for the first time.

**Regulatory basis:** Proceeds of Crime (Money Laundering) and Terrorist Financing Act (PCMLTFA), s.9(1)  
**FINTRAC guideline:** Large Cash Transaction Report — Guideline 7 (revised 2023)  
**Filing deadline:** Within 15 calendar days of the transaction date  
**Filing method:** FINTRAC secure portal (F2R system)  
**Compliance team contact:** AML Compliance, `#aml-compliance` in Slack  

---

## What must be reported

A Large Cash Transaction Report (LCTR) must be filed for every cash transaction where:

1. The transaction type is physical cash (CASH_DEP or CASH_WD in the DW)
2. The amount is $10,000 CAD or more in a single transaction

**Not subject to LCTR:**
- EFT, wire, or interbank transfers of any amount (even if > $10,000)
- Internal transfers between customer accounts
- Cheque deposits (non-cash)
- Debit card transactions

**Structuring:** Multiple related sub-threshold cash transactions within 24 hours that together total $10,000 or more are also reportable. The DW `fintrac_lar_prep.sql` analysis flags these as "structuring candidates" in a separate output section. These require human review — they are not automatically filed as LCTRs.

---

## Monthly filing procedure

This procedure is run monthly by the analytics team in coordination with AML compliance. All LCTRs for transactions in the prior calendar month must be filed within 15 days of month-end.

### Step 1 — Run the FINTRAC prep query

```bash
# In the dbt project directory
dbt compile --select fintrac_lar_prep \
  --vars '{"lar_start_date": "YYYY-MM-01", "lar_end_date": "YYYY-MM-31"}'
```

Copy the compiled SQL from `target/compiled/` into a Snowflake worksheet and run it. The query produces two result sets:
- **LCTR list:** All transactions requiring a report
- **Structuring candidates:** Sub-threshold transactions requiring AML review

Export both to CSV.

### Step 2 — Validate the output

Before sending to compliance, verify:

- [ ] Check `has_same_day_structuring_pattern` column — any TRUE rows need the structuring candidates section reviewed first
- [ ] Spot-check 5 random rows: verify `transaction_type_code` is CASH_DEP or CASH_WD, `amount_cad` ≥ $10,000
- [ ] Confirm no EFT or WIRE transaction types appear in the output
- [ ] Confirm the `extracted_by` field shows your Snowflake username (audit trail requirement)
- [ ] Run `tests/singular/test_large_cash_flag_completeness.sql` directly in Snowflake as a final completeness check

### Step 3 — Send to AML compliance

Email the LCTR CSV and structuring candidates CSV to the AML Compliance team at the address in the compliance team's Confluence page. Subject line: `FINTRAC LCTR — [Month] [Year] — [your name]`.

Include:
- Total LCTR count
- Total LCTR volume in CAD
- Structuring candidate count (if any)
- The date you ran the query and the Snowflake environment (always PROD)

### Step 4 — Compliance review and filing

AML Compliance reviews the output, fills in any FINTRAC form fields not in the DW (e.g. occupation, purpose of transaction), and files directly in F2R. They will confirm filing via email within 5 business days.

### Step 5 — Archive

Save a copy of the LCTR CSV and the confirmation email in SharePoint: `Compliance > FINTRAC > LCTR > [YYYY-MM]`. Retention requirement: 5 years per PCMLTFA s.24.

---

## Exempt entities

Certain entities are exempt from the LCTR requirement per PCMLTFA s.62. Exempt entities include federally regulated financial institutions, provincial governments, and certain Crown corporations. If a large cash transaction involves an exempt counterparty, it does not need to be reported.

The DW does not currently have exempt entity flags. AML Compliance maintains an exempt entity list separately and filters the LCTR output before filing. This is a known gap tracked in Jira DA-601.

---

## If a transaction is missed

If a reportable transaction is discovered after the 15-day window has passed, file a voluntary disclosure with FINTRAC immediately and notify Legal. Do not attempt to suppress or back-date the report. FINTRAC treats late filings more favourably than non-filings.

Contact: AML Compliance lead and Legal at the same time.
