-- MODEL NOTES:
-- GRAIN: One row per month||event_type.
-- QUESTION: How many subscriptions activated/canceled during each month?
-- CONTAINS: Flow metrics (what happened during a period of time, based on events)

with subscription_events as (
    select *
    from {{ref('int_subscription_events_enriched')}}
),

subs_by_event as (
select
count(distinct se.subscription_id) AS ct_subscriptions,
event_type, -- event type determines active status here, even if the status field has already changed
DATE_TRUNC('month',event_at) AS event_happened_month
from subscription_events AS se
group by 2,3
order by 3,2 DESC
)

select *
from subs_by_event



