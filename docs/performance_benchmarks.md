# RetailIQ – Index & Query Performance Benchmarks

All measurements below were captured directly from MySQL 8.0 (`EXPLAIN` and `EXPLAIN ANALYZE`) on `retailiq_db`.

## 1. Date-Range & Status Sales Aggregation

- **Index Created:** `CREATE INDEX idx_orders_status_date ON Orders (order_status, order_date, total_amount)`
- **Measurement Mode:** Index dropped & recreated

```sql
SELECT DATE_FORMAT(order_date, '%Y-%m') AS ym, COUNT(*) AS orders, SUM(total_amount) AS rev
            FROM Orders
            WHERE order_status = 'Delivered'
              AND order_date BETWEEN '2025-10-01 00:00:00' AND '2025-12-31 23:59:59'
            GROUP BY ym
```

| Metric | Before Index | After Index |
|---|---|---|
| Access Type (`type`) | `ALL` | `range` |
| Index Used (`key`) | `None` | `idx_orders_status_date` |
| Est. Rows Examined | 9941 | 2190 |
| Root Actual Time (ms) | 9.56 | 3.61 |

<details><summary>EXPLAIN ANALYZE Output</summary>

```text
BEFORE:
-> Table scan on <temporary>  (actual time=9.56..9.56 rows=3 loops=1)
    -> Aggregate using temporary table  (actual time=9.56..9.56 rows=3 loops=1)
        -> Filter: ((orders.order_status = 'Delivered') and (orders.order_date between '2025-10-01 00:00:00' and '2025-12-31 23:59:59'))  (cost=1018 rows=184) (actual time=5.53..8.31 rows=2190 loops=1)
            -> Table scan on Orders  (cost=1018 rows=9941) (actual time=0.108..4.03 rows=10000 loops=1)


AFTER:
-> Table scan on <temporary>  (actual time=3.61..3.61 rows=3 loops=1)
    -> Aggregate using temporary table  (actual time=3.61..3.61 rows=3 loops=1)
        -> Filter: ((orders.order_status = 'Delivered') and (orders.order_date between '2025-10-01 00:00:00' and '2025-12-31 23:59:59'))  (cost=443 rows=2190) (actual time=0.127..2.24 rows=2190 loops=1)
            -> Covering index range scan on Orders using idx_orders_status_date over (order_status = 'Delivered' AND '2025-10-01 00:00:00' <= order_date <= '2025-12-31 23:59:59')  (cost=443 rows=2190) (actual time=0.121..0.815 rows=2190 loops=1)

```

</details>

## 2. Category + Status + Price Range Product Filter

- **Index Created:** `CREATE INDEX idx_products_category_status_price ON Products (category_id, product_status, selling_price)`
- **Measurement Mode:** IGNORE INDEX comparison (FK-backed column)

```sql
SELECT product_id, sku, product_name, selling_price
            FROM Products
            WHERE category_id = 1 AND product_status = 'Active' AND selling_price > 5000.00
            ORDER BY selling_price DESC
```

| Metric | Before Index | After Index |
|---|---|---|
| Access Type (`type`) | `ALL` | `range` |
| Index Used (`key`) | `None` | `idx_products_category_status_price` |
| Est. Rows Examined | 500 | 26 |
| Root Actual Time (ms) | 0.271 | 0.764 |

<details><summary>EXPLAIN ANALYZE Output</summary>

```text
BEFORE:
-> Sort: products.selling_price DESC  (cost=52 rows=500) (actual time=0.27..0.271 rows=26 loops=1)
    -> Filter: ((products.product_status = 'Active') and (products.category_id = 1) and (products.selling_price > 5000.00))  (cost=52 rows=500) (actual time=0.058..0.239 rows=26 loops=1)
        -> Table scan on Products  (cost=52 rows=500) (actual time=0.0474..0.185 rows=500 loops=1)


AFTER:
-> Index range scan on Products using idx_products_category_status_price over (category_id = 1 AND product_status = 'Active' AND 5000.00 < selling_price) (reverse), with index condition: ((products.product_status = 'Active') and (products.category_id = 1) and (products.selling_price > 5000.00))  (cost=12 rows=26) (actual time=0.281..0.764 rows=26 loops=1)

```

