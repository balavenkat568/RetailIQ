-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- File: queries/04_sales_analysis.sql
-- Scope: Queries 11 to 25 (Sales & Revenue Analytics)
-- Revenue Standard:
--   * Recognized Orders: order_status IN ('Confirmed','Shipped','Delivered','Returned')
--     AND EXISTS settled payment ('Paid','Partially Refunded','Refunded').
--   * Gross Item Sales = SUM(oi.quantity * oi.unit_price)
--   * Net Revenue = SUM(oi.subtotal) - o.discount_amount - Approved/Refunded Returns
--   * Zero 1:N join duplication via pre-aggregated subqueries/CTEs.
-- ============================================================================

USE retailiq_db;
SET @reporting_cutoff = '2025-12-31';

-- ----------------------------------------------------------------------------
-- Query 11
-- Business Question: Calculate total gross sales, discounts, refunds, and net revenue.
-- SQL Concept Used: CTE, EXISTS, LEFT JOIN pre-aggregated returns, SUM(), ROUND()
-- Short Explanation: Aggregates recognized order lines and subtracts order-level
--                    coupons and approved/refunded returns without double counting.
-- Business Importance: Establishes the single source of truth for top-line
--                      financial reporting.
-- ----------------------------------------------------------------------------
WITH item_returns AS (
    SELECT
        order_item_id,
        SUM(CASE WHEN return_status IN ('Approved', 'Refunded') THEN refund_amount ELSE 0.00 END) AS refunded_amt
    FROM Product_Returns
    GROUP BY order_item_id
),
order_totals AS (
    SELECT
        o.order_id,
        o.discount_amount AS order_coupon,
        o.shipping_cost,
        SUM(oi.quantity * oi.unit_price) AS gross_item_sales,
        SUM(oi.discount_amount) AS item_discounts,
        SUM(oi.subtotal) AS item_subtotal,
        SUM(COALESCE(ir.refunded_amt, 0.00)) AS order_refunds
    FROM Orders o
    INNER JOIN Order_Items oi ON o.order_id = oi.order_id
    LEFT JOIN item_returns ir ON oi.order_item_id = ir.order_item_id
    WHERE o.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
      AND DATE(o.order_date) <= @reporting_cutoff
      AND EXISTS (
          SELECT 1 FROM Payments p
          WHERE p.order_id = o.order_id
            AND p.payment_status IN ('Paid', 'Partially Refunded', 'Refunded')
      )
    GROUP BY o.order_id, o.discount_amount, o.shipping_cost
)
SELECT
    COUNT(*) AS total_recognized_orders,
    ROUND(SUM(gross_item_sales), 2) AS gross_sales_inr,
    ROUND(SUM(item_discounts + order_coupon), 2) AS total_discounts_inr,
    ROUND(SUM(order_refunds), 2) AS total_refunds_inr,
    ROUND(SUM(GREATEST(0.00, item_subtotal - order_coupon - order_refunds)), 2) AS net_revenue_inr,
    ROUND(SUM(shipping_cost), 2) AS total_shipping_inr
FROM order_totals;

-- ----------------------------------------------------------------------------
-- Query 12
-- Business Question: Calculate monthly revenue across all 36 calendar months,
--                    handling any missing calendar months cleanly.
-- SQL Concept Used: WITH RECURSIVE calendar spine, LEFT JOIN, COALESCE, DATE_FORMAT
-- Short Explanation: Generates a continuous monthly spine from 2023-01 to 2025-12
--                    and joins vw_monthly_sales so zero-order months still appear.
-- Business Importance: Enables uninterrupted time-series trend visualization in
--                      Power BI and seasonality planning.
-- ----------------------------------------------------------------------------
WITH RECURSIVE month_spine AS (
    SELECT DATE('2023-01-01') AS month_start
    UNION ALL
    SELECT DATE_ADD(month_start, INTERVAL 1 MONTH)
    FROM month_spine
    WHERE month_start < '2025-12-01'
)
SELECT
    DATE_FORMAT(ms.month_start, '%Y-%m') AS year_month_key,
    DATE_FORMAT(ms.month_start, '%b %Y') AS month_label,
    COALESCE(vms.total_orders, 0) AS total_orders,
    COALESCE(vms.gross_sales, 0.00) AS gross_sales,
    COALESCE(vms.total_refunds, 0.00) AS total_refunds,
    COALESCE(vms.net_revenue, 0.00) AS net_revenue
