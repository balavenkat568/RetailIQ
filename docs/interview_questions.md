# RetailIQ – SQL & Project Interview Preparation Guide

This guide prepares you for SQL Developer, Data Analyst, and Entry-Level Database Developer interviews using **RetailIQ (`retailiq_db`)** examples in clear, straightforward English.

---

## Part 1: 20 Beginner SQL Questions & Answers

1. **What is SQL and what are its main sub-languages?**
   SQL (Structured Query Language) communicates with relational databases. Its sub-languages are **DDL** (`CREATE`, `ALTER`, `DROP`), **DML** (`SELECT`, `INSERT`, `UPDATE`, `DELETE`), **DCL** (`GRANT`, `REVOKE`), and **TCL** (`START TRANSACTION`, `COMMIT`, `ROLLBACK`).
2. **What is a Primary Key?**
   A column (or combination of columns) that uniquely identifies every row in a table and cannot be `NULL`. Example: `customer_id` in `Customers`.
3. **What is a Foreign Key?**
   A column in a child table referencing a Primary/Unique Key in a parent table to enforce referential integrity. Example: `Orders.customer_id` references `Customers.customer_id`.
4. **What is the difference between `WHERE` and `HAVING`?**
   `WHERE` filters individual rows **before** grouping; `HAVING` filters aggregated groups **after** `GROUP BY`. In RetailIQ, `WHERE order_status = 'Delivered'` filters rows, whereas `HAVING COUNT(order_id) >= 2` filters repeat customers.
5. **What is the difference between `CHAR` and `VARCHAR`?**
   `CHAR(n)` is fixed-length (padded with spaces); `VARCHAR(n)` is variable-length, storing only actual characters plus length bytes. RetailIQ uses `VARCHAR(150)` for emails so short emails do not waste space.
6. **Why did RetailIQ use `DECIMAL(12,2)` instead of `FLOAT` or `DOUBLE` for prices?**
   `FLOAT` and `DOUBLE` are binary floating-point types that introduce tiny rounding inaccuracies (e.g., `0.1 + 0.2 != 0.3`). `DECIMAL(12,2)` stores exact base-10 currency values for INR accounting.
7. **What is the difference between `DELETE`, `TRUNCATE`, and `DROP`?**
   `DELETE` removes specific rows (`WHERE`), fires triggers, and can be rolled back. `TRUNCATE` removes all rows quickly by resetting pages (minimal logging). `DROP` removes the entire table structure and data.
8. **What does `DISTINCT` do?**
   Removes duplicate rows from a result set. Example: `SELECT DISTINCT city FROM Customers;` lists unique Indian cities served.
9. **What is `NULL`, and how do you test for it?**
   `NULL` represents a missing or unknown value (not zero or empty string). You must test it with `IS NULL` or `IS NOT NULL` (e.g., `WHERE delivery_date IS NULL`), never `= NULL`.
10. **What does `COALESCE()` do?**
    Returns the first non-NULL expression in a list. Example: `COALESCE(SUM(refund_amount), 0.00)` turns missing return totals into `0.00`.
11. **What is the difference between `IN` and `BETWEEN`?**
    `IN` checks membership against a discrete list (`order_status IN ('Confirmed','Shipped','Delivered')`), whereas `BETWEEN` checks an inclusive continuous range (`selling_price BETWEEN 1000 AND 5000`).
12. **How does `LIKE` pattern matching work?**
    `%` matches zero or more characters; `_` matches a single character. Example: `email LIKE '%@gmail.com'`.
13. **What is `AUTO_INCREMENT`?**
    Automatically generates sequential integer Primary Key values on `INSERT` (`customer_id`, `order_id`, etc.).
14. **What is a `UNIQUE` constraint vs. a `PRIMARY KEY`?**
    Both prevent duplicate values, but a table can have only **one** Primary Key (never `NULL`), while it can have **multiple** `UNIQUE` constraints (e.g., `Customers.email` and `Customers.phone`).
