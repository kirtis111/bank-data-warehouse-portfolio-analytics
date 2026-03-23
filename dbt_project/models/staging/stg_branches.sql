with source as (

    select * from {{ source('raw', 'branch_master') }}

),

provinces as (

    select * from {{ ref('ref_provinces') }}

),

renamed as (

    select
        b.branch_code,
        trim(b.branch_name)                         as branch_name,
        trim(b.city)                                as city,
        upper(trim(b.province_code))                as province_code,
        upper(left(regexp_replace(b.postal_code, ' ', ''), 3)) as postal_code_fsa,

        -- enrich with regional grouping from the provinces seed
        p.province_name,
        p.region,
        p.is_atlantic,
        p.is_prairie,

        -- CMA is NULL for rural branches outside Statistics Canada-defined metro areas
        trim(b.cma_name)                            as cma_name,
        b.cma_name is not null                      as is_metro_branch,

        upper(trim(b.branch_type))                  as branch_type,
        coalesce(b.is_active, true)                 as is_active,

        b._loaded_at

    from source b
    left join provinces p
        on upper(trim(b.province_code)) = p.province_code

)

select * from renamed
