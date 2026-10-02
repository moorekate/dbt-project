-- MODEL NOTES:
-- GRAIN: One row per date
-- QUESTION: How many subscriptions were currently active by day? (NOT "activated", active)
-- Assumption: This model uses date-level state history. If we need to capture subscriptions that 
-- activate and cancel within the same day (currently doesn't), I’d preserve timestamps and use a daily 
-- overlap join.

with days as (
    select *
    from {{source('raw','days')}}
),

subscription_state_history as (
    select *
    from {{ref('int_subscription_state_history')}}
),

daily_active as (
select 
d.date_day,
count(distinct sh.subscription_id)
from days AS d
left join subscription_state_history AS sh 
    on sh.subscription_state = 'active' -- so days with zero active subs remain
    and sh.valid_from <= d.date_day
    and (sh.valid_to > d.date_day or sh.valid_to is NULL)
-- where sh.subscription_state = 'active' -- would've filtered those out 
group by date_day
)

select *
from daily_active