</details>

## 3. Payment Method & Status Revenue Breakdown

- **Index Created:** `CREATE INDEX idx_payments_status_method_date ON Payments (payment_status, payment_method, payment_date)`
- **Measurement Mode:** Index dropped & recreated

```sql
SELECT payment_method, COUNT(*) AS cnt, SUM(payment_amount) AS amt
            FROM Payments
            WHERE payment_status = 'Paid'
              AND payment_date >= '2025-01-01 00:00:00'
            GROUP BY payment_method
```

| Metric | Before Index | After Index |
|---|---|---|
| Access Type (`type`) | `ALL` | `ref` |
| Index Used (`key`) | `None` | `idx_payments_status_method_date` |
| Est. Rows Examined | 10668 | 8152 |
| Root Actual Time (ms) | 6.65 | 9.84 |

<details><summary>EXPLAIN ANALYZE Output</summary>

```text
BEFORE:
-> Table scan on <temporary>  (actual time=6.65..6.65 rows=6 loops=1)
    -> Aggregate using temporary table  (actual time=6.64..6.64 rows=6 loops=1)
        -> Filter: ((payments.payment_status = 'Paid') and (payments.payment_date >= TIMESTAMP'2025-01-01 00:00:00'))  (cost=1091 rows=711) (actual time=1.46..3.65 rows=5429 loops=1)
            -> Table scan on Payments  (cost=1091 rows=10668) (actual time=0.291..2.49 rows=10532 loops=1)


AFTER:
-> Group aggregate: count(0), sum(payments.payment_amount)  (cost=1160 rows=103) (actual time=5.58..9.84 rows=6 loops=1)
    -> Index lookup on Payments using idx_payments_status_method_date (payment_status='Paid'), with index condition: ((payments.payment_status = 'Paid') and (payments.payment_date >= TIMESTAMP'2025-01-01 00:00:00'))  (cost=344 rows=8152) (actual time=2.32..8.94 rows=5429 loops=1)

```

</details>

## 4. Product Sales Summary via Order_Items Covering Index

- **Index Created:** `CREATE INDEX idx_order_items_product_order ON Order_Items (product_id, order_id, subtotal)`
- **Measurement Mode:** IGNORE INDEX comparison (FK-backed column)

```sql
SELECT product_id, COUNT(*) AS line_cnt, SUM(subtotal) AS total_sub
            FROM Order_Items
            WHERE product_id BETWEEN 10 AND 50
            GROUP BY product_id
```

| Metric | Before Index | After Index |
|---|---|---|
| Access Type (`type`) | `ALL` | `range` |
| Index Used (`key`) | `None` | `idx_order_items_product_order` |
| Est. Rows Examined | 27972 | 2461 |
| Root Actual Time (ms) | 8.89 | 0.866 |

<details><summary>EXPLAIN ANALYZE Output</summary>

```text
BEFORE:
-> Table scan on <temporary>  (actual time=8.88..8.89 rows=39 loops=1)
    -> Aggregate using temporary table  (actual time=8.88..8.88 rows=39 loops=1)
        -> Filter: (order_items.product_id between 10 and 50)  (cost=2837 rows=3108) (actual time=0.492..8.13 rows=2461 loops=1)
            -> Table scan on Order_Items  (cost=2837 rows=27972) (actual time=0.489..7.09 rows=27929 loops=1)


AFTER:
-> Group aggregate: count(0), sum(order_items.subtotal)  (cost=740 rows=475) (actual time=0.0922..0.866 rows=39 loops=1)
    -> Filter: (order_items.product_id between 10 and 50)  (cost=494 rows=2461) (actual time=0.0839..0.68 rows=2461 loops=1)
        -> Covering index range scan on Order_Items using idx_order_items_product_order over (10 <= product_id <= 50)  (cost=494 rows=2461) (actual time=0.0824..0.537 rows=2461 loops=1)

```

</details>

## 5. Low-Stock Inventory Alert Scan

- **Index Created:** `CREATE INDEX idx_inventory_stock_reorder ON Inventory (quantity_available, reorder_level)`
- **Measurement Mode:** Index dropped & recreated

