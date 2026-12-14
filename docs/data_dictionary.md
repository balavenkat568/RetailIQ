# RetailIQ – Data Dictionary

All 11 tables in `retailiq_db` (Engine: `InnoDB`, Charset: `utf8mb4`, Collation: `utf8mb4_0900_ai_ci`).

---

## 1. `Customers`
Stores registered customer profiles and demographics.

| Column Name | Data Type | Constraints | Relationships | Description | Example Value |
|---|---|---|---|---|---|
| `customer_id` | `INT` | `PK, AUTO_INCREMENT, NOT NULL` | Referenced by `Orders.customer_id` | Unique customer identifier | `101` |
| `first_name` | `VARCHAR(60)` | `NOT NULL` | — | Customer first name | `Ananya` |
| `last_name` | `VARCHAR(60)` | `NOT NULL` | — | Customer last name | `Reddy` |
| `email` | `VARCHAR(150)` | `NOT NULL, UNIQUE` | — | Unique lowercase email | `ananya.reddy101@gmail.com` |
| `phone` | `VARCHAR(20)` | `NOT NULL, UNIQUE` | — | Indian mobile number | `+91-9849012345` |
| `gender` | `ENUM('Male','Female','Other','Prefer not to say')` | `NOT NULL` | — | Customer gender | `Female` |
| `date_of_birth` | `DATE` | `NOT NULL` | — | Birth date | `1996-08-14` |
| `city` | `VARCHAR(80)` | `NOT NULL` | — | Primary Indian city | `Hyderabad` |
| `state` | `VARCHAR(80)` | `NOT NULL` | — | Indian state | `Telangana` |
| `country` | `VARCHAR(60)` | `NOT NULL, DEFAULT 'India'` | — | Country name | `India` |
| `registration_date` | `DATE` | `NOT NULL, CHECK (>= date_of_birth)` | — | Account signup date | `2023-03-19` |
| `created_at` | `TIMESTAMP` | `NOT NULL, DEFAULT CURRENT_TIMESTAMP` | — | Record creation timestamp | `2023-03-19 14:22:10` |

## 2. `Categories`
Product taxonomy table (15 e-commerce categories).

| Column Name | Data Type | Constraints | Relationships | Description | Example Value |
|---|---|---|---|---|---|
| `category_id` | `INT` | `PK, AUTO_INCREMENT, NOT NULL` | Referenced by `Products.category_id` | Category identifier | `1` |
| `category_name` | `VARCHAR(100)` | `NOT NULL, UNIQUE` | — | Unique category title | `Electronics` |
| `description` | `VARCHAR(500)` | `NOT NULL` | — | Scope of products in category | `Smartphones, laptops, audio...` |

## 3. `Suppliers`
Approved Indian product vendors and distributors.

| Column Name | Data Type | Constraints | Relationships | Description | Example Value |
|---|---|---|---|---|---|
| `supplier_id` | `INT` | `PK, AUTO_INCREMENT, NOT NULL` | Referenced by `Products.supplier_id` | Supplier identifier | `12` |
| `supplier_name` | `VARCHAR(150)` | `NOT NULL, UNIQUE` | — | Registered vendor name | `Sharma Aura Distributors` |
| `contact_person` | `VARCHAR(100)` | `NOT NULL` | — | Primary account manager | `Rajesh Sharma` |
| `email` | `VARCHAR(150)` | `NOT NULL, UNIQUE` | — | Vendor contact email | `sales@sharmaaura12.in` |
| `phone` | `VARCHAR(20)` | `NOT NULL` | — | Vendor phone number | `+91-9811223344` |
| `city` | `VARCHAR(80)` | `NOT NULL` | — | Warehouse/HQ city | `Mumbai` |
| `state` | `VARCHAR(80)` | `NOT NULL` | — | Vendor state | `Maharashtra` |
| `country` | `VARCHAR(60)` | `NOT NULL, DEFAULT 'India'` | — | Country | `India` |

## 4. `Products`
Master SKU catalog with current cost and selling prices.

| Column Name | Data Type | Constraints | Relationships | Description | Example Value |
|---|---|---|---|---|---|
| `product_id` | `INT` | `PK, AUTO_INCREMENT, NOT NULL` | Referenced by `Order_Items`, `Inventory`, `Inventory_Transactions` | Product identifier | `42` |
| `product_name` | `VARCHAR(180)` | `NOT NULL` | — | Display product title | `Aura Bluetooth ANC Headphones Plus #042` |
| `sku` | `VARCHAR(40)` | `NOT NULL, UNIQUE` | — | Stock Keeping Unit code | `RIQ-ELE-0042` |
| `category_id` | `INT` | `NOT NULL, FK` | `Categories(category_id)` | Category reference | `1` |
| `supplier_id` | `INT` | `NOT NULL, FK` | `Suppliers(supplier_id)` | Supplier reference | `12` |
| `cost_price` | `DECIMAL(12,2)` | `NOT NULL, CHECK (>= 0)` | — | Current procurement cost (INR) | `3200.00` |
| `selling_price` | `DECIMAL(12,2)` | `NOT NULL, CHECK (> 0)` | — | Current catalog list price (INR) | `4499.00` |
| `product_description` | `TEXT` | `NULL` | — | Detailed product notes | `Aura Bluetooth ANC...` |
| `product_status` | `ENUM('Active','Inactive','Discontinued')` | `NOT NULL, DEFAULT 'Active'` | — | Merchandising status | `Active` |
| `created_at` | `TIMESTAMP` | `NOT NULL, DEFAULT CURRENT_TIMESTAMP` | — | Catalog launch timestamp | `2022-09-10 11:00:00` |

