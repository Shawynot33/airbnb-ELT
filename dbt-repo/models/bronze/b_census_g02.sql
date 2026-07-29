-- Census General 02 LGA
{{
    config(
        unique_key='lga_code_2016',
        alias='census_g02_lga'
    )
}}

select * from {{ source('raw', 'census_g02_lga') }}