-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- File: queries/05_customer_analysis.sql
-- Scope: Queries 26 to 37 (Customer Behavior, Retention & RFM Segmentation)
-- ============================================================================

USE retailiq_db;
SET @reporting_cutoff = '2025-12-31';

-- ----------------------------------------------------------------------------
-- Query 26
-- Business Question: Find the top 10 highest-spending customers by lifetime net spend.
-- SQL Concept Used: View Querying / Aggregation, ORDER BY, LIMIT
-- Short Explanation: Ranks customers by lifetime_net_spend (after returns).
-- Business Importance: Identifies VIP customers for loyalty perks and early-access
--                      sale invitations.
-- ----------------------------------------------------------------------------
SELECT
    customer_id,
    customer_name,
    city,
    state,
    total_orders,
    lifetime_net_spend,
    avg_order_value,
    last_order_date
FROM vw_customer_summary
ORDER BY lifetime_net_spend DESC, total_orders DESC
LIMIT 10;

-- ----------------------------------------------------------------------------
-- Query 27
-- Business Question: Find customers who have never placed any order.
-- SQL Concept Used: NOT EXISTS (and LEFT JOIN ... IS NULL alternative)
-- Short Explanation: Uses NOT EXISTS against Orders to isolate registered accounts
--                    with zero historical purchases.
-- Business Importance: Builds the target audience for welcome-offer reactivation
--                      email/SMS campaigns.
-- ----------------------------------------------------------------------------
SELECT
    c.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    c.email,
    c.city,
    c.registration_date,
    DATEDIFF(@reporting_cutoff, c.registration_date) AS days_since_signup
FROM Customers c
WHERE NOT EXISTS (
    SELECT 1 FROM Orders o
    WHERE o.customer_id = c.customer_id
)
ORDER BY c.registration_date ASC;

-- ----------------------------------------------------------------------------
-- Query 28
-- Business Question: Identify repeat customers (2 or more recognized orders).
-- SQL Concept Used: GROUP BY, HAVING COUNT(*) >= 2
-- Short Explanation: Filters customers with at least 2 valid paid orders.
-- Business Importance: Measures loyal customer base and recurring revenue stability.
-- ----------------------------------------------------------------------------
SELECT
    customer_id,
    customer_name,
    city,
    total_orders,
    lifetime_net_spend,
    first_order_date,
    last_order_date
FROM vw_customer_summary
WHERE total_orders >= 2
ORDER BY total_orders DESC, lifetime_net_spend DESC;

-- ----------------------------------------------------------------------------
-- Query 29
-- Business Question: Identify one-time buyers (customers with exactly 1 order).
-- SQL Concept Used: WHERE total_orders = 1 (or HAVING COUNT(*) = 1)
-- Short Explanation: Isolates single-purchase customers for second-order conversion.
-- Business Importance: Converting 1-time buyers into 2-time buyers is one of the
--                      highest-ROI levers in e-commerce CRM.
-- ----------------------------------------------------------------------------
SELECT
    customer_id,
    customer_name,
    city,
    total_orders,
    lifetime_net_spend,
    first_order_date
FROM vw_customer_summary
WHERE total_orders = 1
ORDER BY lifetime_net_spend DESC;

-- ----------------------------------------------------------------------------
-- Query 30
-- Business Question: Calculate customer lifetime spending (including tenure & AOV).
-- SQL Concept Used: DATEDIFF(), NULLIF(), Stored Function GetCustomerTotalSpending()
-- Short Explanation: Computes net CLV, tenure in days, and order frequency across
--                    all active customers.
-- Business Importance: Benchmarks customer acquisition cost (CAC) payback limits.
-- ----------------------------------------------------------------------------
SELECT
    customer_id,
    customer_name,
    city,
    registration_date,
    total_orders,
    gross_merchandise_spend,
    total_refunds,
    lifetime_net_spend,
    avg_order_value,
    DATEDIFF(@reporting_cutoff, registration_date) AS tenure_days
FROM vw_customer_summary
WHERE total_orders > 0
ORDER BY lifetime_net_spend DESC
LIMIT 50;

-- ----------------------------------------------------------------------------
-- Query 31
-- Business Question: Identify inactive (churn-risk) customers who ordered previously
--                    but made no orders in the last 180 days before cutoff.
-- SQL Concept Used: DATEDIFF(), DATE_SUB(), HAVING / WHERE on MAX(order_date)
-- Short Explanation: Finds buyers whose last_order_date is more than 180 days
--                    before @reporting_cutoff.
-- Business Importance: Triggers win-back campaigns before customers churn permanently.
-- ----------------------------------------------------------------------------
SELECT
    customer_id,
    customer_name,
    email,
    city,
    total_orders,
    lifetime_net_spend,
    last_order_date,
    DATEDIFF(@reporting_cutoff, last_order_date) AS days_inactive
