-- Generic test: assert_scd2_no_overlap
--
-- Verifies that no two SCD2 records for the same business key have overlapping
-- valid date ranges. A non-zero result means the SCD2 merge produced invalid records.
--
-- Usage in schema.yml:
--   tests:
--     - assert_scd2_no_overlap:
--         business_key_column: customer_id
--         valid_from_column: dbt_valid_from
--         valid_to_column: dbt_valid_to
--
-- The test returns rows that represent overlapping record pairs.
-- Zero rows = test passes.

{% test assert_scd2_no_overlap(model, business_key_column, valid_from_column, valid_to_column) %}

with records as (

    select
        {{ business_key_column }}               as business_key,
        {{ valid_from_column }}                 as valid_from,
        coalesce({{ valid_to_column }},
            '9999-12-31'::date)                 as valid_to_coalesced

    from {{ model }}

),

overlaps as (

    select
        a.business_key,
        a.valid_from                            as a_valid_from,
        a.valid_to_coalesced                    as a_valid_to,
        b.valid_from                            as b_valid_from,
        b.valid_to_coalesced                    as b_valid_to

    from records a
    inner join records b
        on a.business_key = b.business_key
        -- self-join: find pairs where the ranges overlap but are not the same row
        and a.valid_from  < b.valid_to_coalesced
        and a.valid_to_coalesced > b.valid_from
        and a.valid_from != b.valid_from  -- exclude same row matching itself

)

select * from overlaps

{% endtest %}