FROM month_spine ms
LEFT JOIN vw_monthly_sales vms
    ON ms.month_start = STR_TO_DATE(vms.sales_month, '%Y-%m-%d')
ORDER BY ms.month_start ASC;

-- ----------------------------------------------------------------------------
-- Query 13
-- Business Question: Calculate yearly revenue, order volume, and units sold.
-- SQL Concept Used: View querying, YEAR(), SUM(), ROUND()
-- Short Explanation: Aggregates recognized sales metrics per calendar year.
-- Business Importance: Demonstrates multi-year top-line scale and trajectory for
--                      annual business reviews.
-- ----------------------------------------------------------------------------
SELECT
    sales_year,
    total_orders,
    total_units_sold,
    gross_sales,
    total_discounts,
    total_refunds,
    net_revenue,
    gross_profit,
    gross_margin_pct
FROM vw_yearly_sales
ORDER BY sales_year ASC;

-- ----------------------------------------------------------------------------
-- Query 14
-- Business Question: Calculate daily sales revenue and order counts (latest 30 active days).
-- SQL Concept Used: DATE(), GROUP BY, ORDER BY, LIMIT
-- Short Explanation: Summarizes recognized daily revenue from vw_sales_dashboard.
-- Business Importance: Supports daily operations standups and flash-sale monitoring.
-- ----------------------------------------------------------------------------
SELECT
    order_day,
    day_of_week,
    day_type,
    COUNT(*) AS recognized_orders,
    SUM(total_items) AS units_sold,
    ROUND(SUM(recognized_net_revenue), 2) AS daily_net_revenue
FROM vw_sales_dashboard
WHERE order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
  AND order_day <= @reporting_cutoff
GROUP BY order_day, day_of_week, day_type
ORDER BY order_day DESC
LIMIT 30;

-- ----------------------------------------------------------------------------
-- Query 15
-- Business Question: Find the top 10 highest-selling products by net quantity sold.
-- SQL Concept Used: View/JOIN aggregation, ORDER BY, LIMIT
-- Short Explanation: Ranks products by net_units_sold (gross units minus approved returns).
-- Business Importance: Identifies high-velocity SKUs requiring priority warehouse
--                      slotting and buffer stock.
-- ----------------------------------------------------------------------------
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    units_sold AS gross_units_sold,
    units_returned,
    net_units_sold,
    net_revenue
FROM vw_product_performance
ORDER BY net_units_sold DESC, net_revenue DESC
LIMIT 10;

-- ----------------------------------------------------------------------------
-- Query 16
-- Business Question: Find the top 10 products by net revenue.
-- SQL Concept Used: ORDER BY DESC, LIMIT, Derived Metrics
-- Short Explanation: Ranks products by net_revenue after line discounts and refunds.
-- Business Importance: Highlights core revenue drivers that warrant supplier
--                      volume discounts and marketing protection.
-- ----------------------------------------------------------------------------
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    net_units_sold,
    net_revenue,
    gross_profit,
    gross_margin_pct
FROM vw_product_performance
ORDER BY net_revenue DESC, gross_profit DESC
LIMIT 10;

-- ----------------------------------------------------------------------------
-- Query 17
-- Business Question: Find the second-highest-selling product by net revenue,
--                    correctly handling ties.
-- SQL Concept Used: CTE, DENSE_RANK() OVER(ORDER BY ...)
-- Short Explanation: Uses DENSE_RANK() so if multiple products tie for 1st or
--                    2nd place, every tied 2nd-place product is returned accurately.
-- Business Importance: Classic SQL interview pattern for tie-safe ranking
--                      without brittle OFFSET/LIMIT hacks.
-- ----------------------------------------------------------------------------
WITH ranked_products AS (
    SELECT
        product_id,
        sku,
        product_name,
        category_name,
        net_units_sold,
        net_revenue,
        DENSE_RANK() OVER (ORDER BY net_revenue DESC) AS rev_rank
    FROM vw_product_performance
    WHERE net_revenue > 0
)
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    net_units_sold,
    net_revenue,
    rev_rank
FROM ranked_products
WHERE rev_rank = 2;

