{{
    config(
        unique_key='host_id',
        alias='g_dim_host'
    )
}}

WITH source AS (

    SELECT * FROM {{ ref('host_info_snapshot') }}

),

cleaned AS (
    SELECT
        host_id,
        host_name,
        host_since,
        host_is_superhost,
        host_neighbourhood,
        CASE 
            WHEN dbt_valid_from = (SELECT min(dbt_valid_from) FROM source)
            THEN '1900-01-01'::timestamp
            ELSE dbt_valid_from
        END AS dbt_valid_from,
        dbt_valid_to AS dbt_valid
    FROM source
),

unknown AS (
    SELECT
        '0' AS host_id,
        'unknown' AS host_name,
        CURRENT_DATE AS host_since,
        'f' AS host_is_superhost,
        'unknown' AS host_neighbourhood,
        '1900-01-01'::timestamp AS valid_from,
        null::timestamp AS valid_to
)

SELECT * FROM unknown
UNION ALL
SELECT * FROM cleaned