FROM vw_customer_summary
WHERE total_orders > 0
  AND last_order_date < DATE_SUB(@reporting_cutoff, INTERVAL 180 DAY)
ORDER BY lifetime_net_spend DESC;

-- ----------------------------------------------------------------------------
-- Query 32
-- Business Question: Find customers whose lifetime spending is above average.
-- SQL Concept Used: Subquery in WHERE clause comparing against AVG()
-- Short Explanation: Computes average lifetime spend across ordering customers and
--                    returns everyone exceeding that threshold.
-- Business Importance: Separates above-average revenue contributors for priority care.
-- ----------------------------------------------------------------------------
SELECT
    customer_id,
    customer_name,
    city,
    total_orders,
    lifetime_net_spend,
    ROUND((SELECT AVG(lifetime_net_spend) FROM vw_customer_summary WHERE total_orders > 0), 2) AS avg_customer_spend
FROM vw_customer_summary
WHERE total_orders > 0
  AND lifetime_net_spend > (
      SELECT AVG(lifetime_net_spend)
      FROM vw_customer_summary
      WHERE total_orders > 0
  )
ORDER BY lifetime_net_spend DESC;

-- ----------------------------------------------------------------------------
-- Query 33
-- Business Question: Calculate overall customer repeat-purchase retention rate.
-- SQL Concept Used: CTE, Conditional Aggregation, NULLIF()
-- Short Explanation: Computes % of buying customers who placed >= 2 recognized orders,
--                    plus % of registered customers who converted at least once.
-- Business Importance: Core retention KPI tracked by growth and product teams.
-- ----------------------------------------------------------------------------
SELECT
    COUNT(*) AS total_registered_customers,
    SUM(CASE WHEN total_orders >= 1 THEN 1 ELSE 0 END) AS active_buyers,
    SUM(CASE WHEN total_orders >= 2 THEN 1 ELSE 0 END) AS repeat_buyers,
    SUM(CASE WHEN total_orders = 1 THEN 1 ELSE 0 END) AS one_time_buyers,
    SUM(CASE WHEN total_orders = 0 THEN 1 ELSE 0 END) AS zero_order_customers,
    ROUND((SUM(CASE WHEN total_orders >= 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0)) * 100, 2) AS buyer_conversion_rate_pct,
    ROUND((SUM(CASE WHEN total_orders >= 2 THEN 1 ELSE 0 END) / NULLIF(SUM(CASE WHEN total_orders >= 1 THEN 1 ELSE 0 END), 0)) * 100, 2) AS repeat_retention_rate_pct
FROM vw_customer_summary;

-- ----------------------------------------------------------------------------
-- Query 34
-- Business Question: Segment customers into High, Medium, and Low value tiers.
-- SQL Concept Used: CASE expression, GROUP BY, SUM() OVER()
-- Short Explanation: Summarizes customer count, total spend, and revenue share
--                    across High (>= ₹50k), Medium (₹15k–₹50k), Low (< ₹15k), and No Orders.
-- Business Importance: Guides budget allocation across loyalty tiers.
-- ----------------------------------------------------------------------------
SELECT
    customer_segment,
    COUNT(*) AS customer_count,
    ROUND((COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0)) * 100, 2) AS customer_share_pct,
    ROUND(SUM(lifetime_net_spend), 2) AS segment_revenue,
    ROUND((SUM(lifetime_net_spend) / NULLIF(SUM(SUM(lifetime_net_spend)) OVER (), 0)) * 100, 2) AS revenue_share_pct,
    ROUND(AVG(lifetime_net_spend), 2) AS avg_segment_clv
FROM vw_customer_summary
GROUP BY customer_segment
ORDER BY segment_revenue DESC;

