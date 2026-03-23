with source as (

    select * from {{ source('raw', 'loan_originations') }}

),

renamed as (

    select
        -- keys
        loan_id,
        customer_id,
        product_code,
        branch_code,

        -- surrogate key
        {{ dbt_utils.generate_surrogate_key(['loan_id']) }} as loan_key,

        -- dates
        origination_date::date                  as origination_date,
        maturity_date::date                     as maturity_date,

        -- monetary amounts — source stores cents
        {{ cents_to_dollars('original_principal_cents') }} as original_principal_cad,

        -- interest rate — source stores basis points (e.g. 525 = 5.25%)
        -- Convert to percentage for readability. Regulatory calculations use percent.
        round(interest_rate_bps::decimal / 100, 4) as interest_rate_pct,

        -- loan term in months (calculated, not stored in source)
        datediff(
            'month',
            origination_date::date,
            maturity_date::date
        )                                       as term_months,

        amortization_months,

        -- loan status from origination system
        upper(trim(loan_status))                as loan_status_code,

        -- flag for non-performing (loose definition — use IFRS 9 staging in
        -- int_loan_performance for regulatory reporting)
        case
            when upper(trim(loan_status)) in ('IN_ARREARS', 'WRITTEN_OFF', 'FORECLOSURE')
            then true
            else false
        end                                     as is_non_performing,

        _loaded_at

    from source

)

select * from renamed
