# dim_date — column reference

Grain: one row per calendar date. Date range: 2010-01-01 to 2035-12-31 (9,497 rows).

Join pattern: `left join dim_date d on fact.transaction_date = d.calendar_date` — or `on fact.date_key = d.date_key` if using the integer key.

**Important:** Always use `dim_date.fiscal_year` and `dim_date.fiscal_quarter` for period grouping — do not derive fiscal periods in ad hoc queries. The fiscal year convention (November year-end) is implemented once in dim_date and the `fiscal_year` macro. Using these ensures consistency with every other report in the system.

| Column | Type | Description |
|---|---|---|
| `date_key` | INTEGER | Surrogate key in YYYYMMDD format (e.g. 20241031). FK in fact tables. |
| `calendar_date` | DATE | The calendar date this row represents. |
| `calendar_year` | INTEGER | Calendar year (e.g. 2024). |
| `calendar_month` | INTEGER | Calendar month number (1–12). |
| `calendar_day` | INTEGER | Day of month (1–31). |
| `month_name` | VARCHAR | Full English month name (e.g. "October"). Note trailing spaces — use `trim()` if comparing. |
| `month_abbr` | VARCHAR | 3-character month abbreviation (e.g. "Oct"). |
| `calendar_quarter` | INTEGER | Calendar quarter (1–4). Not the fiscal quarter — use `fiscal_quarter` for reporting. |
| `calendar_quarter_name` | VARCHAR | Calendar quarter label (e.g. "Q3"). |
| `day_of_week` | INTEGER | Day of week, 0=Sunday, 6=Saturday (Snowflake `dayofweek()` convention). |
| `day_of_week_iso` | INTEGER | ISO day of week, 1=Monday, 7=Sunday. Use this for business day logic. |
| `day_name` | VARCHAR | Full English day name (e.g. "Tuesday"). Note trailing spaces. |
| `day_abbr` | VARCHAR | 3-character day abbreviation (e.g. "Tue"). |
| `day_of_year` | INTEGER | Day number within the year (1–366). |
| `week_of_year` | INTEGER | ISO week number (1–53). |
| `is_weekday` | BOOLEAN | TRUE for Monday–Friday. |
| `is_bank_holiday` | BOOLEAN | TRUE if the date is in `ref_bank_holidays` (Ontario/federal scope). See seed docs for coverage details. |
| `is_business_day` | BOOLEAN | TRUE if `is_weekday AND NOT is_bank_holiday`. Use for business day counting. |
| `fiscal_year` | INTEGER | Fiscal year using November year-end. See DEC-003. |
| `fiscal_quarter` | VARCHAR | Fiscal quarter label (Q1–Q4). See DEC-003 for the month mapping. |
| `fiscal_period_label` | VARCHAR | Combined label (e.g. "FY2025-Q1"). |
| `is_month_end` | BOOLEAN | TRUE if this date is the last calendar day of its month. |
| `is_calendar_quarter_end` | BOOLEAN | TRUE for March 31, June 30, September 30, December 31. |
| `days_ago` | INTEGER | Days between this date and `current_date()`. Positive for past dates. |

---

# dim_product — column reference

Grain: one row per product code. Type 1 — full refresh. OSFI risk weights joined from `ref_osfi_product_weights` seed.

| Column | Type | Description | PIPEDA |
|---|---|---|---|
| `product_key` | VARCHAR | Surrogate key. | Public |
| `product_code` | VARCHAR | Source system product code. Natural key. | Public |
| `product_name` | VARCHAR | Full product name from the product catalogue. | Public |
| `product_category` | VARCHAR | High-level category (DEPOSIT, MORTGAGE, PERSONAL_LOAN, CREDIT_CARD, LINE_OF_CREDIT, COMMERCIAL_LOAN, INVESTMENT). | Public |
| `is_regulated_deposit` | BOOLEAN | TRUE if eligible for CDIC deposit insurance coverage. | Public |
| `is_loan_product` | BOOLEAN | TRUE for lending products. | Public |
| `is_deposit_product` | BOOLEAN | TRUE for deposit and investment products. | Public |
| `osfi_product_type_name` | VARCHAR | OSFI asset class name from `ref_osfi_product_weights`. NULL if no OSFI mapping. | Public |
| `rwa_weight_pct` | DECIMAL | Basel III risk weight percentage. NULL for deposit/liability products. | Public |
| `rwa_category` | VARCHAR | Risk weight category label (e.g. "Low-weight", "Standard retail", "Standard corporate"). | Public |
| `basel_asset_class` | VARCHAR | Basel III asset class (e.g. "Retail mortgage", "Corporate"). | Public |
| `is_retail_exposure` | BOOLEAN | TRUE if classified as retail under Basel III. Affects RWA methodology. | Public |
| `ifrs9_default_stage` | INTEGER | Default IFRS 9 stage for performing loans of this type (always 1 at origination). | Public |

---

# dim_branch — column reference

Grain: one row per branch code. Type 1 — full refresh. Includes inactive branches for historical fact joins.

| Column | Type | Description | PIPEDA |
|---|---|---|---|
| `branch_key` | VARCHAR | Surrogate key. | Public |
| `branch_code` | VARCHAR | Source system branch code. Natural key. | Public |
| `branch_name` | VARCHAR | Full branch name. | Public |
| `branch_street_address` | VARCHAR | Branch street address. | Public |
| `branch_city` | VARCHAR | Branch city. | Public |
| `province_code` | VARCHAR | Two-character ISO province/territory code. | Public |
| `province_name` | VARCHAR | Full province/territory name. | Public |
| `postal_code_fsa` | VARCHAR | Forward sortation area (first 3 chars). | Public |
| `region` | VARCHAR | Regional grouping (Pacific, Prairie, Ontario, Quebec, Atlantic, North). | Public |
| `is_atlantic` | BOOLEAN | TRUE for NB, NL, NS, PE. | Public |
| `is_prairie` | BOOLEAN | TRUE for AB, MB, SK. | Public |
| `cma_name` | VARCHAR | Statistics Canada Census Metropolitan Area name. NULL for rural branches outside defined CMAs. | Public |
| `is_metro_branch` | BOOLEAN | TRUE if `cma_name` is not null. | Public |
| `branch_type` | VARCHAR | FULL_SERVICE, ABM_ONLY, or DIGITAL. | Public |
| `is_active` | BOOLEAN | FALSE for closed branches retained for historical joins. | Public |

---

# Data dictionary — README

## Structure

Each mart table has its own column reference file in this directory. The `metric_glossary.md` is the single source of truth for metric definitions used across all reports.

## How to maintain

**When you add a new column to a mart model:**
1. Add the column to `_marts_schema.yml` with a description and at least a `not_null` test
2. Add the column to the relevant column reference file in this directory
3. If the column surfaces a new metric in any report, add the metric to `metric_glossary.md`

**When a business user asks "what does this column mean?"**
Point them here first. If the answer is not here, write it and commit it — the next person will have the same question.

**When a metric definition changes:**
1. Update `metric_glossary.md`
2. Document the change in `docs/decisions/`
3. Update any Power BI tooltip that shows the definition
4. Notify any teams who use the metric in external reports

## Files in this directory

| File | Contents |
|---|---|
| `metric_glossary.md` | All metric definitions — the most important file |
| `fct_transactions.md` | fct_transactions and fct_loans column references |
| `dim_customer.md` | dim_customer column reference + SCD2 explanation |
| `dim_date_product_branch.md` | dim_date, dim_product, dim_branch column references |
| `README.md` | This file |
