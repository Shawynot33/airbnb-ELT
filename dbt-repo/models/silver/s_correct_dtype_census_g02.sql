{{
    config(
        unique_key='lga_code', 
        alias='s_census_g02'
    )
}}
-- Select correct source
WITH source AS (

    SELECT * FROM {{ ref('b_census_g02') }}

),
-- Ensure columns are in the correct datatype
renamed AS (

    SELECT 
        lga_code_2016 AS lga_code,
        CAST(median_age_persons AS SMALLINT) AS median_age_persons,
        CAST(median_mortgage_repay_monthly AS SMALLINT) AS median_mortgage_repay_monthly,
        CAST(median_tot_prsnl_inc_weekly AS SMALLINT) AS median_tot_prsnl_inc_weekly,
        CAST(median_rent_weekly AS SMALLINT) AS median_rent_weekly,
        CAST(median_tot_fam_inc_weekly AS SMALLINT) AS median_tot_fam_inc_weekly,
        CAST(average_num_psns_per_bedroom AS NUMERIC(5,2)) AS average_num_psns_per_bedroom,
        CAST(median_tot_hhd_inc_weekly AS SMALLINT) AS median_tot_hhd_inc_weekly,
        CAST(average_household_size AS NUMERIC(5,2)) AS average_household_size
    FROM source
)

SELECT * FROM renamed