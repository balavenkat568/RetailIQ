-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- File: queries/01_basic_queries.sql
-- Scope: Queries 1 to 10 (Basic Analysis + Fundamental SQL Concepts)
-- ============================================================================

USE retailiq_db;
SET @reporting_cutoff = '2025-12-31';

-- ----------------------------------------------------------------------------
-- Query 1
-- Business Question: Display all customers with formatted full names and age.
-- SQL Concept Used: SELECT, CONCAT(), TIMESTAMPDIFF(), ORDER BY, LIMIT
-- Short Explanation: Retrieves customer contact and demographic details sorted
--                    by registration date (most recent first; capped for display).
-- Business Importance: Provides the CRM and support team with a clean master
--                      customer directory.
-- ----------------------------------------------------------------------------
SELECT
    customer_id,
    CONCAT(first_name, ' ', last_name) AS full_name,
    LOWER(email) AS email,
    phone,
    gender,
    TIMESTAMPDIFF(YEAR, date_of_birth, @reporting_cutoff) AS age_years,
    city,
    state,
    registration_date
FROM Customers
ORDER BY registration_date DESC, customer_id DESC
LIMIT 100;

-- ----------------------------------------------------------------------------
-- Query 2
-- Business Question: Display all active products available in the catalog.
-- SQL Concept Used: SELECT, WHERE, INNER JOIN, ORDER BY
-- Short Explanation: Filters Products where product_status = 'Active' and
--                    joins Categories to show category names.
-- Business Importance: Powers storefront catalog listings and prevents
--                      discontinued or inactive SKUs from being promoted.
-- ----------------------------------------------------------------------------
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    p.cost_price,
    p.selling_price,
    ROUND(p.selling_price - p.cost_price, 2) AS unit_margin_inr,
    p.product_status
FROM Products p
INNER JOIN Categories c ON p.category_id = c.category_id
WHERE p.product_status = 'Active'
ORDER BY c.category_name ASC, p.selling_price DESC;

-- ----------------------------------------------------------------------------
-- Query 3
-- Business Question: Find active products priced above ₹5,000.
-- SQL Concept Used: WHERE, Comparison operator (>), AND, ORDER BY
-- Short Explanation: Filters high-ticket catalog items with selling_price > 5000.
-- Business Importance: Identifies premium merchandise eligible for EMI options,
--                      targeted warranty upsells, and high-value fraud checks.
-- ----------------------------------------------------------------------------
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    p.selling_price
FROM Products p
INNER JOIN Categories c ON p.category_id = c.category_id
WHERE p.selling_price > 5000.00
  AND p.product_status = 'Active'
ORDER BY p.selling_price DESC;

-- ----------------------------------------------------------------------------
-- Query 4
-- Business Question: Find all customers located in Hyderabad.
-- SQL Concept Used: WHERE, LIKE / Exact Match, String Functions
-- Short Explanation: Filters customer records where city matches 'Hyderabad'
--                    and formats location output.
-- Business Importance: Supports hyper-local marketing campaigns, regional
--                      warehouse allocation, and same-day delivery planning.
-- ----------------------------------------------------------------------------
SELECT
    customer_id,
    CONCAT(first_name, ' ', last_name) AS customer_name,
    email,
    phone,
    city,
    state,
    registration_date
FROM Customers
WHERE city = 'Hyderabad'
ORDER BY registration_date DESC;

-- ----------------------------------------------------------------------------
-- Query 5
-- Business Question: Count the total number of registered customers.
-- SQL Concept Used: Aggregate Function COUNT(), Conditional COUNT with CASE
-- Short Explanation: Counts total customers alongside gender breakdown.
-- Business Importance: Tracks overall addressable customer base size for
--                      executive KPI reporting.
-- ----------------------------------------------------------------------------
SELECT
    COUNT(*) AS total_customers,
    SUM(CASE WHEN gender = 'Male' THEN 1 ELSE 0 END) AS male_customers,
    SUM(CASE WHEN gender = 'Female' THEN 1 ELSE 0 END) AS female_customers,
    SUM(CASE WHEN gender IN ('Other', 'Prefer not to say') THEN 1 ELSE 0 END) AS other_undisclosed
FROM Customers;

