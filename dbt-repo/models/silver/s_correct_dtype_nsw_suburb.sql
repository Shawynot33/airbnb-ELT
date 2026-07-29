{{
    config(
        unique_key='lga_code', 
        alias='s_nsw_suburb'
    )
}}
-- Select correct source
WITH suburb_source AS (

    SELECT
        INITCAP(lga_name) AS lga_name,
        INITCAP(suburb_name) AS suburb_name
    FROM {{ ref('b_nsw_suburb') }}

),

code_source AS (

    SELECT * FROM {{ ref('s_correct_dtype_nsw_code')}}

),
-- Ensure columns are in the correct datatype
-- Combine the code and suburb tables via lga_name
renamed AS (

    SELECT
        code.lga_code AS lga_code,
        code.lga_name AS lga_name,
        sub.suburb_name AS suburb_name
    FROM suburb_source sub
    LEFT JOIN code_source code
    ON sub.lga_name = code.lga_name

)

SELECT * FROM renamed
