{{
    config(
        unique_key='lga_code', 
        alias='s_nsw_code'
    )
}}
-- Select correct source
WITH source AS (

    SELECT * FROM {{ ref('b_nsw_code') }}

),
-- Ensure columns are in the correct datatype
renamed AS (
    SELECT
        CONCAT('LGA', lga_code) AS lga_code,
        INITCAP(lga_name) AS lga_name
    FROM source
)

SELECT * FROM renamed