-- ----------------------------------------------------------------------------
-- Query 6
-- Business Question: Count total products in the catalog by status.
-- SQL Concept Used: COUNT(), GROUP BY, CASE expression
-- Short Explanation: Summarizes catalog size across Active, Inactive, and
--                    Discontinued statuses.
-- Business Importance: Helps merchandising teams monitor catalog breadth and
--                      retire stale SKUs.
-- ----------------------------------------------------------------------------
SELECT
    COUNT(*) AS total_products,
    SUM(CASE WHEN product_status = 'Active' THEN 1 ELSE 0 END) AS active_products,
    SUM(CASE WHEN product_status = 'Inactive' THEN 1 ELSE 0 END) AS inactive_products,
    SUM(CASE WHEN product_status = 'Discontinued' THEN 1 ELSE 0 END) AS discontinued_products
FROM Products;

-- ----------------------------------------------------------------------------
-- Query 7
-- Business Question: Find the minimum and maximum product selling prices.
-- SQL Concept Used: MIN(), MAX(), GROUP BY with ROLLUP / overall summary
-- Short Explanation: Computes lowest, highest, and price spread across all
--                    products and per category.
-- Business Importance: Establishes pricing guardrails and reveals category
--                      price dispersion.
-- ----------------------------------------------------------------------------
SELECT
    c.category_name,
    MIN(p.selling_price) AS min_selling_price,
    MAX(p.selling_price) AS max_selling_price,
    ROUND(MAX(p.selling_price) - MIN(p.selling_price), 2) AS price_spread
FROM Products p
INNER JOIN Categories c ON p.category_id = c.category_id
GROUP BY c.category_name
ORDER BY max_selling_price DESC;

-- ----------------------------------------------------------------------------
-- Query 8
-- Business Question: Calculate the overall average selling price and cost price.
-- SQL Concept Used: AVG(), ROUND(), Aggregate functions
-- Short Explanation: Computes mean catalog cost, mean selling price, and
--                    average markup across active products.
-- Business Importance: Benchmarks portfolio price positioning against target
--                      average basket sizes.
-- ----------------------------------------------------------------------------
SELECT
    COUNT(*) AS active_sku_count,
    ROUND(AVG(cost_price), 2) AS avg_cost_price,
    ROUND(AVG(selling_price), 2) AS avg_selling_price,
    ROUND(AVG(selling_price - cost_price), 2) AS avg_unit_markup
FROM Products
WHERE product_status = 'Active';

-- ----------------------------------------------------------------------------
-- Query 9
-- Business Question: Find products within a specified price range (₹1,000 to ₹5,000)
--                    excluding Inactive/Discontinued items.
-- SQL Concept Used: BETWEEN, IN, NOT, AND, LIKE
-- Short Explanation: Uses BETWEEN for inclusive price bounds and NOT IN for
--                    status filtering, plus optional keyword search via LIKE.
-- Business Importance: Supports mid-tier promotional landing pages (e.g.,
--                      "Best Gifts Under ₹5,000").
-- ----------------------------------------------------------------------------
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    p.selling_price,
    CASE
        WHEN p.selling_price < 2000 THEN 'Budget Mid-Tier'
        WHEN p.selling_price <= 3500 THEN 'Core Mid-Tier'
        ELSE 'Upper Mid-Tier'
    END AS price_band
FROM Products p
INNER JOIN Categories c ON p.category_id = c.category_id
WHERE p.selling_price BETWEEN 1000.00 AND 5000.00
  AND p.product_status NOT IN ('Inactive', 'Discontinued')
  AND p.product_name NOT LIKE '%Test%'
ORDER BY p.selling_price ASC;

-- ----------------------------------------------------------------------------
-- Query 10
-- Business Question: Display distinct customer cities and customer counts per city.
-- SQL Concept Used: DISTINCT, GROUP BY, COUNT(), HAVING, ORDER BY
-- Short Explanation: Lists every unique Indian city served along with state
--                    and customer density.
-- Business Importance: Guides regional logistics hubs and localized ad spend.
-- ----------------------------------------------------------------------------
SELECT DISTINCT
    city,
    state,
    COUNT(customer_id) AS registered_customers
FROM Customers
GROUP BY city, state
HAVING COUNT(customer_id) > 0
ORDER BY registered_customers DESC, city ASC;
