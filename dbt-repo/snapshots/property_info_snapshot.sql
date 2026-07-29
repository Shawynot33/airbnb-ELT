{% snapshot property_info_snapshot %}
{{
        config(
          strategy='check',
          unique_key='listing_id',
          check_cols=['property_type', 'room_type','accommodates'],
          alias='property_info'
        )
    }}
-- Obtain property information for snapshot
WITH prop_snap AS (
    SELECT
        listing_id,
        listing_neighbourhood,
        property_type,
        room_type,
        accommodates
    FROM {{ ref('s_correct_dtype_facts')}}
)
SELECT * FROM prop_snap

{% endsnapshot %}