15. **What is a `CHECK` constraint?**
    Enforces a Boolean rule on column values at write time (supported and enforced in MySQL 8.0.16+). Example: `CHECK (quantity_available >= 0)` prevents negative inventory.
16. **How do `COUNT(*)` and `COUNT(column)` differ?**
    `COUNT(*)` counts all rows including `NULL`s; `COUNT(column)` counts only non-`NULL` values in that column (e.g., `COUNT(delivery_date)` excludes undelivered orders).
17. **What does `ORDER BY` with `LIMIT` do?**
    `ORDER BY` sorts the output (`ASC` or `DESC`), and `LIMIT` caps the number of returned rows—used in Top-10 product and customer queries.
18. **What is a `CASE` expression?**
    Conditional `IF/THEN/ELSE` logic inside SQL. RetailIQ uses `CASE` to classify customers into `High Value`, `Medium Value`, and `Low Value` tiers.
19. **What is `UNION` vs. `UNION ALL`?**
    `UNION` combines query results and removes duplicates (extra sort cost); `UNION ALL` keeps all rows as-is and is faster when streams are already distinct.
20. **What is the logical execution order of a SQL `SELECT` query?**
    `FROM` / `JOIN` → `WHERE` → `GROUP BY` → `HAVING` → `SELECT` → `DISTINCT` → `ORDER BY` → `LIMIT`. Knowing this explains why column aliases defined in `SELECT` cannot be used in `WHERE`.

---

## Part 2: 20 Intermediate SQL Questions & Answers

1. **Explain `INNER JOIN`, `LEFT JOIN`, and `RIGHT JOIN`.**
   `INNER JOIN` returns matching rows in both tables. `LEFT JOIN` returns all left-table rows plus matching right rows (`NULL` when unmatched)—used to include customers with zero orders. `RIGHT JOIN` keeps all right-table rows.
2. **How do you simulate `FULL OUTER JOIN` in MySQL?**
   MySQL lacks native `FULL OUTER JOIN`, so you combine a `LEFT JOIN` and a `RIGHT JOIN` using `UNION` (demonstrated in `queries/02_intermediate_queries.sql`).
3. **What is a `SELF JOIN`, and where did you use it?**
   Joining a table to itself. Query 67 self-joins `Order_Items` (`a.order_id = b.order_id AND a.product_id < b.product_id`) to discover frequently co-purchased product pairs without duplicate mirror pairs.
4. **What is a `CROSS JOIN`?**
   Produces the Cartesian product of two tables. RetailIQ uses it to build a complete `(City × Payment_Method)` coverage matrix and a `(Year × Product)` inventory balance matrix.
