-- dim_date
--
-- Date dimension spanning 2010-01-01 to 2035-12-31.
-- Every analytical model that needs date attributes joins here on date_key (integer YYYYMMDD).
--
-- Fiscal year convention: November year-end.
-- See docs/decisions/dec_003_fiscal_year_convention.md.
--
-- Bank holidays: Ontario and federally-observed holidays only.
-- See seeds/ref_bank_holidays.csv and its update procedure in seeds/_seeds.yml.

with date_spine as (

    {{
        dbt_utils.date_spine(
            datepart = 'day',
            start_date = "cast('" ~ var('project_start_date') ~ "' as date)",
            end_date   = "cast('" ~ var('project_end_date')   ~ "' as date)"
        )
    }}

),

holidays as (

    select holiday_date from {{ ref('ref_bank_holidays') }}

),

calendar as (

    select
        cast(date_day as date)                                  as calendar_date,

        -- integer key in YYYYMMDD format — used as FK in fact tables
        cast(to_char(date_day, 'YYYYMMDD') as integer)          as date_key,

        -- calendar attributes
        year(date_day)                                          as calendar_year,
        month(date_day)                                         as calendar_month,
        day(date_day)                                           as calendar_day,
        to_char(date_day, 'Month')                              as month_name,
        to_char(date_day, 'Mon')                                as month_abbr,
        quarter(date_day)                                       as calendar_quarter,
        'Q' || quarter(date_day)                                as calendar_quarter_name,
        dayofweek(date_day)                                     as day_of_week,       -- 0=Sun
        dayofweekiso(date_day)                                  as day_of_week_iso,   -- 1=Mon
        to_char(date_day, 'Day')                                as day_name,
        to_char(date_day, 'Dy')                                 as day_abbr,
        dayofyear(date_day)                                     as day_of_year,
        weekofyear(date_day)                                    as week_of_year,

        -- business day flag: Mon-Fri and not a bank holiday
        dayofweekiso(date_day) between 1 and 5                  as is_weekday,

        -- fiscal year — November year-end per dec_003
        {{ fiscal_year('date_day') }}                           as fiscal_year,
        {{ fiscal_quarter('date_day') }}                        as fiscal_quarter,
        'FY' || {{ fiscal_year('date_day') }} || '-'
            || {{ fiscal_quarter('date_day') }}                 as fiscal_period_label,

        -- month-end / quarter-end / year-end flags
        date_day = last_day(date_day)                           as is_month_end,
        date_day = last_day(date_day)
            and month(date_day) in (2, 5, 8, 11)               as is_calendar_quarter_end,

        -- relative to today
        datediff('day', date_day, current_date())               as days_ago

    from date_spine

),

with_holidays as (

    select
        c.*,
        h.holiday_date is not null                              as is_bank_holiday,
        c.is_weekday and h.holiday_date is null                 as is_business_day

    from calendar c
    left join holidays h
        on c.calendar_date = h.holiday_date

)

select * from with_holidays
order by calendar_date
