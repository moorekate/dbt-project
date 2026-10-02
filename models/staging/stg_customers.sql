with source as (

    select *
    from {{ source('raw','customers') }}

),

renamed as (

    select
        customer_id,
        email,
        cast(created_at as date) as created_at
    from source

)

select *
from renamed