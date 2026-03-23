-- dim_regulatory
--
-- Regulatory reference dimension. Bridges product classifications to OSFI reporting
-- line items, IFRS 9 stage definitions, and CDIC deposit insurance categories.
--
-- This dimension is the lookup table used by analyses/regulatory_capital_adequacy.sql
-- and the BCAR schedule preparation notebook.
--
-- The osfi_line_item column maps to the OSFI P&C Return Schedule 1 line items.
-- See docs/regulatory/osfi_bcar_mapping.md for the full mapping table.

with products as (

    select * from {{ ref('stg_products') }}

),

gl_codes as (

    select * from {{ ref('stg_gl_codes') }}

),

osfi_weights as (

    select * from {{ ref('ref_osfi_product_weights') }}

),

ifrs9 as (

    select * from {{ ref('ref_ifrs9_stages') }}

),

product_regulatory as (

    select
        {{ dbt_utils.generate_surrogate_key(['p.product_code']) }}
                                                    as regulatory_key,
        p.product_code,
        p.product_name,
        p.product_category,

        -- OSFI capital treatment
        w.rwa_weight_pct,
        w.rwa_category,
        w.basel_asset_class,
        w.is_retail                                 as is_retail_exposure,

        -- CDIC deposit insurance category
        case
            when p.is_regulated_deposit = true
                and p.product_category = 'DEPOSIT'
                then 'Eligible deposit — chequing/savings'
            when p.is_regulated_deposit = true
                and p.product_code like '%GIC%'
                then 'Eligible deposit — GIC/term'
            when p.is_regulated_deposit = true
                and p.product_code like '%TFSA%'
                then 'Eligible deposit — TFSA'
            when p.is_regulated_deposit = true
                and p.product_code like '%RRSP%'
                then 'Eligible deposit — RRSP'
            else 'Not eligible for CDIC coverage'
        end                                         as cdic_deposit_category,

        p.is_regulated_deposit                      as is_cdic_eligible,

        -- IFRS 9 default stage for performing loans
        w.ifrs9_default_stage,

        -- GL code linkage for OSFI return line items
        g.gl_code,
        g.osfi_line_item,
        g.has_osfi_mapping

    from products p
    left join osfi_weights w
        on p.product_code = w.product_type_code
    left join gl_codes g
        on p.product_code = g.gl_code   -- not a perfect join key; adjust when GL mapping is finalized

)

select * from product_regulatory
