with source as (

    select * from {{ source('raw', 'product_master') }}

),

osfi_weights as (

    select * from {{ ref('ref_osfi_product_weights') }}

),

renamed as (

    select
        p.product_code,
        trim(p.product_name)                        as product_name,
        upper(trim(p.product_category))             as product_category,
        coalesce(p.is_regulated_deposit, false)     as is_regulated_deposit,

        -- OSFI classification from seed — joined on product_code
        -- NULL for products not in the seed (shouldn't happen in prod; flag in testing)
        w.product_type_name                         as osfi_product_type_name,
        w.rwa_weight_pct,
        w.rwa_category,
        w.basel_asset_class,
        w.is_retail                                 as is_retail_exposure,
        w.ifrs9_default_stage,

        -- derived flags for reporting convenience
        p.product_category in ('MORTGAGE', 'PERSONAL_LOAN', 'CREDIT_CARD',
                               'LINE_OF_CREDIT', 'COMMERCIAL_LOAN')
                                                    as is_loan_product,
        p.product_category in ('DEPOSIT', 'INVESTMENT')
                                                    as is_deposit_product,

        p._loaded_at

    from source p
    left join osfi_weights w
        on upper(trim(p.product_code)) = upper(trim(w.product_type_code))

)

select * from renamed
