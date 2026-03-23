# DAG specification — bank_dwh_daily

Analyst-authored specification for the daily Airflow DAG. Data Engineering implements and maintains the actual DAG code in the platform repo. This document is the authoritative requirements source — if the implementation diverges from this spec, the spec takes precedence.

**DE owner:** Data Engineering  
**Analytics owner:** Analytics team  
**Last updated:** October 2024  
**Implementation status:** Live in production since January 2024

---

## Schedule

- **Cron:** `0 6 * * 1-5` (06:00 ET, Monday–Friday)
- **Skip on bank holidays:** No — the pipeline should run on bank holidays. Business may not operate but data still needs to be current for the next business day.
- **Manual trigger:** Must be possible via Airflow UI for DE to run ad hoc

## SLA

- **Target completion time:** 07:30 ET (90 minutes from start)
- **Hard SLA:** 09:00 ET — if the pipeline has not completed by 09:00 ET, the on-call analyst should be notified
- **Freshness SLA:** Data in gold tables must be no older than 24 hours by the time the GE checkpoint runs

---

## Task dependencies

```
[extract_transactions]  ─┐
[extract_customers]      ├─→ [load_bronze] ─→ [dbt_staging] ─→ [dbt_intermediate] ─→ [dbt_marts]
[extract_loans]          │                                                                │
[extract_reference]     ─┘                                                               │
                                                                                         ↓
                                                                                   [dbt_tests]
                                                                                         │
                                                                                         ↓
                                                                                   [ge_validate]
                                                                                         │
                                                                                         ↓
                                                                                    [notify_success]
```

All extract tasks run in parallel. `load_bronze` waits for all four. dbt tasks run sequentially (staging before intermediate before marts). `ge_validate` runs after `dbt_tests`.

## Task configuration

| Task | Retries | Retry delay | Timeout |
|---|---|---|---|
| `extract_*` | 3 | 5 minutes | 30 minutes |
| `load_bronze` | 2 | 2 minutes | 45 minutes |
| `dbt_staging` | 1 | 2 minutes | 20 minutes |
| `dbt_intermediate` | 1 | 2 minutes | 10 minutes |
| `dbt_marts` | 1 | 5 minutes | 30 minutes |
| `dbt_tests` | 0 | — | 15 minutes |
| `ge_validate` | 0 | — | 20 minutes |
| `notify_success` | 1 | 1 minute | 5 minutes |

**Note on retries:** `dbt_tests` and `ge_validate` have zero retries intentionally. A failing test should not be retried — it should fail the pipeline and alert. Retrying a test does not fix the underlying data problem.

## Failure handling

**On any task failure:**
1. Send a Slack message to `#data-platform` and `#analytics-engineering` with: DAG name, failed task name, run timestamp, link to Airflow log
2. Send an email to the analytics team lead and the DE on-call contact
3. Do NOT retry the full DAG automatically — wait for human review

**On `dbt_tests` failure specifically:**
- Also send a notification to `#analytics-engineering` with the name of the failing test
- The failing test output should be captured in the task log

**On `ge_validate` failure specifically:**
- Post the expectation suite name and failing expectation to `#data-platform`
- Update the GE validation log table (see control table spec below)

## Control table

DE should maintain a control table at `analytics_prod.marts.ge_validation_log` with the following schema:

```sql
create table if not exists ge_validation_log (
    run_id          varchar,
    run_date        date,
    run_timestamp   timestamp_tz,
    table_name      varchar,
    suite_name      varchar,
    validation_success boolean,
    expectation_type varchar,
    column_name     varchar,
    observed_value  varchar,
    failure_message varchar
);
```

One row per expectation per run. The Streamlit Data Quality page and the Power BI Pipeline Health page read from this table.

## Additional requests

1. **Month-end full-refresh for `fct_loans`:** On the last business day of each calendar month, add a step that runs `dbt run --select fct_loans --full-refresh` after the standard marts run. This ensures the accumulating snapshot is complete for that snapshot date.

2. **dbt docs publish:** A separate weekly DAG (Sundays 02:00 ET) should run `dbt docs generate` and publish the output to the static docs site. This is separate from the daily pipeline.

---

# CI requirements specification

Analyst-authored requirements for the CI pipeline that runs on every PR to `main`. DE implements in GitHub Actions. These requirements ensure that analyst PRs maintain code quality and don't break production.

**Implementation:** `.github/workflows/pr_checks.yml` in the platform repo  
**Trigger:** Every PR targeting the `main` branch of this repo

---

## Required checks (all must pass for merge)

### 1. dbt compile

**Command:** `dbt compile --target staging`  
**Pass condition:** Exit code 0, no compilation errors  
**Failure means:** A model references a non-existent ref(), has a Jinja syntax error, or uses a macro incorrectly

### 2. dbt staging tests

**Command:** `dbt test --select staging --target staging`  
**Pass condition:** All staging layer tests pass  
**Failure means:** A source definition is wrong or staging model produces unexpected values  
**Note:** Run against a real Snowflake staging environment, not mocked data. DE manages the staging Snowflake credentials as CI secrets.

### 3. sqlfluff lint

**Command:** `sqlfluff lint dbt_project/models/ dbt_project/analyses/ dbt_project/tests/ --dialect snowflake --templater dbt`  
**Pass condition:** No L or E severity violations  
**Configuration:** `ci/sqlfluff/.sqlfluff`  
**Rules to enforce:** L010 (keyword case — must be uppercase), L031 (table alias — must be used), L034 (column ordering — wildcard last)  
**Max line length:** 100 characters

### 4. YAML validation

**Command:** `dbt parse` (validates all YAML schema files)  
**Pass condition:** No YAML parse errors  
**Failure means:** A `_schema.yml` or `_sources.yml` file has invalid structure

### 5. Seed schema check

**Command:** `dbt seed --dry-run` (validate seed CSV headers match `_seeds.yml` definitions)  
**Pass condition:** No schema mismatches

---

## What CI does NOT run (by design)

- **mart-layer dbt tests:** Too slow for CI and require full pipeline data. Run manually before merging PRs that change mart models.
- **GE suites:** GE runs post-pipeline in the daily DAG. CI would require a full data load to be meaningful.
- **Python tests for the Streamlit app:** No automated Python test suite exists yet (backlog DA-610).

---

## Environment and secrets

DE manages the following GitHub repository secrets required for CI:

- `SNOWFLAKE_ACCOUNT` — the staging Snowflake account identifier
- `SNOWFLAKE_CI_USER` — a read-only CI service account
- `SNOWFLAKE_CI_PASSWORD` — the CI service account password
- `DBT_USER` — set to `ci` so schemas land in `dbt_ci_*` prefix in staging

The CI service account has the `TRANSFORMER_STAGING` Snowflake role with access to the staging databases only. It has no access to production.
