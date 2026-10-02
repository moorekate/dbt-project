## GENERIC DATA TESTS ##
- a reusable, parameterized SQL query that checks your data for quality or integrity issues (i.e. a data quality check)

SKELETON 
models:
  - name: MODEL_NAME

    columns:
      - name: COLUMN_NAME
        data_tests:
          - TEST_NAME

EXAMPLE
models:
  - name: stg_subscription_events

    columns:
      - name: event_id
        data_tests:
          - unique
          - not_null

## Types of built-in generic data tests: ##
**(1) unique** - use for when a column must uniquely identify the grain
**(2) not_null** -  use to test columns that should contain absolutely NO null rows
    - ex. subscription_id, event_id, event_at, customer_id
    - some columns are intended to be null! don't use mindlessly!
## NOTE: unique and not_null are the MOST COMMON, use on the key where appropriate!##
**(3) accepted_values** - does a field only contain accepted values?
    - use for: controlled fields like subscription state or event type

more specific config:
columns:
    - name: subscription_state
    data_tests:
        - accepted_values:
            arguments:
                values:
                    - active
                    - pending_cancellation
                    - canceled

**(4) relationships** - tests whether a **foreign key** actually corresponds to a record in the table it;s supposed to reference/join to

more specific config:
columns:
    - name: subscription_id
  data_tests:
    - relationships:
        arguments:
          to: ref('stg_subscriptions') -- joins to what model/table?
          field: subscription_id -- joins on what field?
Ex. In this example, we;re checking whether a valid subscritpion exists in the subscriptions table that an event is saying it acted upon. 

## How to choose what generic tests you need ##
- Pay attention to your grain!
- One row per x --> unique, not_null

## SINGULAR DATA TESTS ## i.e. custom business rules or INVARIANTS - things we DO NOT want to occur in our business logic ##
Use when: I need to test something more specific than unique/not_null/accepted_values/relationships

**tests/** -- written into it's own directory
    **test_filename.sql** -- as an individual file per test
        -- SQL defines the test evaluation criteria as a row pull
        -- Rows returned --> **FAIL**

## Good subscription-domain singular tests: ##
    ex1. Susbcription cancellation cannot precede subscription start
        select *
        from {{ ref('stg_subscriptions') }}

        where canceled_at < started_at   

    ex2. Validity intervals cannot go backwards
        select *
        from {{ ref('int_subscription_state_history') }}

        where valid_to <= valid_from
    
    ex3. Canceled subscription should have a non-null 'canceled_at' 

        select *
        from {{ ref('int_subscription_current_state') }}

        where subscription_state = 'canceled'
            and canceled_at is null

**Can also be used for COMPLETENESS checks**
- Required values --> not_null
- Referenced records --> relationships
- An entire day's data --> custom test comparing expected dates against dates present
- Part of a batch --> Custom test comparing received row counts with an upstream batch count
- An unusual amount of data --> Custom test or package test checking volume against an expected threshold

**example** a singular test checking yesterday’s subscription events:
-- tests/subscription_events_volume.sql

select count(*) as row_count
from {{ source('raw', 'subscription_events') }}
where cast(event_at as date) = current_date - interval '1 day'
having count(*) < 100

## UNIT TESTS ##    **Test the CODE, not the DATA!**
- use static inputs
- can run before the full model is materialized

dbt recommends unit tests for:
    - date math
    - window functions
    - complicated CASE expressions
    - edge cases
    - models with important transformation logic

**SKELETON SETUP**
unit_tests:
  - name: NAME_OF_TEST
    model: MODEL_BEING_TESTED

    given:
      - input: ref('UPSTREAM_MODEL')
        rows:
          - {column_1: value, column_2: value}
          - {column_1: value, column_2: value}

    expect:
      rows:
        - {output_column_1: expected_value, output_column_2: expected_value}

## dbt Source Freshness Checks ##
- Did my upstream source data arrive when it was supposed to?
→ applied to source data
→ checks latest arrival/update time
→ detects stale upstream data

Where are source-freshness checks configured in dbt?
- configured in the YAML where you define your sources (_sources.yml file)

sources:
  - name: raw
    tables:
      - name: subscription_events

        config:
          freshness:
            warn_after:
              count: 1
              period: hour
            error_after:
              count: 6
              period: hour

          loaded_at_field: event_at

How are freshness checks run?
Locally --> dbt source freshness (command)
Production --> configure your dbt deployment/orchestrator to run freshness checks on a schedule
    
