-- ----------------------------------------------------------------------------
-- Query 35
-- Business Question: Perform RFM (Recency, Frequency, Monetary) customer segmentation.
-- SQL Concept Used: CTE, DATEDIFF(), NTILE(5) OVER(), CASE segmentation
-- Short Explanation: Scores each active buyer 1–5 on Recency (lower days = higher score),
--                    Frequency, and Monetary value, then maps into actionable RFM segments.
-- Business Importance: Industry-standard behavioral segmentation for personalized CRM.
-- ----------------------------------------------------------------------------
WITH rfm_base AS (
    SELECT
        customer_id,
        customer_name,
        city,
        DATEDIFF(@reporting_cutoff, last_order_date) AS recency_days,
        total_orders AS frequency,
        lifetime_net_spend AS monetary
    FROM vw_customer_summary
    WHERE total_orders > 0
),
rfm_scores AS (
    SELECT
        *,
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC, monetary ASC) AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC) AS m_score
    FROM rfm_base
)
SELECT
    customer_id,
    customer_name,
    city,
    recency_days,
    frequency,
    monetary,
    r_score,
    f_score,
    m_score,
    CONCAT(r_score, f_score, m_score) AS rfm_cell,
    CASE
        WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
        WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal Customers'
        WHEN r_score >= 4 AND f_score <= 2 THEN 'Recent Promising'
        WHEN r_score <= 2 AND f_score >= 3 AND m_score >= 3 THEN 'At Risk High-Value'
        WHEN r_score <= 2 AND f_score <= 2 THEN 'Hibernating / Lost'
        ELSE 'Needs Attention'
    END AS rfm_segment
FROM rfm_scores
ORDER BY monetary DESC
LIMIT 100;

-- ----------------------------------------------------------------------------
-- Query 36
-- Business Question: Calculate monthly new customer acquisition over time.
-- SQL Concept Used: WITH RECURSIVE calendar spine, LEFT JOIN, SUM() OVER()
-- Short Explanation: Tracks monthly new registrations and cumulative customer growth.
-- Business Importance: Monitors top-of-funnel acquisition velocity across campaigns.
-- ----------------------------------------------------------------------------
WITH RECURSIVE month_spine AS (
    SELECT DATE('2022-06-01') AS month_start
    UNION ALL
    SELECT DATE_ADD(month_start, INTERVAL 1 MONTH)
    FROM month_spine
    WHERE month_start < '2025-12-01'
),
monthly_signups AS (
    SELECT
        DATE_FORMAT(registration_date, '%Y-%m-01') AS reg_month,
        COUNT(*) AS new_customers
    FROM Customers
    WHERE registration_date <= @reporting_cutoff
    GROUP BY reg_month
)
SELECT
    DATE_FORMAT(ms.month_start, '%Y-%m') AS acquisition_month,
    COALESCE(s.new_customers, 0) AS new_customers,
    SUM(COALESCE(s.new_customers, 0)) OVER (ORDER BY ms.month_start) AS cumulative_customers
FROM month_spine ms
LEFT JOIN monthly_signups s
    ON ms.month_start = STR_TO_DATE(s.reg_month, '%Y-%m-%d')
ORDER BY ms.month_start ASC;

-- ----------------------------------------------------------------------------
-- Query 37
-- Business Question: Find the most popular product category for each customer.
-- SQL Concept Used: CTE, Multi-table JOIN, ROW_NUMBER() OVER(PARTITION BY customer_id)
-- Short Explanation: Aggregates each customer's net spend and units per category,
--                    then picks their #1 category using ROW_NUMBER() with tie-breakers.
-- Business Importance: Powers personalized category recommendations on homepage & email.
-- ----------------------------------------------------------------------------
WITH cust_cat_spend AS (
    SELECT
        c.customer_id,
        CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
        cat.category_name,
        SUM(oi.quantity) AS units_bought,
        ROUND(SUM(oi.subtotal), 2) AS category_spend
    FROM Customers c
    INNER JOIN Orders o ON c.customer_id = o.customer_id
    INNER JOIN Order_Items oi ON o.order_id = oi.order_id
    INNER JOIN Products p ON oi.product_id = p.product_id
    INNER JOIN Categories cat ON p.category_id = cat.category_id
    WHERE o.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
      AND EXISTS (
          SELECT 1 FROM Payments pay
          WHERE pay.order_id = o.order_id
            AND pay.payment_status IN ('Paid', 'Partially Refunded', 'Refunded')
      )
    GROUP BY c.customer_id, customer_name, cat.category_name
),
ranked_pref AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY category_spend DESC, units_bought DESC, category_name ASC
        ) AS pref_rank
    FROM cust_cat_spend
)
SELECT
    customer_id,
    customer_name,
    category_name AS favorite_category,
    units_bought,
    category_spend
FROM ranked_pref
WHERE pref_rank = 1
ORDER BY category_spend DESC
LIMIT 100;
