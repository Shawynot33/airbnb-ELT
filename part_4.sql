-- Part 4: Ad-hoc analysis --



--	Question a. --
-- 	What are the demographic differences (e.g. age group distribution, household size) between the top 3 performing and lowest 3 performing 
-- 	LGAs based on estimated revenue per active listing over the last 12 months?

-- Calculate LGA performance based on Airbnb revenue
WITH lga_performance AS (
    SELECT
        listing_neighbourhood AS lga_name,                       -- LGA / suburb name
        AVG(avg_estimated_revenue) AS avg_revenue_per_month,     -- Average revenue per month
        SUM(avg_estimated_revenue) AS total_revenue_12_months    -- Total revenue over 12 months
    FROM dbt_gold.dm_listing_neighbourhood
    GROUP BY lga_name
),
-- Rank LGAs by average monthly revenue
ranked_lgas AS (
    SELECT
        lga_name,
        avg_revenue_per_month,
        total_revenue_12_months,
        RANK() OVER (ORDER BY avg_revenue_per_month DESC) AS rank_desc,  -- Rank top to bottom
        RANK() OVER (ORDER BY avg_revenue_per_month ASC) AS rank_asc     -- Rank bottom to top
    FROM lga_performance
),
-- Map LGA names to LGA codes for census data joins
lga_mapped AS (
    SELECT
        rl.*,
        lc.lga_code
    FROM ranked_lgas rl
    LEFT JOIN dbt_silver.s_nsw_code lc
        ON rl.lga_name = lc.lga_name
),
-- Aggregate demographics for the top 3 and bottom 3 LGAs
aggregated_demographics AS (
    SELECT
        -- Assign labels based on ranking
        CASE 
            WHEN lm.rank_desc = 1 THEN 'Top 1'
            WHEN lm.rank_desc = 2 THEN 'Top 2'
            WHEN lm.rank_desc = 3 THEN 'Top 3'
            WHEN lm.rank_asc = 1 THEN 'Bottom 1'
            WHEN lm.rank_asc = 2 THEN 'Bottom 2'
            WHEN lm.rank_asc = 3 THEN 'Bottom 3'
        END AS performance_rank_label,
        lm.lga_name,
        ROUND(lm.avg_revenue_per_month, 2) AS avg_revenue_per_month,
        ROUND(lm.total_revenue_12_months, 2) AS total_revenue_12_months,
        -- Total population
        g01.tot_p_p AS total_population,
        -- Young adults 15–24
        (g01.age_15_19_yr_p + g01.age_20_24_yr_p) AS age_15_24_total,
        ROUND(100.0 * (g01.age_15_19_yr_p + g01.age_20_24_yr_p) / g01.tot_p_p, 2) AS age_15_24_pct,
        -- Working-age adults 25–64
        (g01.age_25_34_yr_p + g01.age_35_44_yr_p + g01.age_45_54_yr_p + g01.age_55_64_yr_p) AS age_25_64_total,
        ROUND(100.0 * (g01.age_25_34_yr_p + g01.age_35_44_yr_p + g01.age_45_54_yr_p + g01.age_55_64_yr_p) / g01.tot_p_p, 2) AS age_25_64_pct,
        -- Older adults 65+
        (g01.age_65_74_yr_p + g01.age_75_84_yr_p + g01.age_85ov_p) AS age_65_plus_total,
        ROUND(100.0 * (g01.age_65_74_yr_p + g01.age_75_84_yr_p + g01.age_85ov_p) / g01.tot_p_p, 2) AS age_65_plus_pct,
        -- Household and income metrics
        g02.average_household_size,
        g02.median_tot_hhd_inc_weekly,
        g02.median_tot_prsnl_inc_weekly
    FROM lga_mapped lm
    LEFT JOIN dbt_silver.s_census_g02 g02
        ON lm.lga_code = g02.lga_code
    LEFT JOIN dbt_silver.s_census_g01 g01
        ON lm.lga_code = g01.lga_code
    -- Only include top 3 and bottom 3 LGAs
    WHERE lm.rank_desc <= 3 OR lm.rank_asc <= 3
)
-- Step 5: Select final results and order by performance rank
SELECT *
FROM aggregated_demographics
ORDER BY 
    CASE performance_rank_label
        WHEN 'Top 1' THEN 1
        WHEN 'Top 2' THEN 2
        WHEN 'Top 3' THEN 3
        WHEN 'Bottom 1' THEN 4
        WHEN 'Bottom 2' THEN 5
        WHEN 'Bottom 3' THEN 6
    END;
        
