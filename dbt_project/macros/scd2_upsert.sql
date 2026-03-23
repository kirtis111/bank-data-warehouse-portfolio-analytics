{% macro scd2_upsert(
    source_relation,
    target_relation,
    business_key_columns,
    tracked_columns,
    effective_date_column='load_date',
    surrogate_key_column='surrogate_key'
) %}

    {#
        SCD Type 2 merge macro.

        Generates a MERGE statement that:
        - Expires the current record (sets dbt_valid_to) when a tracked attribute changes
        - Inserts a new record with the updated attributes and a new dbt_valid_from
        - Inserts new business keys that have never been seen before
        - Leaves unchanged records untouched

        Parameters:
            source_relation      - the CTE or relation with incoming data
            target_relation      - the target dimension table
            business_key_columns - list of columns that identify a unique entity
                                   (e.g. ['customer_id'])
            tracked_columns      - list of columns that trigger a new SCD2 record when changed
                                   (e.g. ['street_address', 'income_band', 'credit_score_band'])
            effective_date_column - column in source_relation containing the record's as-of date
            surrogate_key_column  - name of the surrogate key column in the target table

        Usage in a mart model:
            {{ scd2_upsert(
                source_relation='int_customer_latest',
                target_relation=this,
                business_key_columns=['customer_id'],
                tracked_columns=['street_address', 'city', 'province_code', 'postal_code',
                                 'income_band', 'credit_score_band', 'relationship_manager_id'],
                effective_date_column='record_date'
            ) }}
    #}

    {# Build the join condition on business keys #}
    {% set bk_join %}
        {% for col in business_key_columns %}
            target.{{ col }} = source.{{ col }}
            {% if not loop.last %} and {% endif %}
        {% endfor %}
    {% endset %}

    {# Build the change detection condition across all tracked columns #}
    {% set change_condition %}
        {% for col in tracked_columns %}
            coalesce(cast(target.{{ col }} as varchar), '__null__')
            <> coalesce(cast(source.{{ col }} as varchar), '__null__')
            {% if not loop.last %} or {% endif %}
        {% endfor %}
    {% endset %}

    {# Columns to insert for new/changed records #}
    {% set all_insert_columns = business_key_columns + tracked_columns %}

    merge into {{ target_relation }} as target
    using {{ source_relation }} as source
        on (
            {{ bk_join }}
            and target.dbt_is_current = true
        )

    -- Record exists and an attribute has changed: expire the current record
    when matched and (
        {{ change_condition }}
    ) then update set
        target.dbt_valid_to   = source.{{ effective_date_column }},
        target.dbt_is_current = false

    -- New business key never seen before: insert as a current record
    when not matched then insert (
        {{ surrogate_key_column }},
        {% for col in all_insert_columns %}
        {{ col }},
        {% endfor %}
        dbt_valid_from,
        dbt_valid_to,
        dbt_is_current
    ) values (
        {{ dbt_utils.generate_surrogate_key(business_key_columns + [effective_date_column]) }},
        {% for col in all_insert_columns %}
        source.{{ col }},
        {% endfor %}
        source.{{ effective_date_column }},
        null,
        true
    );

    -- For changed records: the merge above expired the old record.
    -- Now insert the new version as the current record.
    insert into {{ target_relation }} (
        {{ surrogate_key_column }},
        {% for col in all_insert_columns %}
        {{ col }},
        {% endfor %}
        dbt_valid_from,
        dbt_valid_to,
        dbt_is_current
    )
    select
        {{ dbt_utils.generate_surrogate_key(business_key_columns + [effective_date_column]) }},
        {% for col in all_insert_columns %}
        source.{{ col }},
        {% endfor %}
        source.{{ effective_date_column }}    as dbt_valid_from,
        null                                  as dbt_valid_to,
        true                                  as dbt_is_current
    from {{ source_relation }} as source
    inner join {{ target_relation }} as target
        on (
            {{ bk_join }}
            and target.dbt_is_current = false
            and target.dbt_valid_to   = source.{{ effective_date_column }}
        )
    ;

{% endmacro %}
