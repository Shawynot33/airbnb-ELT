{% snapshot host_info_snapshot %}
{{
        config(
          strategy='check',
          unique_key='host_id',
          check_cols=['host_name', 'host_is_superhost','host_neighbourhood'],
          alias='host_info'
        )
    }}
-- Obtain host information for snapshot
WITH host_snap AS (
    SELECT DISTINCT
        host_id,
        host_name,
        host_is_superhost,
        host_neighbourhood,
        host_since
    FROM {{ ref('s_correct_dtype_facts')}}
)
SELECT * FROM host_snap

{% endsnapshot %}