## 5. `Orders`
Customer order header records.

| Column Name | Data Type | Constraints | Relationships | Description | Example Value |
|---|---|---|---|---|---|
| `order_id` | `INT` | `PK, AUTO_INCREMENT, NOT NULL` | Referenced by `Order_Items`, `Payments` | Order identifier | `5001` |
| `customer_id` | `INT` | `NOT NULL, FK` | `Customers(customer_id)` | Buyer identifier | `101` |
| `order_date` | `DATETIME` | `NOT NULL` | — | Order placement timestamp | `2025-10-18 19:42:11` |
| `order_status` | `ENUM('Pending','Confirmed','Shipped','Delivered','Cancelled','Returned')` | `NOT NULL, DEFAULT 'Pending'` | — | Fulfillment lifecycle state | `Delivered` |
| `shipping_address` | `VARCHAR(255)` | `NOT NULL` | — | Street delivery address | `42, Jubilee Hills Road, Hyderabad` |
| `shipping_city` | `VARCHAR(80)` | `NOT NULL` | — | Delivery city | `Hyderabad` |
| `shipping_cost` | `DECIMAL(10,2)` | `NOT NULL, DEFAULT 0.00, CHECK (>= 0)` | — | Delivery fee charged (INR) | `0.00` |
| `discount_amount` | `DECIMAL(12,2)` | `NOT NULL, DEFAULT 0.00, CHECK (>= 0)` | — | Order-level cart coupon (INR) | `100.00` |
| `total_amount` | `DECIMAL(12,2)` | `NOT NULL, DEFAULT 0.00, CHECK (>= 0)` | — | `SUM(item.subtotal) + shipping - order_discount` | `4399.00` |
| `delivery_date` | `DATE` | `NULL, CHECK (NULL OR >= DATE(order_date))` | — | Actual delivery date | `2025-10-22` |

## 6. `Order_Items`
Junction table resolving `Orders` ↔ `Products` (M:N) and preserving historical prices/costs.

| Column Name | Data Type | Constraints | Relationships | Description | Example Value |
|---|---|---|---|---|---|
| `order_item_id` | `INT` | `PK, AUTO_INCREMENT, NOT NULL` | Referenced by `Product_Returns` | Line item identifier | `14002` |
| `order_id` | `INT` | `NOT NULL, FK, UNIQUE(order_id, product_id)` | `Orders(order_id)` | Parent order | `5001` |
| `product_id` | `INT` | `NOT NULL, FK, UNIQUE(order_id, product_id)` | `Products(product_id)` | Purchased product | `42` |
| `quantity` | `INT` | `NOT NULL, CHECK (> 0)` | — | Units purchased | `1` |
| `unit_price` | `DECIMAL(12,2)` | `NOT NULL, CHECK (> 0)` | — | Historical selling price/unit | `4499.00` |
| `unit_cost` | `DECIMAL(12,2)` | `NOT NULL, CHECK (>= 0)` | — | Historical cost price/unit | `3200.00` |
| `discount_amount` | `DECIMAL(12,2)` | `NOT NULL, DEFAULT 0.00, CHECK (0..qty*unit_price)` | — | Line-item discount (INR) | `0.00` |
| `subtotal` | `DECIMAL(12,2)` | `NOT NULL, CHECK (>= 0)` | — | `(quantity * unit_price) - discount_amount` | `4499.00` |

## 7. `Payments`
Payment attempts and settlement records per order (1:N).

| Column Name | Data Type | Constraints | Relationships | Description | Example Value |
|---|---|---|---|---|---|
| `payment_id` | `INT` | `PK, AUTO_INCREMENT, NOT NULL` | — | Payment attempt ID | `5210` |
| `order_id` | `INT` | `NOT NULL, FK` | `Orders(order_id)` | Associated order | `5001` |
| `payment_date` | `DATETIME` | `NOT NULL` | — | Payment timestamp | `2025-10-18 19:45:00` |
| `payment_method` | `ENUM('UPI','Credit Card','Debit Card','Net Banking','Cash on Delivery','Wallet')` | `NOT NULL` | — | Checkout payment rail | `UPI` |
| `payment_status` | `ENUM('Pending','Paid','Failed','Refunded','Partially Refunded')` | `NOT NULL, DEFAULT 'Pending'` | — | Settlement state | `Paid` |
| `payment_amount` | `DECIMAL(12,2)` | `NOT NULL, CHECK (>= 0)` | — | Transaction amount (INR) | `4399.00` |
| `transaction_reference` | `VARCHAR(100)` | `NOT NULL, UNIQUE` | — | Gateway reference code | `TXN-20251018-005210` |

