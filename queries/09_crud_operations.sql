-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- File: queries/09_crud_operations.sql
-- Purpose: Demonstrate safe CRUD operations, Stored Procedure calls, Stored
--          Function calls, ACID Transactions, SAVEPOINT, and Error Handling.
-- Safety: All state-mutating demonstrations run inside an isolated transaction
--         that rolls back at the end so the demonstration dataset stays clean.
-- ============================================================================

USE retailiq_db;

-- ============================================================================
-- SECTION A: STORED FUNCTION DEMONSTRATIONS (READ-ONLY)
-- ============================================================================
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    p.cost_price,
    p.selling_price,
    CalculateProfitMargin(p.cost_price, p.selling_price) AS catalog_margin_pct,
    CalculateDiscountedPrice(p.selling_price, 15.00) AS price_after_15pct_off,
    CalculateProductProfit(p.product_id) AS historical_net_profit,
    GetStockStatus(i.quantity_available, i.reorder_level) AS stock_status
FROM Products p
INNER JOIN Inventory i ON p.product_id = i.product_id
LIMIT 10;

SELECT
    c.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    GetCustomerTotalSpending(c.customer_id) AS total_net_spending
FROM Customers c
LIMIT 10;

-- ============================================================================
-- SECTION B: ANALYTICAL STORED PROCEDURE DEMONSTRATIONS
-- ============================================================================
CALL GetMonthlySalesReport(2025);
CALL GetTopSellingProducts(5);
CALL GetLowStockProducts();
CALL GetCategoryProfit();
CALL GetCustomerOrderHistory(1);
CALL GetCustomerLifetimeValue(1);

-- ============================================================================
-- SECTION C: CRUD + SAVEPOINT + ROLLBACK DEMONSTRATION (SAFE ISOLATED TX)
-- ============================================================================
START TRANSACTION;

-- 1. CREATE (INSERT) a temporary customer record
INSERT INTO Customers (
    first_name, last_name, email, phone, gender,
    date_of_birth, city, state, country, registration_date
) VALUES (
    'Aarav', 'DemoTest', 'aarav.demotest@example.in', '+91-9000000001',
    'Male', '1998-05-14', 'Hyderabad', 'Telangana', 'India', '2025-12-01'
);
SET @demo_cust_id = LAST_INSERT_ID();

-- 2. READ (SELECT) newly created customer
SELECT customer_id, first_name, last_name, email, city
FROM Customers
WHERE customer_id = @demo_cust_id;

SAVEPOINT sp_after_insert;

-- 3. UPDATE customer city
UPDATE Customers
SET city = 'Bengaluru', state = 'Karnataka'
WHERE customer_id = @demo_cust_id;

SELECT customer_id, city, state
FROM Customers
WHERE customer_id = @demo_cust_id;

-- 4. DELETE temporary customer
DELETE FROM Customers
WHERE customer_id = @demo_cust_id;

-- Roll back the entire demo transaction so demo dataset remains untouched
ROLLBACK;

-- ============================================================================
-- SECTION D: TRANSACTIONAL STORED PROCEDURE EXAMPLE CALLS (REFERENCE)
-- ============================================================================
-- Successful AddCustomer example:
-- CALL AddCustomer('Diya', 'Nair', 'diya.nair.new@gmail.com', '+91-9888812345',
--                  'Female', '1997-08-20', 'Pune', 'Maharashtra', 'India',
--                  '2025-12-01', @new_cust_id);
-- SELECT @new_cust_id;
--
-- Unsuccessful AddCustomer (duplicate email -> raises SQLSTATE 45000):
-- CALL AddCustomer('Diya', 'Nair', 'diya.nair.new@gmail.com', '+91-9888812346',
--                  'Female', '1997-08-20', 'Pune', 'Maharashtra', 'India',
--                  '2025-12-01', @err_cust_id);
--
-- Successful PlaceOrder + CancelOrder inventory round-trip:
-- CALL PlaceOrder(1, 1, 2, 0.00, 0.00, '12 MG Road', 'Hyderabad', 'UPI', @ord_id);
-- CALL CancelOrder(@ord_id);
--
-- Unsuccessful PlaceOrder (excessive quantity -> raises Insufficient stock error):
-- CALL PlaceOrder(1, 1, 999999, 0.00, 0.00, '12 MG Road', 'Hyderabad', 'UPI', @fail_id);