-- ----------------------------------------------------------------------------
-- Query 18
-- Business Question: Calculate overall and yearly Average Order Value (AOV).
-- SQL Concept Used: AVG(), NULLIF() division-by-zero protection, GROUP BY WITH ROLLUP
-- Short Explanation: Computes average net revenue per recognized order overall
--                    and across each year.
-- Business Importance: Measures basket-building effectiveness and free-shipping
--                      threshold impact.
-- ----------------------------------------------------------------------------
SELECT
    COALESCE(CAST(order_year AS CHAR), 'ALL YEARS') AS period_year,
    COUNT(*) AS recognized_orders,
    ROUND(SUM(recognized_net_revenue), 2) AS total_net_revenue,
    ROUND(SUM(recognized_net_revenue) / NULLIF(COUNT(*), 0), 2) AS avg_order_value_inr
FROM vw_sales_dashboard
WHERE order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
  AND order_day <= @reporting_cutoff
GROUP BY order_year WITH ROLLUP;

-- ----------------------------------------------------------------------------
-- Query 19
-- Business Question: Identify the best-performing sales month by net revenue.
-- SQL Concept Used: CTE, DENSE_RANK() OVER(), Tie-safe filtering
-- Short Explanation: Ranks all months by net_revenue descending and picks rank = 1.
-- Business Importance: Pinpoints peak seasonal demand (e.g., Diwali festive surge)
--                      for capacity planning.
-- ----------------------------------------------------------------------------
WITH ranked_months AS (
    SELECT
        sales_month,
        month_label,
        total_orders,
        net_revenue,
        gross_profit,
        DENSE_RANK() OVER (ORDER BY net_revenue DESC) AS rnk
    FROM vw_monthly_sales
)
SELECT
    sales_month,
    month_label,
    total_orders,
    net_revenue,
    gross_profit
FROM ranked_months
WHERE rnk = 1;

-- ----------------------------------------------------------------------------
-- Query 20
-- Business Question: Identify the worst-performing active sales month by net revenue.
-- SQL Concept Used: CTE, DENSE_RANK() OVER(ORDER BY ... ASC)
-- Short Explanation: Ranks calendar months ascending to isolate the lowest revenue month.
-- Business Importance: Reveals off-season demand troughs where promotional events
--                      or clearance campaigns can smooth cash flow.
-- ----------------------------------------------------------------------------
WITH ranked_months AS (
    SELECT
        sales_month,
        month_label,
        total_orders,
        net_revenue,
        gross_profit,
        DENSE_RANK() OVER (ORDER BY net_revenue ASC) AS rnk
    FROM vw_monthly_sales
)
SELECT
    sales_month,
    month_label,
    total_orders,
    net_revenue,
    gross_profit
FROM ranked_months
WHERE rnk = 1;

-- ----------------------------------------------------------------------------
-- Query 21
-- Business Question: Calculate Month-over-Month (MoM) revenue growth %.
-- SQL Concept Used: LAG() OVER(ORDER BY ...), NULLIF(), Recursive calendar spine
-- Short Explanation: Compares each month's net revenue against the prior month
--                    using LAG(), safely handling month 1 and zero denominators.
-- Business Importance: Tracks short-term sales momentum and post-festival dips.
-- ----------------------------------------------------------------------------
WITH RECURSIVE month_spine AS (
    SELECT DATE('2023-01-01') AS month_start
    UNION ALL
    SELECT DATE_ADD(month_start, INTERVAL 1 MONTH)
    FROM month_spine
    WHERE month_start < '2025-12-01'
),
monthly_series AS (
    SELECT
        ms.month_start,
        DATE_FORMAT(ms.month_start, '%Y-%m') AS year_month_key,
        COALESCE(vms.net_revenue, 0.00) AS net_revenue
    FROM month_spine ms
    LEFT JOIN vw_monthly_sales vms
        ON ms.month_start = STR_TO_DATE(vms.sales_month, '%Y-%m-%d')
)
SELECT
    year_month_key,
    net_revenue,
    LAG(net_revenue) OVER (ORDER BY month_start) AS prev_month_revenue,
    ROUND(net_revenue - LAG(net_revenue) OVER (ORDER BY month_start), 2) AS mom_diff_inr,
    ROUND(
        ((net_revenue - LAG(net_revenue) OVER (ORDER BY month_start))
         / NULLIF(LAG(net_revenue) OVER (ORDER BY month_start), 0)) * 100,
        2
    ) AS mom_growth_pct
