with source as (

    select * from {{ source('raw', 'gl_codes') }}

),

renamed as (

    select
        upper(trim(gl_code))                        as gl_code,
        trim(gl_description)                        as gl_description,
        upper(trim(osfi_line_item))                 as osfi_line_item,

        -- flag GL codes that map to OSFI regulatory return line items
        osfi_line_item is not null                  as has_osfi_mapping,

        _loaded_at

    from source

)

select * from renamed
