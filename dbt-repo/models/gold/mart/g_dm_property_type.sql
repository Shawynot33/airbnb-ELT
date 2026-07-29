{{
    config(
        alias='dm_property_type'
    )
}}

WITH fact_listing AS (
    SELECT
        scraped_date,
        listing_id,
        host_id,
        price,
        has_availability,
        availability_30,
        review_scores_rating
    FROM {{ ref('g_facts_listing') }}
    WHERE valid_to IS NULL
      AND listing_id != '0'
),

dim_property AS (
    SELECT
        listing_id,
        listing_neighbourhood,
        property_type,
        room_type,
        accommodates
    FROM {{ ref('g_dim_property') }}
    WHERE valid_to IS NULL
),

dim_host AS (
    SELECT
        host_id,
        host_is_superhost
    FROM {{ ref('g_dim_host') }}
    WHERE valid_to IS NULL
),

base_agg AS (
    SELECT 
          p.listing_neighbourhood,
          p.property_type,
          p.room_type,
          p.accommodates,
          DATE_TRUNC('month', f.scraped_date) AS month_date,
          TO_CHAR(f.scraped_date, 'MM/YYYY') AS month_year,
          COUNT(1) AS number_of_listings,
          MIN(CASE WHEN f.has_availability = 't' THEN f.price ELSE 0 END) AS min_price_active_listing,
          MAX(CASE WHEN f.has_availability = 't' THEN f.price ELSE 0 END) AS max_price_active_listing,
          PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CASE WHEN f.has_availability = 't' THEN f.price ELSE 0 END) AS median_price_active_listing,
          ROUND(AVG(CASE WHEN f.has_availability = 't' THEN f.price ELSE 0 END), 2) AS avg_price_active_listing,
          COUNT(DISTINCT h.host_id) AS number_of_distinct_host,
          COUNT(DISTINCT CASE WHEN h.host_is_superhost = 't' THEN h.host_id END) AS number_of_distinct_superhosts,
          ROUND(AVG(CASE WHEN f.has_availability = 't' THEN f.review_scores_rating ELSE 0 END), 2) AS avg_review_scores_rating,
          SUM(CASE WHEN f.has_availability = 't' THEN (30 - f.availability_30) ELSE 0 END) AS total_number_of_stays,
          ROUND(AVG(CASE WHEN f.has_availability = 't' THEN (30 - f.availability_30) * f.price ELSE 0 END), 2) AS avg_estimated_revenue_per_active_listing,
          SUM(CASE WHEN f.has_availability = 't' THEN 1 ELSE 0 END) AS active_listing,
          SUM(CASE WHEN f.has_availability = 'f' THEN 1 ELSE 0 END) AS inactive_listing
    FROM fact_listing f
    LEFT JOIN dim_property p ON f.listing_id = p.listing_id
    LEFT JOIN dim_host h ON f.host_id = h.host_id
    GROUP BY 
          p.listing_neighbourhood,
          p.property_type,
          p.room_type,
          p.accommodates,
          DATE_TRUNC('month', f.scraped_date),
          TO_CHAR(f.scraped_date, 'MM/YYYY')
),

final_agg AS (
    SELECT 
          listing_neighbourhood,
          property_type,
          room_type,
          accommodates,
          month_year,
          number_of_listings,
          min_price_active_listing,
          max_price_active_listing,
          median_price_active_listing,
          avg_price_active_listing,
          number_of_distinct_host,
          number_of_distinct_superhosts,
          avg_review_scores_rating,
          total_number_of_stays,
          avg_estimated_revenue_per_active_listing,
          active_listing,
          inactive_listing,
          LAG(active_listing) OVER (
              PARTITION BY listing_neighbourhood, property_type, room_type, accommodates
              ORDER BY month_date
          ) AS last_month_active_listing,
          LAG(inactive_listing) OVER (
              PARTITION BY listing_neighbourhood, property_type, room_type, accommodates
              ORDER BY month_date
          ) AS last_month_inactive_listing
    FROM base_agg
),

final_output AS (
    SELECT
          listing_neighbourhood,
          property_type,
          room_type,
          accommodates,
          month_year,
          ROUND(active_listing::NUMERIC / number_of_listings * 100, 2) AS active_listing_rate,
          min_price_active_listing,
          max_price_active_listing,
          median_price_active_listing,
          avg_price_active_listing,
          number_of_distinct_host,
          ROUND(number_of_distinct_superhosts::NUMERIC / number_of_distinct_host * 100, 2) AS superhost_rate,
          avg_review_scores_rating,
          CASE  
                WHEN last_month_active_listing IS NULL OR last_month_active_listing = 0 THEN NULL
                ELSE ROUND((active_listing - last_month_active_listing)::NUMERIC / last_month_active_listing * 100, 2)
          END AS percent_change_active_listing,
          CASE  
                WHEN last_month_inactive_listing IS NULL OR last_month_inactive_listing = 0 THEN NULL
                ELSE ROUND((inactive_listing - last_month_inactive_listing)::NUMERIC / last_month_inactive_listing * 100, 2)
          END AS percent_change_inactive_listing,
          total_number_of_stays,
          avg_estimated_revenue_per_active_listing
    FROM final_agg
)

SELECT *
FROM final_output
ORDER BY 
      listing_neighbourhood,
      property_type,
      room_type,
      accommodates,
      month_year


