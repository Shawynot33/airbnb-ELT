{{
    config(
        unique_key='listing_id',
        alias='g_dim_property'
    )
}}

WITH source AS (

    SELECT * FROM {{ ref('property_info_snapshot') }}

),

cleaned AS (
    SELECT
        listing_id,
        listing_neighbourhood,
        property_type,
        room_type,
        accommodates,
        CASE
            WHEN dbt_valid_from = (SELECT min(dbt_valid_from) FROM source)
            THEN '1900-01-01'::timestamp
            ELSE dbt_valid_from
        END AS valid_from,
        dbt_valid_to AS valid_to
    FROM source
),

unknown AS (
    SELECT
        '0' AS listing_id,
        'unknown' AS listing_neighbourhood,
        'unknown' AS property_type,
        'unknown' AS room_type,
        0 AS accommodates,
        '1990-01-01'::timestamp AS valid_from,
        null::timestamp AS valid_to
)
SELECT * FROM unknown
UNION ALL
SELECT * FROM cleaned