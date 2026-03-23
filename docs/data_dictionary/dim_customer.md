# dim_customer — column reference

Grain: one row per customer per tracked-attribute change (SCD Type 2).

**Before you query this table:** Always filter on `dbt_is_current = TRUE` to get the current record for each customer. If you need the customer's attributes at a point in time (e.g. what province were they in when this loan was originated?), join using a date range filter on `dbt_valid_from` and `dbt_valid_to` instead.

**The most common mistake:** joining `fct_transactions` to `dim_customer` on `customer_key` or `customer_id` without the `dbt_is_current` filter. You will get one row per historical version of each customer, multiplying your transaction rows.

**If you're not sure which to use, use this pattern:**
```sql
-- Current attributes
join dim_customer c
    on t.customer_key = c.customer_key
    and c.dbt_is_current = true

-- Or use int_customer_current if available in your target environment
join marts.dim_customer c on t.customer_key = c.customer_key
where c.dbt_is_current = true
```

---

## Tracked attributes (SCD2 — a change creates a new row)

Changes to these attributes create a new dimension row and expire the old one. Historical values are preserved.

| Column | Type | Description | PIPEDA |
|---|---|---|---|
| `street_address` | VARCHAR | Mailing street address. | Confidential |
| `city` | VARCHAR | City. | Confidential |
| `province_code` | VARCHAR | Two-character ISO province/territory code. | Internal |
| `postal_code_fsa` | VARCHAR | Forward sortation area (first 3 characters of postal code). Full postal code is not stored. | Internal |
| `income_band` | VARCHAR | Income band from CRM: `<50K`, `50K-100K`, `100K-150K`, `150K-250K`, `250K+`, `Unknown`. | Confidential |
| `credit_score_band` | VARCHAR | Equifax credit score band, updated monthly: `Poor`, `Fair`, `Good`, `Very Good`, `Exceptional`, `Unknown`. | Confidential |
| `relationship_manager_id` | VARCHAR | Employee ID of assigned RM. NULL for unassigned accounts. | Internal |

**Decision document:** `docs/decisions/dec_002_scd2_tracked_attributes.md` explains why these specific attributes are tracked and why others (phone, email) are not.

---

## Overwrite attributes (updated in place — no new row)

These columns are updated in the current record without creating a new version.

| Column | Type | Description | PIPEDA |
|---|---|---|---|
| `email_address` | VARCHAR | Primary email address (lowercase). | Confidential |
| `phone_area_code` | VARCHAR | Area code only (first 3 digits of phone number). Full number is not stored per data handling standards. | Confidential |
| `is_deleted` | BOOLEAN | TRUE if the customer record was soft-deleted in the CRM. Deleted customers are excluded from analytics but retained for audit. | Internal |

---

## Identity columns

| Column | Type | Description | PIPEDA |
|---|---|---|---|
| `customer_key` | VARCHAR | Surrogate key — unique per customer per SCD2 version. | Internal |
| `customer_id` | VARCHAR | Natural key from the CRM. Not unique in this table. | Internal |
| `full_name` | VARCHAR | Concatenation of first_name and last_name. | Confidential |
| `first_name` | VARCHAR | Customer given name. | Confidential |
| `last_name` | VARCHAR | Customer family name. | Confidential |
| `date_of_birth` | DATE | Date of birth. Restricted to compliance use. | Confidential |
| `sin_hash` | VARCHAR | SHA-256 hash of the Social Insurance Number. Raw SIN is never stored in any analytical system. | Restricted |

---

## SCD2 metadata columns

| Column | Type | Description |
|---|---|---|
| `dbt_valid_from` | DATE | Date this version of the record became effective. |
| `dbt_valid_to` | DATE | Date this version was superseded. NULL = currently active. |
| `dbt_is_current` | BOOLEAN | TRUE for the currently active record per `customer_id`. Always filter on this for point-in-current queries. |

---

## Compliance columns

| Column | Type | Description | PIPEDA |
|---|---|---|---|
| `pipeda_classification` | VARCHAR | Always `Confidential` for customer records. Drives masking and access control. | — |
| `snapshot_date` | DATE | The CRM snapshot date from which this record version was derived. | Internal |

---

## Historical record count

A customer who has lived at three addresses and changed income bands twice will have four rows in dim_customer — one expired row per change plus one current row. The total row count in dim_customer is therefore always greater than the number of unique customers.

To get the unique customer count:
```sql
select count(distinct customer_id) from dim_customer
-- or equivalently:
select count(*) from dim_customer where dbt_is_current = true
```