-- Further look at other demographics e.g. australian citizen, male and female percentage

-- Calculate average revenue per LGA
WITH lga_performance AS (
    SELECT
        listing_neighbourhood AS lga_name,          -- LGA / suburb name
        AVG(avg_estimated_revenue) AS avg_revenue_per_month  -- Average monthly revenue
    FROM dbt_gold.dm_listing_neighbourhood
    GROUP BY listing_neighbourhood
),
-- Rank LGAs by revenue
lga_ranked AS (
    SELECT
        lga_name,
        avg_revenue_per_month,
        RANK() OVER (ORDER BY avg_revenue_per_month DESC) AS rank_desc,  -- Top revenue
        RANK() OVER (ORDER BY avg_revenue_per_month ASC) AS rank_asc     -- Bottom revenue
    FROM lga_performance
),
-- Select top 3 and bottom 3 LGAs with labels
selected_lgas AS (
    SELECT
        lga_name,
        avg_revenue_per_month,
        rank_desc,
        rank_asc,
        CASE 
            WHEN rank_desc = 1 THEN 'Top 1'
            WHEN rank_desc = 2 THEN 'Top 2'
            WHEN rank_desc = 3 THEN 'Top 3'
            WHEN rank_asc = 1 THEN 'Bottom 1'
            WHEN rank_asc = 2 THEN 'Bottom 2'
            WHEN rank_asc = 3 THEN 'Bottom 3'
        END AS performance_label
    FROM lga_ranked
    WHERE rank_desc <= 3 OR rank_asc <= 3
),
-- Map LGA names to LGA codes
selected_lgas_mapped AS (
    SELECT
        s.lga_name,
        s.avg_revenue_per_month,
        s.performance_label,
        lc.lga_code
    FROM selected_lgas s
    LEFT JOIN dbt_silver.s_nsw_code lc
        ON s.lga_name = lc.lga_name
),
-- Get demographic percentages for selected LGAs
lga_demographics AS (
    SELECT
        s.performance_label,
        s.lga_name,
        ROUND(100.0 * g01.tot_p_m / g01.tot_p_p, 2) AS male_pct,                       -- Male %
        ROUND(100.0 * g01.tot_p_f / g01.tot_p_p, 2) AS female_pct,                     -- Female %
        ROUND(100.0 * g01.australian_citizen_p / g01.tot_p_p, 2) AS pct_australian_citizen, -- Australian citizen %
        ROUND(s.avg_revenue_per_month, 2) AS avg_revenue_per_month                      -- Average monthly revenue
    FROM selected_lgas_mapped s
    LEFT JOIN dbt_silver.s_census_g01 g01
        ON s.lga_code = g01.lga_code
    LEFT JOIN dbt_silver.s_census_g02 g02
        ON s.lga_code = g02.lga_code
)
-- Final selection ordered by performance label
SELECT *
FROM lga_demographics
ORDER BY 
    CASE performance_label
        WHEN 'Top 1' THEN 1
        WHEN 'Top 2' THEN 2
        WHEN 'Top 3' THEN 3
        WHEN 'Bottom 3' THEN 4
        WHEN 'Bottom 2' THEN 5
        WHEN 'Bottom 1' THEN 6
    END;




--	Question b. --
--	Is there a correlation between the median age of a neighbourhood (from Census data) and the revenue generated per active listing in that neighbourhood?


-- Calculate correlation between median age and average estimated revenue
SELECT 
    corr(g02.median_age_persons, dmn.avg_estimated_revenue) AS corr_median_age_revenue
FROM dbt_gold.dm_listing_neighbourhood dmn
JOIN dbt_silver.s_nsw_code sc
    ON dmn.listing_neighbourhood = sc.lga_name    -- Map neighbourhood to LGA code
JOIN dbt_silver.s_census_g02 g02
    ON sc.lga_code = g02.lga_code;               -- Join with census data



