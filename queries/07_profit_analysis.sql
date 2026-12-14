-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- File: queries/07_profit_analysis.sql
-- Scope: Queries 48 to 54 (Profitability, Margins & Discount Impact)
-- ============================================================================

USE retailiq_db;
SET @reporting_cutoff = '2025-12-31';

-- ----------------------------------------------------------------------------
-- Query 48
-- Business Question: Calculate total recognized gross profit and overall margin %.
-- SQL Concept Used: View Aggregation, SUM(), NULLIF(), ROUND()
-- Short Explanation: Sums net_revenue, net_cogs, and gross_profit across all
--                    recognized years from vw_yearly_sales.
-- Business Importance: Measures bottom-line merchandising profitability after
--                      item/order discounts and approved refunds.
-- ----------------------------------------------------------------------------
SELECT
    SUM(total_orders) AS recognized_orders,
    ROUND(SUM(gross_sales), 2) AS gross_sales_inr,
    ROUND(SUM(total_discounts), 2) AS total_discounts_inr,
    ROUND(SUM(total_refunds), 2) AS total_refunds_inr,
    ROUND(SUM(net_revenue), 2) AS net_revenue_inr,
    ROUND(SUM(total_cogs), 2) AS net_cogs_inr,
    ROUND(SUM(gross_profit), 2) AS total_gross_profit_inr,
    ROUND((SUM(gross_profit) / NULLIF(SUM(net_revenue), 0)) * 100, 2) AS overall_gross_margin_pct
FROM vw_yearly_sales;

-- ----------------------------------------------------------------------------
-- Query 49
-- Business Question: Calculate category-wise gross profit and margin ranking.
-- SQL Concept Used: View Querying, RANK() OVER(), SUM() OVER()
-- Short Explanation: Compares net revenue, COGS, gross profit, margin %, and
--                    profit contribution share across all 15 categories.
-- Business Importance: Guides category expansion and ad spend toward high-margin
--                      categories rather than vanity revenue alone.
-- ----------------------------------------------------------------------------
SELECT
    category_id,
    category_name,
    total_units_sold,
    net_revenue,
    net_cogs,
    gross_profit,
    gross_margin_pct,
    ROUND((gross_profit / NULLIF(SUM(gross_profit) OVER (), 0)) * 100, 2) AS profit_share_pct,
    RANK() OVER (ORDER BY gross_profit DESC) AS profit_rank
FROM vw_category_performance
ORDER BY gross_profit DESC;

-- ----------------------------------------------------------------------------
-- Query 50
-- Business Question: Calculate product-wise catalog and realized gross margins.
-- SQL Concept Used: Stored Function CalculateProfitMargin(), View Querying
-- Short Explanation: Compares theoretical catalog margin against realized margin
--                    after discounts and returns for sold products.
-- Business Importance: Reveals margin leakage between list price and realized price.
-- ----------------------------------------------------------------------------
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    cost_price,
    selling_price,
    catalog_margin_pct,
    net_units_sold,
    net_revenue,
    gross_profit,
    realized_margin_pct,
    ROUND(realized_margin_pct - catalog_margin_pct, 2) AS margin_leakage_pts,
    profitability_tier
FROM vw_profit_analysis
WHERE units_sold > 0
ORDER BY gross_profit DESC
LIMIT 50;

-- ----------------------------------------------------------------------------
-- Query 51
-- Business Question: Find the 10 most profitable products by total gross profit.
-- SQL Concept Used: ORDER BY DESC, LIMIT, Derived Profit Share
-- Short Explanation: Ranks all products by realized gross_profit descending.
-- Business Importance: Identifies core profit engines that subsidize lower-margin
--                      traffic drivers.
-- ----------------------------------------------------------------------------
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    net_units_sold,
    net_revenue,
    net_cogs,
    gross_profit,
    realized_margin_pct
FROM vw_profit_analysis
ORDER BY gross_profit DESC
LIMIT 10;

-- ----------------------------------------------------------------------------
-- Query 52
-- Business Question: Identify loss-making products (negative gross profit or
--                    selling price below cost price).
-- SQL Concept Used: WHERE with OR, Computed Loss Metrics, ORDER BY ASC
-- Short Explanation: Flags products generating negative realized gross profit or
--                    cataloged below cost price.
-- Business Importance: Immediate action list for repricing, discount caps, or
--                      vendor cost renegotiation.
-- ----------------------------------------------------------------------------
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    cost_price,
    selling_price,
    units_sold,
    net_revenue,
    net_cogs,
    gross_profit,
    realized_margin_pct,
    profitability_tier
