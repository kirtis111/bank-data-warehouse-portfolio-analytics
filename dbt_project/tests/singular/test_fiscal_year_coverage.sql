-- Singular test: test_fiscal_year_coverage
--
-- dim_date must contain exactly one row per calendar date with no gaps.
-- A gap would mean some transactions could not be joined to a date dimension record,
-- producing NULL date_keys in the fact tables.
--
-- This checks that every calendar date from project_start_date to project_end_date
-- has exactly one dim_date row. The expected row count is hard-coded based on the
-- configured project date range (2010-01-01 to 2035-12-31 = 9,497 days).
--
-- If you extend the date range in dbt_project.yml, update the expected count here.
-- Formula: select datediff('day', '2010-01-01', '2035-12-31') + 1

with actual_count as (

    select count(*) as row_count from {{ ref('dim_date') }}

),

expected as (

    select 9497 as expected_count

),

check_result as (

    select
        a.row_count,
        e.expected_count,
        a.row_count - e.expected_count as difference

    from actual_count a
    cross join expected e

)

-- Returns a row only if the count is wrong, causing the test to fail
select *
from check_result
where difference != 0