FROM monthly_series
ORDER BY month_start ASC;

-- ----------------------------------------------------------------------------
-- Query 22
-- Business Question: Calculate Year-over-Year (YoY) revenue growth %.
-- SQL Concept Used: LAG() OVER(ORDER BY sales_year), NULLIF()
-- Short Explanation: Compares annual recognized net revenue against the previous year.
-- Business Importance: Evaluates macro annual business expansion for leadership.
-- ----------------------------------------------------------------------------
SELECT
    sales_year,
    total_orders,
    net_revenue,
    LAG(net_revenue) OVER (ORDER BY sales_year) AS prev_year_revenue,
    ROUND(net_revenue - LAG(net_revenue) OVER (ORDER BY sales_year), 2) AS yoy_diff_inr,
    ROUND(
        ((net_revenue - LAG(net_revenue) OVER (ORDER BY sales_year))
         / NULLIF(LAG(net_revenue) OVER (ORDER BY sales_year), 0)) * 100,
        2
    ) AS yoy_growth_pct
FROM vw_yearly_sales
ORDER BY sales_year ASC;

-- ----------------------------------------------------------------------------
-- Query 23
-- Business Question: Calculate cumulative (running total) monthly revenue.
-- SQL Concept Used: SUM() OVER(ORDER BY ... ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
-- Short Explanation: Computes a running total of net revenue across all 36 months.
-- Business Importance: Tracks cumulative progress toward multi-year revenue targets.
-- ----------------------------------------------------------------------------
SELECT
    sales_month,
    month_label,
    net_revenue,
    ROUND(
        SUM(net_revenue) OVER (ORDER BY sales_month ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW),
        2
    ) AS cumulative_net_revenue
FROM vw_monthly_sales
ORDER BY sales_month ASC;

-- ----------------------------------------------------------------------------
-- Query 24
-- Business Question: Compare weekday vs. weekend sales performance.
-- SQL Concept Used: CASE, DAYOFWEEK(), GROUP BY, Average Daily Revenue
-- Short Explanation: Compares total and per-day average orders/revenue between
--                    Monday–Friday and Saturday–Sunday.
-- Business Importance: Validates weekend traffic surges to optimize weekend
--                      flash offers and customer support staffing.
-- ----------------------------------------------------------------------------
SELECT
    day_type,
    COUNT(DISTINCT order_day) AS active_days,
    COUNT(*) AS total_orders,
    ROUND(COUNT(*) / NULLIF(COUNT(DISTINCT order_day), 0), 2) AS avg_orders_per_day,
    ROUND(SUM(recognized_net_revenue), 2) AS total_net_revenue,
    ROUND(SUM(recognized_net_revenue) / NULLIF(COUNT(DISTINCT order_day), 0), 2) AS avg_daily_revenue,
    ROUND(AVG(recognized_net_revenue), 2) AS avg_order_value
FROM vw_sales_dashboard
WHERE order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
  AND order_day <= @reporting_cutoff
GROUP BY day_type
ORDER BY avg_daily_revenue DESC;

-- ----------------------------------------------------------------------------
-- Query 25
-- Business Question: Calculate city-wise recognized revenue and revenue share %.
-- SQL Concept Used: GROUP BY, SUM() OVER(), Window Percentage Share
-- Short Explanation: Aggregates net revenue by shipping city and computes each
--                    city's percentage contribution to total revenue.
-- Business Importance: Prioritizes Tier-1/Tier-2 fulfillment centers and regional ads.
-- ----------------------------------------------------------------------------
SELECT
    shipping_city,
    COUNT(*) AS total_orders,
    COUNT(DISTINCT customer_id) AS unique_buyers,
    ROUND(SUM(recognized_net_revenue), 2) AS net_revenue,
    ROUND(AVG(recognized_net_revenue), 2) AS avg_order_value,
    ROUND(
        (SUM(recognized_net_revenue) / NULLIF(SUM(SUM(recognized_net_revenue)) OVER (), 0)) * 100,
        2
    ) AS revenue_share_pct
FROM vw_sales_dashboard
WHERE order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
  AND order_day <= @reporting_cutoff
GROUP BY shipping_city
ORDER BY net_revenue DESC;
