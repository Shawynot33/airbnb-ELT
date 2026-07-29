-- airbnb_listings.sql
{{
    config(
        unique_key='listing_unique_id',
        alias='airbnb_listings'
    )
}}

select
    {{ dbt_utils.generate_surrogate_key(['listing_id', 'scraped_date']) }} as listing_unique_id,
    *
from {{ source('raw', 'airbnb_listings') }}
