with source as (

    select * from {{ source('raw', 'loan_payments') }}

),

renamed as (

    select
        payment_id,
        loan_id,

        payment_date::date                          as payment_date,

        {{ cents_to_dollars('amount_cents') }}       as amount_received_cad,
        {{ cents_to_dollars('principal_cents') }}    as principal_applied_cad,
        {{ cents_to_dollars('interest_cents') }}     as interest_applied_cad,

        upper(trim(payment_status))                 as payment_status,

        -- days past due relative to scheduled payment date
        -- The source system provides the scheduled_date for each payment;
        -- we calculate DPD here so int_loan_performance can use it without re-deriving it.
        -- For MISSED payments, DPD is calculated from scheduled_date to today.
        -- For RECEIVED payments, DPD is 0 (or negative if early — floored at 0).
        case
            when upper(trim(payment_status)) = 'RECEIVED'
                then 0
            when upper(trim(payment_status)) = 'MISSED'
                then greatest(
                    datediff('day', scheduled_date::date, current_date()),
                    0
                )
            when upper(trim(payment_status)) = 'PARTIAL'
                then greatest(
                    datediff('day', scheduled_date::date, current_date()),
                    0
                )
            else 0
        end                                         as days_past_due,

        scheduled_date::date                        as scheduled_date,

        _loaded_at

    from source

)

select * from renamed
