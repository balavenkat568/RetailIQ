-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- Script: 06_views.sql
-- Purpose: Create 12 reusable analytical SQL views for reporting and Power BI.
-- Note: Every view isolates 1:N Payments and Product_Returns aggregations
--       before joining to prevent duplicate revenue/quantity inflation.
-- ============================================================================

USE retailiq_db;

-- Helper pre-aggregated return metrics per order_item_id are embedded inline
-- inside views so every view is self-contained and safe in Power BI / MySQL.

-- 1. vw_customer_summary
CREATE OR REPLACE VIEW vw_customer_summary AS
WITH valid_orders AS (
    SELECT
        o.order_id,
        o.customer_id,
        o.order_date,
        o.discount_amount AS order_discount,
        o.shipping_cost,
        o.total_amount
    FROM Orders o
    WHERE o.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
      AND EXISTS (
          SELECT 1 FROM Payments p
          WHERE p.order_id = o.order_id
            AND p.payment_status IN ('Paid', 'Partially Refunded', 'Refunded')
      )
),
order_financials AS (
    SELECT
        vo.order_id,
        vo.customer_id,
        vo.order_date,
        COALESCE(SUM(oi.subtotal), 0.00) - vo.order_discount AS net_merch_before_returns,
        COALESCE(SUM(ret.refunded_amt), 0.00) AS order_refunds,
        GREATEST(0.00, COALESCE(SUM(oi.subtotal), 0.00) - vo.order_discount - COALESCE(SUM(ret.refunded_amt), 0.00)) AS net_revenue
    FROM valid_orders vo
    INNER JOIN Order_Items oi ON vo.order_id = oi.order_id
    LEFT JOIN (
        SELECT
            order_item_id,
            SUM(CASE WHEN return_status IN ('Approved', 'Refunded') THEN refund_amount ELSE 0.00 END) AS refunded_amt
        FROM Product_Returns
        GROUP BY order_item_id
    ) ret ON oi.order_item_id = ret.order_item_id
    GROUP BY vo.order_id, vo.customer_id, vo.order_date, vo.order_discount
)
SELECT
    c.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    c.email,
    c.phone,
    c.gender,
    c.city,
    c.state,
    c.registration_date,
    COUNT(orf.order_id) AS total_orders,
    COALESCE(ROUND(SUM(orf.net_merch_before_returns), 2), 0.00) AS gross_merchandise_spend,
    COALESCE(ROUND(SUM(orf.order_refunds), 2), 0.00) AS total_refunds,
    COALESCE(ROUND(SUM(orf.net_revenue), 2), 0.00) AS lifetime_net_spend,
    COALESCE(ROUND(AVG(orf.net_revenue), 2), 0.00) AS avg_order_value,
    MIN(DATE(orf.order_date)) AS first_order_date,
    MAX(DATE(orf.order_date)) AS last_order_date,
    CASE
        WHEN COUNT(orf.order_id) = 0 THEN 'No Orders'
        WHEN COALESCE(SUM(orf.net_revenue), 0.00) >= 50000 THEN 'High Value'
        WHEN COALESCE(SUM(orf.net_revenue), 0.00) >= 15000 THEN 'Medium Value'
        ELSE 'Low Value'
    END AS customer_segment
FROM Customers c
LEFT JOIN order_financials orf ON c.customer_id = orf.customer_id
GROUP BY
    c.customer_id, c.first_name, c.last_name, c.email, c.phone,
    c.gender, c.city, c.state, c.registration_date;


