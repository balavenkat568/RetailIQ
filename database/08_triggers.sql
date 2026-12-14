-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- Script: 08_triggers.sql
-- Purpose: Implement automatic inventory deduction, restoration, negative-stock
--          prevention, duplicate-return prevention, and audit logging.
-- Note: Bulk seed loading sets @DISABLE_RETAILIQ_TRIGGERS = 1 to avoid
--       double-counting historical Inventory_Transactions.
-- ============================================================================

USE retailiq_db;

DROP TRIGGER IF EXISTS trg_inventory_before_update;
DROP TRIGGER IF EXISTS trg_order_items_before_insert;
DROP TRIGGER IF EXISTS trg_order_items_after_insert;
DROP TRIGGER IF EXISTS trg_orders_before_update;
DROP TRIGGER IF EXISTS trg_orders_after_update;
DROP TRIGGER IF EXISTS trg_returns_before_insert;
DROP TRIGGER IF EXISTS trg_returns_after_insert;
DROP TRIGGER IF EXISTS trg_returns_after_update;
DROP TRIGGER IF EXISTS trg_products_after_update;

DELIMITER //

-- 1. Prevent negative inventory and keep last_updated accurate
CREATE TRIGGER trg_inventory_before_update
BEFORE UPDATE ON Inventory
FOR EACH ROW
BEGIN
    IF NEW.quantity_available < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Inventory constraint violation: quantity_available cannot become negative.';
    END IF;
    SET NEW.last_updated = CURRENT_TIMESTAMP;
END //

-- 2. Validate stock availability (with row lock) before inserting Order_Items
CREATE TRIGGER trg_order_items_before_insert
BEFORE INSERT ON Order_Items
FOR EACH ROW
BEGIN
    DECLARE v_stock INT DEFAULT NULL;
    DECLARE v_order_status VARCHAR(20);

    IF COALESCE(@DISABLE_RETAILIQ_TRIGGERS, 0) = 0 THEN
        IF NEW.quantity <= 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Order item quantity must be greater than zero.';
        END IF;

        SELECT order_status INTO v_order_status
        FROM Orders
        WHERE order_id = NEW.order_id;

        IF v_order_status IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Referenced order does not exist.';
        END IF;

        IF v_order_status = 'Cancelled' THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Cannot add items to a Cancelled order.';
        END IF;

        SELECT quantity_available INTO v_stock
        FROM Inventory
        WHERE product_id = NEW.product_id
        FOR UPDATE;

        IF v_stock IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Inventory record missing for product.';
        END IF;

        IF v_stock < NEW.quantity THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Insufficient inventory stock for requested product quantity.';
        END IF;
    END IF;
END //

-- 3. Deduct inventory once and log PURCHASE_DEDUCTION + low-stock alert
CREATE TRIGGER trg_order_items_after_insert
AFTER INSERT ON Order_Items
FOR EACH ROW
BEGIN
    DECLARE v_remaining INT;
    DECLARE v_reorder INT;

    IF COALESCE(@DISABLE_RETAILIQ_TRIGGERS, 0) = 0 THEN
        UPDATE Inventory
        SET quantity_available = quantity_available - NEW.quantity
        WHERE product_id = NEW.product_id;

        INSERT INTO Inventory_Transactions (
            product_id, transaction_type, quantity_change,
            reference_id, transaction_date, description
        ) VALUES (
            NEW.product_id,
            'PURCHASE_DEDUCTION',
            -NEW.quantity,
            NEW.order_id,
            NOW(),
            CONCAT('Stock deducted automatically for Order #', NEW.order_id)
        );

        SELECT quantity_available, reorder_level
        INTO v_remaining, v_reorder
        FROM Inventory
        WHERE product_id = NEW.product_id;

        IF v_remaining <= v_reorder THEN
            INSERT INTO Audit_Logs (
                table_name, record_id, action_type, old_value, new_value, changed_by
            ) VALUES (
                'Inventory',
                NEW.product_id,
                'STOCK_ALERT',
                CONCAT('reorder_level=', v_reorder),
                CONCAT('quantity_available=', v_remaining),
                CURRENT_USER()
            );
        END IF;
    END IF;
END //

