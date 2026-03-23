-- dim_product
--
-- Product dimension. Type 1 — full refresh from the product catalogue.
-- OSFI risk weights are joined from the ref_osfi_product_weights seed.
-- Changes to RWA weights (e.g. after an OSFI guideline revision) flow in automatically
-- when the seed is updated and dbt is re-run.

with products as (

    select * from {{ ref('stg_products') }}

),

final as (

    select
        {{ dbt_utils.generate_surrogate_key(['product_code']) }}
                                as product_key,
        product_code,
        product_name,
        product_category,
        is_regulated_deposit,
        is_loan_product,
        is_deposit_product,
        osfi_product_type_name,
        rwa_weight_pct,
        rwa_category,
        basel_asset_class,
        is_retail_exposure,
        ifrs9_default_stage

    from products

)

select * from final