FROM vw_profit_analysis
WHERE gross_profit < 0
   OR selling_price < cost_price
ORDER BY gross_profit ASC;

-- ----------------------------------------------------------------------------
-- Query 53
-- Business Question: Calculate monthly gross profit and margin % trend.
-- SQL Concept Used: CTE, Recursive Calendar Spine, LAG() comparison
-- Short Explanation: Tracks monthly gross profit across all 36 months with
--                    month-over-month profit change.
-- Business Importance: Detects seasonal margin compression during heavy discount
--                      festival months.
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
    COALESCE(vms.net_revenue, 0.00) AS net_revenue,
    COALESCE(vms.total_cogs, 0.00) AS total_cogs,
    COALESCE(vms.gross_profit, 0.00) AS gross_profit,
    ROUND((COALESCE(vms.gross_profit, 0.00) / NULLIF(COALESCE(vms.net_revenue, 0.00), 0)) * 100, 2) AS gross_margin_pct,
    ROUND(
        COALESCE(vms.gross_profit, 0.00)
        - LAG(COALESCE(vms.gross_profit, 0.00)) OVER (ORDER BY ms.month_start),
        2
    ) AS mom_profit_change
FROM month_spine ms
LEFT JOIN vw_monthly_sales vms
    ON ms.month_start = STR_TO_DATE(vms.sales_month, '%Y-%m-%d')
ORDER BY ms.month_start ASC;

-- ----------------------------------------------------------------------------
-- Query 54
-- Business Question: Analyse the impact of discounts on gross profit and margin %.
-- SQL Concept Used: CASE bucketing, CTE, GROUP BY, Conditional Aggregation
-- Short Explanation: Buckets recognized line items by effective item discount %
--                    (0%, 1–10%, 10–20%, >20%) and measures realized margin %.
-- Business Importance: Quantifies discount elasticity and finds the discount
--                      threshold where unit profit erodes rapidly.
-- ----------------------------------------------------------------------------
WITH line_profit AS (
    SELECT
        oi.order_item_id,
        oi.quantity,
        (oi.quantity * oi.unit_price) AS gross_line_amount,
        oi.discount_amount,
        CASE
            WHEN oi.discount_amount = 0 THEN '0% (Full Price)'
            WHEN (oi.discount_amount / NULLIF(oi.quantity * oi.unit_price, 0)) <= 0.10 THEN '1% - 10% Discount'
            WHEN (oi.discount_amount / NULLIF(oi.quantity * oi.unit_price, 0)) <= 0.20 THEN '10.01% - 20% Discount'
            ELSE '> 20% Heavy Discount'
        END AS discount_band,
        (oi.subtotal - COALESCE(ret.refunded_amt, 0.00)) AS net_line_rev,
        ((oi.quantity - COALESCE(ret.returned_qty, 0)) * oi.unit_cost) AS net_line_cogs
    FROM Order_Items oi
    INNER JOIN Orders o ON oi.order_id = o.order_id
    LEFT JOIN (
        SELECT
            order_item_id,
            SUM(CASE WHEN return_status IN ('Approved', 'Refunded') THEN quantity_returned ELSE 0 END) AS returned_qty,
            SUM(CASE WHEN return_status IN ('Approved', 'Refunded') THEN refund_amount ELSE 0.00 END) AS refunded_amt
        FROM Product_Returns
        GROUP BY order_item_id
    ) ret ON oi.order_item_id = ret.order_item_id
    WHERE o.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
      AND DATE(o.order_date) <= @reporting_cutoff
      AND EXISTS (
          SELECT 1 FROM Payments p
          WHERE p.order_id = o.order_id
            AND p.payment_status IN ('Paid', 'Partially Refunded', 'Refunded')
      )
)
SELECT
    discount_band,
    COUNT(*) AS line_item_count,
    SUM(quantity) AS total_units,
    ROUND(SUM(gross_line_amount), 2) AS gross_sales,
    ROUND(SUM(discount_amount), 2) AS total_discount_given,
    ROUND(SUM(net_line_rev), 2) AS net_revenue,
    ROUND(SUM(net_line_rev - net_line_cogs), 2) AS gross_profit,
    ROUND((SUM(net_line_rev - net_line_cogs) / NULLIF(SUM(net_line_rev), 0)) * 100, 2) AS realized_margin_pct
FROM line_profit
GROUP BY discount_band
ORDER BY realized_margin_pct DESC;