--	Question c.	--
--	What will be the best type of listing (property type, room type and accommodates for) for the top 5 “listing_neighbourhood” (in terms of 
--	average estimated revenue per active listing) to have the highest number of stays?


-- Get all active listings and calculate total stays per month
WITH active_listings AS (
    SELECT
        f.listing_id,
        f.host_id,
        f.price,
        f.availability_30,
        (30 - f.availability_30) AS total_stays
    FROM dbt_gold.g_facts_listing f
    WHERE f.has_availability = 't'
      AND f.valid_to IS NULL
),
-- Join listing info with property details
listing_with_property AS (
    SELECT
        a.listing_id,
        a.host_id,
        a.price,
        a.total_stays,
        p.listing_neighbourhood,
        p.property_type,
        p.room_type,
        p.accommodates
    FROM active_listings a
    JOIN dbt_gold.g_dim_property p
        ON a.listing_id = p.listing_id
    WHERE p.valid_to IS NULL
),
-- Calculate estimated revenue for each listing
listing_revenue AS (
    SELECT
        listing_id,
        listing_neighbourhood,
        property_type,
        room_type,
        accommodates,
        total_stays,
        (price * total_stays) AS estimated_revenue
    FROM listing_with_property
),
-- Identify top 5 neighbourhoods based on average revenue
top5_neighbourhoods AS (
    SELECT
        listing_neighbourhood,
        AVG(estimated_revenue) AS neighbourhood_avg_revenue
    FROM listing_revenue
    GROUP BY listing_neighbourhood
    ORDER BY neighbourhood_avg_revenue DESC
    LIMIT 5
),
-- Summarise listings within top 5 neighbourhoods by property and room type
neighbourhood_summary AS (
    SELECT
        lr.listing_neighbourhood,
        lr.property_type,
        lr.room_type,
        lr.accommodates,
        ROUND(SUM(lr.total_stays), 2) AS total_stays,              
        ROUND(AVG(lr.estimated_revenue), 2) AS avg_estimated_revenue
    FROM listing_revenue lr
    JOIN top5_neighbourhoods t5
        ON lr.listing_neighbourhood = t5.listing_neighbourhood
    GROUP BY
        lr.listing_neighbourhood,
        lr.property_type,
        lr.room_type,
        lr.accommodates
),
-- Rank listing combinations by total stays per neighbourhood
ranked_summary AS (
    SELECT ns.*,
           t5.neighbourhood_avg_revenue,
           ROW_NUMBER() OVER (
               PARTITION BY ns.listing_neighbourhood
               ORDER BY ns.total_stays DESC                       
           ) AS rn
    FROM neighbourhood_summary ns
    JOIN top5_neighbourhoods t5
        ON ns.listing_neighbourhood = t5.listing_neighbourhood
)
-- Select the top combination per neighbourhood, showing both listing and neighbourhood level revenue
SELECT
    listing_neighbourhood,
    property_type,
    room_type,
    accommodates,
    total_stays,
    avg_estimated_revenue,
    ROUND(neighbourhood_avg_revenue, 2) AS neighbourhood_avg_revenue
FROM ranked_summary
WHERE rn = 1
ORDER BY neighbourhood_avg_revenue DESC;




--	Question d. --
--	For hosts with multiple listings are their properties concentrated within the same LGA, or are they distributed across different LGAs?

