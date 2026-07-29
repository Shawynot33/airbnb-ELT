{{
    config(
        alias='dm_listing_neighbourhood'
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
        listing_neighbourhood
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

base_aggregates AS (
    SELECT
        p.listing_neighbourhood,
        DATE_TRUNC('month', f.scraped_date) AS month_date,
        TO_CHAR(f.scraped_date, 'MM/YYYY') AS month_year,
        COUNT(*) AS total_listings,
        MIN(CASE WHEN f.has_availability = 't' THEN f.price ELSE 0 END) AS min_active_price,
        MAX(CASE WHEN f.has_availability = 't' THEN f.price ELSE 0 END) AS max_active_price,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY CASE WHEN f.has_availability = 't' THEN f.price ELSE 0 END) AS median_active_price,
        ROUND(AVG(CASE WHEN f.has_availability = 't' THEN f.price ELSE 0 END), 2) AS avg_active_price,
        COUNT(DISTINCT h.host_id) AS distinct_hosts,
        COUNT(DISTINCT CASE WHEN h.host_is_superhost = 't' THEN h.host_id END) AS distinct_superhosts,
        ROUND(AVG(CASE WHEN f.has_availability = 't' THEN f.review_scores_rating ELSE 0 END), 2) AS avg_review_score,
        SUM(CASE WHEN f.has_availability = 't' THEN (30 - f.availability_30) ELSE 0 END) AS total_stays,
        ROUND(AVG(CASE WHEN f.has_availability = 't' THEN (30 - f.availability_30) * f.price ELSE 0 END), 2) AS avg_estimated_revenue,
        SUM(CASE WHEN f.has_availability = 't' THEN 1 ELSE 0 END) AS active_listings,
        SUM(CASE WHEN f.has_availability = 'f' THEN 1 ELSE 0 END) AS inactive_listings
    FROM fact_listing f
    LEFT JOIN dim_property p ON f.listing_id = p.listing_id
    LEFT JOIN dim_host h ON f.host_id = h.host_id
    GROUP BY
        p.listing_neighbourhood,
        DATE_TRUNC('month', f.scraped_date),
        TO_CHAR(f.scraped_date, 'MM/YYYY')
),

aggregated_stats AS (
    SELECT
        listing_neighbourhood,
        month_date,
        month_year,
        total_listings,
        min_active_price,
        max_active_price,
        median_active_price,
        avg_active_price,
        distinct_hosts,
        distinct_superhosts,
        avg_review_score,
        total_stays,
        avg_estimated_revenue,
        active_listings,
        LAG(active_listings) OVER (
            PARTITION BY listing_neighbourhood
            ORDER BY month_date
        ) AS prev_active_listings,
        inactive_listings,
        LAG(inactive_listings) OVER (
            PARTITION BY listing_neighbourhood
            ORDER BY month_date
        ) AS prev_inactive_listings
    FROM base_aggregates
),

final_output AS (
    SELECT
        listing_neighbourhood,
        month_year,
        ROUND(active_listings::NUMERIC / total_listings * 100, 2) AS active_listing_rate,
        min_active_price,
        max_active_price,
        median_active_price,
        avg_active_price,
        distinct_hosts,
        ROUND(distinct_superhosts::NUMERIC / distinct_hosts * 100, 2) AS superhost_rate,
        avg_review_score,
        CASE
            WHEN prev_active_listings IS NULL OR prev_active_listings = 0 THEN NULL
            ELSE ROUND((active_listings - prev_active_listings)::NUMERIC / prev_active_listings * 100, 2)
        END AS pct_change_active_listings,
        CASE
            WHEN prev_inactive_listings IS NULL OR prev_inactive_listings = 0 THEN NULL
            ELSE ROUND((inactive_listings - prev_inactive_listings)::NUMERIC / prev_inactive_listings * 100, 2)
        END AS pct_change_inactive_listings,
        total_stays,
        avg_estimated_revenue
    FROM aggregated_stats
)

SELECT * FROM final_output
