-- dim_customer
--
-- SCD Type 2 customer dimension.
--
-- Tracked attributes (a change to any of these creates a new row):
--   street_address, city, province_code, postal_code_fsa
--   income_band, credit_score_band, relationship_manager_id
--
-- Overwrite attributes (updated in place, no new row):
--   email_address, phone_area_code, is_deleted
--
-- See docs/decisions/dec_002_scd2_tracked_attributes.md for the rationale.
--
-- The scd2_upsert macro handles the MERGE logic. This model defines the source CTE
-- and calls the macro. See macros/scd2_upsert.sql for macro documentation.
--
-- IMPORTANT: Always filter on dbt_is_current = TRUE when you need the current record.
-- Use the int_customer_current intermediate model to avoid repeating this filter.

{{
    config(
        materialized = 'incremental',
        unique_key = 'customer_key',
        incremental_strategy = 'merge'
    )
}}

with source as (

    select
        customer_id,
        first_name,
        last_name,
        full_name,
        email_address,
        phone_area_code,
        date_of_birth,
        sin_hash,
        street_address,
        city,
        province_code,
        postal_code_fsa,
        income_band,
        credit_score_band,
        relationship_manager_id,
        pipeda_classification,
        is_deleted,
        snapshot_date                   as record_date

    from {{ ref('stg_customers') }}
    where is_deleted = false

),

-- For incremental runs, only bring in records that are newer than what we already have
{% if is_incremental() %}

new_records as (

    select s.*
    from source s
    inner join {{ this }} t
        on s.customer_id = t.customer_id
        and s.record_date > t.dbt_valid_from

    union all

    -- Brand new customer IDs not yet in the dimension
    select s.*
    from source s
    left join {{ this }} t on s.customer_id = t.customer_id
    where t.customer_id is null

),

{% else %}

new_records as (select * from source),

{% endif %}

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['customer_id', 'record_date']) }}
                                        as customer_key,
        customer_id,
        first_name,
        last_name,
        full_name,
        email_address,
        phone_area_code,
        date_of_birth,
        sin_hash,
        street_address,
        city,
        province_code,
        postal_code_fsa,
        income_band,
        credit_score_band,
        relationship_manager_id,
        pipeda_classification,
        is_deleted,
        record_date                     as dbt_valid_from,
        cast(null as date)              as dbt_valid_to,
        true                            as dbt_is_current

    from new_records

)

select * from final