-- 4. Guard against invalid order state transitions (e.g. double cancellation)
CREATE TRIGGER trg_orders_before_update
BEFORE UPDATE ON Orders
FOR EACH ROW
BEGIN
    IF COALESCE(@DISABLE_RETAILIQ_TRIGGERS, 0) = 0 THEN
        IF OLD.order_status = 'Cancelled' AND NEW.order_status = 'Cancelled' THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Order is already Cancelled; duplicate cancellation blocked.';
        END IF;

        IF OLD.order_status IN ('Delivered', 'Returned') AND NEW.order_status = 'Cancelled' THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Delivered or Returned orders cannot be cancelled; process a return instead.';
        END IF;
    END IF;
END //

-- 5. Restore inventory exactly once when an eligible order transitions to Cancelled
CREATE TRIGGER trg_orders_after_update
AFTER UPDATE ON Orders
FOR EACH ROW
BEGIN
    IF COALESCE(@DISABLE_RETAILIQ_TRIGGERS, 0) = 0 THEN
        IF OLD.order_status <> NEW.order_status THEN
            INSERT INTO Audit_Logs (
                table_name, record_id, action_type, old_value, new_value, changed_by
            ) VALUES (
                'Orders',
                NEW.order_id,
                'STATUS_CHANGE',
                OLD.order_status,
                NEW.order_status,
                CURRENT_USER()
            );
        END IF;

        IF OLD.order_status IN ('Pending', 'Confirmed', 'Shipped')
           AND NEW.order_status = 'Cancelled' THEN
            IF NOT EXISTS (
                SELECT 1
                FROM Inventory_Transactions
                WHERE transaction_type = 'ORDER_CANCELLATION'
                  AND reference_id = NEW.order_id
            ) THEN
                UPDATE Inventory inv
                INNER JOIN Order_Items oi ON inv.product_id = oi.product_id
                SET inv.quantity_available = inv.quantity_available + oi.quantity
                WHERE oi.order_id = NEW.order_id;

                INSERT INTO Inventory_Transactions (
                    product_id, transaction_type, quantity_change,
                    reference_id, transaction_date, description
                )
                SELECT
                    oi.product_id,
                    'ORDER_CANCELLATION',
                    oi.quantity,
                    NEW.order_id,
                    NOW(),
                    CONCAT('Stock restored automatically on cancellation of Order #', NEW.order_id)
                FROM Order_Items oi
                WHERE oi.order_id = NEW.order_id;
            END IF;
        END IF;
    END IF;
END //

-- 6. Prevent excessive or duplicate returns on Product_Returns INSERT
CREATE TRIGGER trg_returns_before_insert
BEFORE INSERT ON Product_Returns
FOR EACH ROW
BEGIN
    DECLARE v_purchased_qty INT DEFAULT 0;
    DECLARE v_already_returned INT DEFAULT 0;
    DECLARE v_order_status VARCHAR(20);
    DECLARE v_delivery_date DATE;

    IF COALESCE(@DISABLE_RETAILIQ_TRIGGERS, 0) = 0 THEN
        SELECT oi.quantity, o.order_status, o.delivery_date
        INTO v_purchased_qty, v_order_status, v_delivery_date
        FROM Order_Items oi
        INNER JOIN Orders o ON oi.order_id = o.order_id
        WHERE oi.order_item_id = NEW.order_item_id;

        IF v_purchased_qty IS NULL OR v_purchased_qty = 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Referenced order_item_id does not exist.';
        END IF;

        IF v_order_status NOT IN ('Delivered', 'Returned') OR v_delivery_date IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Returns can only be created after order delivery.';
        END IF;

        IF DATE(NEW.return_date) < v_delivery_date THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Return date cannot be earlier than the delivery date.';
        END IF;

        SELECT COALESCE(SUM(quantity_returned), 0)
        INTO v_already_returned
        FROM Product_Returns
        WHERE order_item_id = NEW.order_item_id
          AND return_status <> 'Rejected';

        IF (v_already_returned + NEW.quantity_returned) > v_purchased_qty THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Duplicate or excessive return blocked: total returned quantity exceeds purchased quantity.';
        END IF;
    END IF;
END //