-- 2. vw_product_performance
CREATE OR REPLACE VIEW vw_product_performance AS
WITH item_returns AS (
    SELECT
        order_item_id,
        SUM(CASE WHEN return_status IN ('Approved', 'Refunded') THEN quantity_returned ELSE 0 END) AS returned_qty,
        SUM(CASE WHEN return_status IN ('Approved', 'Refunded') THEN refund_amount ELSE 0.00 END) AS refunded_amt
    FROM Product_Returns
    GROUP BY order_item_id
)
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    cat.category_id,
    cat.category_name,
    s.supplier_id,
    s.supplier_name,
    p.cost_price,
    p.selling_price,
    p.product_status,
    COALESCE(SUM(oi.quantity), 0) AS units_sold,
    COALESCE(SUM(COALESCE(ir.returned_qty, 0)), 0) AS units_returned,
    COALESCE(SUM(oi.quantity - COALESCE(ir.returned_qty, 0)), 0) AS net_units_sold,
    COALESCE(ROUND(SUM(oi.quantity * oi.unit_price), 2), 0.00) AS gross_sales,
    COALESCE(ROUND(SUM(oi.discount_amount), 2), 0.00) AS item_discounts,
    COALESCE(ROUND(SUM(oi.subtotal), 2), 0.00) AS net_sales_before_returns,
    COALESCE(ROUND(SUM(COALESCE(ir.refunded_amt, 0.00)), 2), 0.00) AS total_refunds,
    COALESCE(ROUND(SUM(oi.subtotal - COALESCE(ir.refunded_amt, 0.00)), 2), 0.00) AS net_revenue,
    COALESCE(ROUND(SUM((oi.quantity - COALESCE(ir.returned_qty, 0)) * oi.unit_cost), 2), 0.00) AS net_cogs,
    COALESCE(ROUND(SUM(
        (oi.subtotal - COALESCE(ir.refunded_amt, 0.00))
        - ((oi.quantity - COALESCE(ir.returned_qty, 0)) * oi.unit_cost)
    ), 2), 0.00) AS gross_profit,
    ROUND(
        CASE
            WHEN COALESCE(SUM(oi.subtotal - COALESCE(ir.refunded_amt, 0.00)), 0) = 0 THEN 0.00
            ELSE (
                SUM((oi.subtotal - COALESCE(ir.refunded_amt, 0.00)) - ((oi.quantity - COALESCE(ir.returned_qty, 0)) * oi.unit_cost))
                / SUM(oi.subtotal - COALESCE(ir.refunded_amt, 0.00))
            ) * 100
        END,
        2
    ) AS gross_margin_pct,
    ROUND(
        CASE
            WHEN COALESCE(SUM(oi.quantity), 0) = 0 THEN 0.00
            ELSE (SUM(COALESCE(ir.returned_qty, 0)) / SUM(oi.quantity)) * 100
        END,
        2
    ) AS return_rate_pct
FROM Products p
INNER JOIN Categories cat ON p.category_id = cat.category_id
INNER JOIN Suppliers s ON p.supplier_id = s.supplier_id
LEFT JOIN (
    SELECT oi_inner.*
    FROM Order_Items oi_inner
    INNER JOIN Orders o ON oi_inner.order_id = o.order_id
    WHERE o.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
      AND EXISTS (
          SELECT 1 FROM Payments pay
          WHERE pay.order_id = o.order_id
            AND pay.payment_status IN ('Paid', 'Partially Refunded', 'Refunded')
      )
) oi ON p.product_id = oi.product_id
LEFT JOIN item_returns ir ON oi.order_item_id = ir.order_item_id
GROUP BY
    p.product_id, p.sku, p.product_name, cat.category_id, cat.category_name,
    s.supplier_id, s.supplier_name, p.cost_price, p.selling_price, p.product_status;


