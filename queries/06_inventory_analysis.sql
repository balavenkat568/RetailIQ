-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- File: queries/06_inventory_analysis.sql
-- Scope: Queries 38 to 47 (Inventory Health, Turnover & Supplier Stock Value)
-- ============================================================================

USE retailiq_db;
SET @reporting_cutoff = '2025-12-31';

-- ----------------------------------------------------------------------------
-- Query 38
-- Business Question: Identify low-stock active products (at or below reorder level,
--                    excluding zero-stock items which are out-of-stock).
-- SQL Concept Used: View Querying / WHERE, Comparison Operators, ORDER BY
-- Short Explanation: Finds active SKUs with 1 <= quantity_available <= reorder_level.
-- Business Importance: Triggers immediate purchase orders to prevent stockouts.
-- ----------------------------------------------------------------------------
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    supplier_name,
    quantity_available,
    reorder_level,
    (reorder_level - quantity_available) AS deficit_below_reorder,
    stock_status
FROM vw_inventory_status
WHERE product_status = 'Active'
  AND quantity_available > 0
  AND quantity_available <= reorder_level
ORDER BY quantity_available ASC, product_name ASC;

-- ----------------------------------------------------------------------------
-- Query 39
-- Business Question: Identify out-of-stock products (quantity_available = 0).
-- SQL Concept Used: WHERE, INNER JOIN, ORDER BY
-- Short Explanation: Lists all products whose available stock has reached zero.
-- Business Importance: Eliminates lost sales by flagging emergency restock items
--                      and hiding unavailable listings if needed.
-- ----------------------------------------------------------------------------
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    supplier_name,
    product_status,
    quantity_available,
    reorder_level,
    last_restock_date
FROM vw_inventory_status
WHERE quantity_available = 0
ORDER BY product_status ASC, category_name ASC;

-- ----------------------------------------------------------------------------
-- Query 40
-- Business Question: Find products that have never been sold.
-- SQL Concept Used: NOT EXISTS (anti-join pattern)
-- Short Explanation: Identifies catalog SKUs with zero rows in Order_Items
--                    for valid/recognized orders (or zero sales at all).
-- Business Importance: Highlights dead inventory tying up working capital,
--                      signaling candidates for bundling or markdowns.
-- ----------------------------------------------------------------------------
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    p.product_status,
    p.cost_price,
    p.selling_price,
    i.quantity_available,
    ROUND(i.quantity_available * p.cost_price, 2) AS tied_up_capital_inr
FROM Products p
INNER JOIN Categories c ON p.category_id = c.category_id
INNER JOIN Inventory i ON p.product_id = i.product_id
WHERE NOT EXISTS (
    SELECT 1
    FROM Order_Items oi
    INNER JOIN Orders o ON oi.order_id = o.order_id
    WHERE oi.product_id = p.product_id
      AND o.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
)
ORDER BY tied_up_capital_inr DESC;

-- ----------------------------------------------------------------------------
-- Query 41
-- Business Question: Find slow-moving products (sold in the bottom 25% of velocity
--                    with positive stock remaining).
-- SQL Concept Used: CTE, NTILE(4) OVER(), JOIN with vw_inventory_status
-- Short Explanation: Ranks active stocked products by net_units_sold and isolates
--                    the lowest velocity quartile (excluding zero-sale products).
-- Business Importance: Identifies overstocked items needing promotional discounts.
-- ----------------------------------------------------------------------------
WITH velocity_quartiles AS (
    SELECT
        vp.product_id,
        vp.sku,
        vp.product_name,
        vp.category_name,
        vp.net_units_sold,
        vp.net_revenue,
        inv.quantity_available,
        ROUND(inv.quantity_available * vp.cost_price, 2) AS stock_cost_value,
        NTILE(4) OVER (ORDER BY vp.net_units_sold ASC, vp.net_revenue ASC) AS velocity_quartile
    FROM vw_product_performance vp
    INNER JOIN vw_inventory_status inv ON vp.product_id = inv.product_id
    WHERE vp.product_status = 'Active'
      AND vp.net_units_sold > 0
      AND inv.quantity_available > 0
)
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    net_units_sold,
    net_revenue,
    quantity_available,
    stock_cost_value
FROM velocity_quartiles
WHERE velocity_quartile = 1
ORDER BY net_units_sold ASC, stock_cost_value DESC;

