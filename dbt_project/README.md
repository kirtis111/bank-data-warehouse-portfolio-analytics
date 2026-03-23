# dbt project — bank_portfolio_analytics

This is the dbt project for the retail banking analytical layer. It transforms raw Snowflake source tables (owned and loaded by Data Engineering) into a dimensional mart that feeds Power BI, the Streamlit Customer 360 app, and regulatory reporting.

---

## Running locally

```bash
# From the dbt_project/ directory
dbt deps                          # install packages (first time and after packages.yml changes)
dbt compile                       # check for syntax errors without running anything
dbt run --select staging          # run all staging models
dbt run --select marts            # run all mart models
dbt run                           # run everything
dbt test --select staging         # test staging models only
dbt test                          # run all tests
```

Most of the time you are working on a single model:

```bash
# Run one model and all models downstream of it
dbt run --select stg_transactions+

# Run one model and all its upstream dependencies
dbt run --select +dim_customer

# Run a specific model and its direct parents (one level up)
dbt run --select dim_customer --select 1+dim_customer
```

### Incremental models

`fct_transactions` and `fct_loans` are incremental. During development, use `--full-refresh` to rebuild from scratch:

```bash
dbt run --select fct_transactions --full-refresh
```

Do not run `--full-refresh` on prod — that is the pipeline's job and it is slow. If prod needs a full refresh, raise it with DE.

---

## Layer structure

### Staging (`models/staging/`)

One model per source system. Always views. Their job is narrow: cast types correctly, rename columns to project-standard snake_case, apply the `cents_to_dollars` macro to any integer cent fields, and generate surrogate keys.

No business logic here. If you are tempted to put a CASE statement in a staging model that encodes a business rule, it belongs in intermediate instead.

Source definitions live in `_stg_sources.yml`. Freshness checks run as part of the daily pipeline — if a source has not been loaded in 25 hours, you get a Slack warning. At 49 hours you get an error and the downstream dbt run is blocked.

### Intermediate (`models/intermediate/`)

Ephemeral models — dbt compiles them inline and they are never visible as Snowflake objects. This layer is where complex joins, business rule logic, and derived columns live before they reach the mart.

If a mart model is getting complex, the answer is almost always to push the complexity into an intermediate model.

### Marts (`models/marts/`)

The gold layer. Star schema: two fact tables (`fct_transactions`, `fct_loans`) and five dimensions (`dim_customer`, `dim_product`, `dim_date`, `dim_branch`, `dim_regulatory`). These are the tables that Power BI, Streamlit, and analysis SQL connect to.

`dim_customer` is SCD Type 2. See `macros/scd2_upsert.sql` for how the merge is handled. When querying the current state of a customer, always filter on `dbt_is_current = TRUE` or use `int_customer_current` as your source. Never join on `customer_id` directly to `dim_customer` without the filter — you will get duplicate rows for customers whose address or income band has changed.

The `_marts_schema.yml` file contains all column-level documentation and tests. If you add a column, add it there too.

### Analyses (`analyses/`)

SQL files that dbt can compile (resolving `ref()` calls and Jinja) but does not materialize. These are for recurring business queries — month-end portfolio summary, regulatory capital calculation, FINTRAC prep — that need dbt's graph references but do not belong as permanent tables.

To run an analysis file and see the output:
```bash
dbt compile --select monthly_portfolio_summary
# compiled SQL appears in target/compiled/bank_portfolio_analytics/analyses/
# copy it into a Snowflake worksheet and run it there
```

Or set a `run_date` variable:
```bash
dbt compile --select monthly_portfolio_summary --vars '{"run_date": "2024-10-31"}'
```

### Seeds (`seeds/`)

CSV files maintained by analysts. These are small reference tables: province codes, bank holidays, OSFI RWA weights, PIPEDA classification rules, FINTRAC thresholds.

```bash
dbt seed                          # load all seeds
dbt seed --select ref_provinces   # load one seed
```

Seeds that feed regulatory calculations (`ref_osfi_product_weights`, `ref_fintrac_thresholds`, `ref_ifrs9_stages`) require a second analyst's review before a PR that changes them is merged. Note this in your PR description.

---

## Common errors and fixes

**`Compilation Error: 'ref' function received value that is not a string`**
You probably used `{{ ref(model_name) }}` without quotes. It should be `{{ ref('model_name') }}`.

**`Database Error: Object 'MARTS_DEV.DIM_CUSTOMER' does not exist`**
The dimension hasn't been built in your dev environment yet. Run `dbt run --select dim_customer` first.

**`Test Error: unique constraint failed on dim_customer.customer_key`**
SCD2 is generating duplicate surrogate keys. Check that the `scd2_upsert` macro is receiving distinct `(business_key, valid_from)` combinations from its source CTE. Usually caused by duplicates in the staging model.

**`Freshness Error on source 'raw_transactions'`**
The daily ingestion job did not complete. Check Airflow. Do not start an analysis from stale data without noting it.

---

## Tests

Schema tests are defined in `_stg_sources.yml` and `_marts_schema.yml`. Custom tests are in `tests/generic/` and `tests/singular/`.

The 30+ tests in the mart schema cover:
- `not_null` and `unique` on every surrogate key
- FK `relationships` between every fact column and its dimension
- `accepted_values` for all status and code columns
- `dbt_expectations.expect_column_values_to_be_between` for rate and amount columns
- Custom SCD2 overlap test for `dim_customer`
- FINTRAC completeness test for large cash flagging

Tests should stay green. If a test fails in dev before you open a PR, either fix the model or — if the test is wrong — discuss with the team before changing it.
