{{
    config(
        unique_key='listing_unique_id',
        alias='g_facts_listing'
    )
}}

WITH source AS (

    SELECT * FROM {{ ref('listing_info_snapshot') }}

),

cleaned AS (
    SELECT
        listing_unique_id,
        scraped_date,
        listing_id,
        host_id,
        price,
        has_availability,
        availability_30,
        number_of_reviews,
        review_scores_rating,
        review_scores_accuracy,
        review_scores_cleanliness,
        review_scores_checkin,
        review_scores_communication,
        review_scores_value,
        CASE
            WHEN dbt_valid_from = (SELECT min(dbt_valid_from) FROM source)
            THEN '1990-01-01'::timestamp
            ELSE dbt_valid_from
        END AS valid_from,
        dbt_valid_to AS valid_to
    FROM source
),

unknown AS (
    SELECT
        '0' AS listing_unique_id,
        CURRENT_DATE AS scraped_date,
        '0' AS listing_id,
        '0' AS host_id,
        0 AS price,
        'f' AS has_availability,
        0 AS availability_30,
        0 AS number_of_reviews,
        0 AS review_scores_rating,
        0 AS review_scores_accuracy,
        0 AS review_scores_cleanliness,
        0 AS review_scores_checkin,
        0 AS review_scores_communication,
        0 AS review_scores_value,
        '1900-01-01'::timestamp AS valid_from,
        null::timestamp AS valid_to
)

SELECT * FROM unknown
UNION ALL
SELECT * FROM cleaned