-- 3. vw_monthly_sales
CREATE OR REPLACE VIEW vw_monthly_sales AS
WITH order_agg AS (
    SELECT
        o.order_id,
        DATE_FORMAT(o.order_date, '%Y-%m-01') AS sales_month,
        YEAR(o.order_date) AS sales_year,
        MONTH(o.order_date) AS sales_month_num,
        o.customer_id,
        o.discount_amount AS order_discount,
        o.shipping_cost,
        SUM(oi.quantity) AS order_units,
        SUM(oi.quantity * oi.unit_price) AS gross_item_sales,
        SUM(oi.discount_amount) AS item_discounts,
        SUM(oi.subtotal) AS item_subtotal,
        SUM((oi.quantity - COALESCE(ret.returned_qty, 0)) * oi.unit_cost) AS net_cogs,
        SUM(COALESCE(ret.refunded_amt, 0.00)) AS order_refunds
    FROM Orders o
    INNER JOIN Order_Items oi ON o.order_id = oi.order_id
    LEFT JOIN (
        SELECT
            order_item_id,
            SUM(CASE WHEN return_status IN ('Approved', 'Refunded') THEN quantity_returned ELSE 0 END) AS returned_qty,
            SUM(CASE WHEN return_status IN ('Approved', 'Refunded') THEN refund_amount ELSE 0.00 END) AS refunded_amt
        FROM Product_Returns
        GROUP BY order_item_id
    ) ret ON oi.order_item_id = ret.order_item_id
    WHERE o.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
      AND EXISTS (
          SELECT 1 FROM Payments p
          WHERE p.order_id = o.order_id
            AND p.payment_status IN ('Paid', 'Partially Refunded', 'Refunded')
      )
    GROUP BY o.order_id, sales_month, sales_year, sales_month_num, o.customer_id, o.discount_amount, o.shipping_cost
)
SELECT
    sales_month,
    sales_year,
    sales_month_num,
    DATE_FORMAT(STR_TO_DATE(sales_month, '%Y-%m-%d'), '%b %Y') AS month_label,
    COUNT(order_id) AS total_orders,
    COUNT(DISTINCT customer_id) AS unique_customers,
    SUM(order_units) AS total_units_sold,
    ROUND(SUM(gross_item_sales), 2) AS gross_sales,
    ROUND(SUM(item_discounts + order_discount), 2) AS total_discounts,
    ROUND(SUM(order_refunds), 2) AS total_refunds,
    ROUND(SUM(GREATEST(0.00, item_subtotal - order_discount - order_refunds)), 2) AS net_revenue,
    ROUND(SUM(shipping_cost), 2) AS total_shipping_collected,
    ROUND(SUM(net_cogs), 2) AS total_cogs,
    ROUND(SUM(GREATEST(0.00, item_subtotal - order_discount - order_refunds) - net_cogs), 2) AS gross_profit,
    ROUND(AVG(GREATEST(0.00, item_subtotal - order_discount - order_refunds)), 2) AS avg_order_value
FROM order_agg
GROUP BY sales_month, sales_year, sales_month_num;


-- 4. vw_yearly_sales
CREATE OR REPLACE VIEW vw_yearly_sales AS
SELECT
    sales_year,
    SUM(total_orders) AS total_orders,
    SUM(total_units_sold) AS total_units_sold,
    ROUND(SUM(gross_sales), 2) AS gross_sales,
    ROUND(SUM(total_discounts), 2) AS total_discounts,
    ROUND(SUM(total_refunds), 2) AS total_refunds,
    ROUND(SUM(net_revenue), 2) AS net_revenue,
    ROUND(SUM(total_cogs), 2) AS total_cogs,
    ROUND(SUM(gross_profit), 2) AS gross_profit,
    ROUND(
        CASE WHEN SUM(net_revenue) = 0 THEN 0.00
             ELSE (SUM(gross_profit) / SUM(net_revenue)) * 100
        END, 2
    ) AS gross_margin_pct
FROM vw_monthly_sales
GROUP BY sales_year;


-- 5. vw_category_performance
CREATE OR REPLACE VIEW vw_category_performance AS
SELECT
    cat.category_id,
    cat.category_name,
    COUNT(DISTINCT vp.product_id) AS total_products,
    SUM(vp.units_sold) AS total_units_sold,
    SUM(vp.units_returned) AS total_units_returned,
    ROUND(SUM(vp.gross_sales), 2) AS gross_sales,
    ROUND(SUM(vp.item_discounts), 2) AS total_item_discounts,
    ROUND(SUM(vp.total_refunds), 2) AS total_refunds,
    ROUND(SUM(vp.net_revenue), 2) AS net_revenue,
    ROUND(SUM(vp.net_cogs), 2) AS net_cogs,
    ROUND(SUM(vp.gross_profit), 2) AS gross_profit,
    ROUND(
        CASE WHEN SUM(vp.net_revenue) = 0 THEN 0.00
             ELSE (SUM(vp.gross_profit) / SUM(vp.net_revenue)) * 100
        END, 2
    ) AS gross_margin_pct,
    ROUND(
        CASE WHEN SUM(vp.units_sold) = 0 THEN 0.00
             ELSE (SUM(vp.units_returned) / SUM(vp.units_sold)) * 100
        END, 2
    ) AS return_rate_pct
FROM Categories cat
LEFT JOIN vw_product_performance vp ON cat.category_id = vp.category_id
GROUP BY cat.category_id, cat.category_name;


