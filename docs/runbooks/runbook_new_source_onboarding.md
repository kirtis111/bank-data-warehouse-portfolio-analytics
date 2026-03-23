# Runbook — New source system onboarding

Use when a new source system or data feed needs to be integrated into the analytical layer. This runbook covers the analyst-owned steps. DE-owned steps are noted but not detailed here — coordinate with the `#data-platform` team for those.

Typical timeline from request to production: 4–8 weeks depending on source complexity and DE capacity.

---

## Phase 1 — Business requirements (analyst)

Before any technical work begins:

- [ ] Document the business use case: what question will this data answer that cannot be answered today?
- [ ] Identify the data owner in the source system (the person who knows what the fields mean)
- [ ] Create a BR document in `docs/business_requirements/` using the template
- [ ] Get business owner sign-off on requirements before involving DE

---

## Phase 2 — Data assessment (analyst + DE)

Once DE has landed a sample of the source data in the raw layer (dev environment):

- [ ] Create an EDA notebook in `notebooks/eda/` following the existing naming convention (`NN_source_name_profile.ipynb`)
- [ ] Profile: row counts, null rates, date coverage, value distributions, duplicate check
- [ ] Identify all PII fields — classify each using the PIPEDA framework before proceeding
- [ ] If any Restricted fields are present (SIN, full date of birth, passport number), stop and engage the CDO's office before continuing
- [ ] Document findings in the EDA notebook's summary cell

Key questions to answer in EDA:
1. What is the grain? (one row per what?)
2. Is there a natural key? Is it unique?
3. What is the historical coverage start date?
4. Is the load full-refresh or incremental? What is the watermark column?
5. Are monetary amounts stored as integers (cents) or decimals?
6. What time zone are timestamps in?

---

## Phase 3 — Staging model (analyst)

- [ ] Create `models/staging/stg_[source_name].sql` following the existing staging model patterns:
  - Cast all columns to explicit types
  - Rename to snake_case following project conventions
  - Apply `cents_to_dollars` macro to monetary fields
  - Apply `classify_pipeda` macro to sensitive columns
  - Generate surrogate key with `dbt_utils.generate_surrogate_key`
- [ ] Add source definition to `models/staging/_stg_sources.yml`:
  - `freshness` block with warn/error thresholds
  - Column-level descriptions for all columns
  - `loaded_at_field` pointing to the DE pipeline timestamp column
- [ ] Run `dbt run --select stg_[source_name]` in dev — verify row count and spot-check output
- [ ] Run `dbt test --select stg_[source_name]` — all tests must pass

---

## Phase 4 — Integration (analyst)

Determine where the new data fits in the existing model graph:

**Option A — New fact table:** Create `models/marts/fct_[name].sql` following the `fct_transactions` or `fct_loans` pattern. Define the grain, join to relevant dimensions, document in `_marts_schema.yml`.

**Option B — Enriches an existing model:** Add an intermediate model (`models/intermediate/int_[description].sql`) that joins the new source to an existing intermediate or staging model.

**Option C — Reference data (seed-like):** If the source is a small lookup table that analysts maintain, consider a seed file in `seeds/` instead of a staging model.

- [ ] Write or update intermediate models as needed
- [ ] Update `_marts_schema.yml` with column docs and tests for any new mart columns
- [ ] Run full `dbt test` in dev — all tests must pass
- [ ] Update `docs/data_dictionary/` with column references for any new mart table or columns

---

## Phase 5 — Data quality expectations (analyst)

- [ ] Create a new GE expectation suite in `data_quality/expectations/[table]_suite.json`
- [ ] At minimum include: row count, not_null on primary key, accepted_values for code columns
- [ ] Add the suite to the GE checkpoint configuration — coordinate with DE
- [ ] Document SLA thresholds in `data_quality/data_quality_slas.md`

---

## Phase 6 — Production deployment (DE + analyst)

- [ ] DE merges the raw ingestion code to the platform repo
- [ ] DE adds the new source to the daily Airflow DAG (per `docs/specifications/dag_spec.md`)
- [ ] Analyst submits a PR with: staging model, schema YAML, intermediate/mart models, GE suite, data dictionary updates
- [ ] PR reviewed by analytics peer + DE lead
- [ ] After merge: run `dbt run` in staging, confirm output, DE promotes to prod
- [ ] Monitor first 3 prod runs for freshness failures or unexpected row counts

---

# Runbook — OSFI quarterly submission

Condensed checklist version. See `docs/regulatory/quarterly_submission_checklist.md` for the full procedure including day-by-day timeline.

**Internal deadline:** T+8 business days after quarter-end  
**OSFI external deadline:** T+30 calendar days after quarter-end

### Quick checklist

- [ ] `fct_loans` snapshot exists for the quarter-end date
- [ ] Run `notebooks/regulatory/osfi_bcar_validation.ipynb` — all assertions pass
- [ ] QoQ RWA change is within ±15% or is documented with an explanation
- [ ] Second analyst spot-checks 5 loans against the CAR Guideline weight table
- [ ] Compliance signs the validation notebook
- [ ] BCAR inputs exported to Excel and emailed to Finance with the signed notebook
- [ ] Filed in SharePoint: `Compliance > OSFI > BCAR > [YYYY-QN]`
