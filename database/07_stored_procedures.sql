-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- Script: 07_stored_procedures.sql
-- Purpose: Implement 13 stored procedures for transactional operations and
--          parameterized business reporting with validation & ACID safety.
-- Note: Inventory deduction on Order_Items INSERT and restoration on Order
--       cancellation / Return approval are handled automatically by triggers
--       (08_triggers.sql) so every stock change executes exactly once.
-- ============================================================================

USE retailiq_db;

DROP PROCEDURE IF EXISTS AddCustomer;
DROP PROCEDURE IF EXISTS AddProduct;
DROP PROCEDURE IF EXISTS PlaceOrder;
DROP PROCEDURE IF EXISTS CancelOrder;
DROP PROCEDURE IF EXISTS ProcessReturn;
DROP PROCEDURE IF EXISTS UpdateInventory;
DROP PROCEDURE IF EXISTS RestockProduct;
DROP PROCEDURE IF EXISTS GetCustomerOrderHistory;
DROP PROCEDURE IF EXISTS GetMonthlySalesReport;
DROP PROCEDURE IF EXISTS GetTopSellingProducts;
DROP PROCEDURE IF EXISTS GetLowStockProducts;
DROP PROCEDURE IF EXISTS GetCategoryProfit;
DROP PROCEDURE IF EXISTS GetCustomerLifetimeValue;

DELIMITER //

