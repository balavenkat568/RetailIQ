-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- File: queries/02_intermediate_queries.sql
-- Purpose: Demonstrate all SQL Join types, Subqueries, Correlated Subqueries,
--          EXISTS/NOT EXISTS, UNION/UNION ALL, and Date/String operations
--          required in Stage 5 through practical retail analytics scenarios.
-- ============================================================================

USE retailiq_db;
SET @reporting_cutoff = '2025-12-31';

-- ----------------------------------------------------------------------------
-- Concept 1: INNER JOIN
-- Business Use Case: List recent delivered orders with customer name & payment method.
-- ----------------------------------------------------------------------------
SELECT
    o.order_id,
    DATE(o.order_date) AS order_day,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    c.city,
    o.total_amount,
    p.payment_method,
    p.payment_status
FROM Orders o
INNER JOIN Customers c ON o.customer_id = c.customer_id
INNER JOIN (
    SELECT p1.order_id, p1.payment_method, p1.payment_status
    FROM Payments p1
    INNER JOIN (
        SELECT order_id, MAX(payment_id) AS max_pid
        FROM Payments
        GROUP BY order_id
    ) latest ON p1.payment_id = latest.max_pid
) p ON o.order_id = p.order_id
WHERE o.order_status = 'Delivered'
ORDER BY o.order_date DESC
LIMIT 25;

-- ----------------------------------------------------------------------------
-- Concept 2: LEFT JOIN
-- Business Use Case: Show every category alongside its total sales (including
--                    categories that might have zero sales).
-- ----------------------------------------------------------------------------
SELECT
    cat.category_id,
    cat.category_name,
    COUNT(DISTINCT p.product_id) AS catalog_products,
    COALESCE(SUM(oi.quantity), 0) AS units_sold,
    COALESCE(ROUND(SUM(oi.subtotal), 2), 0.00) AS gross_merch_sales
FROM Categories cat
LEFT JOIN Products p ON cat.category_id = p.category_id
LEFT JOIN Order_Items oi ON p.product_id = oi.product_id
LEFT JOIN Orders o
    ON oi.order_id = o.order_id
   AND o.order_status IN ('Confirmed', 'Shipped', 'Delivered', 'Returned')
GROUP BY cat.category_id, cat.category_name
ORDER BY gross_merch_sales DESC;

-- ----------------------------------------------------------------------------
-- Concept 3: RIGHT JOIN
-- Business Use Case: Ensure all Suppliers appear in vendor coverage audit,
--                    even if any supplier currently has 0 active products.
-- ----------------------------------------------------------------------------
SELECT
    s.supplier_id,
    s.supplier_name,
    s.city,
    COUNT(p.product_id) AS active_products_supplied
FROM Products p
RIGHT JOIN Suppliers s
    ON p.supplier_id = s.supplier_id
   AND p.product_status = 'Active'
GROUP BY s.supplier_id, s.supplier_name, s.city
ORDER BY active_products_supplied ASC, s.supplier_name ASC;

-- ----------------------------------------------------------------------------
-- Concept 4: FULL OUTER JOIN Simulation (MySQL-compatible via LEFT + RIGHT + UNION)
-- Business Use Case: Audit reconciliation between Customers who placed orders
--                    and Cities served by Suppliers (city footprint comparison).
-- ----------------------------------------------------------------------------
SELECT
    c_cities.city AS customer_city,
    c_cities.customer_count,
    s_cities.supplier_count
FROM (
    SELECT city, COUNT(*) AS customer_count
    FROM Customers
    GROUP BY city
) c_cities
LEFT JOIN (
    SELECT city, COUNT(*) AS supplier_count
    FROM Suppliers
    GROUP BY city
) s_cities ON c_cities.city = s_cities.city

UNION

SELECT
    s_cities.city AS customer_city,
    c_cities.customer_count,
    s_cities.supplier_count
FROM (
    SELECT city, COUNT(*) AS customer_count
    FROM Customers
    GROUP BY city
) c_cities
RIGHT JOIN (
    SELECT city, COUNT(*) AS supplier_count
    FROM Suppliers
    GROUP BY city
) s_cities ON c_cities.city = s_cities.city
ORDER BY customer_count DESC;

