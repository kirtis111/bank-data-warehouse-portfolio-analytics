with source as (

    select * from {{ source('raw', 'crm_customers') }}

),

-- The CRM sends a daily full extract, so there can be multiple rows per customer_id
-- (one per snapshot_date). We keep only the most recent snapshot for each customer.
-- Historical snapshots drive SCD2 in dim_customer — don't discard them if building
-- that model from scratch; this view intentionally shows the current state only.
deduped as (

    select *
    from source
    qualify row_number() over (
        partition by customer_id
        order by snapshot_date desc, _loaded_at desc
    ) = 1

),

renamed as (

    select
        -- keys
        customer_id,

        -- name — kept as-is for internal use; never expose in public-facing output
        -- PIPEDA classification: Confidential
        trim(first_name)                                  as first_name,
        trim(last_name)                                   as last_name,
        trim(first_name) || ' ' || trim(last_name)        as full_name,

        -- contact details — phone masked to area code only per data handling standards
        -- PIPEDA classification: Confidential
        lower(trim(email_address))                        as email_address,
        left(regexp_replace(phone_number, '[^0-9]', ''), 3) as phone_area_code,

        -- date of birth — kept as-is; only expose to compliance and AML teams
        -- PIPEDA classification: Confidential
        date_of_birth::date                               as date_of_birth,

        -- SIN: source system hashes before writing to raw; we carry the hash only
        -- PIPEDA classification: Restricted
        sin_hash,

        -- address
        -- PIPEDA classifications vary by field — see ref_pipeda_classification
        trim(street_address)                              as street_address,
        trim(city)                                        as city,
        upper(trim(province_code))                        as province_code,
        -- FSA only (first 3 characters of postal code) for analytical purposes
        upper(left(regexp_replace(postal_code, ' ', ''), 3)) as postal_code_fsa,

        -- segmentation attributes
        income_band,
        credit_score_band,
        relationship_manager_id,

        -- PIPEDA classification column used by mart-layer security filtering
        -- and for the CDO's quarterly PIPEDA audit
        'Confidential'                                    as pipeda_classification,

        -- record state
        coalesce(is_deleted, false)                       as is_deleted,
        snapshot_date::date                               as snapshot_date,
        _loaded_at

    from deduped

)

select * from renamed