-- 6. vw_inventory_status
CREATE OR REPLACE VIEW vw_inventory_status AS
SELECT
    i.inventory_id,
    p.product_id,
    p.sku,
    p.product_name,
    cat.category_name,
    s.supplier_name,
    p.product_status,
    p.cost_price,
    p.selling_price,
    i.quantity_available,
    i.reorder_level,
    ROUND(i.quantity_available * p.cost_price, 2) AS inventory_cost_value,
    ROUND(i.quantity_available * p.selling_price, 2) AS inventory_retail_value,
    CASE
        WHEN i.quantity_available = 0 THEN 'Out of Stock'
        WHEN i.quantity_available <= i.reorder_level THEN 'Low Stock'
        WHEN i.quantity_available <= (i.reorder_level * 5) THEN 'Adequate'
        ELSE 'Overstocked'
    END AS stock_status,
    i.last_restock_date,
    i.last_updated
FROM Inventory i
INNER JOIN Products p ON i.product_id = p.product_id
INNER JOIN Categories cat ON p.category_id = cat.category_id
INNER JOIN Suppliers s ON p.supplier_id = s.supplier_id;


-- 7. vw_low_stock_products
CREATE OR REPLACE VIEW vw_low_stock_products AS
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    supplier_name,
    quantity_available,
    reorder_level,
    GREATEST(0, (reorder_level * 2) - quantity_available) AS suggested_restock_qty,
    stock_status,
    last_restock_date
FROM vw_inventory_status
WHERE quantity_available <= reorder_level
  AND product_status = 'Active';


-- 8. vw_profit_analysis
CREATE OR REPLACE VIEW vw_profit_analysis AS
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    cost_price,
    selling_price,
    ROUND(((selling_price - cost_price) / NULLIF(selling_price, 0)) * 100, 2) AS catalog_margin_pct,
    units_sold,
    net_units_sold,
    net_revenue,
    net_cogs,
    gross_profit,
    gross_margin_pct AS realized_margin_pct,
    CASE
        WHEN gross_profit < 0 THEN 'Loss-Making'
        WHEN gross_margin_pct < 15 THEN 'Low Margin'
        WHEN gross_margin_pct < 35 THEN 'Healthy Margin'
        ELSE 'High Margin'
    END AS profitability_tier
FROM vw_product_performance;


-- 9. vw_return_analysis
CREATE OR REPLACE VIEW vw_return_analysis AS
SELECT
    pr.return_id,
    pr.return_date,
    DATE_FORMAT(pr.return_date, '%Y-%m-01') AS return_month,
    pr.return_reason,
    pr.return_status,
    pr.quantity_returned,
    pr.refund_amount,
    oi.order_item_id,
    oi.order_id,
    o.order_date,
    o.delivery_date,
    DATEDIFF(DATE(pr.return_date), o.delivery_date) AS days_after_delivery,
    p.product_id,
    p.sku,
    p.product_name,
    cat.category_name,
    c.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    c.city AS customer_city
FROM Product_Returns pr
INNER JOIN Order_Items oi ON pr.order_item_id = oi.order_item_id
INNER JOIN Orders o ON oi.order_id = o.order_id
INNER JOIN Products p ON oi.product_id = p.product_id
INNER JOIN Categories cat ON p.category_id = cat.category_id
INNER JOIN Customers c ON o.customer_id = c.customer_id;


-- 10. vw_payment_summary
CREATE OR REPLACE VIEW vw_payment_summary AS
SELECT
    payment_method,
    COUNT(*) AS total_attempts,
    SUM(CASE WHEN payment_status IN ('Paid', 'Partially Refunded', 'Refunded') THEN 1 ELSE 0 END) AS successful_payments,
    SUM(CASE WHEN payment_status = 'Failed' THEN 1 ELSE 0 END) AS failed_payments,
    SUM(CASE WHEN payment_status = 'Pending' THEN 1 ELSE 0 END) AS pending_payments,
    ROUND(
        (SUM(CASE WHEN payment_status = 'Failed' THEN 1 ELSE 0 END) / COUNT(*)) * 100,
        2
    ) AS failure_rate_pct,
    ROUND(
        SUM(CASE WHEN payment_status IN ('Paid', 'Partially Refunded', 'Refunded') THEN payment_amount ELSE 0.00 END),
        2
    ) AS total_settled_amount
FROM Payments
GROUP BY payment_method;


