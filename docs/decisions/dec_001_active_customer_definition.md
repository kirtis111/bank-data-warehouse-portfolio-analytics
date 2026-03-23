# DEC-001 — Active customer definition

**Status:** Ratified  
**Date:** July 19, 2024  
**Initiated by:** Analytics team (in response to INV-002)  
**Ratified by:** VP Retail Banking, CFO analyst, Analytics team lead  
**Implemented in:** `int_customer_balances.sql`, Power BI measure "Active Customers", `docs/data_dictionary/metric_glossary.md`

---

## Background

In July 2024 four separate reports were showing four different "active customer" counts for the same period, ranging from 1.59M to 2.10M. The CFO asked for a single agreed definition at an executive meeting. No one in the room had a confident answer.

Investigation notebook: `notebooks/investigations/inv_002_active_customer_definition.ipynb`

---

## Options considered

**Option A: Transaction in last 30 days** (was the Power BI definition)
- Count at June 30, 2024: 1,621,445
- Pro: Simple, easily reproducible
- Con: Penalizes infrequent but genuinely active customers (e.g. someone who pays a monthly bill); produces a different number every day of the month

**Option B: Open account with non-zero balance** (CRM definition)
- Count at June 30, 2024: 1,847,302
- Pro: Simple; aligns with how branch staff think about customers
- Con: Includes customers who opened an account and never used it; includes dormant accounts

**Option C: Any customer relationship** (Finance definition)
- Count at June 30, 2024: 2,103,881
- Pro: Most inclusive; no ambiguity about what "active" means
- Con: Includes customers whose only interaction was a fully repaid loan from 2014; misleading for engagement reporting

**Option D: Transaction in last 90 days OR active loan** (proposed at the July 15 meeting)
- Count at June 30, 2024: 1,683,990
- Pro: Captures truly engaged customers; stable over time (90-day window smooths day-of-month variation); includes loan-only customers who don't transact frequently
- Con: Slightly more complex to compute; requires joining two fact tables

**Option E: In-branch transaction in last 90 days** (Branch Operations scorecard definition)
- Count at June 30, 2024: 1,589,204
- Not a candidate for the enterprise definition — too narrow for customers who primarily bank digitally

---

## Decision

**Option D: At least one non-internal transaction in the trailing 90 calendar days, OR has at least one active loan as of the reporting date.**

Rationale from the July 15 meeting:
- The 90-day window is long enough that the number is stable day-to-day, making month-over-month comparisons meaningful
- Including loan customers recognizes that a customer with an active mortgage is meaningfully engaged with the bank even if they don't log in every month
- It is more conservative than the Finance definition, which is appropriate for engagement reporting (we don't want to claim a dormant account is an active customer)

---

## Impact

- Power BI report "Active Customers" measure updated from 30-day to 90-day window (July 19, 2024). The measure does not yet include the loan component due to a DAX composite model constraint — see `reporting/powerbi/dax_measures.md` backlog item.
- Branch Operations scorecard retains its own definition but the owner (Operations team) was notified to add a note to their report clarifying it is a subset of the enterprise definition.
- Finance retains its "any customer relationship" definition for its own purposes. It is now explicitly labelled "Total customer relationships" in Finance materials to distinguish it.
- The CRM dashboard definition ("open account") was not changed — CRM team manages their own metrics.

---

## Review

This definition will be reviewed annually in July. If the business strategy shifts significantly (e.g. a major push into digital-only accounts or a change in the loan portfolio mix), reconsider whether the 90-day window and loan component remain appropriate.

Next review: July 2025. Owner: Analytics team lead.
