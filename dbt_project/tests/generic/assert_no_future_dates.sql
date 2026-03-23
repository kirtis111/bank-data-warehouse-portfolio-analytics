-- Generic test: assert_no_future_dates
--
-- Verifies that a date column contains no values in the future.
-- Useful for transaction dates, origination dates, and payment dates
-- where a future value would indicate a data quality issue rather than
-- a scheduled event.
--
-- Usage in schema.yml:
--   columns:
--     - name: transaction_date
--       tests:
--         - assert_no_future_dates

{% test assert_no_future_dates(model, column_name) %}

select
    {{ column_name }},
    count(*) as row_count

from {{ model }}

where {{ column_name }} > current_date()

group by 1

{% endtest %}
