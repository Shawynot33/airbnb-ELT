{{
    config(
        alias='dm_host_neighbourhood'
    )
}}

WITH facts_listing AS (
	SELECT
		scraped_date,
		listing_id,
		host_id,
		price,
		has_availability,
		availability_30
	FROM {{ ref('g_facts_listing') }}
),

nsw_suburb AS (

	SELECT * FROM {{ ref('s_correct_dtype_nsw_suburb') }}

),

dim_host AS (

	SELECT 
		h.host_id,
		h.host_neighbourhood,
		s.lga_code,
		s.lga_name
	FROM
		{{ ref('g_dim_host') }} h 
	LEFT JOIN nsw_suburb s
	ON h.host_neighbourhood = s.suburb_name
	WHERE h.host_id != '0'

),

monthly_aggregation AS (
    SELECT
        h.host_neighbourhood AS host_neighbourhood,
        h.lga_code AS lga_code,
        h.lga_name AS lga_name,
        TO_CHAR(f.scraped_date, 'MM/YYYY') AS month_year,
        COUNT(DISTINCT f.host_id) AS total_distinct_hosts,
        SUM(
            CASE 
                WHEN f.has_availability = 't' 
                THEN (30 - f.availability_30) * f.price
                ELSE 0
            END
        ) AS total_estimated_revenue
    FROM facts_listing f
    LEFT JOIN dim_host h
        ON f.host_id = h.host_id
    GROUP BY
        h.host_neighbourhood,
        h.lga_code,
        h.lga_name,
        DATE_TRUNC('month', f.scraped_date),
        TO_CHAR(f.scraped_date, 'MM/YYYY')
),

final_output AS (
    SELECT
        host_neighbourhood,
        lga_code,
        lga_name,
        month_year,
        total_distinct_hosts,
        ROUND(total_estimated_revenue, 2) AS total_estimated_revenue,
        ROUND(total_estimated_revenue / NULLIF(total_distinct_hosts, 0), 2) AS revenue_per_host
    FROM monthly_aggregation
    WHERE lga_code IS NOT NULL
)

SELECT *
FROM final_output
ORDER BY
    host_neighbourhood,
    lga_code,
    month_year