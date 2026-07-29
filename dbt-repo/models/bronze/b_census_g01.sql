-- Census General 01 LGA
{{
    config(
        unique_key='lga_code_2016',
        alias='census_g01_lga'
    )
}}

select * from {{ source('raw', 'census_g01_lga') }}