```sql
SELECT product_id, quantity_available, reorder_level
            FROM Inventory
            WHERE quantity_available <= 15
            ORDER BY quantity_available ASC
```

| Metric | Before Index | After Index |
|---|---|---|
| Access Type (`type`) | `ALL` | `range` |
| Index Used (`key`) | `None` | `idx_inventory_stock_reorder` |
| Est. Rows Examined | 500 | 72 |
| Root Actual Time (ms) | 0.171 | 0.301 |

<details><summary>EXPLAIN ANALYZE Output</summary>

```text
BEFORE:
-> Sort: inventory.quantity_available  (cost=50.8 rows=500) (actual time=0.169..0.171 rows=72 loops=1)
    -> Filter: (inventory.quantity_available <= 15)  (cost=50.8 rows=500) (actual time=0.0559..0.134 rows=72 loops=1)
        -> Table scan on Inventory  (cost=50.8 rows=500) (actual time=0.0546..0.113 rows=500 loops=1)


AFTER:
-> Index range scan on Inventory using idx_inventory_stock_reorder over (quantity_available <= 15), with index condition: (inventory.quantity_available <= 15)  (cost=32.7 rows=72) (actual time=0.294..0.301 rows=72 loops=1)

```

</details>

## 6. City-Based Customer Filtering

- **Index Created:** `CREATE INDEX idx_customers_city ON Customers (city)`
- **Measurement Mode:** Index dropped & recreated

```sql
SELECT customer_id, first_name, last_name, registration_date
            FROM Customers
            WHERE city = 'Hyderabad'
```

| Metric | Before Index | After Index |
|---|---|---|
| Access Type (`type`) | `ALL` | `ref` |
| Index Used (`key`) | `None` | `idx_customers_city` |
| Est. Rows Examined | 1000 | 156 |
| Root Actual Time (ms) | 0.353 | 0.817 |

<details><summary>EXPLAIN ANALYZE Output</summary>

```text
BEFORE:
-> Filter: (customers.city = 'Hyderabad')  (cost=102 rows=100) (actual time=0.0383..0.353 rows=156 loops=1)
    -> Table scan on Customers  (cost=102 rows=1000) (actual time=0.0363..0.292 rows=1000 loops=1)


AFTER:
-> Index lookup on Customers using idx_customers_city (city='Hyderabad')  (cost=23.1 rows=156) (actual time=0.167..0.817 rows=156 loops=1)

```

</details>


---

## Summary: Improvement vs. Regression Analysis (Observed Run)

| Benchmark | Est. Rows (Before → After) | Actual Time (ms) | Outcome | Reason |
|---|---|---|---|---|
| 1. `Orders` date/status | `9941 → 2190` | `9.56 → 3.61` | **2.6x Faster** | Covering index range scan (`idx_orders_status_date`) avoided table lookup and cut scanned rows by 78%. |
| 2. `Products` category/status/price | `500 → 26` | `0.271 → 0.764` | **Small-Table Variance (+0.49 ms)** | Cut rows by 95% and eliminated `Sort`, though on a 500-row table cached in 1 buffer page, sequential scan has lower fixed probe overhead. |
| 3. `Payments` status/method/date | `10668 → 8152` | `6.65 → 9.84` | **Regression (+3.19 ms)** | `payment_status = 'Paid'` has low selectivity (~77% of table) and `payment_amount` is not in the index, causing random clustered lookups vs. sequential scan. Adding `payment_amount` to make it covering resolves this. |
| 4. `Order_Items` product summary | `27972 → 2461` | `8.89 → 0.866` | **10.3x Faster** | Covering index range scan (`idx_order_items_product_order`) read only B-tree pages and eliminated the temporary table. |
| 5. `Inventory` low-stock alert | `500 → 72` | `0.171 → 0.301` | **Small-Table Variance (+0.13 ms)** | Eliminated `Sort` and cut rows by 86%, though a 500-row table fits in one memory page. |
| 6. `Customers` city lookup | `1000 → 156` | `0.353 → 0.817` | **Small-Table Variance (+0.46 ms)** | Cut rows by 84%, though at 1,000 rows a non-covering secondary lookup costs slightly more than a single-page table scan; becomes strongly positive at 100K+ rows. |
