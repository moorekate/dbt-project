with source as (

    select *
    from {{ source('raw','subscription_events') }}

),

renamed as (

    select
        event_id,
        subscription_id,
        event_type,
        cast(event_at as timestamp) as event_at,
        plan_id,
        cast(loaded_at as timestamp) as loaded_at

    from source

)

select * from renamed
