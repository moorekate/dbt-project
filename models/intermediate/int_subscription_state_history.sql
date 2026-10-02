-- MODEL NOTES:
-- Good Question: How many subscriptions were active, pending cancellation, or canceled on any particular date?
-- Extension: How many subscriptions were active on each day throughout a month? -> DATE SPINE

-- Answer Query: Date given 2026-10-01
-- Helpful Diagram:  valid_from --------> X <-------- valid_to
--    select 
--        subscription_state,
--        count(distinct subscription_id) as subscriptions
--    from int_subscription_state_history
--    -- BETWEEN doesn't allow NULLs, and remember we have NULLs for valid_to!
--    where valid_from <= '2026-10-01'
--        and (valid_to > '2026-10-01'or valid_to is null)
--     -- and subscription_state = '<subscription_state>' -- filtering to a aparticular state
--    group by subscription_state

-- MODEL SQL STARTS HERE

with subscription_events as (

    select *
    from {{ ref('int_subscription_events_enriched') }}

),

joined as (
select 
    se.subscription_id,
    case -- reused current state logic!
        when event_type in ('started', 'plan_changed') then 'active'
        when event_type = 'cancellation_requested' then 'pending cancellation'
        when event_type = 'canceled' then 'canceled'
    else null end as subscription_state, 
    se.event_at AS valid_from,
    lead(se.event_at) over ( -- gets the next row's timestamp per subscription id!
        partition by se.subscription_id
        order by se.event_at
    ) as valid_to -- NULL is the latest known state, and we don't know yet when it ends
from subscription_events AS se
order by subscription_id, valid_from DESC
)

select *
from joined