## 8. `Inventory`
Current real-time warehouse stock per product (`1:1` with `Products`).

| Column Name | Data Type | Constraints | Relationships | Description | Example Value |
|---|---|---|---|---|---|
| `inventory_id` | `INT` | `PK, AUTO_INCREMENT, NOT NULL` | — | Inventory row ID | `42` |
| `product_id` | `INT` | `NOT NULL, UNIQUE, FK` | `Products(product_id)` | 1:1 product link | `42` |
| `quantity_available` | `INT` | `NOT NULL, DEFAULT 0, CHECK (>= 0)` | — | Current sellable units | `38` |
| `reorder_level` | `INT` | `NOT NULL, DEFAULT 15, CHECK (>= 0)` | — | Low-stock alert threshold | `15` |
| `last_restock_date` | `DATE` | `NULL` | — | Most recent restock date | `2025-11-05` |
| `last_updated` | `TIMESTAMP` | `NOT NULL, DEFAULT CURRENT_TIMESTAMP ON UPDATE` | — | Last stock update timestamp | `2025-12-28 16:12:00` |

## 9. `Product_Returns`
Customer return requests, approvals, and refund calculations.

| Column Name | Data Type | Constraints | Relationships | Description | Example Value |
|---|---|---|---|---|---|
| `return_id` | `INT` | `PK, AUTO_INCREMENT, NOT NULL` | — | Return ID | `312` |
| `order_item_id` | `INT` | `NOT NULL, FK` | `Order_Items(order_item_id)` | Returned line item | `14002` |
| `return_date` | `DATETIME` | `NOT NULL` | — | Return submission timestamp | `2025-10-26 11:30:00` |
| `return_reason` | `ENUM('Defective Product','Wrong Item Delivered','Size/Fit Issue','Quality Not as Expected','Damaged in Transit','Changed Mind','Late Delivery')` | `NOT NULL` | — | Customer return reason | `Size/Fit Issue` |
| `quantity_returned` | `INT` | `NOT NULL, CHECK (> 0)` | — | Units returned | `1` |
| `refund_amount` | `DECIMAL(12,2)` | `NOT NULL, CHECK (>= 0)` | — | Refund issued (INR) | `1299.00` |
| `return_status` | `ENUM('Requested','Approved','Rejected','Refunded')` | `NOT NULL, DEFAULT 'Requested'` | — | Workflow state | `Refunded` |

## 10. `Inventory_Transactions`
Immutable stock-movement ledger reconciling `Inventory.quantity_available`.

| Column Name | Data Type | Constraints | Relationships | Description | Example Value |
|---|---|---|---|---|---|
| `transaction_id` | `INT` | `PK, AUTO_INCREMENT, NOT NULL` | — | Ledger entry ID | `18420` |
| `product_id` | `INT` | `NOT NULL, FK` | `Products(product_id)` | Affected product | `42` |
| `transaction_type` | `ENUM('INITIAL_STOCK','PURCHASE_DEDUCTION','ORDER_CANCELLATION','RETURN_RESTOCK','MANUAL_RESTOCK','ADJUSTMENT')` | `NOT NULL` | — | Movement cause | `PURCHASE_DEDUCTION` |
| `quantity_change` | `INT` | `NOT NULL, CHECK (<> 0)` | — | Signed stock delta | `-1` |
| `reference_id` | `INT` | `NULL` | — | `order_id` or `return_id` | `5001` |
| `transaction_date` | `DATETIME` | `NOT NULL, DEFAULT CURRENT_TIMESTAMP` | — | Event timestamp | `2025-10-18 19:42:11` |
| `description` | `VARCHAR(255)` | `NOT NULL` | — | Human-readable audit note | `Stock deducted for Order #5001` |

## 11. `Audit_Logs`
System-level audit trail maintained by database triggers.

| Column Name | Data Type | Constraints | Relationships | Description | Example Value |
|---|---|---|---|---|---|
| `audit_id` | `BIGINT` | `PK, AUTO_INCREMENT, NOT NULL` | — | Audit log ID | `1` |
| `table_name` | `VARCHAR(60)` | `NOT NULL` | — | Source table modified | `Inventory` |
| `record_id` | `INT` | `NOT NULL` | — | Primary key of affected row | `42` |
| `action_type` | `ENUM('INSERT','UPDATE','DELETE','STATUS_CHANGE','PRICE_CHANGE','STOCK_ALERT')` | `NOT NULL` | — | Triggered event category | `STOCK_ALERT` |
| `old_value` | `VARCHAR(500)` | `NULL` | — | Prior value snapshot | `reorder_level=15` |
| `new_value` | `VARCHAR(500)` | `NULL` | — | New value snapshot | `quantity_available=12` |
| `changed_by` | `VARCHAR(100)` | `NOT NULL, DEFAULT 'SYSTEM'` | — | Database user / actor | `root@localhost` |
| `changed_at` | `TIMESTAMP` | `NOT NULL, DEFAULT CURRENT_TIMESTAMP` | — | Audit timestamp | `2025-12-28 16:12:00` |
