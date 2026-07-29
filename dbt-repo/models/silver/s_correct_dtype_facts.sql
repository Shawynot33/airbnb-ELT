{{
    config(
        unique_key='listing_unique_id',
        alias='s_airbnb_listings'
    )
}}
-- Select correct source
WITH source AS (

    SELECT * FROM {{ ref('b_facts') }}

),
-- Ensure columns are in the correct datatype
renamed AS (
    SELECT
        listing_unique_id,
        listing_id,
        CAST(scrape_id AS BIGINT) AS scrape_id,
        TO_DATE(scraped_date, 'YYYY-MM-DD') AS scraped_date,
        host_id,
        INITCAP(COALESCE(NULLIF(host_name, 'NaN'), 'Unknown')) AS host_name,
        TO_DATE(host_since, 'DD/MM/YYYY') AS host_since,
        
        -- If missing, assume 'f' (false)
        COALESCE(NULLIF(host_is_superhost, 'NaN'), 'f') AS host_is_superhost,

        -- Clean text and fill missing with 'Unknown' for neighbourhoods
        INITCAP(COALESCE(NULLIF(host_neighbourhood, 'NaN'), 'Unknown')) AS host_neighbourhood,
        INITCAP(COALESCE(NULLIF(listing_neighbourhood, 'NaN'), 'Unknown')) AS listing_neighbourhood,
        INITCAP(COALESCE(NULLIF(property_type, 'NaN'), 'Unknown')) AS property_type,
        INITCAP(COALESCE(NULLIF(room_type, 'NaN'), 'Unknown')) AS room_type,

        -- Replace missing numerics safely
        CAST(COALESCE(NULLIF(accommodates, 'NaN'), '1') AS INTEGER) AS accommodates,
        CAST(NULLIF(NULLIF(price, 'NaN'), '') AS NUMERIC(10,2)) AS price,

        -- Default missing availability to 'f'
        COALESCE(NULLIF(has_availability, 'NaN'), 'f') AS has_availability,

		CAST(COALESCE(NULLIF(availability_30, 'NaN'), '0') AS INTEGER) AS availability_30,
        CAST(COALESCE(NULLIF(number_of_reviews, 'NaN'), '0') AS INTEGER) AS number_of_reviews,
        CAST(COALESCE(NULLIF(review_scores_rating, 'NaN'), '0') AS INTEGER) AS review_scores_rating,
        CAST(COALESCE(NULLIF(review_scores_accuracy, 'NaN'), '0') AS INTEGER) AS review_scores_accuracy,
        CAST(COALESCE(NULLIF(review_scores_cleanliness, 'NaN'), '0') AS INTEGER) AS review_scores_cleanliness,
        CAST(COALESCE(NULLIF(review_scores_checkin, 'NaN'), '0') AS INTEGER) AS review_scores_checkin,
        CAST(COALESCE(NULLIF(review_scores_communication, 'NaN'), '0') AS INTEGER) AS review_scores_communication,
        CAST(COALESCE(NULLIF(review_scores_value, 'NaN'), '0') AS INTEGER) AS review_scores_value
    FROM source
    WHERE host_since NOT IN ('NaN', '')
),
deduped AS (
    SELECT *
    FROM (
        SELECT *,
            ROW_NUMBER() OVER (PARTITION BY listing_unique_id ORDER BY scraped_date DESC) AS rn
        FROM renamed
    ) t
    WHERE rn = 1
)

SELECT * FROM deduped