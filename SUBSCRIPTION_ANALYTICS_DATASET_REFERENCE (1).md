# Subscription Analytics Dataset Reference

A reference for designing subscription datasets in dbt. Start with the
**business question**, then define the **grain**, then choose the
appropriate source models and transformations.

## Core Rule

Before writing SQL, ask:

1.  What question are analysts trying to answer?
2.  What should one row represent?
3.  What uniquely identifies that row?
4.  What is the grain of each input?
5.  What cardinality will each join create?
6.  Is the question about an **event**, **current state**, **historical
    state**, or **time-period metric**?

------------------------------------------------------------------------

## Core Dataset Patterns

### 1. Current Subscriptions

**Grain:** One row per subscription.

**Typical fields:** - `subscription_id` - `customer_id` -
`current_plan_id` - `subscription_state` - `started_at` -
`canceled_at` - `current_period_end`

**Answers:** - How many subscriptions are active now? - Which plan is
each subscription currently on? - What does the current subscriber base
look like?

**Pattern:** Current state.

------------------------------------------------------------------------

### 2. Subscription Events

**Grain:** One row per subscription event.

**Typical fields:** - `event_id` - `subscription_id` - `event_type` -
`event_at` - `plan_id`

**Possible event types:** - `started` - `plan_changed` -
`cancellation_requested` - `canceled` - `reactivated`

**Answers:** - What happened? - When did subscriptions start? - How many
cancellations occurred during a period? - When did customers change
plans?

**Pattern:** Event/flow data.

------------------------------------------------------------------------

### 3. Subscription State History

**Grain:** One row per subscription × state period.

**Typical fields:** - `subscription_id` - `subscription_state` -
`valid_from` - `valid_to`

Example:

  subscription_id   subscription_state     valid_from   valid_to
  ----------------- ---------------------- ------------ ------------
  sub_001           active                 2026-01-01   2026-09-15
  sub_001           pending cancellation   2026-09-15   2026-10-01
  sub_001           canceled               2026-10-01   NULL

**Answers:** - What state was this subscription in on date X? - How many
subscriptions were active at the end of a historical month? - What did
the subscriber base look like historically?

**Point-in-time condition:**

``` sql
valid_from <= reporting_date
and (
    valid_to > reporting_date
    or valid_to is null
)
```

Think of the validity interval as:

``` text
valid_from <= reporting_date < valid_to
```

**Pattern:** Historical state / SCD-II-like history.

------------------------------------------------------------------------

### 4. Monthly Subscription Metrics

**Grain:** One row per month.

**Typical fields:** - `month` - `subscriptions_started` -
`subscriptions_canceled` - `active_subscriptions_end_of_month` -
`net_subscription_change`

**Answers:** - How is the subscriber base changing over time? - How many
subscriptions started/canceled each month? - How many subscriptions were
active at each month-end?

This combines two types of metrics:

**Flow metrics --- what happened DURING the month** - starts -
cancellations - plan changes - net adds

**State/stock metrics --- what was true AS OF month-end** - active
subscriptions - pending cancellations - MRR at month-end

Remember:

> **Flow = during. State/stock = as of.**

------------------------------------------------------------------------

### 5. Customer Subscription Summary

**Grain:** One row per customer.

**Typical fields:** - `customer_id` - `first_subscription_started_at` -
`latest_subscription_started_at` - `current_active_subscription_count` -
`lifetime_subscription_count` - `has_active_subscription`

**Answers:** - What is each customer's subscription history? - How many
customers currently subscribe? - How many subscriptions has a customer
had?

Important distinction:

> A customer and a subscription are not necessarily the same grain. One
> customer may have multiple subscriptions.

------------------------------------------------------------------------

### 6. Plan Transition History

**Grain:** One row per plan transition.

**Typical fields:** - `subscription_id` - `previous_plan_id` -
`new_plan_id` - `changed_at`

Useful SQL pattern:

``` sql
lag(plan_id) over (
    partition by subscription_id
    order by event_at
) as previous_plan_id
```

**Answers:** - Which plans are customers switching from/to? - How often
do subscribers upgrade? - How often do subscribers downgrade?

Plan metadata or pricing can be joined afterward to classify transitions
as upgrades/downgrades.

------------------------------------------------------------------------

### 7. Plan Performance

**Grain:** Usually one row per plan × reporting period.

**Typical fields:** - `month` - `plan_id` - `subscriptions_started` -
`subscriptions_canceled` - `active_subscriptions_end_of_month`

**Answers:** - Which plans are growing? - Which plans experience more
cancellations? - How does the active base differ by plan?

Be careful with historical plan membership. A subscription's current
`plan_id` may not be the plan it had historically.

------------------------------------------------------------------------

### 8. Cohort Retention

