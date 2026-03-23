# DAX measures reference

All measures used in the portfolio analytics Power BI report. Each entry documents the formula, the business definition, the report page(s) it appears on, and any known limitations.

If you add a new measure, add it to this file in the same PR. If you change a measure definition, update this file and add an entry to `docs/decisions/` if the change affects a regulated or agreed-upon metric.

Last updated: October 2024

---

## Portfolio summary page measures

### Total Transaction Volume (MTD)

```dax
Total Transaction Volume MTD =
CALCULATE(
    SUMX(
        fct_transactions,
        ABS(fct_transactions[amount_cad])
    ),
    fct_transactions[is_internal_transfer] = FALSE,
    DATESMTD(dim_date[calendar_date])
)
```

**Definition:** Absolute value of all non-internal transactions in the current month to date. Excludes FX revaluation entries (transaction_type_code not in the accepted values list — see INV-001). Does not double-count internal transfers.

**Appears on:** Portfolio Summary (header KPI card)

**Known limitation:** Uses absolute value, so a $1M withdrawal and a $1M deposit both contribute $1M to volume. This is the gross volume definition. For net flow, use the Net Deposit Flow measure.

---

### Total Transaction Volume (QTD)

```dax
Total Transaction Volume QTD =
CALCULATE(
    SUMX(
        fct_transactions,
        ABS(fct_transactions[amount_cad])
    ),
    fct_transactions[is_internal_transfer] = FALSE,
    DATESQTD(dim_date[calendar_date])
)
```

**Definition:** Same as MTD, but scoped to the fiscal quarter to date. Uses `dim_date[fiscal_quarter]` and `dim_date[fiscal_year]` for the fiscal-aware quarter boundary.

**Appears on:** Portfolio Summary (trend chart)

---

### Net Deposit Flow (MTD)

```dax
Net Deposit Flow MTD =
CALCULATE(
    SUM(fct_transactions[amount_cad]),
    fct_transactions[is_internal_transfer] = FALSE,
    fct_transactions[is_deposit_product] = TRUE,
    DATESMTD(dim_date[calendar_date])
)
```

**Definition:** Sum of signed transaction amounts for deposit products only, month to date. Positive = net inflow (more deposits than withdrawals). Negative = net outflow.

**Appears on:** Portfolio Summary (KPI card with directional arrow)

---

### Active Customers

```dax
Active Customers =
CALCULATE(
    DISTINCTCOUNT(fct_transactions[customer_id]),
    fct_transactions[is_internal_transfer] = FALSE,
    DATESINPERIOD(
        dim_date[calendar_date],
        LASTDATE(dim_date[calendar_date]),
        -90,
        DAY
    )
)
```

**Definition:** Distinct count of customer IDs with at least one non-internal transaction in the trailing 90 calendar days. This is the agreed definition from `docs/decisions/dec_001_active_customer_definition.md`. The 90-day window is a rolling window ending on the last date in the current filter context.

**Important:** This measure does NOT include the "has active loan" component of the agreed definition because fct_loans is in a separate table and the relationship creates ambiguity in some filter contexts. The customer-with-loan component adds approximately 3–5% to the count. A combined measure is on the backlog (DA-537).

**Appears on:** Portfolio Summary (KPI card), Customer Analytics (trend chart)

---

### NPL Rate

```dax
NPL Rate =
DIVIDE(
    CALCULATE(
        SUM(fct_loans[outstanding_principal_cad]),
        fct_loans[is_credit_impaired] = TRUE
    ),
    SUM(fct_loans[outstanding_principal_cad]),
    BLANK()
)
```

**Definition:** Outstanding principal of IFRS 9 Stage 3 (credit-impaired) loans divided by total outstanding principal of active loans. Shown as a percentage. Returns BLANK() rather than 0 when there are no loans in the filter context, which prevents misleading zeros on drill-through pages with no data.

**See:** `docs/decisions/dec_004_npd_definition.md` — this uses the IFRS 9 definition (Stage 3), not the OSFI 90-DPD definition. For OSFI reporting, use the `days_past_due >= 90` filter instead.

**Appears on:** Portfolio Summary (KPI card + trend chart), Loan Portfolio page

---

### Loan Book Size

```dax
Loan Book Size =
CALCULATE(
    SUM(fct_loans[outstanding_principal_cad]),
    fct_loans[loan_status] <> "WRITTEN_OFF",
    fct_loans[loan_status] <> "PAID_OFF"
)
```

**Definition:** Sum of outstanding principal for all active loans at the snapshot date in the current filter context. Written-off and paid-off loans are explicitly excluded.

**Appears on:** Portfolio Summary, Loan Portfolio

---

### Loan Book Growth (QoQ)

```dax
Loan Book Growth QoQ =
VAR CurrentBook =
    CALCULATE(
        [Loan Book Size],
        LASTDATE(dim_date[calendar_date])
    )
VAR PriorQuarterBook =
    CALCULATE(
        [Loan Book Size],
        DATEADD(dim_date[calendar_date], -1, QUARTER)
    )
RETURN
    DIVIDE(CurrentBook - PriorQuarterBook, PriorQuarterBook, BLANK())
```

**Definition:** Quarter-over-quarter change in loan book size, expressed as a ratio (format as percentage in the visual). Uses fiscal quarter boundaries via the dim_date fiscal_year and fiscal_quarter columns.

**Appears on:** Loan Portfolio page (trend chart subtitle)

---

## Customer analytics page measures

### Customer Count by Income Band

```dax
Customer Count by Income Band =
DISTINCTCOUNT(dim_customer[customer_id])
```

**Note:** This is a simple distinctcount on the customer dimension, which is filtered by the income_band slicer on the Customer Analytics page. It counts current records only because the dim_customer table is filtered to `dbt_is_current = TRUE` in the Power BI data model relationship.

---

### Average Balance per Customer (proxy)

```dax
Avg Net Balance per Customer =
DIVIDE(
    SUM(fct_transactions[amount_cad]),
    DISTINCTCOUNT(fct_transactions[customer_id]),
    BLANK()
)
```

**Definition:** Sum of signed transaction amounts divided by distinct customer count. This is a transaction-flow proxy for balance, not an actual account balance. See the tooltip on this visual for the caveat. Actual balances require the balance_snapshots source (pending DE delivery, DA-398).

---

## Pipeline health page measures

### Last Successful Run (hours ago)

```dax
Hours Since Last Run =
DATEDIFF(
    MAX(ge_validation_log[run_timestamp]),
    NOW(),
    HOUR
)
```

**Format:** Shown as integer hours. Conditional formatting: green < 25h, amber 25–48h, red > 48h (matching the GE freshness SLA thresholds in `data_quality/data_quality_slas.md`).

---

### GE Validation Pass Rate (30 days)

```dax
GE Pass Rate 30d =
DIVIDE(
    CALCULATE(
        COUNTROWS(ge_validation_log),
        ge_validation_log[validation_success] = TRUE,
        DATESINPERIOD(ge_validation_log[run_date], TODAY(), -30, DAY)
    ),
    CALCULATE(
        COUNTROWS(ge_validation_log),
        DATESINPERIOD(ge_validation_log[run_date], TODAY(), -30, DAY)
    ),
    BLANK()
)
```

**Format:** Percentage. Target: ≥ 95% pass rate over trailing 30 days.
