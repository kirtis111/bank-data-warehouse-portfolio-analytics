# Contributing

## Who contributes to this repo

This repo is maintained by the Data & Analytics team. Data Engineering has read access and reviews any changes to `docs/specifications/`. If you are from DE and need to understand what an analyst spec is asking for, start there.

---

## Branching

All work happens on feature branches off `main`.

```
feature/your-short-description
fix/what-you-are-fixing
analysis/what-you-are-analysing
docs/what-you-are-documenting
```

Examples that are fine: `feature/add-npl-rate-measure`, `fix/scd2-overlap-test`, `analysis/q4-board-deck`, `docs/update-metric-glossary`

Examples that are not: `janes-branch`, `test2`, `final_FINAL`

---

## Naming conventions

### dbt models

Follow the project convention without exception. If you are unsure, look at an existing model in the same layer.

| Layer | Prefix | Materialization | Example |
|---|---|---|---|
| Staging | `stg_` | view | `stg_transactions` |
| Intermediate | `int_` | ephemeral | `int_loan_performance` |
| Mart — fact | `fct_` | table or incremental | `fct_transactions` |
| Mart — dimension | `dim_` | table | `dim_customer` |
| Analysis | none | compiled only | `monthly_portfolio_summary` |

Column names: `snake_case` throughout. Monetary columns end in `_cad` or `_usd`. Date columns end in `_date` (type DATE) or `_at` (type TIMESTAMP). Boolean columns start with `is_` or `has_`.

### SQL style

sqlfluff enforces the basics automatically (dialect: snowflake, keywords uppercase, consistent aliasing). A few things it doesn't catch:

- One CTE per logical step — do not nest subqueries
- Alias every CTE with a meaningful name, not `a`, `b`, `tmp`
- Comment any non-obvious business rule inline with `-- reason:`
- If you're applying a FINTRAC or OSFI rule, cite the guideline reference in a comment

### Seeds

Seed filenames: `ref_` prefix, singular noun, snake_case (`ref_provinces.csv`, not `provinces_lookup.csv`).

Seeds are analyst-maintained. Before updating a seed that feeds a regulatory calculation (anything prefixed with `ref_osfi_` or `ref_fintrac_`), get a review from a second analyst and note the change reason in the PR description.

### Analysis SQL

Files in `analysis/` follow the pattern: `noun_verb.sql`. The noun is the subject (`deposit`, `loan`, `customer`), the verb describes what you're doing (`concentration_by_province`, `vintage_npd_rate`, `stress_test_extract`).

Stakeholder request files include the requester and date context in a header comment block — see existing files in `analysis/stakeholder_requests/` for the pattern.

---

## Pull request checklist

Before opening a PR, make sure:

- [ ] `dbt compile` passes with no errors
- [ ] Any new model has a corresponding entry in the relevant `_schema.yml` with at least a description and `not_null` test on the primary key
- [ ] Any new metric is defined in `docs/data_dictionary/metric_glossary.md`
- [ ] If you changed a metric definition, the decision is logged in `docs/decisions/`
- [ ] Notebook outputs are stripped (`nbstripout --check notebooks/`)
- [ ] No credentials, API keys, or real customer data in any file

### PR description template

```
## What this does
One paragraph. What changed and why.

## Testing
What did you run locally to verify this works?
dbt models: `dbt run --select ...` + `dbt test --select ...`
Analysis SQL: ran in Snowflake dev, results reviewed by...

## Impact
Does this change any existing metric? Does it touch any regulatory output?
If yes, who was consulted?

## Reviewer notes
Anything you want the reviewer to pay particular attention to.
```

---

## Review expectations

- Every PR needs at least one peer review from another analyst before merge
- Reviews should take < 2 business days — if yours is sitting longer, post in `#analytics-engineering`
- If a PR changes a regulatory output (anything that feeds OSFI or FINTRAC), tag the team lead for sign-off
- Nitpick freely, but distinguish between blockers and suggestions: use `[blocker]` or `[nit]` prefixes in review comments

---

## Requesting DE changes

If your work requires infrastructure changes (new source table, DAG schedule change, CI test addition), document it in `docs/specifications/` using the existing files as a template and tag `#data-platform` in Slack. Do not modify files in `airflow/`, `infra/`, or `.github/workflows/` directly — those are DE-owned.

---

## Questions

`#analytics-engineering` in Slack. If it's a question that others would benefit from knowing the answer to, ask there instead of a DM.