-- ----------------------------------------------------------------------------
-- Query 42
-- Business Question: Identify fast-moving products (top 10% velocity quartile/decile).
-- SQL Concept Used: CTE, NTILE(10) OVER(), ORDER BY
-- Short Explanation: Isolates top-decile SKUs by net units sold alongside current stock.
-- Business Importance: Ensures flagship high-turnover products receive higher safety
--                      stock thresholds and supplier SLAs.
-- ----------------------------------------------------------------------------
WITH velocity_deciles AS (
    SELECT
        vp.product_id,
        vp.sku,
        vp.product_name,
        vp.category_name,
        vp.net_units_sold,
        vp.net_revenue,
        inv.quantity_available,
        inv.reorder_level,
        inv.stock_status,
        NTILE(10) OVER (ORDER BY vp.net_units_sold DESC, vp.net_revenue DESC) AS top_decile
    FROM vw_product_performance vp
    INNER JOIN vw_inventory_status inv ON vp.product_id = inv.product_id
    WHERE vp.net_units_sold > 0
)
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    net_units_sold,
    net_revenue,
    quantity_available,
    reorder_level,
    stock_status
FROM velocity_deciles
WHERE top_decile = 1
ORDER BY net_units_sold DESC;

-- ----------------------------------------------------------------------------
-- Query 43
-- Business Question: Calculate total inventory cost value and retail value by category.
-- SQL Concept Used: SUM(), GROUP BY WITH ROLLUP, Potential Gross Margin
-- Short Explanation: Multiplies quantity_available by cost_price and selling_price
--                    across each category plus a grand total rollup row.
-- Business Importance: Quantifies working capital locked in warehouse stock.
-- ----------------------------------------------------------------------------
SELECT
    COALESCE(category_name, 'ALL CATEGORIES (TOTAL)') AS category_name,
    COUNT(*) AS sku_count,
    SUM(quantity_available) AS total_units_in_stock,
    ROUND(SUM(inventory_cost_value), 2) AS total_cost_value_inr,
    ROUND(SUM(inventory_retail_value), 2) AS total_retail_value_inr,
    ROUND(SUM(inventory_retail_value - inventory_cost_value), 2) AS potential_gross_margin_inr
FROM vw_inventory_status
GROUP BY category_name WITH ROLLUP;

-- ----------------------------------------------------------------------------
-- Query 44
-- Business Question: Calculate annual inventory turnover ratio using historical
--                    inventory balances reconstructed from Inventory_Transactions.
-- SQL Concept Used: CTEs, Window / Historical Balance Reconstruction, NULLIF()
-- Short Explanation: Reconstructs opening and closing inventory values per year
--                    from Inventory_Transactions (sum of quantity_change up to year
--                    boundaries * cost_price), then computes COGS / Avg Inventory.
-- Business Importance: Avoids the common mistake of using only today's snapshot stock;
--                      accurately measures capital efficiency year over year.
-- ----------------------------------------------------------------------------
WITH years AS (
    SELECT 2023 AS yr, DATE('2023-01-01') AS yr_start, DATE('2023-12-31') AS yr_end
    UNION ALL SELECT 2024, DATE('2024-01-01'), DATE('2024-12-31')
    UNION ALL SELECT 2025, DATE('2025-01-01'), DATE('2025-12-31')
),
yearly_balances AS (
    SELECT
        y.yr,
        p.product_id,
        p.cost_price,
        COALESCE(SUM(CASE WHEN DATE(it.transaction_date) < y.yr_start THEN it.quantity_change ELSE 0 END), 0) AS opening_units,
        COALESCE(SUM(CASE WHEN DATE(it.transaction_date) <= y.yr_end THEN it.quantity_change ELSE 0 END), 0) AS closing_units
    FROM years y
    CROSS JOIN Products p
    LEFT JOIN Inventory_Transactions it ON p.product_id = it.product_id
    GROUP BY y.yr, p.product_id, p.cost_price
),
yearly_avg_inv AS (
    SELECT
        yr,
        ROUND(SUM(GREATEST(opening_units, 0) * cost_price), 2) AS opening_inv_value,
        ROUND(SUM(GREATEST(closing_units, 0) * cost_price), 2) AS closing_inv_value,
        ROUND(SUM(((GREATEST(opening_units, 0) + GREATEST(closing_units, 0)) / 2.0) * cost_price), 2) AS avg_inv_value
    FROM yearly_balances
    GROUP BY yr
)
SELECT
    ys.sales_year,
    ys.total_cogs,
    yi.opening_inv_value,
    yi.closing_inv_value,
    yi.avg_inv_value,
    ROUND(ys.total_cogs / NULLIF(yi.avg_inv_value, 0), 2) AS inventory_turnover_ratio,
    ROUND(365 / NULLIF(ys.total_cogs / NULLIF(yi.avg_inv_value, 0), 0), 1) AS avg_days_to_sell
