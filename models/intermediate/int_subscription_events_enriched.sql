-- MODEL NOTES:
-- Event types can be: started, plan_changed, cancellation_requested, canceled
-- Goal: Reconstructing the lifecycle of a subscription
-- Grain: One row per subscription event, enriched with customer and plan information
-- plus subscription event ordering

with subscription_events as (

    select *
    from {{ ref('stg_subscription_events') }}

),

customers as (

    select *
    from {{ ref('stg_customers') }}

),

subscriptions as (

    select *
    from {{ ref('stg_subscriptions') }}

),

plans as (

    select *
    from {{ ref('stg_plans') }}

),

ranked_events as (

    select
        *,
        row_number() over (
            partition by subscription_id
            order by event_at asc
        ) as event_order

    from subscription_events
),

joined AS (
select
    c.customer_id,
    s.subscription_id,
    s.status, -- pretending this doesn't exist for now
    s.started_at,
    s.canceled_at,
    s.updated_at,
    s.current_period_end,
    re.event_id,
    re.event_type,
    re.event_at,
    re.event_order,
    p.plan_name

from customers as c

left join subscriptions as s
    using (customer_id)

left join ranked_events as re 
    using (subscription_id)
    
left join plans AS p 
  on re.plan_id = p.plan_id

order by customer_id, event_order ASC
)

select * 
from joined