-- ----------------------------------------------------------------------------
-- Concept 5: SELF JOIN
-- Business Use Case: Find pairs of customers living in the same city who
--                    registered on the exact same date (potential referral/household).
-- ----------------------------------------------------------------------------
SELECT
    c1.city,
    c1.registration_date,
    c1.customer_id AS customer_1_id,
    CONCAT(c1.first_name, ' ', c1.last_name) AS customer_1_name,
    c2.customer_id AS customer_2_id,
    CONCAT(c2.first_name, ' ', c2.last_name) AS customer_2_name
FROM Customers c1
INNER JOIN Customers c2
    ON c1.city = c2.city
   AND c1.registration_date = c2.registration_date
   AND c1.customer_id < c2.customer_id
ORDER BY c1.registration_date DESC
LIMIT 25;

-- ----------------------------------------------------------------------------
-- Concept 6: CROSS JOIN
-- Business Use Case: Build a complete (City x Payment Method) coverage matrix
--                    showing actual order counts including zero-combination cells.
-- ----------------------------------------------------------------------------
WITH distinct_cities AS (
    SELECT DISTINCT city FROM Customers
),
distinct_methods AS (
    SELECT DISTINCT payment_method FROM Payments
),
city_method_counts AS (
    SELECT
        o.shipping_city,
        p.payment_method,
        COUNT(DISTINCT o.order_id) AS order_count
    FROM Orders o
    INNER JOIN Payments p ON o.order_id = p.order_id
    WHERE p.payment_status IN ('Paid', 'Partially Refunded', 'Refunded')
    GROUP BY o.shipping_city, p.payment_method
)
SELECT
    dc.city,
    dm.payment_method,
    COALESCE(cmc.order_count, 0) AS settled_orders
FROM distinct_cities dc
CROSS JOIN distinct_methods dm
LEFT JOIN city_method_counts cmc
    ON dc.city = cmc.shipping_city
   AND dm.payment_method = cmc.payment_method
ORDER BY dc.city ASC, settled_orders DESC;

-- ----------------------------------------------------------------------------
-- Concept 7: Correlated Subquery
-- Business Use Case: Find products whose selling_price exceeds the average
--                    selling_price of their own category.
-- ----------------------------------------------------------------------------
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    p.selling_price,
    ROUND((
        SELECT AVG(p2.selling_price)
        FROM Products p2
        WHERE p2.category_id = p.category_id
    ), 2) AS category_avg_price
FROM Products p
INNER JOIN Categories c ON p.category_id = c.category_id
WHERE p.selling_price > (
    SELECT AVG(p2.selling_price)
    FROM Products p2
    WHERE p2.category_id = p.category_id
)
ORDER BY c.category_name ASC, p.selling_price DESC
LIMIT 40;

-- ----------------------------------------------------------------------------
-- Concept 8: EXISTS & NOT EXISTS
-- Business Use Case: Customers who placed at least one Delivered order AND
--                    never had a Rejected return.
-- ----------------------------------------------------------------------------
SELECT
    c.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    c.city
FROM Customers c
WHERE EXISTS (
    SELECT 1 FROM Orders o
    WHERE o.customer_id = c.customer_id
      AND o.order_status = 'Delivered'
)
AND NOT EXISTS (
    SELECT 1
    FROM Orders o
    INNER JOIN Order_Items oi ON o.order_id = oi.order_id
    INNER JOIN Product_Returns pr ON oi.order_item_id = pr.order_item_id
    WHERE o.customer_id = c.customer_id
      AND pr.return_status = 'Rejected'
)
ORDER BY c.customer_id ASC
LIMIT 30;

-- ----------------------------------------------------------------------------
-- Concept 9: UNION and UNION ALL
-- Business Use Case: Unified Action Center feed combining Out-of-Stock Alerts
--                    and Pending Return Approvals (UNION ALL keeps distinct streams).
-- ----------------------------------------------------------------------------
SELECT
    'CRITICAL_STOCKOUT' AS alert_type,
    CAST(p.product_id AS CHAR) AS entity_id,
    p.product_name AS summary,
    CAST(i.last_updated AS DATETIME) AS event_time
FROM Inventory i
INNER JOIN Products p ON i.product_id = p.product_id
WHERE i.quantity_available = 0
  AND p.product_status = 'Active'

UNION ALL

SELECT
    'PENDING_RETURN_REVIEW' AS alert_type,
    CAST(pr.return_id AS CHAR) AS entity_id,
    CONCAT('OrderItem #', pr.order_item_id, ' - ', pr.return_reason) AS summary,
    pr.return_date AS event_time
FROM Product_Returns pr
WHERE pr.return_status = 'Requested'
ORDER BY event_time DESC
LIMIT 40;