**Grain:** One row per cohort × subscription age.

Example:

  ---------------------------------------------------------------------------------
  start_cohort     months_since_start   original_subscribers   retained_subscribers
  -------------- -------------------- ---------------------- ----------------------
  2026-01                           0                    100                    100

  2026-01                           1                    100                     90

  2026-01                           2                    100                     82
  ---------------------------------------------------------------------------------

**Answers:** - Do newer subscriber cohorts retain better? - What
percentage of subscribers remain after N months? - How quickly do
cohorts churn?

Usually requires: - original subscription start date/cohort - historical
subscription state - date/month spine

------------------------------------------------------------------------

### 9. Churn Dataset

**Possible grain:** One row per churn event or churn episode.

**Typical fields:** - `subscription_id` - `customer_id` - `started_at` -
`churned_at` - `tenure` - `plan_id` - relevant customer/subscription
attributes

**Answers:** - Who churned? - When did they churn? - What
characteristics did churned subscriptions have? - How long were they
subscribed before churn?

Clarify the definition of churn before building this dataset.

------------------------------------------------------------------------

### 10. Subscription Lifecycle / Tenure

**Grain:** One row per subscription.

**Typical fields:** - `subscription_id` - `started_at` - `ended_at` -
`tenure_days` - `current_state` - `number_of_plan_changes` -
`number_of_cancellation_requests` - `reactivation_count`

**Answers:** - How long do subscriptions last? - What does a typical
lifecycle look like? - How much activity occurs before churn?

------------------------------------------------------------------------

### 11. Subscription Entitlements

**Grain:** One row per subscription × product.

Possible relationship:

``` text
subscription
    ↓
plan
    ↓
plan_products
    ↓
product
```

**Typical fields:** - `subscription_id` - `plan_id` - `product_id` -
entitlement/access state

**Answers:** - What products does each subscription grant access to? -
How many subscriptions have access to product X?

**Important:** Joining a plan to multiple products changes the grain and
creates multiple rows per subscription.

------------------------------------------------------------------------

### 12. Customer Entitlements

**Grain:** One row per customer × product.

**Typical fields:** - `customer_id` - `product_id` - source
subscription - access state

**Answers:** - What can each customer access right now? - How many
unique customers have access to each product?

This may require deduplicating products when a customer has multiple
subscriptions that grant the same entitlement.

------------------------------------------------------------------------

### 13. Subscription Periodic Snapshot

**Grain:** One row per subscription × reporting date/month.

Example:

  month     subscription_id   state    plan_id
  --------- ----------------- -------- ---------
  2026-03   sub_001           active   basic
  2026-04   sub_001           active   premium

**Answers:** - What did each subscription look like at every reporting
period? - How many active subscriptions existed by plan each month?

This can make downstream historical analysis easier because analysts do
not repeatedly need validity-range joins.

Tradeoff: it produces substantially more rows than state-history data.

------------------------------------------------------------------------

### 14. Payments / Revenue Events

**Grain:** One row per financial transaction.

**Typical fields:** - `payment_id` - `subscription_id` - `customer_id` -
`amount` - `payment_at` - transaction status/type

**Answers:** - How much revenue was collected? - Which subscriptions
generated payments? - What payment activity happened during a period?

Do not assume subscription state and payment state are equivalent.

------------------------------------------------------------------------

### 15. Monthly Recurring Revenue Snapshot

**Grain:** One row per subscription × month.

**Typical fields:** - `subscription_id` - `month` - `plan_id` - `mrr` -
subscription state

**Answers:** - What was MRR at each month-end? - How did recurring
revenue change? - Which subscriptions/plans contributed to MRR?

Revenue definitions and billing rules should be clarified before
implementation.

------------------------------------------------------------------------

## Fast Question → Dataset Mapping

### "What is true right now?"

Use:

``` text
Current subscription dataset
Grain: one row / subscription
```

### "What happened?"

Use:

``` text
Subscription events
Grain: one row / event
```

### "What was true on date X?"

Use:

``` text
Subscription state history
Grain: one row / subscription × state period
```

### "How many started/canceled during each month?"

Use:

``` text
Events → aggregate by month
Grain: one row / month
Metric type: FLOW
```

### "How many were active at each month-end?"

Use:

``` text
State history + date spine
Grain: one row / month
Metric type: STATE/STOCK
```

### "How are subscriptions moving between plans?"

Use:

``` text
Plan transition dataset
Grain: one row / plan transition
```

### "What is each customer's subscription relationship?"

Use:

``` text
Customer subscription summary
Grain: one row / customer
```

### "Which products can subscribers access?"

Use:

``` text
Subscription entitlements
Grain: one row / subscription × product
```

### "How does retention differ by signup period?"

Use:

