{% macro cents_to_dollars(column_name, scale=2) %}
    {#
        Converts an integer cent amount to a decimal dollar amount.
        Source systems store monetary values as integers (cents) to avoid floating-point issues.
        This macro converts them to DECIMAL(18, scale) at the staging layer.

        Usage: {{ cents_to_dollars('amount_cents') }}
               {{ cents_to_dollars('fee_amount_cents', scale=4) }}
    #}
    round({{ column_name }}::decimal(18, {{ scale + 2 }}) / 100, {{ scale }})
{% endmacro %}
