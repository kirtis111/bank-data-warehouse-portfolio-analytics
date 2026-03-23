{% macro classify_pipeda(column_name) %}

    {#
        Returns the PIPEDA sensitivity level for a given column name by matching it against
        patterns in the ref_pipeda_classification seed table.

        Returns one of: 'Public', 'Internal', 'Confidential', 'Restricted'
        Defaults to 'Internal' if no pattern matches — err on the side of caution.

        The seed table uses SQL LIKE-style patterns with * as the wildcard character.
        Matching is case-insensitive. First matching pattern wins (seed row order matters).

        Usage in a staging model:
            {{ classify_pipeda('customer_sin') }}        --> 'Restricted'
            {{ classify_pipeda('email_address') }}       --> 'Confidential'
            {{ classify_pipeda('province_code') }}       --> 'Public'
            {{ classify_pipeda('transaction_amount') }}  --> 'Internal'

        In a SELECT context:
            '{{ classify_pipeda('customer_sin') }}' as sin_pipeda_classification,

        Note: this macro is evaluated at compile time using the seed CSV data loaded into
        dbt's compilation context. If you update the seed, run `dbt seed` before `dbt compile`
        to pick up the changes.
    #}

    {%- set pipeda_patterns = dbt_utils.get_column_values(
        table=ref('ref_pipeda_classification'),
        column='field_pattern'
    ) -%}

    {%- set pipeda_levels = dbt_utils.get_column_values(
        table=ref('ref_pipeda_classification'),
        column='sensitivity_level'
    ) -%}

    {%- set result = 'Internal' -%}

    {%- for i in range(pipeda_patterns | length) -%}
        {%- set pattern = pipeda_patterns[i] | lower | replace('*', '%') -%}
        {%- set col_lower = column_name | lower -%}

        {%- if col_lower | regex_search(pattern | replace('%', '.*')) and result == 'Internal' -%}
            {%- set result = pipeda_levels[i] -%}
        {%- endif -%}
    {%- endfor -%}

    {{ result }}

{% endmacro %}
