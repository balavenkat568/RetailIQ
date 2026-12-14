-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- File: queries/03_advanced_queries.sql
-- Scope: Queries 63 to 70 (Advanced Window Functions, Cohort, Market Basket,
--        ABC Classification, Pareto 80/20, Recursive CTE, LEAD/LAG)
-- ============================================================================

USE retailiq_db;
SET @reporting_cutoff = '2025-12-31';

-- ----------------------------------------------------------------------------
-- Query 63
-- Business Question: Rank every active product within its category by net revenue,
--                    comparing ROW_NUMBER(), RANK(), and DENSE_RANK().
-- SQL Concept Used: Window Functions, PARTITION BY, ROW_NUMBER, RANK, DENSE_RANK
-- Short Explanation: Partitions products by category_name and demonstrates how
--                    the three ranking functions handle ties identically or distinctly.
-- Business Importance: Builds category merchandising leaderboards.
-- ----------------------------------------------------------------------------
SELECT
    category_name,
    product_id,
    sku,
    product_name,
    net_units_sold,
    net_revenue,
    ROW_NUMBER() OVER (PARTITION BY category_name ORDER BY net_revenue DESC, product_id ASC) AS row_num,
    RANK()       OVER (PARTITION BY category_name ORDER BY net_revenue DESC) AS rev_rank,
    DENSE_RANK() OVER (PARTITION BY category_name ORDER BY net_revenue DESC) AS rev_dense_rank
FROM vw_product_performance
WHERE net_revenue > 0
ORDER BY category_name ASC, rev_dense_rank ASC
LIMIT 120;

-- ----------------------------------------------------------------------------
-- Query 64
-- Business Question: Find the top 3 products by net revenue in every category.
-- SQL Concept Used: CTE, DENSE_RANK() OVER(PARTITION BY category_id), Filtering
-- Short Explanation: Uses DENSE_RANK() partitioned by category so ties for 3rd
--                    place are preserved fairly across all 15 categories.
-- Business Importance: Curates "Best Sellers" carousels on every category page.
-- ----------------------------------------------------------------------------
WITH category_ranked AS (
    SELECT
        category_id,
        category_name,
        product_id,
        sku,
        product_name,
        net_units_sold,
        net_revenue,
        gross_profit,
        DENSE_RANK() OVER (PARTITION BY category_id ORDER BY net_revenue DESC) AS cat_rank
    FROM vw_product_performance
    WHERE net_revenue > 0
)
SELECT
    category_name,
    cat_rank,
    product_id,
    sku,
    product_name,
    net_units_sold,
    net_revenue,
    gross_profit
FROM category_ranked
WHERE cat_rank <= 3
ORDER BY category_name ASC, cat_rank ASC;

