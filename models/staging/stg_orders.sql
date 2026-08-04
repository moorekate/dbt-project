select
    order_id,
    user_id,
    book_id,
    revenue

from {{ source('raw','orders') }}
