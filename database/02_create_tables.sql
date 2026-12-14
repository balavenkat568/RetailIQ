-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- Script: 02_create_tables.sql
-- Purpose: Create all 3NF core tables and supporting Audit_Logs table.
-- Engine: InnoDB | Charset: utf8mb4
-- ============================================================================

USE retailiq_db;

-- 1. Customers
CREATE TABLE IF NOT EXISTS Customers (
    customer_id       INT            NOT NULL AUTO_INCREMENT,
    first_name        VARCHAR(60)    NOT NULL,
    last_name         VARCHAR(60)    NOT NULL,
    email             VARCHAR(150)   NOT NULL,
    phone             VARCHAR(20)    NOT NULL,
    gender            ENUM('Male', 'Female', 'Other', 'Prefer not to say') NOT NULL,
    date_of_birth     DATE           NOT NULL,
    city              VARCHAR(80)    NOT NULL,
    state             VARCHAR(80)    NOT NULL,
    country           VARCHAR(60)    NOT NULL DEFAULT 'India',
    registration_date DATE           NOT NULL,
    created_at        TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_customers PRIMARY KEY (customer_id),
    CONSTRAINT uq_customers_email UNIQUE (email),
    CONSTRAINT uq_customers_phone UNIQUE (phone)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 2. Categories
CREATE TABLE IF NOT EXISTS Categories (
    category_id   INT           NOT NULL AUTO_INCREMENT,
    category_name VARCHAR(100)  NOT NULL,
    description   VARCHAR(500)  NOT NULL,
    CONSTRAINT pk_categories PRIMARY KEY (category_id),
    CONSTRAINT uq_categories_name UNIQUE (category_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 3. Suppliers
CREATE TABLE IF NOT EXISTS Suppliers (
    supplier_id    INT           NOT NULL AUTO_INCREMENT,
    supplier_name  VARCHAR(150)  NOT NULL,
    contact_person VARCHAR(100)  NOT NULL,
    email          VARCHAR(150)  NOT NULL,
    phone          VARCHAR(20)   NOT NULL,
    city           VARCHAR(80)   NOT NULL,
    state          VARCHAR(80)   NOT NULL,
    country        VARCHAR(60)   NOT NULL DEFAULT 'India',
    CONSTRAINT pk_suppliers PRIMARY KEY (supplier_id),
    CONSTRAINT uq_suppliers_email UNIQUE (email),
    CONSTRAINT uq_suppliers_name UNIQUE (supplier_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 4. Products
CREATE TABLE IF NOT EXISTS Products (
    product_id          INT             NOT NULL AUTO_INCREMENT,
    product_name        VARCHAR(180)    NOT NULL,
    sku                 VARCHAR(40)     NOT NULL,
    category_id         INT             NOT NULL,
    supplier_id         INT             NOT NULL,
    cost_price          DECIMAL(12, 2)  NOT NULL,
    selling_price       DECIMAL(12, 2)  NOT NULL,
    product_description TEXT            NULL,
    product_status      ENUM('Active', 'Inactive', 'Discontinued') NOT NULL DEFAULT 'Active',
    created_at          TIMESTAMP       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_products PRIMARY KEY (product_id),
    CONSTRAINT uq_products_sku UNIQUE (sku)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 5. Orders
CREATE TABLE IF NOT EXISTS Orders (
    order_id         INT             NOT NULL AUTO_INCREMENT,
    customer_id      INT             NOT NULL,
    order_date       DATETIME        NOT NULL,
    order_status     ENUM('Pending', 'Confirmed', 'Shipped', 'Delivered', 'Cancelled', 'Returned') NOT NULL DEFAULT 'Pending',
    shipping_address VARCHAR(255)    NOT NULL,
    shipping_city    VARCHAR(80)     NOT NULL,
    shipping_cost    DECIMAL(10, 2)  NOT NULL DEFAULT 0.00,
    discount_amount  DECIMAL(12, 2)  NOT NULL DEFAULT 0.00,
    total_amount     DECIMAL(12, 2)  NOT NULL DEFAULT 0.00,
    delivery_date    DATE            NULL,
    CONSTRAINT pk_orders PRIMARY KEY (order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 6. Order_Items (Junction table resolving M:N between Orders and Products; preserves historical price/cost)
CREATE TABLE IF NOT EXISTS Order_Items (
    order_item_id   INT             NOT NULL AUTO_INCREMENT,
    order_id        INT             NOT NULL,
    product_id      INT             NOT NULL,
    quantity        INT             NOT NULL,
    unit_price      DECIMAL(12, 2)  NOT NULL,
    unit_cost       DECIMAL(12, 2)  NOT NULL,
    discount_amount DECIMAL(12, 2)  NOT NULL DEFAULT 0.00,
    subtotal        DECIMAL(12, 2)  NOT NULL,
    CONSTRAINT pk_order_items PRIMARY KEY (order_item_id),
    CONSTRAINT uq_order_items_order_product UNIQUE (order_id, product_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 7. Payments
CREATE TABLE IF NOT EXISTS Payments (
    payment_id            INT             NOT NULL AUTO_INCREMENT,
    order_id              INT             NOT NULL,
    payment_date          DATETIME        NOT NULL,
    payment_method        ENUM('UPI', 'Credit Card', 'Debit Card', 'Net Banking', 'Cash on Delivery', 'Wallet') NOT NULL,
    payment_status        ENUM('Pending', 'Paid', 'Failed', 'Refunded', 'Partially Refunded') NOT NULL DEFAULT 'Pending',
    payment_amount        DECIMAL(12, 2)  NOT NULL,
    transaction_reference VARCHAR(100)    NOT NULL,
    CONSTRAINT pk_payments PRIMARY KEY (payment_id),
    CONSTRAINT uq_payments_tx_ref UNIQUE (transaction_reference)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 8. Inventory (1:1 relationship with Products via UNIQUE product_id)
CREATE TABLE IF NOT EXISTS Inventory (
    inventory_id       INT        NOT NULL AUTO_INCREMENT,
    product_id         INT        NOT NULL,
    quantity_available INT        NOT NULL DEFAULT 0,
    reorder_level      INT        NOT NULL DEFAULT 15,
    last_restock_date  DATE       NULL,
    last_updated       TIMESTAMP  NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT pk_inventory PRIMARY KEY (inventory_id),
    CONSTRAINT uq_inventory_product UNIQUE (product_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 9. Product_Returns
CREATE TABLE IF NOT EXISTS Product_Returns (
    return_id         INT             NOT NULL AUTO_INCREMENT,
    order_item_id     INT             NOT NULL,
    return_date       DATETIME        NOT NULL,
    return_reason     ENUM(
                          'Defective Product',
                          'Wrong Item Delivered',
                          'Size/Fit Issue',
                          'Quality Not as Expected',
                          'Damaged in Transit',
                          'Changed Mind',
                          'Late Delivery'
                      ) NOT NULL,
    quantity_returned INT             NOT NULL,
    refund_amount     DECIMAL(12, 2)  NOT NULL,
    return_status     ENUM('Requested', 'Approved', 'Rejected', 'Refunded') NOT NULL DEFAULT 'Requested',
    CONSTRAINT pk_product_returns PRIMARY KEY (return_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 10. Inventory_Transactions (Immutable ledger of stock movements)
CREATE TABLE IF NOT EXISTS Inventory_Transactions (
    transaction_id   INT           NOT NULL AUTO_INCREMENT,
    product_id       INT           NOT NULL,
    transaction_type ENUM(
                         'INITIAL_STOCK',
                         'PURCHASE_DEDUCTION',
                         'ORDER_CANCELLATION',
                         'RETURN_RESTOCK',
                         'MANUAL_RESTOCK',
                         'ADJUSTMENT'
                     ) NOT NULL,
    quantity_change  INT           NOT NULL,
    reference_id     INT           NULL,
    transaction_date DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    description      VARCHAR(255)  NOT NULL,
    CONSTRAINT pk_inventory_transactions PRIMARY KEY (transaction_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 11. Audit_Logs (Supporting table for price changes, stock alerts, order transitions, and trigger audits)
CREATE TABLE IF NOT EXISTS Audit_Logs (
    audit_id    BIGINT        NOT NULL AUTO_INCREMENT,
    table_name  VARCHAR(60)   NOT NULL,
    record_id   INT           NOT NULL,
    action_type ENUM('INSERT', 'UPDATE', 'DELETE', 'STATUS_CHANGE', 'PRICE_CHANGE', 'STOCK_ALERT') NOT NULL,
    old_value   VARCHAR(500)  NULL,
    new_value   VARCHAR(500)  NULL,
    changed_by  VARCHAR(100)  NOT NULL DEFAULT 'SYSTEM',
    changed_at  TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_audit_logs PRIMARY KEY (audit_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
