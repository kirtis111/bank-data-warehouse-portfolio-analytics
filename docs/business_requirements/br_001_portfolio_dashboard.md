# BR-001 — Portfolio analytics Power BI dashboard

**Status:** Delivered  
**Request date:** June 12, 2023  
**Delivery date:** September 4, 2023  
**Requested by:** VP Retail Banking  
**Business owner:** CFO's office  
**Analytics owner:** Analytics team lead  
**Sign-off:** VP Retail Banking ✓, CFO analyst ✓ (September 4, 2023)

---

## Business problem

The monthly management pack was assembled manually in Excel by the Finance team, taking approximately 2 business days per month. Numbers were frequently challenged because different teams pulled the same metrics from different systems with different definitions. Leadership wanted a single live source of truth they could reference at any time, not just on the 3rd business day of the month.

## Use cases

1. CFO and VP Retail Banking want to see current-month transaction volume, active customers, and loan book size without waiting for the monthly Excel pack
2. Regional leads want to see provincial breakdown of deposit flow to identify geographic trends
3. Risk Management wants a live NPL rate they can monitor between formal reporting cycles
4. Analytics team wants a pipeline health view showing whether the data is fresh

## Stakeholders

| Name | Role | Access level |
|---|---|---|
| CFO | Consumer | National view |
| VP Retail Banking | Consumer | National view |
| Ontario Regional Lead | Consumer | Ontario view |
| Western Regional Lead | Consumer | Western view |
| Analytics team | Owner + admin | National view |
| BI Operations | Admin | National view |

## Accepted metric definitions

All metrics use the definitions in `docs/data_dictionary/metric_glossary.md`. During requirements gathering the following definition questions were escalated and resolved:

- **Active customers:** 90-day + loan definition ratified in DEC-001
- **Transaction volume:** Excludes internal transfers and FX revaluations (documented after INV-001)
- **NPL rate:** IFRS 9 Stage 3 basis for internal reporting (DEC-004)

## Acceptance criteria

The dashboard was accepted when it satisfied all of the following, verified by the business owner on September 4, 2023:

- [x] Portfolio Summary page displays Transaction Volume MTD, Active Customers, Loan Book Size, NPL Rate in header KPI cards
- [x] Data is no more than 24 hours stale by 07:30 ET on business days
- [x] Provincial breakdown is available via slicer on all pages
- [x] Row-level security restricts regional leads to their province(s)
- [x] Report can be exported to PDF for inclusion in the management pack
- [x] All metric definitions match `docs/data_dictionary/metric_glossary.md`
- [x] Pipeline Health page shows last successful run timestamp per table

## Out of scope (not delivered)

- Customer-level drill-through (delivered separately in BR-002)
- Automated email distribution of the PDF (raised as a future enhancement with BI Ops)
- Mobile-optimised layout (the report is designed for desktop)

---

# BR-002 — Customer 360 Streamlit app

**Status:** Delivered  
**Request date:** August 3, 2023  
**Delivery date:** November 14, 2023  
**Requested by:** Head of Retail Relationship Management  
**Business owner:** Head of Retail Relationship Management  
**Analytics owner:** Analytics team  
**Sign-off:** Head of Retail Relationship Management ✓, Compliance ✓ (November 14, 2023)

---

## Business problem

Relationship managers (RMs) needed a way to quickly pull up a customer's full financial picture before a client meeting. The existing process required logging into four separate systems (CRM, core banking, loan origination, credit bureau interface) and manually combining information. RMs reported spending 20–30 minutes per client preparation session.

## Use cases

1. RM enters a customer ID before a client meeting and sees their current deposits, open loans, credit score band, and 90-day transaction summary on one screen
2. Compliance officer looks up a flagged customer to review their transaction history and PIPEDA classification
3. Analytics team uses the app to spot-check DW data before a management presentation

## Access and security

- Internal tool only — not accessible outside the corporate network
- Password-gated (shared access code); full SSO is a future enhancement pending IT infrastructure work
- PIPEDA classification banner appears prominently so users are aware of the data sensitivity
- Date of birth and SIN hash are not displayed to any user through the app — compliance access only via direct Snowflake query with logged access

## Acceptance criteria

- [x] Customer lookup by customer ID returns results in < 3 seconds on average
- [x] Current customer record displayed (SCD2 current flag applied)
- [x] Open loans show product, balance, rate, DPD, IFRS 9 stage
- [x] 90-day transaction summary shows counts, deposit total, last activity date
- [x] PIPEDA classification banner visible on every customer view
- [x] App does not display date_of_birth or sin_hash to any user
- [x] "Not found" handled gracefully with a helpful message
- [x] Data quality page accessible to analytics team for monitoring

## PIPEDA considerations

Reviewed by Compliance before delivery. Key decisions:

- Full name: displayed (Confidential — internal use authorised)
- Email: not displayed (no operational need in this app context)
- Income band: displayed as band only, not as a dollar figure (Confidential)
- Credit score band: displayed as band only (Confidential)
- Date of birth: not displayed
- SIN hash: not displayed — the hash has no utility for RMs and displaying it would be inappropriate

These decisions are binding for the current version. Any change to displayed fields requires Compliance sign-off.
