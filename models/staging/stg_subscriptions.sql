with source as (

    select *
    from {{ source('raw','subscriptions') }}

),

renamed as (

    select
        subscription_id,
        customer_id,
        plan_id,
        status,
        cast(started_at as date) as started_at,
        cast(canceled_at as date) as canceled_at,
        cast(current_period_end as date) as current_period_end,
        cast(updated_at as timestamp) as updated_at

    from source

)

select * from renamed
