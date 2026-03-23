with source as (

    select * from {{ source('raw', 'core_transactions') }}

),

renamed as (

    select
        -- keys
        transaction_id,
        customer_id,
        account_id,
        branch_code,
        product_code,

        -- surrogate key for fact table joins
        {{ dbt_utils.generate_surrogate_key(['transaction_id']) }} as transaction_key,

        -- dates
        transaction_date::date                            as transaction_date,
        date_trunc('month', transaction_date::date)       as transaction_month,

        -- monetary — source stores cents as integer, convert to decimal dollars
        {{ cents_to_dollars('amount_cents') }}            as amount_cad,

        -- a positive amount_cents is a credit to the account (deposit, interest received, etc.)
        -- a negative amount_cents is a debit (withdrawal, fee, etc.)
        case when amount_cents >= 0 then 'CREDIT' else 'DEBIT' end as debit_credit_indicator,

        -- transaction attributes
        upper(trim(transaction_type))                     as transaction_type_code,
        upper(trim(channel_code))                         as channel_code,

        coalesce(is_internal_transfer, false)             as is_internal_transfer,

        -- FINTRAC large cash flag
        -- Per PCMLTFA s.9(1): single cash transaction >= $10,000 CAD must be reported.
        -- Cash types only — EFT and wire transfers are excluded per FINTRAC guidelines.
        -- See ref_fintrac_thresholds and docs/regulatory/fintrac_large_cash_procedure.md
        case
            when transaction_type in ('CASH_DEP', 'CASH_WD')
                and abs({{ cents_to_dollars('amount_cents') }}) >= 10000.00
            then true
            else false
        end                                               as is_large_cash_transaction,

        -- pipeline metadata
        _loaded_at

    from source

)

select * from renamed
