-- dim_branch
--
-- Branch dimension. Type 1 (full refresh) — branches don't change attributes frequently,
-- and historical branch attribute changes are not required for any current regulatory report.
-- If point-in-time branch tracking becomes necessary, convert to SCD2.
--
-- Includes closed branches (is_active = FALSE) so historical transactions always have
-- a matching branch dimension record.

with branches as (

    select * from {{ ref('stg_branches') }}

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['branch_code']) }}
                            as branch_key,
        branch_code,
        branch_name,
        street_address      as branch_street_address,
        city                as branch_city,
        province_code,
        province_name,
        postal_code_fsa,
        region,
        is_atlantic,
        is_prairie,
        cma_name,
        is_metro_branch,
        branch_type,
        is_active

    from branches

)

select * from final