``` text
Cohort retention
Grain: one row / cohort × subscription age
```

### "Who churned and what did they look like?"

Use:

``` text
Churn dataset
Grain: one row / churn event or episode
```

------------------------------------------------------------------------

## Subscription Business Rules to Clarify

Before modeling, ask questions such as:

### Cancellation

-   Does `cancellation_requested` immediately make a subscription
    inactive?
-   Or does access continue through `current_period_end`?
-   What exactly counts as churn?

### Reactivation

-   Can canceled subscriptions reactivate?
-   Does reactivation reuse the same `subscription_id`?
-   Or does it create a new subscription?

### Customers vs Subscriptions

-   Can one customer have multiple subscriptions?
-   Can multiple subscriptions be active concurrently?
-   Are we measuring subscriptions or unique subscribers/customers?

### Plans

-   Can a subscription change plans?
-   Do we need historical plan membership?
-   Is `plan_id` mutable?
-   What constitutes an upgrade vs downgrade?

### Products / Entitlements

-   Can one plan contain multiple products?
-   Can multiple subscriptions grant the same customer the same product?

### Historical Reporting

-   Do analysts need current state only?
-   Historical state as of arbitrary dates?
-   Events occurring during periods?
-   Precomputed daily/monthly snapshots?

These answers determine the appropriate grain and modeling strategy.

------------------------------------------------------------------------

## Join / Grain Checklist

Before every join:

``` text
What is the grain of the LEFT side?
What is the grain of the RIGHT side?
What relationship is this?

1:1
1:M
M:1
M:M

What will happen to my row count?
What should the OUTPUT grain be?
```

Example:

``` text
subscriptions
1 row / subscription

JOIN

subscription_events
many rows / subscription

RESULT
many rows / subscription
```

If you expected to preserve one row per subscription, that join requires
additional aggregation/deduplication.

------------------------------------------------------------------------

## Useful SQL Patterns

### Latest record per entity

``` sql
row_number() over (
    partition by subscription_id
    order by updated_at desc
) as row_num
```

Then keep:

``` sql
where row_num = 1
```

### Previous value

``` sql
lag(plan_id) over (
    partition by subscription_id
    order by event_at
) as previous_plan_id
```

### Next event / validity boundary

``` sql
lead(event_at) over (
    partition by subscription_id
    order by event_at
) as valid_to
```

### Point-in-time state

``` sql
valid_from <= reporting_date
and (
    valid_to > reporting_date
    or valid_to is null
)
```

### Monthly event flow

``` sql
date_trunc('month', event_at)
```

Then aggregate events by reporting month.

------------------------------------------------------------------------

## dbt Layering

A useful default:

``` text
SOURCE
    ↓
STAGING
    ↓
INTERMEDIATE
    ↓
MART
```

### Staging

Use for: - renaming - casting - basic cleaning - standardized fields

Usually stays close to the source grain.

### Intermediate

Use for reusable modeling/business logic: - enriched events -
deduplicated records - current-state derivation - subscription state
history - plan transitions

### Mart

Use for business-facing datasets: - monthly subscription metrics - plan
performance - customer subscription summary - cohort retention - churn
analysis datasets

------------------------------------------------------------------------

## Interview Framework

When asked to construct a dataset, work through this order:

### 1. Business question

> What exactly do analysts need to measure?

### 2. Grain

> What should one row represent?

### 3. Key

> What uniquely identifies one row at that grain?

### 4. Inputs

> Which source/staging/intermediate datasets contain the required
> information?

### 5. Cardinality

> What happens to the grain when those inputs are joined?

### 6. Business rules

> Are cancellation, reactivation, plan changes, etc. defined clearly?

### 7. Transformation

Write the SQL only after the above is understood.

### 8. Validation

Check: - row counts - duplicate keys - nulls - expected event/state
counts - join fanout - boundary dates

### 9. Tests

Ask:

> What must always be true at this grain?

Examples: - key is unique where appropriate - key is not null - foreign
keys have valid relationships - states/event types use accepted values

### 10. Materialization

Decide whether the model should be: - view - table - incremental -
ephemeral

based on size, cost, reuse, and update behavior.

------------------------------------------------------------------------

## Core Mental Model

If stuck, classify the question:

``` text
"What is true NOW?"
→ CURRENT STATE

"What HAPPENED?"
→ EVENTS

"What was true AT TIME X?"
→ STATE HISTORY

"What happened DURING X?"
→ FLOW

"What was true AS OF X?"
→ STATE / STOCK

"How did an entity CHANGE?"
→ TRANSITIONS / WINDOW FUNCTIONS

"How is this TRENDING?"
→ PERIODIC FACT / MART
```

Then return to:

> **Business question → grain → key → inputs → cardinality →
> transformation → validation.**