-- 1. AddCustomer: Validates inputs, prevents duplicate email/phone, returns new customer_id
CREATE PROCEDURE AddCustomer(
    IN  p_first_name        VARCHAR(60),
    IN  p_last_name         VARCHAR(60),
    IN  p_email             VARCHAR(150),
    IN  p_phone             VARCHAR(20),
    IN  p_gender            VARCHAR(20),
    IN  p_date_of_birth     DATE,
    IN  p_city              VARCHAR(80),
    IN  p_state             VARCHAR(80),
    IN  p_country           VARCHAR(60),
    IN  p_registration_date DATE,
    OUT p_customer_id       INT
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_first_name IS NULL OR TRIM(p_first_name) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'First name is required.';
    END IF;
    IF p_last_name IS NULL OR TRIM(p_last_name) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Last name is required.';
    END IF;
    IF p_email IS NULL OR p_email NOT LIKE '%_@__%.__%' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A valid email address is required.';
    END IF;
    IF p_phone IS NULL OR TRIM(p_phone) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Phone number is required.';
    END IF;
    IF p_gender NOT IN ('Male', 'Female', 'Other', 'Prefer not to say') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid gender value.';
    END IF;
    IF p_date_of_birth IS NULL OR p_registration_date < p_date_of_birth THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Registration date cannot precede date of birth.';
    END IF;
    IF EXISTS (SELECT 1 FROM Customers WHERE email = p_email) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Duplicate email: a customer with this email already exists.';
    END IF;
    IF EXISTS (SELECT 1 FROM Customers WHERE phone = p_phone) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Duplicate phone: a customer with this phone already exists.';
    END IF;

    START TRANSACTION;

    INSERT INTO Customers (
        first_name, last_name, email, phone, gender,
        date_of_birth, city, state, country, registration_date
    ) VALUES (
        TRIM(p_first_name), TRIM(p_last_name), LOWER(TRIM(p_email)), TRIM(p_phone),
        p_gender, p_date_of_birth, TRIM(p_city), TRIM(p_state),
        COALESCE(NULLIF(TRIM(p_country), ''), 'India'), p_registration_date
    );

    SET p_customer_id = LAST_INSERT_ID();
    COMMIT;
END //


-- 2. AddProduct: Inserts product + initializes 1:1 Inventory + INITIAL_STOCK ledger atomically
CREATE PROCEDURE AddProduct(
    IN  p_product_name        VARCHAR(180),
    IN  p_sku                 VARCHAR(40),
    IN  p_category_id         INT,
    IN  p_supplier_id         INT,
    IN  p_cost_price          DECIMAL(12, 2),
    IN  p_selling_price       DECIMAL(12, 2),
    IN  p_product_description TEXT,
    IN  p_initial_stock       INT,
    IN  p_reorder_level       INT,
    OUT p_product_id          INT
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_product_name IS NULL OR TRIM(p_product_name) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Product name is required.';
    END IF;
    IF p_sku IS NULL OR TRIM(p_sku) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'SKU is required.';
    END IF;
    IF p_cost_price < 0 OR p_selling_price <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cost price must be >= 0 and selling price must be > 0.';
    END IF;
    IF p_initial_stock < 0 OR p_reorder_level < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Initial stock and reorder level must be >= 0.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM Categories WHERE category_id = p_category_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Referenced category_id does not exist.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM Suppliers WHERE supplier_id = p_supplier_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Referenced supplier_id does not exist.';
    END IF;
    IF EXISTS (SELECT 1 FROM Products WHERE sku = TRIM(p_sku)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Duplicate SKU: product SKU already exists.';
    END IF;

    START TRANSACTION;

    INSERT INTO Products (
        product_name, sku, category_id, supplier_id,
        cost_price, selling_price, product_description, product_status
    ) VALUES (
        TRIM(p_product_name), UPPER(TRIM(p_sku)), p_category_id, p_supplier_id,
        p_cost_price, p_selling_price, p_product_description, 'Active'
    );

    SET p_product_id = LAST_INSERT_ID();

    INSERT INTO Inventory (product_id, quantity_available, reorder_level, last_restock_date)
    VALUES (p_product_id, p_initial_stock, p_reorder_level, CURDATE());

    IF p_initial_stock > 0 THEN
        INSERT INTO Inventory_Transactions (
            product_id, transaction_type, quantity_change,
            reference_id, transaction_date, description
        ) VALUES (
            p_product_id, 'INITIAL_STOCK', p_initial_stock,
            NULL, NOW(), CONCAT('Initial stock added for SKU ', UPPER(TRIM(p_sku)))
        );
    END IF;

    COMMIT;
END //


-- 3. PlaceOrder: Atomic single-item order creation with row lock, SAVEPOINT, Payment & Trigger deduction
CREATE PROCEDURE PlaceOrder(
    IN  p_customer_id      INT,
    IN  p_product_id       INT,
    IN  p_quantity         INT,
    IN  p_item_discount    DECIMAL(12, 2),
    IN  p_order_discount   DECIMAL(12, 2),
    IN  p_shipping_address VARCHAR(255),
    IN  p_shipping_city    VARCHAR(80),
    IN  p_payment_method   VARCHAR(30),
    OUT p_order_id         INT
)
BEGIN
    DECLARE v_unit_price    DECIMAL(12, 2);
    DECLARE v_unit_cost     DECIMAL(12, 2);
    DECLARE v_prod_status   VARCHAR(20);
    DECLARE v_stock_avail   INT;
    DECLARE v_reg_date      DATE;
    DECLARE v_gross_line    DECIMAL(12, 2);
    DECLARE v_subtotal      DECIMAL(12, 2);
    DECLARE v_shipping_cost DECIMAL(10, 2);
    DECLARE v_total_amount  DECIMAL(12, 2);
    DECLARE v_tx_ref        VARCHAR(100);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_quantity IS NULL OR p_quantity <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Order quantity must be greater than zero.';
    END IF;
    IF p_item_discount < 0 OR p_order_discount < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Discounts cannot be negative.';
    END IF;
    IF p_payment_method NOT IN ('UPI', 'Credit Card', 'Debit Card', 'Net Banking', 'Cash on Delivery', 'Wallet') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Unsupported payment method.';
    END IF;

    SELECT registration_date INTO v_reg_date
    FROM Customers
    WHERE customer_id = p_customer_id;

    IF v_reg_date IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Customer does not exist.';
    END IF;

    START TRANSACTION;

    -- Lock product and inventory row to prevent concurrent overselling
    SELECT p.selling_price, p.cost_price, p.product_status, i.quantity_available
    INTO v_unit_price, v_unit_cost, v_prod_status, v_stock_avail
    FROM Products p
    INNER JOIN Inventory i ON p.product_id = i.product_id
    WHERE p.product_id = p_product_id
    FOR UPDATE;

    IF v_unit_price IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Product or inventory record not found.';
    END IF;
    IF v_prod_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot place order for an Inactive or Discontinued product.';
    END IF;
    IF v_stock_avail < p_quantity THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Insufficient stock available to fulfill order.';
    END IF;

    SET v_gross_line = ROUND(v_unit_price * p_quantity, 2);
    IF p_item_discount > v_gross_line THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Item discount cannot exceed gross item price.';
    END IF;

    SET v_subtotal = ROUND(v_gross_line - p_item_discount, 2);
    SET v_shipping_cost = IF(v_subtotal >= 999.00, 0.00, 49.00);
    IF p_order_discount > v_subtotal THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Order coupon discount cannot exceed item subtotal.';
    END IF;

    SET v_total_amount = ROUND(v_subtotal + v_shipping_cost - p_order_discount, 2);

    INSERT INTO Orders (
        customer_id, order_date, order_status, shipping_address,
        shipping_city, shipping_cost, discount_amount, total_amount, delivery_date
    ) VALUES (
        p_customer_id, NOW(), 'Confirmed', p_shipping_address,
        p_shipping_city, v_shipping_cost, p_order_discount, v_total_amount, NULL
    );

    SET p_order_id = LAST_INSERT_ID();

    SAVEPOINT sp_before_order_items;

    -- Trigger trg_order_items_after_insert automatically deducts stock once and writes PURCHASE_DEDUCTION
    INSERT INTO Order_Items (
        order_id, product_id, quantity, unit_price,
        unit_cost, discount_amount, subtotal
    ) VALUES (
        p_order_id, p_product_id, p_quantity, v_unit_price,
        v_unit_cost, p_item_discount, v_subtotal
    );

    SET v_tx_ref = CONCAT('TXN-LIVE-', DATE_FORMAT(NOW(), '%Y%m%d%H%i%s'), '-', p_order_id, '-', CONNECTION_ID());

    INSERT INTO Payments (
        order_id, payment_date, payment_method, payment_status,
        payment_amount, transaction_reference
    ) VALUES (
        p_order_id, NOW(), p_payment_method,
        IF(p_payment_method = 'Cash on Delivery', 'Pending', 'Paid'),
        v_total_amount, v_tx_ref
    );

    COMMIT;
END //


-- 4. CancelOrder: Safely cancels Pending/Confirmed/Shipped orders; trigger restores stock once
CREATE PROCEDURE CancelOrder(
    IN p_order_id INT
)
BEGIN
    DECLARE v_status VARCHAR(20);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT order_status INTO v_status
    FROM Orders
    WHERE order_id = p_order_id
    FOR UPDATE;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Order not found.';
    END IF;
    IF v_status = 'Cancelled' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Order is already Cancelled.';
    END IF;
    IF v_status IN ('Delivered', 'Returned') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Delivered or Returned orders cannot be cancelled; use ProcessReturn instead.';
    END IF;

    -- trg_orders_after_update handles inventory restoration + ORDER_CANCELLATION ledger once
    UPDATE Orders
    SET order_status = 'Cancelled'
    WHERE order_id = p_order_id;

    -- Reconcile payment status idempotently
    UPDATE Payments
    SET payment_status = CASE
        WHEN payment_status = 'Paid' THEN 'Refunded'
        WHEN payment_status = 'Pending' THEN 'Failed'
        ELSE payment_status
    END
    WHERE order_id = p_order_id
      AND payment_status IN ('Paid', 'Pending');

    COMMIT;
END //


-- 5. ProcessReturn: Validates return eligibility, prevents duplicate/excess returns, computes refund
CREATE PROCEDURE ProcessReturn(
    IN  p_order_item_id     INT,
    IN  p_quantity_returned INT,
    IN  p_return_reason     VARCHAR(60),
    IN  p_return_status     VARCHAR(20),
    OUT p_return_id         INT,
    OUT p_refund_amount     DECIMAL(12, 2)
)
BEGIN
    DECLARE v_order_id        INT;
    DECLARE v_order_status    VARCHAR(20);
    DECLARE v_delivery_date   DATE;
    DECLARE v_purchased_qty   INT;
    DECLARE v_subtotal        DECIMAL(12, 2);
    DECLARE v_already_ret     INT DEFAULT 0;
    DECLARE v_total_order_qty INT;
    DECLARE v_total_ret_qty   INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_quantity_returned IS NULL OR p_quantity_returned <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Return quantity must be greater than zero.';
    END IF;
    IF p_return_status NOT IN ('Requested', 'Approved', 'Rejected', 'Refunded') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid return_status.';
    END IF;

    START TRANSACTION;

    SELECT oi.order_id, oi.quantity, oi.subtotal, o.order_status, o.delivery_date
    INTO v_order_id, v_purchased_qty, v_subtotal, v_order_status, v_delivery_date
    FROM Order_Items oi
    INNER JOIN Orders o ON oi.order_id = o.order_id
    WHERE oi.order_item_id = p_order_item_id
    FOR UPDATE;

    IF v_order_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Order item not found.';
    END IF;
    IF v_order_status NOT IN ('Delivered', 'Returned') OR v_delivery_date IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only delivered order items can be returned.';
    END IF;

    SELECT COALESCE(SUM(quantity_returned), 0)
    INTO v_already_ret
    FROM Product_Returns
    WHERE order_item_id = p_order_item_id
      AND return_status <> 'Rejected'
    FOR UPDATE;

    IF (v_already_ret + p_quantity_returned) > v_purchased_qty THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Duplicate or excessive return: total returned quantity exceeds purchased quantity.';
    END IF;

    IF p_return_status = 'Rejected' THEN
        SET p_refund_amount = 0.00;
    ELSE
        SET p_refund_amount = ROUND((v_subtotal / v_purchased_qty) * p_quantity_returned, 2);
    END IF;

    -- Triggers trg_returns_after_insert handle RETURN_RESTOCK once when Approved/Refunded
    INSERT INTO Product_Returns (
        order_item_id, return_date, return_reason,
        quantity_returned, refund_amount, return_status
    ) VALUES (
        p_order_item_id, NOW(), p_return_reason,
        p_quantity_returned, p_refund_amount, p_return_status
    );

    SET p_return_id = LAST_INSERT_ID();

    IF p_return_status IN ('Approved', 'Refunded') THEN
        UPDATE Orders
        SET order_status = 'Returned'
        WHERE order_id = v_order_id
          AND order_status = 'Delivered';

        SELECT SUM(quantity) INTO v_total_order_qty
        FROM Order_Items WHERE order_id = v_order_id;

        SELECT COALESCE(SUM(pr.quantity_returned), 0) INTO v_total_ret_qty
        FROM Product_Returns pr
        INNER JOIN Order_Items oi ON pr.order_item_id = oi.order_item_id
        WHERE oi.order_id = v_order_id
          AND pr.return_status IN ('Approved', 'Refunded');

        UPDATE Payments
        SET payment_status = IF(v_total_ret_qty >= v_total_order_qty, 'Refunded', 'Partially Refunded')
        WHERE order_id = v_order_id
          AND payment_status IN ('Paid', 'Partially Refunded');
    END IF;

    COMMIT;
END //


-- 6. UpdateInventory: Cycle count / manual stock adjustment (prevents negative stock)
CREATE PROCEDURE UpdateInventory(
    IN p_product_id     INT,
    IN p_new_quantity   INT,
    IN p_reorder_level  INT,
    IN p_reason         VARCHAR(200)
)
BEGIN
    DECLARE v_old_qty INT;
    DECLARE v_diff    INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_new_quantity IS NULL OR p_new_quantity < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'New inventory quantity cannot be negative.';
    END IF;
    IF p_reorder_level IS NOT NULL AND p_reorder_level < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Reorder level cannot be negative.';
    END IF;

    START TRANSACTION;

    SELECT quantity_available INTO v_old_qty
    FROM Inventory
    WHERE product_id = p_product_id
    FOR UPDATE;

    IF v_old_qty IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Inventory record not found for product.';
    END IF;

    SET v_diff = p_new_quantity - v_old_qty;

    UPDATE Inventory
    SET quantity_available = p_new_quantity,
        reorder_level = COALESCE(p_reorder_level, reorder_level)
    WHERE product_id = p_product_id;

    IF v_diff <> 0 THEN
        INSERT INTO Inventory_Transactions (
            product_id, transaction_type, quantity_change,
            reference_id, transaction_date, description
        ) VALUES (
            p_product_id, 'ADJUSTMENT', v_diff,
            NULL, NOW(), COALESCE(NULLIF(TRIM(p_reason), ''), 'Manual inventory audit adjustment')
        );
    END IF;

    COMMIT;
END //


-- 7. RestockProduct: Adds positive replenishment stock and updates last_restock_date
CREATE PROCEDURE RestockProduct(
    IN p_product_id INT,
    IN p_add_qty    INT,
    IN p_note       VARCHAR(200)
)
BEGIN
    DECLARE v_exists INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_add_qty IS NULL OR p_add_qty <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Restock quantity must be greater than zero.';
    END IF;

    START TRANSACTION;

    SELECT COUNT(*) INTO v_exists
    FROM Inventory
    WHERE product_id = p_product_id
    FOR UPDATE;

    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Inventory record not found for product.';
    END IF;

    UPDATE Inventory
    SET quantity_available = quantity_available + p_add_qty,
        last_restock_date = CURDATE()
    WHERE product_id = p_product_id;

    INSERT INTO Inventory_Transactions (
        product_id, transaction_type, quantity_change,
        reference_id, transaction_date, description
    ) VALUES (
        p_product_id, 'MANUAL_RESTOCK', p_add_qty,
        NULL, NOW(), COALESCE(NULLIF(TRIM(p_note), ''), CONCAT('Restocked ', p_add_qty, ' units'))
    );

    COMMIT;
END //


-- 8. GetCustomerOrderHistory: Complete order & payment summary for one customer
CREATE PROCEDURE GetCustomerOrderHistory(
    IN p_customer_id INT
)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM Customers WHERE customer_id = p_customer_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Customer ID not found.';
    END IF;

    SELECT
        o.order_id,
        o.order_date,
        o.order_status,
        o.delivery_date,
        COUNT(oi.order_item_id) AS line_items,
        SUM(oi.quantity) AS total_units,
        ROUND(SUM(oi.subtotal), 2) AS items_subtotal,
        o.discount_amount AS order_coupon,
        o.shipping_cost,
        o.total_amount,
        COALESCE(pay.latest_payment_method, 'N/A') AS payment_method,
        COALESCE(pay.latest_payment_status, 'N/A') AS payment_status
    FROM Orders o
    INNER JOIN Order_Items oi ON o.order_id = oi.order_id
    LEFT JOIN (
        SELECT
            p1.order_id,
            p1.payment_method AS latest_payment_method,
            p1.payment_status AS latest_payment_status
        FROM Payments p1
        INNER JOIN (
            SELECT order_id, MAX(payment_id) AS max_pay_id
            FROM Payments
            GROUP BY order_id
        ) p2 ON p1.payment_id = p2.max_pay_id
    ) pay ON o.order_id = pay.order_id
    WHERE o.customer_id = p_customer_id
    GROUP BY
        o.order_id, o.order_date, o.order_status, o.delivery_date,
        o.discount_amount, o.shipping_cost, o.total_amount,
        pay.latest_payment_method, pay.latest_payment_status
    ORDER BY o.order_date DESC;
END //


-- 9. GetMonthlySalesReport: Monthly KPI breakdown for a given year (or all years if NULL)
CREATE PROCEDURE GetMonthlySalesReport(
    IN p_year INT
)
BEGIN
    SELECT
        sales_month,
        month_label,
        total_orders,
        unique_customers,
        total_units_sold,
        gross_sales,
        total_discounts,
        total_refunds,
        net_revenue,
        gross_profit,
        avg_order_value
    FROM vw_monthly_sales
    WHERE p_year IS NULL OR sales_year = p_year
    ORDER BY sales_month ASC;
END //


-- 10. GetTopSellingProducts: Top N products by net revenue (or units sold)
CREATE PROCEDURE GetTopSellingProducts(
    IN p_limit INT
)
BEGIN
    DECLARE v_limit INT DEFAULT 10;
    IF p_limit IS NOT NULL AND p_limit > 0 THEN
        SET v_limit = p_limit;
    END IF;

    SELECT
        product_id,
        sku,
        product_name,
        category_name,
        units_sold,
        net_units_sold,
        net_revenue,
        gross_profit,
        gross_margin_pct
    FROM vw_product_performance
    ORDER BY net_revenue DESC
    LIMIT v_limit;
END //


-- 11. GetLowStockProducts: Active products at or below reorder threshold
CREATE PROCEDURE GetLowStockProducts()
BEGIN
    SELECT
        product_id,
        sku,
        product_name,
        category_name,
        supplier_name,
        quantity_available,
        reorder_level,
        suggested_restock_qty,
        stock_status,
        last_restock_date
    FROM vw_low_stock_products
    ORDER BY quantity_available ASC, suggested_restock_qty DESC;
END //


-- 12. GetCategoryProfit: Profitability and return-rate scorecard per category
CREATE PROCEDURE GetCategoryProfit()
BEGIN
    SELECT
        category_id,
        category_name,
        total_products,
        total_units_sold,
        net_revenue,
        net_cogs,
        gross_profit,
        gross_margin_pct,
        return_rate_pct
    FROM vw_category_performance
    ORDER BY gross_profit DESC;
END //


-- 13. GetCustomerLifetimeValue: Returns CLV profile and RFM-ready metrics for a customer
CREATE PROCEDURE GetCustomerLifetimeValue(
    IN p_customer_id INT
)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM Customers WHERE customer_id = p_customer_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Customer ID not found.';
    END IF;

    SELECT
        customer_id,
        customer_name,
        email,
        city,
        state,
        registration_date,
        total_orders,
        gross_merchandise_spend,
        total_refunds,
        lifetime_net_spend,
        GetCustomerTotalSpending(customer_id) AS function_verified_spend,
        avg_order_value,
        first_order_date,
        last_order_date,
        customer_segment
    FROM vw_customer_summary
    WHERE customer_id = p_customer_id;
END //

DELIMITER ;
