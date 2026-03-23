# Data dictionary

This directory is the authoritative reference for what every column in the analytical mart means, and for what every metric used in any report means.

It is the first place to look when you are: onboarding, debugging a discrepancy, building a new report, or explaining to a stakeholder why two numbers differ.

## Files

| File | What it covers |
|---|---|
| `metric_glossary.md` | All metrics used in reports and analyses — definitions, SQL, known limitations, and "do not confuse with" notes. Start here. |
| `fct_transactions.md` | Column-level reference for `fct_transactions` and `fct_loans`. Includes PIPEDA classification per column. |
| `dim_customer.md` | Column reference for `dim_customer`. Includes the SCD2 pattern explanation and a note on the most common query mistake. |
| `dim_date_product_branch.md` | Column references for `dim_date`, `dim_product`, and `dim_branch`. |

## Maintenance rules

**One definition per metric.** If a metric appears in two reports with two definitions, one of them is wrong. The glossary is the tiebreaker. Get the definitions aligned and document the decision in `docs/decisions/`.

**Definitions are code.** A metric definition that exists only in someone's head or in a slide deck will diverge from the SQL within six months. Write it here, keep it current, make it the reference.

**Every new mart column gets a dictionary entry.** No column ships to production without a description in `_marts_schema.yml` (dbt) and in the relevant file here. This is enforced in PR review.

**Review trigger.** If a regulatory guideline changes (OSFI, FINTRAC, IFRS), review the affected metric definitions for accuracy within one quarter. The `docs/regulatory/` files will also need updating.
