-- deposit_concentration_by_province.sql
--
-- Provincial deposit share over time.
-- Used for geographic risk disclosure in the annual report and for
-- the geographic concentration section of the OSFI supervisory review.

with monthly_by_province as (

    select
        transaction_month,
        branch_province_code,
        sum(case when debit_credit_indicator = 'CREDIT'
                 and is_internal_transfer = false
                 then amount_cad end)                       as deposit_volume_cad

    from {{ ref('fct_transactions') }}
    group by 1, 2

),

monthly_total as (

    select
        transaction_month,
        sum(deposit_volume_cad)                             as total_deposit_volume_cad

    from monthly_by_province
    group by 1

),

final as (

    select
        mbp.transaction_month,
        mbp.branch_province_code,
        p.province_name,
        p.region,
        mbp.deposit_volume_cad,
        mt.total_deposit_volume_cad,
        round(mbp.deposit_volume_cad / mt.total_deposit_volume_cad * 100, 4)
                                                            as deposit_share_pct

    from monthly_by_province mbp
    inner join monthly_total mt using (transaction_month)
    left join {{ ref('ref_provinces') }} p
        on mbp.branch_province_code = p.province_code

)

select * from final
order by transaction_month, deposit_share_pct desc