FROM vw_yearly_sales ys
INNER JOIN yearly_avg_inv yi ON ys.sales_year = yi.yr
ORDER BY ys.sales_year ASC;

-- ----------------------------------------------------------------------------
-- Query 45
-- Business Question: Estimate days of inventory remaining based on trailing 90-day demand.
-- SQL Concept Used: CTE, DATE_SUB(), NULLIF(), CASE risk classification
-- Short Explanation: Computes average daily units sold over the last 90 days before
--                    @reporting_cutoff and divides current stock by daily velocity.
-- Business Importance: Forward-looking metric that warns buyers before fast sellers
--                      hit zero stock.
-- ----------------------------------------------------------------------------
WITH recent_90d_demand AS (
    SELECT
        oi.product_id,
        SUM(oi.quantity) AS units_sold_90d,
        SUM(oi.quantity) / 90.0 AS avg_daily_units
    FROM Order_Items oi
    INNER JOIN Orders o ON oi.order_id = o.order_id
    WHERE o.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
      AND DATE(o.order_date) BETWEEN DATE_SUB(@reporting_cutoff, INTERVAL 89 DAY) AND @reporting_cutoff
    GROUP BY oi.product_id
)
SELECT
    inv.product_id,
    inv.sku,
    inv.product_name,
    inv.category_name,
    inv.quantity_available,
    COALESCE(r.units_sold_90d, 0) AS units_sold_last_90d,
    ROUND(COALESCE(r.avg_daily_units, 0), 2) AS avg_daily_demand,
    CASE
        WHEN COALESCE(r.avg_daily_units, 0) = 0 THEN NULL
        ELSE ROUND(inv.quantity_available / r.avg_daily_units, 1)
    END AS estimated_days_remaining,
    CASE
        WHEN inv.quantity_available = 0 THEN 'Stockout'
        WHEN COALESCE(r.avg_daily_units, 0) = 0 THEN 'No Recent Demand'
        WHEN (inv.quantity_available / r.avg_daily_units) < 14 THEN 'Critical (< 14 days)'
        WHEN (inv.quantity_available / r.avg_daily_units) < 30 THEN 'Reorder Soon (14-30 days)'
        ELSE 'Healthy (> 30 days)'
    END AS coverage_status
FROM vw_inventory_status inv
LEFT JOIN recent_90d_demand r ON inv.product_id = r.product_id
WHERE inv.product_status = 'Active'
ORDER BY
    CASE
        WHEN inv.quantity_available = 0 THEN 0
        WHEN COALESCE(r.avg_daily_units, 0) = 0 THEN 2
        ELSE 1
    END,
    estimated_days_remaining ASC;

-- ----------------------------------------------------------------------------
-- Query 46
-- Business Question: Identify active products requiring immediate restocking with
--                    supplier contact info and suggested order quantities.
-- SQL Concept Used: Multi-table JOIN, View filtering, Computed restock cost
-- Short Explanation: Combines vw_low_stock_products with Suppliers and Products
--                    to create an actionable procurement purchase sheet.
-- Business Importance: Directly operationalizes inventory alerts for procurement teams.
-- ----------------------------------------------------------------------------
SELECT
    lsp.product_id,
    lsp.sku,
    lsp.product_name,
    lsp.category_name,
    lsp.quantity_available,
    lsp.reorder_level,
    lsp.suggested_restock_qty,
    ROUND(lsp.suggested_restock_qty * p.cost_price, 2) AS estimated_po_cost_inr,
    s.supplier_name,
    s.contact_person,
    s.email AS supplier_email,
    s.phone AS supplier_phone,
    lsp.stock_status
FROM vw_low_stock_products lsp
INNER JOIN Products p ON lsp.product_id = p.product_id
INNER JOIN Suppliers s ON p.supplier_id = s.supplier_id
ORDER BY lsp.quantity_available ASC, estimated_po_cost_inr DESC;

-- ----------------------------------------------------------------------------
-- Query 47
-- Business Question: Find supplier-wise inventory value, sales, and return rate.
-- SQL Concept Used: View Querying / Multi-table Aggregation, ORDER BY
-- Short Explanation: Summarizes stock value and commercial performance per supplier.
-- Business Importance: Supports vendor scorecards, payment term negotiations, and
--                      supplier quality audits.
-- ----------------------------------------------------------------------------
SELECT
    supplier_id,
    supplier_name,
    city,
    state,
    products_supplied,
    total_stock_units,
    inventory_cost_value,
    total_units_sold,
    net_revenue_generated,
    gross_profit_generated,
    supplier_return_rate_pct
FROM vw_supplier_performance
ORDER BY inventory_cost_value DESC, net_revenue_generated DESC;
