with source as (

    select *
    from {{ source('raw','plan_products') }}

),

renamed as (

    select
        plan_id,
        product_id
    from source

)

select *
from renamed