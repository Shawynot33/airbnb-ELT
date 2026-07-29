{% snapshot listing_info_snapshot %}

{{
        config(
          strategy='timestamp',
          unique_key='listing_id',
          updated_at='scraped_date',
          alias='listing_info'
        )
    }}
-- Obtain listing information for snapshot
WITH list_snap AS (
    SELECT
        listing_id,
        scraped_date,
        listing_unique_id,
        host_id,
        price,
        has_availability,
        availability_30,
        number_of_reviews,
        review_scores_rating,
        review_scores_accuracy,
        review_scores_cleanliness,
        review_scores_checkin,
        review_scores_communication,
        review_scores_value
    FROM {{ ref('s_correct_dtype_facts') }}
)
SELECT * FROM list_snap


{% endsnapshot %}
