-- MODEL NOTES: USES A DATE SPINE TABLE (reporting periods) + STATE HISTORY (valid intervals)
-- GRAIN: One row per month||subscription state. (One row per month when filtered to a specific sub state).
-- QUESTION: How many subscriptions were active by the end of X month?
-- CONTAINS: State metrics (X was true at a point in time)

with months as ( -- DATE SPINE

    select *
    from {{ source('raw', 'months') }}

),


subscription_state_history as (

    select *
    from {{ ref('int_subscription_state_history') }}

),

final as (
select
    m.month_start,
    ssh.subscription_state,
    count(distinct ssh.subscription_id) AS ct_subscriptions
from months AS m
left join subscription_state_history AS ssh
    -- answers q: does the validity interval cover month-end?
    on ssh.valid_from <= m.month_end -- state had already begun by month-end
    and (ssh.valid_to > m.month_end or ssh.valid_to is null) -- state hadn't ended yet at month-end
where subscription_state = 'active' and m.month_end <= current_date()
group by 1,2
order by 1 DESC
)

select *
from final

