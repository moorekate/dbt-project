-- MODEL NOTES:
-- Event types can be: started, plan_changed, cancellation_requested, canceled
-- Goal: Figure out the current state of each subscription from its event history. 
-- Grain: Grain: One row per subscription + the subscription status

-- MODELING NOTES:
-- event_type: 'started', 'plan_changed' --> active
-- event_type: 'canceled' --> canceled
-- What about the 'cancellation_requested' event type? 
-- Do we consider a subscription canceled as soon as it's requested, 
-- or when the current subscription period ends? (we have a current_period_end timestamp!)
-- What about a third sub status, such as 'cancellation_pending'? 

-- example from 'int_subscription_event_enriched' (cust_005, sub_005)
-- Sports Monthly - started - event_at: (2026-03-01) --> started_at: (2026-03-01) --> active
-- Sports Monthly - cancellation_requested - event_at: (2026-05-20) --> canceled_at: (2026-05-20) --> canceled or active?
-- Sport Monthly - canceled - current_period_end: (2026-06-01) --> event_at: (2026-06-01) --> canceled

with subscription_events_enriched as (
    select * 
    from {{ ref('int_subscription_events_enriched') }}
),

subscriptions as (
    select *
    from {{ ref('subscriptions') }}
),

latest_subscription_events as (
    select 
        se.subscription_id,
        se.event_type,
        se.current_period_end
    from subscription_events_enriched AS se
    where se.event_order = (
        select max(se2.event_order)
        from subscription_events_enriched AS se2
        where se2.subscription_id = se.subscription_id
        )
),

final as (
select s.* exclude (status),
case
    when lse.event_type IN('canceled','cancellation_requested') then 'canceled'
    when lse.event_type IN('started','plan_changed') then 'active'
    -- invent a possible pending state for 'cancellation_requested'?
    else null end as subscription_current_state
from subscriptions as s
left join latest_subscription_events as lse
    on s.subscription_id=lse.subscription_id
    )

select *
from final