5. **What is a Subquery vs. a Correlated Subquery?**
   A regular subquery runs once independently; a correlated subquery references a column from the outer query and runs per outer row (e.g., finding products priced above their own category's average).
6. **Why is `EXISTS` often preferred over `IN` for large child tables?**
   `EXISTS` stops scanning as soon as the first matching row is found (short-circuit semi-join) and handles `NULL`s safely, whereas `NOT IN` silently returns zero rows if the subquery contains any `NULL`.
7. **What is a View, and why use `vw_*` views in RetailIQ?**
   A View is a saved virtual table defined by a `SELECT` query. RetailIQ's 12 views encapsulate complex revenue/refund/1:N-safe joins so analysts and Power BI consume consistent metrics without rewriting joins.
8. **How do you prevent duplicate revenue when joining `Orders` to `Payments` or `Product_Returns`?**
   Never join a 1:N child table directly into a revenue `SUM()`! Instead, filter payments with `EXISTS (...)` or pre-aggregate `Product_Returns` per `order_item_id` inside a CTE/subquery first.
9. **What is `NULLIF()` and why is it critical in KPI queries?**
   `NULLIF(expr, 0)` returns `NULL` when the denominator is `0`, preventing division-by-zero crashes in margin %, return rate %, and MoM growth formulas.
10. **How do `DATEDIFF()` and `TIMESTAMPDIFF()` differ?**
    `DATEDIFF(d1, d2)` returns the difference in **days**; `TIMESTAMPDIFF(unit, d1, d2)` supports `YEAR`, `QUARTER`, `MONTH`, `DAY`, `HOUR`, etc. (used for customer age and quarterly cohorts).
11. **What does `GROUP BY ... WITH ROLLUP` do?**
    Automatically appends summary subtotal/grand-total rows at the end of grouped results (used in Query 18 AOV and Query 43 total inventory value).
12. **What is the difference between `ON UPDATE CASCADE` and `ON DELETE RESTRICT`?**
    `ON UPDATE CASCADE` propagates primary key updates to child rows; `ON DELETE RESTRICT` blocks deleting a parent (e.g., `Categories` or `Customers`) if child `Products` or `Orders` exist.
13. **What is `InnoDB` vs. `MyISAM`?**
    `InnoDB` supports ACID transactions, row-level locking, crash recovery, and Foreign Keys; `MyISAM` lacks transactions and foreign keys and uses table-level locking. RetailIQ uses `InnoDB` exclusively.
14. **Why use `utf8mb4` instead of `utf8` (utf8mb3) in MySQL?**
    MySQL's legacy `utf8` only supports 3-byte BMP characters. `utf8mb4` is full 4-byte UTF-8, supporting international characters, Rupee symbol (`₹`), and emojis cleanly.
15. **How do you find records in Table A that do not exist in Table B?**
    Use `NOT EXISTS` (Query 27: customers who never ordered; Query 40: products never sold) or `LEFT JOIN ... WHERE b.id IS NULL`.
16. **What is `STR_TO_DATE()` vs. `DATE_FORMAT()`?**
    `DATE_FORMAT(date, fmt)` formats a date into a string (`'Oct 2025'`); `STR_TO_DATE(str, fmt)` parses a string back into a MySQL `DATE`.
17. **What is a composite index, and why does column order matter?**
    An index across multiple columns, e.g., `(order_status, order_date, total_amount)`. Because of the **leftmost prefix rule**, MySQL uses it for queries filtering on `order_status` or `(order_status, order_date)`, and can even satisfy `total_amount` as a covering index.
18. **What is `LAST_INSERT_ID()`?**
    Returns the `AUTO_INCREMENT` ID generated by the most recent `INSERT` in the **current connection**, making it safe under concurrent users.
19. **What is `SIGNAL SQLSTATE '45000'`?**
    Raises a custom user-defined error message inside stored procedures and triggers to abort invalid transactions cleanly.
20. **How does `GREATEST()` / `LEAST()` help in SQL calculations?**
    `GREATEST(0.00, expr)` floors net spend or profit calculations safely; `LEAST()` caps values at an upper bound.

---

## Part 3: 20 Advanced SQL Questions & Answers

1. **What is a CTE (`WITH`) and how does it improve SQL code?**
   A Common Table Expression creates a named temporary result set scoped to one statement, making multi-stage logic (e.g., RFM scoring or cohort retention) modular and readable without nested subqueries.
2. **What is a Recursive CTE and how did you use it?**
   A CTE with an anchor query and a recursive `UNION ALL` member. RetailIQ uses `WITH RECURSIVE` to build continuous calendar month and day spines so zero-sale periods still appear in MoM growth (Query 21) and 7-day moving averages (Query 65).
3. **Explain `ROW_NUMBER()`, `RANK()`, and `DENSE_RANK()` with a tie example.**
   Suppose two products tie at ₹50,000 and the next is ₹40,000:
   - `ROW_NUMBER()`: `1, 2, 3` (arbitrary tie-break)
   - `RANK()`: `1, 1, 3` (skips 2)
   - `DENSE_RANK()`: `1, 1, 2` (no gaps—ideal for Query 17 "second-highest-selling product").
4. **How do `LAG()` and `LEAD()` work?**
   `LAG(col, 1) OVER (ORDER BY ...)` peeks at the previous row's value (used for MoM and YoY growth); `LEAD()` peeks at the next row without expensive self-joins.
5. **What does `NTILE(n)` do?**
   Divides ordered rows into `n` roughly equal buckets. RetailIQ uses `NTILE(5)` for 1–5 RFM scores (Query 35), `NTILE(4)` for slow-moving quartiles (Query 41), and `NTILE(10)` for top-decile fast movers (Query 42).
6. **Explain `ROWS BETWEEN 6 PRECEDING AND CURRENT ROW`.**
   A window frame clause that averages the current day plus the preceding 6 days—used in Query 65 to compute a 7-day moving average of daily revenue.
7. **What is a Covering Index?**
   An index containing every column required by a query (`SELECT`, `WHERE`, `GROUP BY`). MySQL reads only the B-tree index (`Extra: Using index`) without touching the main table pages.
8. **What is the difference between `EXPLAIN` and `EXPLAIN ANALYZE`?**
   `EXPLAIN` displays the optimizer's **estimated** plan (`type`, `key`, `rows`). `EXPLAIN ANALYZE` (MySQL 8.0.18+) actually executes the query and prints real `actual time` and actual row counts at every iterator node.
9. **What are the ACID properties of a transaction?**
   - **Atomicity:** All steps succeed or all roll back (`PlaceOrder` creates `Orders`, `Order_Items`, `Payments`, and updates `Inventory` together).
   - **Consistency:** `CHECK` and `FK` constraints remain valid before and after.
   - **Isolation:** Row locks (`SELECT ... FOR UPDATE`) prevent concurrent buyers from reading stale stock.
   - **Durability:** Once `COMMIT` finishes, InnoDB redo logs persist changes across crashes.
10. **How does `SELECT ... FOR UPDATE` prevent overselling?**
    Acquires an exclusive row lock (`X` lock) on the `Inventory` row inside a transaction. Concurrent transactions attempting to lock the same `product_id` wait until the first transaction commits or rolls back, then read the updated `quantity_available`.
11. **What is a `SAVEPOINT`?**
    A named checkpoint inside a transaction (`SAVEPOINT sp_before_order_items`) allowing partial rollback (`ROLLBACK TO sp_before_order_items`) without discarding earlier work.
12. **How do you prevent triggers and stored procedures from double-counting inventory?**
    Separate responsibilities cleanly: triggers on `Order_Items` (`AFTER INSERT`) and `Orders` (`AFTER UPDATE`) own all purchase deductions and cancellation restorations, while `PlaceOrder` and `CancelOrder` never manually duplicate those `UPDATE Inventory` statements—plus idempotency checks (`NOT EXISTS` in `Inventory_Transactions`) and `@DISABLE_RETAILIQ_TRIGGERS = 1` during bulk seed loading.
13. **What is a Stored Procedure vs. a Stored Function?**
    Stored Procedures (`CALL PlaceOrder(...)`) can perform DML, manage transactions (`START TRANSACTION`/`COMMIT`), and return result sets or `OUT` parameters. Stored Functions (`CalculateProfitMargin(...)`) return a single scalar value and can be called directly inside `SELECT` and `WHERE` clauses.
14. **Why shouldn't you wrap indexed columns in functions inside `WHERE`?**
    Writing `WHERE YEAR(order_date) = 2025` prevents MySQL from using an index on `order_date` (non-SARGable predicate). Instead, write `WHERE order_date >= '2025-01-01' AND order_date < '2026-01-01'` (SARGable range scan).
15. **What is SARGability?**
    "Search ARGument-able"—writing predicates so the query optimizer can perform B-tree index seeks rather than scanning every row.
16. **How do you perform Pareto (80/20) analysis in SQL?**
    Sort entities descending by revenue, compute `SUM(rev) OVER (ORDER BY rev DESC)` divided by `SUM(rev) OVER ()`, and check the cumulative share at 20% of customers (Query 70).
17. **How do you perform ABC Inventory Classification?**
    Rank SKUs by revenue descending, compute cumulative revenue %, and assign Class A (top 70%), Class B (70–90%), and Class C (remaining 10%) (Query 68).
18. **How did you calculate historical Inventory Turnover without relying only on current stock?**
    Query 44 reconstructs opening and closing balances for 2023, 2024, and 2025 by summing `Inventory_Transactions.quantity_change` up to each year boundary, then computes `COGS / Average Inventory Value`.
19. **What causes a Deadlock in MySQL and how do you minimize it?**
    Two transactions locking rows in opposite orders. Keep transactions short, lock rows in a consistent order (e.g., ascending `product_id`), and index `WHERE` columns so InnoDB locks only needed rows rather than scanning whole tables.
20. **What is Normalization (1NF to 3NF) vs. Denormalization?**
    Normalization removes redundancy and update anomalies; controlled denormalization (like preserving `Order_Items.unit_price` and `Orders.total_amount`) protects historical accuracy and speeds up analytical reads.

---

## Part 4: 15 Project-Specific Interview Questions & Answers

1. **Why did you choose MySQL 8.0 for RetailIQ?**
   MySQL 8.0+ enforces `CHECK` constraints, supports modern analytical SQL (`WITH RECURSIVE`, `DENSE_RANK`, `LAG`, `NTILE`, window frames), provides `EXPLAIN ANALYZE`, and uses `InnoDB` for ACID row-level locking—while remaining the most widely used open-source RDBMS for entry-level roles.
2. **Why did you normalize the database to 3NF?**
   To eliminate data anomalies: updating a supplier's phone number or category description happens in one row rather than thousands of product or order rows, while keeping storage clean and referential integrity strict.
3. **Why is `Order_Items` a separate table instead of storing products inside `Orders`?**
   Orders and Products have a **Many-to-Many (M:N)** relationship—one order can contain multiple products, and one product appears in many orders. `Order_Items` resolves M:N cleanly and snapshots historical `unit_price`, `unit_cost`, and line `discount_amount`.
4. **How does inventory automation work in RetailIQ?**
   Every `Order_Items` insert triggers `BEFORE/AFTER INSERT` checks that lock the `Inventory` row, reject insufficient stock, deduct stock once, and append a `PURCHASE_DEDUCTION` row to `Inventory_Transactions`. Cancelling an order or approving a return triggers automatic single-execution restoration and `Audit_Logs` recording.
5. **How do you prevent overselling under concurrent traffic?**
   `PlaceOrder` opens an InnoDB transaction and executes `SELECT ... FOR UPDATE` on `Inventory`, plus `trg_order_items_before_insert` also locks the row and verifies `quantity_available >= NEW.quantity`. Concurrent buyers serialize safely; tested with 5 simultaneous threads racing for 3 units (3 succeed, 2 fail cleanly, final stock = 0).
6. **How did you prevent duplicate stock deductions or duplicate restorations?**
   First, triggers own stock changes so procedures never duplicate updates. Second, `trg_orders_after_update` and `trg_returns_after_*` check `NOT EXISTS (... Inventory_Transactions ...)` before restoring. Third, `trg_orders_before_update` blocks cancelling an already-cancelled order, and `trg_returns_before_insert` blocks cumulative returns exceeding purchased quantity.
7. **How did you avoid double-counting discounts?**
   `Order_Items.discount_amount` holds item-level markdowns (`subtotal = quantity * unit_price - item_discount`), while `Orders.discount_amount` holds strictly order-level cart coupons (`total_amount = SUM(subtotal) + shipping_cost - order_discount`).
8. **How did you calculate monthly sales growth (`MoM`) and handle missing months?**
   Query 21 uses a `WITH RECURSIVE` monthly calendar spine joined with `vw_monthly_sales` via `LEFT JOIN` and applies `LAG(net_revenue) OVER (ORDER BY month_start)` with `NULLIF(..., 0)` so missing months or month-1 comparisons never break.
9. **How did you calculate realized gross profit accurately?**
   `Gross Profit = (SUM(oi.subtotal) - order_coupon - approved_refunds) - SUM((oi.quantity - returned_qty) * oi.unit_cost)`. When returned goods are refunded and restocked, both revenue and COGS reverse proportionally.
10. **How did you prevent duplicate revenue from 1:N joins?**
    Because an order can have multiple `Payments` rows (e.g., a `Failed` attempt followed by `Paid`), views and queries check settled orders via `EXISTS (SELECT 1 FROM Payments ...)` and pre-aggregate `Product_Returns` per `order_item_id` before joining.
11. **Why do you have both `Inventory` and `Inventory_Transactions`?**
    `Inventory` gives O(1) current stock lookup for checkout, while `Inventory_Transactions` provides an immutable ledger enabling historical balance reconstruction (Query 44) and mathematical audit reconciliation (`SUM(quantity_change) == quantity_available`).
12. **How did you prevent bulk seed loading from double-counting inventory?**
    The dataset generator writes reconciled `Inventory` and `Inventory_Transactions`, and `05_insert_data.sql` sets `@DISABLE_RETAILIQ_TRIGGERS = 1` (plus `setup_database.py` loads data before enabling triggers).
13. **What challenges did you face while building RetailIQ, and how did you solve them?**
    Three key engineering challenges came up: (1) preventing double-counting when bulk-loading 27,929 `Order_Items` alongside triggers—solved by executing seed inserts before trigger creation and adding a `@DISABLE_RETAILIQ_TRIGGERS` session guard; (2) avoiding 1:N join revenue inflation when orders have failed payment retries or partial returns—solved by checking settled payments with `EXISTS` and pre-aggregating returns per `order_item_id`; and (3) aligning `vw_sales_dashboard` with `vw_yearly_sales` for unpaid COD orders and handling `NULL` days-remaining sort order in Query 45.
14. **How did indexing improve query performance?**
    Composite indexes aligned with query filter/group patterns (e.g., `(order_status, order_date, total_amount)` and `(product_id, order_id, subtotal)`) shift MySQL from full table scans (`type = ALL`) to range or covering index scans—verified via `EXPLAIN ANALYZE` in `docs/performance_benchmarks.md`.
15. **How would you scale RetailIQ for 100 million orders?**
    Range-partition `Orders` and `Inventory_Transactions` by year/month, add read replicas for analytical `vw_*` and Power BI workloads, materialize daily summary tables via scheduled ETL, archive cold `Audit_Logs`, and move high-frequency inventory reservation counters to Redis + async DB persistence.

---

## Part 5: Ready-to-Use Pitches & Resume Assets

*(All quantitative metrics in this section are strictly cross-checked against live `retailiq_db` validation results.)*

### 30-Second Project Explanation
"I built **RetailIQ**, an end-to-end MySQL 8.0 sales, inventory, and customer analytics system modeling 3 complete years (`2023–2025`) of Indian e-commerce operations across `10,000` orders (`₹152.76M` net revenue, `₹23.87M` gross profit). It features an 11-table 3NF schema, row-level locking (`SELECT ... FOR UPDATE`) and triggers to prevent overselling, 13 stored procedures, 12 views, 70 analytics queries, Power BI exports, and 20 automated `pytest` tests—all verified against live MySQL 8.0."

### 1-Minute Project Explanation
"RetailIQ is a portfolio-grade SQL engineering and analytics project built on MySQL 8.0 (`retailiq_db`). On the transactional side, I designed an 11-table 3NF database with strict CHECK and Foreign Key constraints, stored procedures using `START TRANSACTION` and `SELECT ... FOR UPDATE` to prevent concurrent overselling, and 9 triggers that deduct stock on purchase and restore stock once on cancellation or approved return—reconciled against `31,820` `Inventory_Transactions` rows with zero variance. On the analytics side, I generated a deterministic 3-year Indian e-commerce dataset (`1,000` customers, `500` products, `10,000` orders, `27,929` line items, `848` returns) and executed 70 business queries using recursive calendar spines, `DENSE_RANK()`, `LAG()`, and `NTILE()`, plus `EXPLAIN ANALYZE` benchmarks (up to `10.3x` faster on covering index scans) and 10 Power BI-ready exports."

### 2-Minute Technical Project Explanation
"RetailIQ solves two real-world e-commerce engineering problems: maintaining strict transactional inventory consistency while delivering accurate, non-duplicated financial analytics. First, the schema normalizes 11 tables in 3NF—with deliberate historical price/cost snapshotting in `Order_Items` and separated item vs. order coupon discounts so discounts are never double-counted. Second, inventory updates are driven by `BEFORE/AFTER` triggers guarded against negative stock, duplicate cancellations, and duplicate returns, paired with `PlaceOrder` using `SELECT ... FOR UPDATE` and `SAVEPOINT` for concurrency safety—verified with 5 parallel threads racing for 3 units (3 succeeded, 2 rejected, final stock = `0`). Third, to prevent 1:N join revenue inflation from payment retries or partial returns, all 12 SQL views check settled payments via `EXISTS` and pre-aggregate returns before joining, achieving exact revenue reconciliation (`₹152,758,397.92`). Finally, I validated all 104 SQL statements, 20 `pytest` integration tests, and 6 `EXPLAIN ANALYZE` index benchmarks against live MySQL 8.0.43 and exported 10 datasets for a 4-page Power BI dashboard."

### Resume-Ready Project Description
**RetailIQ – Sales, Inventory & Customer Analytics System** | *MySQL 8.0, Python, Faker, Power BI*
Designed and verified a 3NF relational e-commerce database (`retailiq_db`) with ACID inventory automation, 70 business analytics queries across `10,000` orders (`₹152.76M` net revenue), `EXPLAIN ANALYZE` index tuning, automated concurrency testing (`20/20` pytest passing), and 10 Power BI reporting exports.

### Three Strong Resume Bullet Points
- Architected an 11-table 3NF MySQL 8.0 database (`retailiq_db`) with 13 stored procedures, 5 functions, and 9 triggers using `SELECT ... FOR UPDATE` row locking and idempotent `Inventory_Transactions` ledger reconciliation across `31,820` movements with zero stock variance.
- Authored and verified 70 analytical SQL queries and 12 reporting views using recursive CTEs, `DENSE_RANK()`, `LAG()`, and `NTILE()` across `10,000` orders (`27,929` line items, `₹152.76M` net revenue, `15.62%` gross margin), capturing MoM/YoY growth, RFM segments, quarterly cohorts, and Pareto 80/20 metrics.
- Improved analytical query execution up to `10.3x` via composite covering indexes verified with `EXPLAIN ANALYZE`, passed `20/20` automated `pytest` ACID/concurrency/reconciliation tests, and delivered 10 Power BI CSV exports plus an interactive HTML dashboard.

### LinkedIn Project Description
Excited to share **RetailIQ – Sales, Inventory & Customer Analytics System**, a complete MySQL 8.0 database architecture and analytics project!
- **Database Engineering:** 11 normalized (3NF) InnoDB tables, CHECK/FK constraints, historical price preservation, and ACID concurrency control (`SELECT ... FOR UPDATE`, `SAVEPOINT`, triggers).
- **Business Intelligence:** 70 documented SQL queries (RFM, Cohort Retention, Pareto 80/20, ABC Inventory, Market Basket Pairs, MoM/YoY Growth) and 12 reusable SQL views feeding Power BI exports.
- **Quality & Testing:** Automated `pytest` verification for constraints, inventory reconciliation, concurrency races, and `EXPLAIN ANALYZE` benchmarks.
