-- seasonal_decomposition_inputs.sql
--
-- Weekly deposit flow by province, extracted for seasonal decomposition analysis
-- in Python or Excel. Used in quarterly forecasting and branch planning.
--
-- The seasonal decomposition itself is done in a separate notebook or the Finance
-- forecasting model. This query just extracts the clean input series.
--
-- Typical findings: material deposit inflows in first week of January (RRSP season
-- starts), TFSA contribution spike in first week of the calendar year, month-end
-- corporate payroll deposits in last 2 business days of each month.

select
    date_trunc('week', transaction_date)::date  as week_start,
    branch_province_code                        as province_code,
    product_category,

    -- Gross deposit inflows only (exclude withdrawals for the decomposition series)
    sum(case
        when debit_credit_indicator = 'CREDIT'
        and is_internal_transfer = false
        then amount_cad
        else 0
    end)                                        as deposit_inflow_cad,

    sum(case
        when debit_credit_indicator = 'DEBIT'
        and is_internal_transfer = false
        then abs(amount_cad)
        else 0
    end)                                        as withdrawal_outflow_cad,

    sum(case
        when is_internal_transfer = false
        then amount_cad
        else 0
    end)                                        as net_flow_cad,

    count(distinct customer_id)                 as unique_customers,
    count(*)                                    as transaction_count

from analytics_prod.marts.fct_transactions
where is_deposit_product = true
  and transaction_date >= '2018-01-01'   -- 6+ years for robust seasonal model

group by 1, 2, 3
order by week_start, province_code, product_category
;
