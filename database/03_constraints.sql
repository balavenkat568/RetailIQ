-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- Script: 03_constraints.sql
-- Purpose: Enforce referential integrity (Foreign Keys) and domain integrity
--          (CHECK constraints) across all tables.
-- ============================================================================

USE retailiq_db;

-- ----------------------------------------------------------------------------
-- FOREIGN KEY CONSTRAINTS
-- ----------------------------------------------------------------------------

-- Products -> Categories, Suppliers
ALTER TABLE Products
    ADD CONSTRAINT fk_products_category
        FOREIGN KEY (category_id) REFERENCES Categories (category_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    ADD CONSTRAINT fk_products_supplier
        FOREIGN KEY (supplier_id) REFERENCES Suppliers (supplier_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT;

-- Orders -> Customers
ALTER TABLE Orders
    ADD CONSTRAINT fk_orders_customer
        FOREIGN KEY (customer_id) REFERENCES Customers (customer_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT;

-- Order_Items -> Orders (CASCADE delete line items only if a draft order is deleted), Products (RESTRICT)
ALTER TABLE Order_Items
    ADD CONSTRAINT fk_order_items_order
        FOREIGN KEY (order_id) REFERENCES Orders (order_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    ADD CONSTRAINT fk_order_items_product
        FOREIGN KEY (product_id) REFERENCES Products (product_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT;

-- Payments -> Orders
ALTER TABLE Payments
    ADD CONSTRAINT fk_payments_order
        FOREIGN KEY (order_id) REFERENCES Orders (order_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT;

-- Inventory -> Products
ALTER TABLE Inventory
    ADD CONSTRAINT fk_inventory_product
        FOREIGN KEY (product_id) REFERENCES Products (product_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT;

-- Product_Returns -> Order_Items
ALTER TABLE Product_Returns
    ADD CONSTRAINT fk_returns_order_item
        FOREIGN KEY (order_item_id) REFERENCES Order_Items (order_item_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT;

-- Inventory_Transactions -> Products
ALTER TABLE Inventory_Transactions
    ADD CONSTRAINT fk_inv_tx_product
        FOREIGN KEY (product_id) REFERENCES Products (product_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT;

-- ----------------------------------------------------------------------------
-- CHECK CONSTRAINTS (MySQL 8.0.16+ enforced)
-- ----------------------------------------------------------------------------

-- Customers: registration date cannot precede date of birth
ALTER TABLE Customers
    ADD CONSTRAINT chk_customers_dates
        CHECK (registration_date >= date_of_birth);

-- Products: non-negative cost, strictly positive selling price
ALTER TABLE Products
    ADD CONSTRAINT chk_products_cost_price
        CHECK (cost_price >= 0.00),
    ADD CONSTRAINT chk_products_selling_price
        CHECK (selling_price > 0.00);

-- Orders: non-negative monetary amounts and valid delivery timeline
ALTER TABLE Orders
    ADD CONSTRAINT chk_orders_shipping_cost
        CHECK (shipping_cost >= 0.00),
    ADD CONSTRAINT chk_orders_discount_amount
        CHECK (discount_amount >= 0.00),
    ADD CONSTRAINT chk_orders_total_amount
        CHECK (total_amount >= 0.00),
    ADD CONSTRAINT chk_orders_delivery_date
        CHECK (delivery_date IS NULL OR delivery_date >= DATE(order_date));

-- Order_Items: positive quantity, valid prices, non-exceeding discount, non-negative subtotal
ALTER TABLE Order_Items
    ADD CONSTRAINT chk_order_items_quantity
        CHECK (quantity > 0),
    ADD CONSTRAINT chk_order_items_unit_price
        CHECK (unit_price > 0.00),
    ADD CONSTRAINT chk_order_items_unit_cost
        CHECK (unit_cost >= 0.00),
    ADD CONSTRAINT chk_order_items_discount
        CHECK (discount_amount >= 0.00 AND discount_amount <= (quantity * unit_price)),
    ADD CONSTRAINT chk_order_items_subtotal
        CHECK (subtotal >= 0.00);

-- Payments: non-negative payment amount
ALTER TABLE Payments
    ADD CONSTRAINT chk_payments_amount
        CHECK (payment_amount >= 0.00);

-- Inventory: prevent negative stock and negative reorder threshold
ALTER TABLE Inventory
    ADD CONSTRAINT chk_inventory_quantity_nonneg
        CHECK (quantity_available >= 0),
    ADD CONSTRAINT chk_inventory_reorder_nonneg
        CHECK (reorder_level >= 0);

-- Product_Returns: strictly positive return quantity and non-negative refund
ALTER TABLE Product_Returns
    ADD CONSTRAINT chk_returns_quantity_pos
        CHECK (quantity_returned > 0),
    ADD CONSTRAINT chk_returns_refund_nonneg
        CHECK (refund_amount >= 0.00);

-- Inventory_Transactions: non-zero quantity change
ALTER TABLE Inventory_Transactions
    ADD CONSTRAINT chk_inv_tx_nonzero_change
        CHECK (quantity_change <> 0);
