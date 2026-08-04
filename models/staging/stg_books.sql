select
    book_id,
    title,
    category

from {{ source('raw','books') }}
-- previously {{ ref('books') }}
