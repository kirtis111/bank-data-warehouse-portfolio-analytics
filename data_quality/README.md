# Data quality

Great Expectations suites for the gold layer. Analysts write and maintain the expectation suites here. Data Engineering runs them via the daily Airflow checkpoint after each dbt pipeline run.

---

## What lives here

`expectations/` — one JSON suite per mart table. Each suite defines what "good data" looks like for that table: row count ranges, null checks, value set constraints, distribution checks. Written by analysts, reviewed semi-annually.

`data_quality_slas.md` — the business justification and review history for each threshold. Read this before changing a threshold value — the reasoning matters as much as the number.

## What does NOT live here

- The GE `great_expectations.yml` project config (owned by DE — lives in the platform repo)
- The checkpoint YAML files (DE-owned)
- The data docs HTML output (published to `https://ge-docs.internal.bank.ca` by DE after each run)

---

## Running suites locally

You'll need GE installed (`pip install great-expectations==0.18.19`) and Snowflake credentials in your `.env`.

```bash
# From the repo root
great_expectations checkpoint run ci_checkpoint    # fast — dims only
great_expectations checkpoint run daily_gold_checkpoint  # full suite — slower
```

The `ci_checkpoint` runs in the CI pipeline on every PR (DE-configured). It covers `dim_date` and `dim_branch` only because they don't require a live Snowflake query to the fact tables — they're validated against the compiled dbt output.

---

## Adding a new expectation

1. Open the relevant suite JSON in `expectations/`
2. Add your expectation block following the existing format
3. Add an entry in `data_quality_slas.md` documenting the threshold and justification
4. Run the suite locally to confirm it passes on current data
5. Submit a PR — DE will pick up the updated suite file on the next checkpoint deployment

Common expectation types:

```json
{ "expectation_type": "expect_column_values_to_not_be_null", "kwargs": { "column": "column_name" } }
{ "expectation_type": "expect_column_values_to_be_unique", "kwargs": { "column": "column_name" } }
{ "expectation_type": "expect_column_values_to_be_in_set", "kwargs": { "column": "col", "value_set": ["A", "B"] } }
{ "expectation_type": "expect_column_values_to_be_between", "kwargs": { "column": "col", "min_value": 0, "max_value": 100 } }
{ "expectation_type": "expect_table_row_count_to_be_between", "kwargs": { "min_value": 1000, "max_value": null } }
```

## Changing an existing threshold

1. Update the JSON
2. Update `data_quality_slas.md` — add a row to the change log at the bottom with date, old value, new value, and reason
3. If the threshold change affects a regulatory output (FINTRAC flags, OSFI inputs), notify the compliance team before merging
4. Submit a PR

Threshold changes get extra scrutiny in PR review. A lower minimum row count, for example, might be masking a real data quality problem rather than reflecting a genuine business change.

---

## When a suite fails in production

Follow `docs/runbooks/runbook_data_freshness_alert.md`. The short version:

1. Check whether it's a data issue (Snowflake query returns wrong results) or a pipeline issue (dbt model didn't run)
2. If data issue: investigate with a notebook, document in `notebooks/investigations/`
3. If pipeline issue: notify DE via `#data-platform`
4. Do not change the expectation threshold to make a failure go away — that's suppressing a signal, not fixing a problem