-- 7. Restore sellable inventory when a return is inserted as Approved/Refunded
CREATE TRIGGER trg_returns_after_insert
AFTER INSERT ON Product_Returns
FOR EACH ROW
BEGIN
    DECLARE v_product_id INT;

    IF COALESCE(@DISABLE_RETAILIQ_TRIGGERS, 0) = 0 THEN
        IF NEW.return_status IN ('Approved', 'Refunded') THEN
            IF NOT EXISTS (
                SELECT 1
                FROM Inventory_Transactions
                WHERE transaction_type = 'RETURN_RESTOCK'
                  AND reference_id = NEW.return_id
            ) THEN
                SELECT product_id INTO v_product_id
                FROM Order_Items
                WHERE order_item_id = NEW.order_item_id;

                UPDATE Inventory
                SET quantity_available = quantity_available + NEW.quantity_returned
                WHERE product_id = v_product_id;

                INSERT INTO Inventory_Transactions (
                    product_id, transaction_type, quantity_change,
                    reference_id, transaction_date, description
                ) VALUES (
                    v_product_id,
                    'RETURN_RESTOCK',
                    NEW.quantity_returned,
                    NEW.return_id,
                    NOW(),
                    CONCAT('Sellable stock restored for Return #', NEW.return_id)
                );

                INSERT INTO Audit_Logs (
                    table_name, record_id, action_type, old_value, new_value, changed_by
                ) VALUES (
                    'Product_Returns',
                    NEW.return_id,
                    'INSERT',
                    NULL,
                    CONCAT('status=', NEW.return_status, ', qty=', NEW.quantity_returned, ', refund=', NEW.refund_amount),
                    CURRENT_USER()
                );
            END IF;
        END IF;
    END IF;
END //

-- 8. Restore sellable inventory once if a Requested return is later Approved/Refunded
CREATE TRIGGER trg_returns_after_update
AFTER UPDATE ON Product_Returns
FOR EACH ROW
BEGIN
    DECLARE v_product_id INT;

    IF COALESCE(@DISABLE_RETAILIQ_TRIGGERS, 0) = 0 THEN
        IF OLD.return_status NOT IN ('Approved', 'Refunded')
           AND NEW.return_status IN ('Approved', 'Refunded') THEN
            IF NOT EXISTS (
                SELECT 1
                FROM Inventory_Transactions
                WHERE transaction_type = 'RETURN_RESTOCK'
                  AND reference_id = NEW.return_id
            ) THEN
                SELECT product_id INTO v_product_id
                FROM Order_Items
                WHERE order_item_id = NEW.order_item_id;

                UPDATE Inventory
                SET quantity_available = quantity_available + NEW.quantity_returned
                WHERE product_id = v_product_id;

                INSERT INTO Inventory_Transactions (
                    product_id, transaction_type, quantity_change,
                    reference_id, transaction_date, description
                ) VALUES (
                    v_product_id,
                    'RETURN_RESTOCK',
                    NEW.quantity_returned,
                    NEW.return_id,
                    NOW(),
                    CONCAT('Sellable stock restored on approval of Return #', NEW.return_id)
                );
            END IF;
        END IF;

        IF OLD.return_status <> NEW.return_status THEN
            INSERT INTO Audit_Logs (
                table_name, record_id, action_type, old_value, new_value, changed_by
            ) VALUES (
                'Product_Returns',
                NEW.return_id,
                'STATUS_CHANGE',
                OLD.return_status,
                NEW.return_status,
                CURRENT_USER()
            );
        END IF;
    END IF;
END //

-- 9. Audit product price changes
CREATE TRIGGER trg_products_after_update
AFTER UPDATE ON Products
FOR EACH ROW
BEGIN
    IF COALESCE(@DISABLE_RETAILIQ_TRIGGERS, 0) = 0 THEN
        IF OLD.selling_price <> NEW.selling_price OR OLD.cost_price <> NEW.cost_price THEN
            INSERT INTO Audit_Logs (
                table_name, record_id, action_type, old_value, new_value, changed_by
            ) VALUES (
                'Products',
                NEW.product_id,
                'PRICE_CHANGE',
                CONCAT('cost=', OLD.cost_price, ', sell=', OLD.selling_price),
                CONCAT('cost=', NEW.cost_price, ', sell=', NEW.selling_price),
                CURRENT_USER()
            );
        END IF;
    END IF;
END //

DELIMITER ;
