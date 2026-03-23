# bank-portfolio-analytics

Analytical layer for the retail banking data warehouse. This repo is owned and maintained by the Data & Analytics team. It sits on top of raw ingestion and Snowflake infrastructure managed by Data Engineering.

**What this repo is:** dbt transformation models, ad hoc SQL, Power BI documentation, a Streamlit Customer 360 app, data quality expectation suites, and everything the analytics team produces or maintains.

**What this repo is not:** Terraform, Airflow administration, ingestion pipelines, or GitHub Actions CI configuration. Those live in `de-platform-infra` and are owned by Data Engineering. If you need a change to infrastructure, see `docs/specifications/`.

---

## Quick start

```bash
# Clone and set up your local environment
git clone https://github.com/td-analytics/bank-portfolio-analytics
cd bank-portfolio-analytics
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

# Configure your Snowflake credentials
cp .env.example .env
# Edit .env with your Snowflake username and the dev warehouse name

# Install dbt packages
cd dbt_project
dbt deps

# Run a quick smoke test against dev
dbt compile
dbt test --select staging --target dev
```

You'll need Snowflake access (submit a request via ServiceNow if you don't have it) and to be added to the `TRANSFORMER_DEV` role. Ask your onboarding buddy.

---

## Repo map

```
bank-portfolio-analytics/
│
├── dbt_project/            Core transformation layer
│   ├── models/staging/     One model per source system — views only
│   ├── models/intermediate/Business logic before the mart layer
│   ├── models/marts/       Gold layer — star schema
│   ├── analyses/           dbt-compiled SQL for recurring business queries
│   ├── seeds/              Analyst-maintained reference data (CSV)
│   ├── macros/             Reusable SQL macros
│   └── tests/              Custom generic and singular tests
│
├── notebooks/
│   ├── eda/                Exploratory notebooks run when a new source arrives
│   ├── investigations/     Documented discrepancy investigations
│   └── regulatory/         OSFI and PIPEDA validation notebooks
│
├── analysis/               Organized ad hoc SQL library
│   ├── credit_risk/
│   ├── deposit_analytics/
│   ├── regulatory_prep/
│   └── stakeholder_requests/
│
├── reporting/
│   ├── powerbi/            DAX measures, data model docs, RLS spec
│   └── streamlit/          Customer 360 app (deployed to internal Streamlit server)
│
├── data_quality/           Great Expectations suites written by analysts
│   └── expectations/       DE runs these via the daily Airflow checkpoint
│
└── docs/
    ├── data_dictionary/    Metric glossary and column-level references
    ├── regulatory/         OSFI mappings, PIPEDA classification, filing procedures
    ├── business_requirements/  Signed-off requirements for each major deliverable
    ├── decisions/          Metric definition decisions and rationale
    ├── runbooks/           Step-by-step procedures for recurring operational tasks
    └── specifications/     Analyst specs for DE to implement (DAG, CI, infra changes)
```

---

## Environments

| Environment | Snowflake database | dbt target | Used for |
|---|---|---|---|
| dev | `RAW_DEV` / `MARTS_DEV` | `dev` | Local development — runs land in your personal schema |
| staging | `RAW_STAGING` / `MARTS_STAGING` | `staging` | Pre-prod validation — mirrors prod schema |
| prod | `RAW_PROD` / `MARTS_PROD` | `prod` | Production — only DE pipeline writes here |

The daily pipeline runs at 06:00 ET on business days. Prod data is considered fresh by 07:30 ET. If you're seeing stale data after that, check the Airflow dashboard (link in the team Confluence) or follow the freshness runbook at `docs/runbooks/runbook_data_freshness_alert.md`.

---

## Key contacts

| Area | Owner | Slack |
|---|---|---|
| dbt models and data dictionary | Analytics team | `#analytics-engineering` |
| Airflow / Snowflake infra | Data Engineering | `#data-platform` |
| Power BI gateway | BI Operations | `#bi-ops` |
| PIPEDA and regulatory filings | Chief Data Officer's office | DM the CDO analyst |
| Streamlit app access | Analytics team | `#analytics-engineering` |

---

## Branching and review

- Branch off `main` for all changes: `git checkout -b feature/your-description`
- PR requires at least one analytics team peer review before merge
- dbt compile and staging tests run automatically on every PR (DE-managed CI)
- Do not push directly to `main`
- See `CONTRIBUTING.md` for naming conventions and review checklist

---

## Useful links

- dbt docs site: `https://dbt-docs.internal.bank.ca` (refreshes Sundays 02:00 ET)
- Great Expectations data docs: `https://ge-docs.internal.bank.ca`
- Airflow: `https://airflow.internal.bank.ca` (read access for analysts)
- Confluence space: Data & Analytics > Bank Portfolio Analytics

---

## Last updated

November 2024 — if something in here is wrong or out of date, fix it and submit a PR. The README is a team responsibility.
