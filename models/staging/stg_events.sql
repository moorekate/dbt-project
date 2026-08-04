select
    event_id,
    user_id,
    book_id,
    lower(event_type) as event_type

from {{ source('raw','events') }}