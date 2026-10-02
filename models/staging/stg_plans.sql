with source as (

    select *
    from {{ source('raw','plans') }}

),

renamed as (

    select
        plan_id,
        plan_name,
        billing_interval,
        list_price
    from source

)

select *
from renamed