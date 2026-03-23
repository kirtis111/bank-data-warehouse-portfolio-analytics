# Power BI data model

Documents the data model configuration for the bank portfolio analytics Power BI report. Read this before modifying the model — breaking a relationship here breaks every visual that depends on it.

The `.pbix` file lives in SharePoint: `Data & Analytics > Power BI > bank-portfolio-analytics.pbix`. Do not commit it to this repo.

---

## Table storage modes

| Table | Storage mode | Reason |
|---|---|---|
| `fct_transactions` | DirectQuery | Too large for import (1B+ rows). Queries hit Snowflake live. |
| `fct_loans` | DirectQuery | Updated monthly; import would be stale between refreshes. |
| `dim_customer` | Import | 2M rows, changes slowly; import for performance. Refreshed daily at 06:30 ET. |
| `dim_product` | Import | Small reference table, rarely changes. |
| `dim_date` | Import | Static for the report date range. |
| `dim_branch` | Import | ~800 rows; no performance reason for DirectQuery. |
| `dim_regulatory` | Import | Reference data, rarely changes. |
| `ge_validation_log` | Import | Small control table; refreshed hourly for the Pipeline Health page. |

**Composite model caveat:** Mixing DirectQuery and Import tables creates a composite model. Measures that span both modes (e.g. joining fct_transactions DirectQuery to dim_customer Import) use a "limited relationship" which does not support bidirectional cross-filtering. If you see a visual showing blank values where you expect data, check whether it's crossing a DirectQuery/Import boundary.

---

## Relationships

All relationships are many-to-one from fact to dimension, single direction (fact → dim), unless noted.

| From table | From column | To table | To column | Cardinality | Cross-filter | Active |
|---|---|---|---|---|---|---|
| `fct_transactions` | `date_key` | `dim_date` | `date_key` | Many-to-one | Single | Yes |
| `fct_transactions` | `customer_key` | `dim_customer` | `customer_key` | Many-to-one | Single | Yes |
| `fct_transactions` | `product_key` | `dim_product` | `product_key` | Many-to-one | Single | Yes |
| `fct_transactions` | `branch_key` | `dim_branch` | `branch_key` | Many-to-one | Single | Yes |
| `fct_loans` | `snapshot_date_key` | `dim_date` | `date_key` | Many-to-one | Single | Yes |
| `fct_loans` | `customer_key` | `dim_customer` | `customer_key` | Many-to-one | Single | Yes |
| `fct_loans` | `product_key` | `dim_product` | `product_key` | Many-to-one | Single | Yes |
| `fct_loans` | `branch_key` | `dim_branch` | `branch_key` | Many-to-one | Single | Yes |
| `fct_loans` | `regulatory_key` | `dim_regulatory` | `regulatory_key` | Many-to-one | Single | Yes |

**Why single direction only:** Bidirectional cross-filtering between DirectQuery fact tables and Import dimensions causes poor query performance and unexpected filter propagation. All slice-by-dimension behaviour is handled via the `CALCULATE` + `FILTER` pattern in DAX measures, not through bidirectional relationships.

---

## dim_customer filter

The `dim_customer` Import table contains all SCD2 versions of each customer. In the Power BI model, a calculated table filter is applied to include only current records:

```dax
-- Applied as a table-level filter in the data model (not in DAX measures)
dim_customer_current = FILTER(dim_customer, dim_customer[dbt_is_current] = TRUE)
```

This is implemented as a Snowflake view (`marts.dim_customer_current`) that Power BI imports instead of querying `dim_customer` directly. If you see customer counts that seem inflated, check whether this filter is applied.

---

## Hidden columns

The following columns are hidden from the report canvas (not deleted — they are used by relationships and some measures):

- `fct_transactions[customer_key]` — used by relationship, not shown in visuals
- `fct_transactions[product_key]` — used by relationship
- `fct_transactions[branch_key]` — used by relationship
- `fct_transactions[date_key]` — used by relationship
- `fct_loans[snapshot_date_key]` — used by relationship
- All `dim_*[*_key]` surrogate key columns — not meaningful to report consumers
- `dim_customer[dbt_valid_from]`, `dim_customer[dbt_valid_to]`, `dim_customer[dbt_is_current]` — SCD2 mechanics, hidden but available to measures

---

## Field groupings

Fields in the field list are organized into display folders to make the report easier for Finance and business users to navigate:

**fct_transactions**
- `Dates`: transaction_date, transaction_month, fiscal_year, fiscal_quarter
- `Amounts`: amount_cad, debit_credit_indicator
- `Flags`: is_internal_transfer, is_large_cash_transaction
- `Codes`: transaction_type_code, channel_code
- `Geography`: branch_province_code, branch_region

**dim_customer**
- `Identity`: customer_id, full_name
- `Segmentation`: income_band, credit_score_band, province_code
- `Compliance`: pipeda_classification

---

## Adding a new column from Snowflake

1. Add the column to the dbt mart model and `_marts_schema.yml`
2. After the next dbt run, open the Power BI file from SharePoint
3. Go to Transform Data → the relevant query → Refresh Preview
4. The new column should appear — click the column header to include it
5. Assign it to the appropriate display folder
6. Update this document
7. Save and publish to the Power BI workspace

Do not use Power Query M transformations to create calculated columns that should live in dbt. The rule of thumb: if the logic belongs in the warehouse, put it in dbt. Power BI calculated columns are for presentation-layer formatting only.
