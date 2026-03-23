{% macro fiscal_year(date_column, year_end_month=none) %}
    {#
        Derives the fiscal year from a calendar date.

        The bank uses a November year-end (month 11), which matches the TD/Scotiabank
        reporting convention used by our Finance team. Dates in November are attributed
        to the NEXT fiscal year (e.g. 2024-11-15 = FY2025).

        Parameters:
            date_column    - the DATE or TIMESTAMP column to derive fiscal year from
            year_end_month - the last month of the fiscal year (default: var fiscal_year_end_month)
                             November = 11 (default), December = 12 (calendar year)

        Returns: integer fiscal year (e.g. 2025 for FY2025)

        Examples:
            2024-10-31  --> 2024  (October is before November year-end, still in FY2024)
            2024-11-01  --> 2025  (November onwards is FY2025)
            2025-01-15  --> 2025  (January is within FY2025)
            2025-10-31  --> 2025  (still FY2025)
            2025-11-01  --> 2026  (start of FY2026)
    #}

    {%- set fem = year_end_month if year_end_month is not none else var('fiscal_year_end_month', 11) -%}
    {%- set fiscal_start_month = fem + 1 -%}

    case
        when month({{ date_column }}) >= {{ fiscal_start_month }}
            then year({{ date_column }}) + 1
        else
            year({{ date_column }})
    end

{% endmacro %}


{% macro fiscal_quarter(date_column, year_end_month=none) %}
    {#
        Derives the fiscal quarter (Q1–Q4) from a calendar date given a fiscal year-end month.
        Works in concert with the fiscal_year macro above.

        For a November year-end (FY runs Dec–Nov):
            Dec–Feb  = Q1
            Mar–May  = Q2
            Jun–Aug  = Q3
            Sep–Nov  = Q4
    #}

    {%- set fem = year_end_month if year_end_month is not none else var('fiscal_year_end_month', 11) -%}
    {%- set fiscal_start_month = (fem % 12) + 1 -%}

    case
        when month({{ date_column }}) in (
            {{ fiscal_start_month }},
            ({{ fiscal_start_month }} % 12) + 1,
            (({{ fiscal_start_month }} + 1) % 12) + 1
        ) then 'Q1'
        when month({{ date_column }}) in (
            (({{ fiscal_start_month }} + 2) % 12) + 1,
            (({{ fiscal_start_month }} + 3) % 12) + 1,
            (({{ fiscal_start_month }} + 4) % 12) + 1
        ) then 'Q2'
        when month({{ date_column }}) in (
            (({{ fiscal_start_month }} + 5) % 12) + 1,
            (({{ fiscal_start_month }} + 6) % 12) + 1,
            (({{ fiscal_start_month }} + 7) % 12) + 1
        ) then 'Q3'
        else 'Q4'
    end

{% endmacro %}
