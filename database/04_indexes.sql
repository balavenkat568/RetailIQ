-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- Script: 04_indexes.sql
-- Purpose: Create targeted single-column and composite indexes aligned with
--          analytical and operational query patterns (avoiding redundant indexes).
-- ============================================================================

USE retailiq_db;

-- Customers: city-wise segmentation, monthly cohort/acquisition analysis
CREATE INDEX idx_customers_city
    ON Customers (city);

CREATE INDEX idx_customers_reg_date
    ON Customers (registration_date);

-- Products: category & supplier lookups, active status + price range filtering
CREATE INDEX idx_products_category_status_price
    ON Products (category_id, product_status, selling_price);

CREATE INDEX idx_products_supplier
    ON Products (supplier_id);

-- Orders: date-range revenue reporting, status filtering, customer order history
CREATE INDEX idx_orders_status_date
    ON Orders (order_status, order_date, total_amount);

CREATE INDEX idx_orders_customer_date
    ON Orders (customer_id, order_date);

CREATE INDEX idx_orders_shipping_city
    ON Orders (shipping_city);

-- Order_Items: product sales & profitability aggregation, order-item joins
CREATE INDEX idx_order_items_product_order
    ON Order_Items (product_id, order_id, subtotal);

-- Payments: payment status + method analysis, order payment lookup
CREATE INDEX idx_payments_order_status
    ON Payments (order_id, payment_status);

CREATE INDEX idx_payments_status_method_date
    ON Payments (payment_status, payment_method, payment_date);

-- Inventory: low-stock and out-of-stock alert queries
CREATE INDEX idx_inventory_stock_reorder
    ON Inventory (quantity_available, reorder_level);

-- Product_Returns: return status/reason analytics and order_item lookup
CREATE INDEX idx_returns_order_item_status
    ON Product_Returns (order_item_id, return_status);

CREATE INDEX idx_returns_date_reason
    ON Product_Returns (return_date, return_reason);

-- Inventory_Transactions: product stock movement ledger and date lookups
CREATE INDEX idx_inv_tx_product_date
    ON Inventory_Transactions (product_id, transaction_date);

CREATE INDEX idx_inv_tx_type_ref
    ON Inventory_Transactions (transaction_type, reference_id);

-- Audit_Logs: audit trail lookup by table and timestamp
CREATE INDEX idx_audit_table_record_time
    ON Audit_Logs (table_name, record_id, changed_at);
