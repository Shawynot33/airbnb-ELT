-- NSW LGA to Suburb Mapping
{{
    config(
        unique_key = ['lga_code', 'suburb_name'],
        alias='nsw_lga_suburb'
    )
}}

select * from {{ source('raw', 'nsw_lga_suburb') }}