-- 11. vw_sales_dashboard
CREATE OR REPLACE VIEW vw_sales_dashboard AS
WITH order_summary AS (
    SELECT
        o.order_id,
        o.customer_id,
        o.order_date,
        DATE(o.order_date) AS order_day,
        DATE_FORMAT(o.order_date, '%Y-%m-01') AS order_month,
        YEAR(o.order_date) AS order_year,
        o.order_status,
        o.shipping_city,
        o.shipping_cost,
        o.discount_amount AS order_discount,
        SUM(oi.quantity) AS total_items,
        SUM(oi.subtotal) AS line_subtotal_sum,
        SUM(COALESCE(ret.refunded_amt, 0.00)) AS refunded_amount,
        SUM((oi.quantity - COALESCE(ret.returned_qty, 0)) * oi.unit_cost) AS net_cogs
    FROM Orders o
    INNER JOIN Order_Items oi ON o.order_id = oi.order_id
    LEFT JOIN (
        SELECT
            order_item_id,
            SUM(CASE WHEN return_status IN ('Approved', 'Refunded') THEN quantity_returned ELSE 0 END) AS returned_qty,
            SUM(CASE WHEN return_status IN ('Approved', 'Refunded') THEN refund_amount ELSE 0.00 END) AS refunded_amt
        FROM Product_Returns
        GROUP BY order_item_id
    ) ret ON oi.order_item_id = ret.order_item_id
    GROUP BY
        o.order_id, o.customer_id, o.order_date, o.order_status,
        o.shipping_city, o.shipping_cost, o.discount_amount
)
SELECT
    os.order_id,
    os.customer_id,
    os.order_date,
    os.order_day,
    os.order_month,
    os.order_year,
    DAYNAME(os.order_date) AS day_of_week,
    CASE WHEN DAYOFWEEK(os.order_date) IN (1, 7) THEN 'Weekend' ELSE 'Weekday' END AS day_type,
    os.order_status,
    os.shipping_city,
    os.total_items,
    os.shipping_cost,
    os.order_discount,
    os.refunded_amount,
    CASE
        WHEN os.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
         AND EXISTS (
             SELECT 1 FROM Payments p
             WHERE p.order_id = os.order_id
               AND p.payment_status IN ('Paid', 'Partially Refunded', 'Refunded')
         )
        THEN ROUND(GREATEST(0.00, os.line_subtotal_sum - os.order_discount - os.refunded_amount), 2)
        ELSE 0.00
    END AS recognized_net_revenue,
    CASE
        WHEN os.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
         AND EXISTS (
             SELECT 1 FROM Payments p
             WHERE p.order_id = os.order_id
               AND p.payment_status IN ('Paid', 'Partially Refunded', 'Refunded')
         )
        THEN ROUND((os.line_subtotal_sum - os.order_discount - os.refunded_amount) - os.net_cogs, 2)
        ELSE 0.00
    END AS recognized_gross_profit
FROM order_summary os;


-- 12. vw_supplier_performance
CREATE OR REPLACE VIEW vw_supplier_performance AS
SELECT
    s.supplier_id,
    s.supplier_name,
    s.contact_person,
    s.city,
    s.state,
    COUNT(DISTINCT vp.product_id) AS products_supplied,
    COALESCE(SUM(inv.quantity_available), 0) AS total_stock_units,
    COALESCE(ROUND(SUM(inv.quantity_available * inv.cost_price), 2), 0.00) AS inventory_cost_value,
    COALESCE(SUM(vp.units_sold), 0) AS total_units_sold,
    COALESCE(SUM(vp.units_returned), 0) AS total_units_returned,
    COALESCE(ROUND(SUM(vp.net_revenue), 2), 0.00) AS net_revenue_generated,
    COALESCE(ROUND(SUM(vp.gross_profit), 2), 0.00) AS gross_profit_generated,
    ROUND(
        CASE WHEN COALESCE(SUM(vp.units_sold), 0) = 0 THEN 0.00
             ELSE (SUM(vp.units_returned) / SUM(vp.units_sold)) * 100
        END, 2
    ) AS supplier_return_rate_pct
FROM Suppliers s
LEFT JOIN vw_product_performance vp ON s.supplier_id = vp.supplier_id
LEFT JOIN vw_inventory_status inv ON vp.product_id = inv.product_id
GROUP BY s.supplier_id, s.supplier_name, s.contact_person, s.city, s.state;
