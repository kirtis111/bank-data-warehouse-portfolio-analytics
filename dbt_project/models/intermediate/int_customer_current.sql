-- int_customer_current
--
-- Filters dim_customer to only the currently active SCD2 record per customer.
-- Use this model in any join where you need current customer attributes.
-- Never join directly on dim_customer without filtering on dbt_is_current — you will
-- get fan-out rows for customers whose address or income band has changed historically.
--
-- This is ephemeral so it compiles inline and adds no Snowflake object. If you find
-- yourself writing "where dbt_is_current = true" repeatedly in your models, use this.

with current_customers as (

    select
        customer_key,
        customer_id,
        first_name,
        last_name,
        full_name,
        email_address,
        phone_area_code,
        street_address,
        city,
        province_code,
        postal_code_fsa,
        income_band,
        credit_score_band,
        relationship_manager_id,
        pipeda_classification,
        is_deleted,
        dbt_valid_from,
        dbt_is_current
    from {{ ref('dim_customer') }}
    where dbt_is_current = true

)

select * from current_customers