-- ----------------------------------------------------------------------------
-- Query 65
-- Business Question: Calculate a 7-day moving average of daily recognized sales.
-- SQL Concept Used: WITH RECURSIVE Date Spine, AVG() OVER(ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
-- Short Explanation: Builds a continuous daily date spine for Q4 2025 (festival season),
--                    fills zero-sale days cleanly, and computes a 7-day rolling mean.
-- Business Importance: Smooths weekday/weekend noise to spot true demand trends.
-- ----------------------------------------------------------------------------
WITH RECURSIVE date_spine AS (
    SELECT DATE('2025-10-01') AS cal_date
    UNION ALL
    SELECT DATE_ADD(cal_date, INTERVAL 1 DAY)
    FROM date_spine
    WHERE cal_date < @reporting_cutoff
),
daily_rev AS (
    SELECT
        order_day,
        COUNT(*) AS orders_count,
        ROUND(SUM(recognized_net_revenue), 2) AS daily_revenue
    FROM vw_sales_dashboard
    WHERE order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
      AND order_day BETWEEN '2025-10-01' AND @reporting_cutoff
    GROUP BY order_day
)
SELECT
    ds.cal_date,
    DAYNAME(ds.cal_date) AS day_name,
    COALESCE(dr.orders_count, 0) AS orders_count,
    COALESCE(dr.daily_revenue, 0.00) AS daily_revenue,
    ROUND(
        AVG(COALESCE(dr.daily_revenue, 0.00)) OVER (
            ORDER BY ds.cal_date
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ),
        2
    ) AS moving_avg_7d,
    LEAD(COALESCE(dr.daily_revenue, 0.00), 1) OVER (ORDER BY ds.cal_date) AS next_day_revenue
FROM date_spine ds
LEFT JOIN daily_rev dr ON ds.cal_date = dr.order_day
ORDER BY ds.cal_date ASC;

-- ----------------------------------------------------------------------------
-- Query 66
-- Business Question: Perform quarterly customer cohort retention analysis.
-- SQL Concept Used: CTEs, TIMESTAMPDIFF(QUARTER, ...), Conditional Aggregation
-- Short Explanation: Groups buyers by their first-purchase quarter cohort and
--                    tracks active buyer count at Quarter 0, +1, +2, +3, +4.
-- Business Importance: Evaluates long-term stickiness of customers acquired in
--                      different seasonal periods.
-- ----------------------------------------------------------------------------
WITH valid_cust_orders AS (
    SELECT
        o.customer_id,
        DATE(o.order_date) AS order_day
    FROM Orders o
    WHERE o.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
      AND DATE(o.order_date) <= @reporting_cutoff
      AND EXISTS (
          SELECT 1 FROM Payments p
          WHERE p.order_id = o.order_id
            AND p.payment_status IN ('Paid', 'Partially Refunded', 'Refunded')
      )
),
first_purchase AS (
    SELECT
        customer_id,
        MIN(order_day) AS first_order_day,
        CONCAT(YEAR(MIN(order_day)), '-Q', QUARTER(MIN(order_day))) AS cohort_quarter,
        MAKEDATE(YEAR(MIN(order_day)), 1) + INTERVAL (QUARTER(MIN(order_day)) - 1) QUARTER AS cohort_start_date
    FROM valid_cust_orders
    GROUP BY customer_id
),
cohort_activity AS (
    SELECT
        fp.cohort_quarter,
        fp.cohort_start_date,
        vco.customer_id,
        TIMESTAMPDIFF(
            QUARTER,
            fp.cohort_start_date,
            MAKEDATE(YEAR(vco.order_day), 1) + INTERVAL (QUARTER(vco.order_day) - 1) QUARTER
        ) AS quarter_index
    FROM valid_cust_orders vco
    INNER JOIN first_purchase fp ON vco.customer_id = fp.customer_id
)
SELECT
    cohort_quarter,
    COUNT(DISTINCT CASE WHEN quarter_index = 0 THEN customer_id END) AS q0_cohort_size,
    COUNT(DISTINCT CASE WHEN quarter_index = 1 THEN customer_id END) AS q1_retained,
    COUNT(DISTINCT CASE WHEN quarter_index = 2 THEN customer_id END) AS q2_retained,
    COUNT(DISTINCT CASE WHEN quarter_index = 3 THEN customer_id END) AS q3_retained,
    COUNT(DISTINCT CASE WHEN quarter_index = 4 THEN customer_id END) AS q4_retained,
    ROUND(
        (COUNT(DISTINCT CASE WHEN quarter_index = 1 THEN customer_id END)
         / NULLIF(COUNT(DISTINCT CASE WHEN quarter_index = 0 THEN customer_id END), 0)) * 100,
        2
    ) AS q1_retention_pct
FROM cohort_activity
GROUP BY cohort_quarter, cohort_start_date
ORDER BY cohort_start_date ASC;

-- ----------------------------------------------------------------------------
-- Query 67
-- Business Question: Identify the top 20 frequently purchased product pairs (market basket).
-- SQL Concept Used: SELF JOIN on Order_Items (a.product_id < b.product_id), GROUP BY
-- Short Explanation: Self-joins Order_Items within the same recognized order using
--                    inequality (a.product_id < b.product_id) to avoid self-pairs
--                    and reverse duplicates.
-- Business Importance: Powers "Frequently Bought Together" cross-sell bundles.
-- ----------------------------------------------------------------------------
SELECT
    p1.product_id AS product_1_id,
    p1.product_name AS product_1_name,
    c1.category_name AS category_1,
    p2.product_id AS product_2_id,
    p2.product_name AS product_2_name,
    c2.category_name AS category_2,
    COUNT(DISTINCT a.order_id) AS co_occurrence_orders
FROM Order_Items a
INNER JOIN Order_Items b
    ON a.order_id = b.order_id
   AND a.product_id < b.product_id
INNER JOIN Orders o ON a.order_id = o.order_id
INNER JOIN Products p1 ON a.product_id = p1.product_id
INNER JOIN Categories c1 ON p1.category_id = c1.category_id
INNER JOIN Products p2 ON b.product_id = p2.product_id
INNER JOIN Categories c2 ON p2.category_id = c2.category_id
WHERE o.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
GROUP BY
    p1.product_id, p1.product_name, c1.category_name,
    p2.product_id, p2.product_name, c2.category_name
HAVING co_occurrence_orders >= 3
ORDER BY co_occurrence_orders DESC
LIMIT 20;

-- ----------------------------------------------------------------------------
-- Query 68
-- Business Question: Perform ABC Inventory Classification based on cumulative revenue.
-- SQL Concept Used: CTEs, SUM() OVER() running total, CASE classification
-- Short Explanation: Classifies sold products into Class A (top 70% cumulative revenue),
--                    Class B (next 20%, 70–90%), and Class C (remaining 10%).
-- Business Importance: Focuses cycle counting and safety stock investment on Class A SKUs.
-- ----------------------------------------------------------------------------
WITH prod_rev AS (
    SELECT
        product_id,
        sku,
        product_name,
        category_name,
        net_units_sold,
        net_revenue,
        SUM(net_revenue) OVER () AS total_catalog_revenue,
        SUM(net_revenue) OVER (ORDER BY net_revenue DESC, product_id ASC) AS cumulative_revenue
    FROM vw_product_performance
    WHERE net_revenue > 0
),
abc_calc AS (
    SELECT
        *,
        ROUND((cumulative_revenue / NULLIF(total_catalog_revenue, 0)) * 100, 2) AS cumulative_rev_pct,
        CASE
            WHEN (cumulative_revenue / NULLIF(total_catalog_revenue, 0)) <= 0.70 THEN 'Class A (Vital Few)'
            WHEN (cumulative_revenue / NULLIF(total_catalog_revenue, 0)) <= 0.90 THEN 'Class B (Moderate)'
            ELSE 'Class C (Long Tail)'
        END AS abc_class
    FROM prod_rev
)
SELECT
    abc_class,
    COUNT(*) AS sku_count,
    ROUND(SUM(net_revenue), 2) AS class_revenue,
    ROUND((SUM(net_revenue) / NULLIF(MAX(total_catalog_revenue), 0)) * 100, 2) AS revenue_share_pct
FROM abc_calc
GROUP BY abc_class
ORDER BY abc_class ASC;

-- ----------------------------------------------------------------------------
-- Query 69
-- Business Question: Calculate each category's revenue and profit contribution %.
-- SQL Concept Used: Window SUM() OVER(), NULLIF(), RANK()
-- Short Explanation: Computes category share of total net revenue and gross profit.
-- Business Importance: Aligns procurement budget and category headcount with revenue share.
-- ----------------------------------------------------------------------------
SELECT
    category_id,
    category_name,
    total_products,
    total_units_sold,
    net_revenue,
    ROUND((net_revenue / NULLIF(SUM(net_revenue) OVER (), 0)) * 100, 2) AS revenue_contribution_pct,
    gross_profit,
    ROUND((gross_profit / NULLIF(SUM(gross_profit) OVER (), 0)) * 100, 2) AS profit_contribution_pct,
    gross_margin_pct
FROM vw_category_performance
ORDER BY revenue_contribution_pct DESC;

-- ----------------------------------------------------------------------------
-- Query 70
-- Business Question: Perform Pareto (80/20) analysis of customer revenue contribution.
-- SQL Concept Used: CTEs, ROW_NUMBER(), SUM() OVER() running total, NTILE/Decile
-- Short Explanation: Sorts ordering customers by lifetime_net_spend descending and
--                    calculates what % of revenue comes from the top 20% of buyers.
-- Business Importance: Quantifies revenue concentration risk and VIP program impact.
-- ----------------------------------------------------------------------------
WITH ranked_buyers AS (
    SELECT
        customer_id,
        customer_name,
        city,
        total_orders,
        lifetime_net_spend,
        ROW_NUMBER() OVER (ORDER BY lifetime_net_spend DESC, customer_id ASC) AS cust_rank,
        COUNT(*) OVER () AS total_buyers,
        SUM(lifetime_net_spend) OVER () AS total_buyer_revenue,
        SUM(lifetime_net_spend) OVER (ORDER BY lifetime_net_spend DESC, customer_id ASC) AS cumulative_revenue
    FROM vw_customer_summary
    WHERE total_orders > 0
),
pareto_flags AS (
    SELECT
        *,
        ROUND((cust_rank / NULLIF(total_buyers, 0)) * 100, 2) AS cumulative_customer_pct,
        ROUND((cumulative_revenue / NULLIF(total_buyer_revenue, 0)) * 100, 2) AS cumulative_revenue_pct
    FROM ranked_buyers
)
SELECT
    MAX(CASE WHEN cumulative_customer_pct <= 20.00 THEN cumulative_revenue_pct END) AS top_20_pct_customers_revenue_share,
    MAX(CASE WHEN cumulative_customer_pct <= 50.00 THEN cumulative_revenue_pct END) AS top_50_pct_customers_revenue_share,
    COUNT(CASE WHEN cumulative_revenue_pct <= 80.00 THEN 1 END) AS customers_generating_80_pct_revenue,
    MAX(total_buyers) AS total_active_buyers,
    ROUND((COUNT(CASE WHEN cumulative_revenue_pct <= 80.00 THEN 1 END) / NULLIF(MAX(total_buyers), 0)) * 100, 2) AS pct_of_buyers_driving_80_pct_rev
FROM pareto_flags;