-- Identify hosts who have more than one listing
WITH multi_listing_hosts AS (
    SELECT
        host_id
    FROM dbt_gold.g_facts_listing
    WHERE valid_to IS NULL
    GROUP BY host_id
    HAVING COUNT(listing_id) > 1
),
-- Get host and listing neighbourhoods and their corresponding LGA codes
host_property_lgas AS (
    SELECT
        f.host_id,
        f.listing_id,
        h.host_neighbourhood,
        hp_sub.lga_code AS host_lga,
        p.listing_neighbourhood,
        lp_sub.lga_code AS listing_lga
    FROM dbt_gold.g_facts_listing f
    JOIN multi_listing_hosts ml
        ON f.host_id = ml.host_id
    JOIN dbt_gold.g_dim_host h
        ON f.host_id = h.host_id
    JOIN dbt_gold.g_dim_property p
        ON f.listing_id = p.listing_id
    -- Map host neighbourhood to LGA
    LEFT JOIN dbt_silver.s_nsw_suburb hp_sub
        ON h.host_neighbourhood = hp_sub.suburb_name
    -- Map listing neighbourhood to LGA
    LEFT JOIN dbt_silver.s_nsw_suburb lp_sub
        ON p.listing_neighbourhood = lp_sub.suburb_name  
),
-- Count the number of distinct LGAs each host has listings in
host_lga_distribution AS (
    SELECT
        host_id,
        COUNT(DISTINCT listing_lga) AS distinct_listing_lgas
    FROM host_property_lgas
    WHERE listing_lga IS NOT NULL AND host_lga IS NOT NULL
    GROUP BY host_id
)
-- Categorize hosts as concentrated or distributed based on LGA spread
SELECT
    CASE
        WHEN distinct_listing_lgas = 1 THEN 'Concentrated in one LGA'
        ELSE 'Distributed across multiple LGAs'
    END AS distribution_type,
    COUNT(*) AS num_hosts
FROM host_lga_distribution
GROUP BY distribution_type
ORDER BY num_hosts DESC;


--	Question e. --
--	For hosts with a single Airbnb listing does the estimated revenue over the last 12 months cover the annualised median mortgage repayment 
--	in the corresponding LGA? Which LGA has the highest percentage of hosts that can cover it?


-- Identify hosts with only one active listing
WITH single_listing_hosts AS (
    SELECT 
        host_id
    FROM dbt_gold.g_facts_listing
    WHERE valid_to IS NULL
    GROUP BY host_id
    HAVING COUNT(listing_id) = 1
),
-- Get the host's listing info and calculate approximate annual revenue
host_listing AS (
    SELECT 
        f.listing_id,
        f.host_id,
        f.price,
        -- Approximate annual total stays assuming monthly data
        (30 - f.availability_30) * 12 AS annual_total_stays,
        -- Approximate annual revenue
        (f.price * (30 - f.availability_30) * 12) AS annual_estimated_revenue
    FROM dbt_gold.g_facts_listing f
    JOIN single_listing_hosts s
        ON f.host_id = s.host_id
    WHERE f.valid_to IS NULL
      AND f.has_availability = 't'
),
-- Map each listing to its LGA via the property and suburb tables
host_lga AS (
    SELECT
        hl.host_id,
        hl.listing_id,
        hl.annual_estimated_revenue,
        s.lga_code
    FROM host_listing hl
    JOIN dbt_gold.g_dim_property p
        ON hl.listing_id = p.listing_id
    JOIN dbt_silver.s_nsw_suburb s
        ON p.listing_neighbourhood = s.suburb_name
    WHERE p.valid_to IS NULL
),
-- Compare host revenue to LGA median mortgage 
revenue_vs_mortgage AS (
    SELECT
        h.lga_code,
        h.host_id,
        h.annual_estimated_revenue,
        g.median_mortgage_repay_monthly * 12 AS median_mortgage_annual,
        CASE 
            WHEN h.annual_estimated_revenue >= g.median_mortgage_repay_monthly * 12 THEN 1
            ELSE 0
        END AS can_cover
    FROM host_lga h
    JOIN dbt_silver.s_census_g02 g
        ON h.lga_code = g.lga_code
),
-- Aggregate by LGA to calculate percentage of hosts that can cover mortgage
lga_coverage AS (
    SELECT
        lga_code,
        COUNT(*) AS total_hosts,
        SUM(can_cover) AS hosts_can_cover,
        ROUND(SUM(can_cover)::decimal / COUNT(*) * 100, 2) AS pct_can_cover
    FROM revenue_vs_mortgage
    GROUP BY lga_code
)
-- Join with LGA name
SELECT
    lc.lga_code,
    lga.lga_name,
    lc.total_hosts,
    lc.hosts_can_cover,
    lc.pct_can_cover
FROM lga_coverage lc
JOIN (
    SELECT DISTINCT lga_code, lga_name
    FROM dbt_silver.s_nsw_suburb
) lga
    ON lc.lga_code = lga.lga_code
ORDER BY lc.pct_can_cover DESC
LIMIT 15;




