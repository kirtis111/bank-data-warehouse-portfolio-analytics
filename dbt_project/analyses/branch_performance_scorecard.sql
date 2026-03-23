-- branch_performance_scorecard.sql
--
-- Branch-level scorecard for the monthly management pack.
-- Ranks branches within province by deposit volume and unique customers.
--
-- Used in: Retail Banking monthly operations review
-- Cadence: Monthly, 3rd business day after month-end

{% set report_month_end = var('run_date', run_started_at.strftime('%Y-%m-%d')) %}
{% set report_month_start = "date_trunc('month', '" ~ report_month_end ~ "'::date)" %}
{% set prior_month_start  = "dateadd('month', -1, " ~ report_month_start ~ ")" %}
{% set prior_month_end    = "dateadd('day', -1, "   ~ report_month_start ~ ")" %}

with current_month as (

    select
        branch_code,
        branch_province_code,
        branch_region,
        count(*)                                                as txn_count,
        count(distinct customer_id)                             as unique_customers,
        sum(case when debit_credit_indicator = 'CREDIT'
                 and is_internal_transfer = false
                 then amount_cad end)                           as deposit_volume_cad,
        sum(case when debit_credit_indicator = 'DEBIT'
                 and is_internal_transfer = false
                 then abs(amount_cad) end)                      as withdrawal_volume_cad

    from {{ ref('fct_transactions') }}
    where transaction_date between {{ report_month_start }} and '{{ report_month_end }}'::date
      and is_internal_transfer = false
    group by 1, 2, 3

),

prior_month as (

    select
        branch_code,
        sum(case when debit_credit_indicator = 'CREDIT'
                 and is_internal_transfer = false
                 then amount_cad end)                           as prior_deposit_volume_cad

    from {{ ref('fct_transactions') }}
    where transaction_date between {{ prior_month_start }} and {{ prior_month_end }}
      and is_internal_transfer = false
    group by 1

),

branches as (

    select branch_key, branch_code, branch_name, branch_type, is_active
    from {{ ref('dim_branch') }}

),

scored as (

    select
        '{{ report_month_end }}'                                as report_date,
        b.branch_name,
        c.branch_code,
        c.branch_province_code,
        c.branch_region,
        b.branch_type,
        b.is_active,

        c.txn_count,
        c.unique_customers,
        c.deposit_volume_cad,
        c.withdrawal_volume_cad,
        c.deposit_volume_cad - c.withdrawal_volume_cad         as net_flow_cad,

        -- MoM deposit growth
        round(div0(
            c.deposit_volume_cad - p.prior_deposit_volume_cad,
            p.prior_deposit_volume_cad
        ) * 100, 2)                                             as deposit_growth_mom_pct,

        -- Rank within province
        rank() over (
            partition by c.branch_province_code
            order by c.deposit_volume_cad desc
        )                                                       as province_rank_by_deposits,

        rank() over (
            partition by c.branch_province_code
            order by c.unique_customers desc
        )                                                       as province_rank_by_customers

    from current_month c
    left join prior_month p using (branch_code)
    left join branches b using (branch_code)

)

select *
from scored
order by branch_province_code, province_rank_by_deposits
