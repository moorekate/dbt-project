-- MODEL NOTES: Building an incremental model off of 'stg_subscription_events' 
-- (which is currently a view), for use as the canconical input for downstream 
-- models involving subscription events

{{
    config(
        materialized='incremental',
        unique_key='event_id',
        incremental_strategy='merge'
    )
}}

with subscription_events as (

    select *
    from {{ ref('stg_subscription_events') }}

    {% if is_incremental() %} -- this is Jinja, not SQL
    -- only include the following SQL when this is an incremental run, i.e. any run other than the first-ever run

        where event_at >= (
            select max(event_at) - interval '3 days'
            from {{ this }}
        )

    {% endif %}

)

select *
from subscription_events