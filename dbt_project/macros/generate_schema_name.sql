{% macro generate_schema_name(custom_schema_name, node) -%}
    {#
        Custom schema name generation.

        Default dbt behaviour concatenates the target schema with the custom schema
        using an underscore, producing names like 'dbt_jane_staging'. This macro
        produces cleaner names:

            dev target:     dbt_<user>_<custom_schema>   (e.g. dbt_jsmith_marts)
            staging target: staging_<custom_schema>       (e.g. staging_marts)
            prod target:    <custom_schema>               (e.g. marts)

        This means prod runs land in the clean schema names Power BI and analysis
        SQL reference (marts, staging, reference), while dev runs are isolated to
        each analyst's personal schema prefix.
    #}

    {%- set default_schema = target.schema -%}

    {%- if custom_schema_name is none -%}
        {{ default_schema }}

    {%- elif target.name == 'prod' -%}
        {{ custom_schema_name | trim }}

    {%- elif target.name == 'staging' -%}
        staging_{{ custom_schema_name | trim }}

    {%- else -%}
        {{ default_schema }}_{{ custom_schema_name | trim }}

    {%- endif -%}

{%- endmacro %}
