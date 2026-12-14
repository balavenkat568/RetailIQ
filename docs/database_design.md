# RetailIQ – Database Design & Normalization

## 1. Design Philosophy
`retailiq_db` uses **MySQL 8.0** with the **InnoDB** storage engine (supporting ACID transactions, foreign keys, and row-level locking) and **`utf8mb4` (`utf8mb4_0900_ai_ci`)** encoding.

## 2. Table Relationships & Cardinality
| Parent Table | Child Table | Cardinality | Relationship Meaning |
|---|---|---|---|
| `Categories` | `Products` | `1 : N` | Each category classifies many products (`RESTRICT` delete). |
| `Suppliers` | `Products` | `1 : N` | Each supplier supplies many products (`RESTRICT` delete). |
| `Products` | `Inventory` | `1 : 1` | Exactly one inventory record per product (`UNIQUE product_id`). |
| `Products` | `Inventory_Transactions` | `1 : N` | Every stock change appends an immutable ledger entry. |
| `Customers` | `Orders` | `1 : N` | A customer can place zero, one, or many orders. |
| `Orders` | `Order_Items` | `1 : N` | An order contains one or more line items (`CASCADE` delete). |
| `Products` | `Order_Items` | `1 : N` | Resolves **M:N** between `Orders` and `Products` via `Order_Items`. |
| `Orders` | `Payments` | `1 : N` | An order can have multiple payment attempts (e.g., Failed retry then Paid). |
| `Order_Items` | `Product_Returns` | `1 : N` | An order line can have one or more partial return records (capped at `quantity`). |
| *(Any)* | `Audit_Logs` | Logical | Stores price changes, order/return status transitions, and low-stock alerts. |

## 3. Normalization Walkthrough (1NF → 2NF → 3NF)

### First Normal Form (1NF)
- **Rule:** Atomic column values, no repeating groups, and a defined Primary Key per table.
- **RetailIQ Example:** Instead of storing comma-separated `product_ids` or `quantities` inside `Orders`, each purchased SKU is stored as an atomic row in `Order_Items` with `order_item_id` as Primary Key.

### Second Normal Form (2NF)
- **Rule:** Every non-key attribute must depend on the entire Primary Key (no partial dependencies).
- **RetailIQ Example:** In `Order_Items`, `quantity`, `unit_price`, `unit_cost`, `discount_amount`, and `subtotal` depend on the specific `(order_id, product_id)` line item (`order_item_id`). Order-level fields like `shipping_address`, `shipping_cost`, and `order_date` depend only on `order_id`, so they live in `Orders` rather than `Order_Items`. Product metadata (`product_name`, `sku`, `category_id`) depends only on `product_id`, so it lives in `Products`.

### Third Normal Form (3NF)
- **Rule:** No transitive dependencies (non-key attributes must depend only on the Primary Key, not on another non-key attribute).
- **RetailIQ Example:** `Products` stores `category_id` and `supplier_id` rather than repeating `category_name`, `category_description`, `supplier_name`, or `supplier_email` on every product row. Similarly, `Orders` stores `customer_id` rather than duplicating customer `email`, `phone`, or `date_of_birth`.

### Documented & Justified Exceptions to Strict 3NF
1. **Historical Price & Cost Snapshot (`Order_Items.unit_price`, `Order_Items.unit_cost`):**
   - *Why:* Catalog prices in `Products` change over time. Copying `unit_price` and `unit_cost` into `Order_Items` at order creation preserves historical revenue and gross margin accuracy.
2. **Materialized Line & Order Totals (`Order_Items.subtotal`, `Orders.total_amount`):**
   - *Why:* Storing `subtotal = (quantity * unit_price) - discount_amount` and `total_amount = SUM(subtotal) + shipping_cost - Orders.discount_amount` provides fast financial auditing and payment reconciliation against `Payments.payment_amount`.
   - *Discount Separation Rule:* `Order_Items.discount_amount` stores item-level markdowns, whereas `Orders.discount_amount` stores strictly order-level cart coupons—preventing double-counting.
3. **Inline City/State/Country (`Customers`, `Suppliers`, `Orders.shipping_city`):**
   - *Why:* Avoiding a separate `Geo_Locations` lookup table keeps queries simple and readable for analytical reporting, while `Orders.shipping_city` preserves historical delivery destination even if a customer later relocates.

## 4. Monetary & Inventory Integrity Rules
- All monetary columns use `DECIMAL(10,2)` or `DECIMAL(12,2)` (never floating-point `FLOAT`/`DOUBLE`) to eliminate rounding drift.
- `Inventory.quantity_available >= 0` is enforced simultaneously by `CHECK` constraint, `BEFORE UPDATE` trigger, and `SELECT ... FOR UPDATE` row locks inside `PlaceOrder`.
- Every stock movement writes a matching `Inventory_Transactions` row so `SUM(quantity_change) = Inventory.quantity_available`.
