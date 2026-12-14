# RetailIQ – Sales, Inventory and Customer Analytics System

A portfolio-grade **MySQL 8.0** relational database and e-commerce analytics system modeling **three complete calendar years (`2023–2025`)** of simulated Indian online retail operations (`retailiq_db`). Built to demonstrate transactional OLTP integrity (3NF schema, row-level locking, automated inventory triggers, stored procedures) alongside OLAP-style business intelligence (70 SQL queries, 12 analytical views, Power BI exports, and an interactive local dashboard).

---

## 1. Project Overview & Problem Statement

E-commerce data teams routinely face two connected challenges:
1. **Transactional Inventory Risks:** Concurrent orders, partial returns, and order cancellations can cause overselling, negative stock, or duplicate stock restorations when updates are not atomic.
2. **Analytical Revenue Distortion:** Naive joins across `Orders -> Payments` (multiple payment retries) or `Orders -> Order_Items -> Product_Returns` inflate revenue, double-count discounts, and misreport gross margins.

**RetailIQ** solves both problems in a single reproducible MySQL 8.0 project using strict Third Normal Form (3NF) design, ACID row locking (`SELECT ... FOR UPDATE`), idempotent ledger triggers, and 70 tie-safe, division-by-zero-safe analytical SQL queries.

---

## 2. Business Objectives
- Enforce 3NF relational integrity with `InnoDB`, `utf8mb4`, `PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, `NOT NULL`, `DEFAULT`, and `CHECK` constraints.
- Preserve historical `unit_price` and `unit_cost` on every order line item and separate item-level vs. order-level discounts to eliminate double counting.
- Automate single-execution inventory deductions, cancellation restorations, and approved-return restocking reconciled against `Inventory_Transactions`.
- Deliver **70 business queries**, **12 reporting views**, **13 stored procedures**, **5 stored functions**, and **9 triggers**.
- Provide **Power BI-ready CSV exports** (`powerbi/`), a 4-page Power BI dashboard specification, and beginner-friendly Windows / MySQL Workbench setup scripts.

---

## 3. Technology Stack
- **Primary Database:** MySQL 8.0+ (`InnoDB`, `utf8mb4`)
- **Database Client:** MySQL Workbench
- **Synthetic Data & Automation:** Python 3, `Faker` (`en_IN`), `mysql-connector-python`, `python-dotenv`, `pytest`
- **Visualization:** Power BI (CSV & MySQL View model) + local HTML/Chart.js dashboard (`reports/dashboard.html`)
- **Diagrams & Documentation:** Mermaid (`ER_Diagram.mmd`), SVG (`ER_Diagram.svg`), Markdown

---

## 4. Architecture & Database Schema

RetailIQ consists of **11 InnoDB tables** (10 core domain tables + `Audit_Logs`):

1. `Customers` – Indian customer profiles, city/state, and signup cohorts (`1,000` rows)
2. `Categories` – 15 e-commerce product categories (`15` rows)
3. `Suppliers` – Verified Indian vendors (`50` rows)
4. `Products` – Master SKU catalog with cost/selling prices and lifecycle status (`500` rows)
5. `Orders` – Order headers, shipping fees, order coupons, and delivery dates (`10,000` rows)
6. `Order_Items` – M:N junction resolving `Orders` ↔ `Products` with historical price/cost (`27,929` rows)
7. `Payments` – 1:N payment attempts (`UPI`, `Credit Card`, `Debit Card`, `Net Banking`, `Cash on Delivery`, `Wallet`) (`10,532` rows)
8. `Inventory` – 1:1 current stock levels and reorder thresholds (`500` rows)
9. `Product_Returns` – Partial and full returns with reasons, statuses, and refunds (`848` rows)
10. `Inventory_Transactions` – Immutable stock movement ledger (`31,820` rows)
11. `Audit_Logs` – Trigger-maintained trail of stock alerts, price edits, and status changes

### Entity Relationship Diagram
![RetailIQ ER Diagram](diagrams/ER_Diagram.svg)

Full schema rationale, 1NF → 3NF walkthrough, and column specifications are documented in:
- [Database Design & Normalization](docs/database_design.md)
- [Complete Data Dictionary](docs/data_dictionary.md)
- [Mermaid ER Source](diagrams/ER_Diagram.mmd)

---

## 5. Folder Structure

```text
RetailIQ/
├── database/
│   ├── 00_master_workbench_setup.sql   # Combined script for MySQL Workbench
│   ├── 01_create_database.sql          # retailiq_db creation (UTF8MB4)
│   ├── 02_create_tables.sql            # 11 InnoDB tables
│   ├── 03_constraints.sql              # Foreign keys & CHECK constraints
│   ├── 04_indexes.sql                  # Single-column & composite indexes
│   ├── 05_insert_data.sql              # Reproducible 3-year seed dataset
│   ├── 06_views.sql                    # 12 analytical SQL views
│   ├── 07_stored_procedures.sql        # 13 transactional & reporting procedures
│   ├── 08_triggers.sql                 # 9 inventory & audit triggers
│   └── 09_functions.sql                # 5 scalar business functions
├── queries/
│   ├── 01_basic_queries.sql            # Queries 1–10 (Basic analysis)
│   ├── 02_intermediate_queries.sql     # Joins, Subqueries, EXISTS, UNION
│   ├── 03_advanced_queries.sql         # Queries 63–70 (Window, Cohort, Pareto, ABC)
│   ├── 04_sales_analysis.sql           # Queries 11–25 (Revenue, MoM/YoY, Cities)
│   ├── 05_customer_analysis.sql        # Queries 26–37 (CLV, Retention, RFM)
│   ├── 06_inventory_analysis.sql       # Queries 38–47 (Stockouts, Turnover, Days Left)
│   ├── 07_profit_analysis.sql          # Queries 48–54 (Gross Profit, Margins, Discounts)
│   ├── 08_returns_analysis.sql         # Queries 55–62 (Returns, Refunds, Payments)
│   └── 09_crud_operations.sql          # Safe CRUD, SAVEPOINT, Procedures & Functions
├── datasets/                           # Generated CSV seed files (seed = 42)
├── scripts/
│   ├── db_config.py                    # .env-based MySQL connector (no hardcoded secrets)
│   ├── generate_data.py                # Synthetic Indian e-commerce generator
│   ├── setup_database.py               # Idempotent MySQL installer
│   ├── validate_database.py            # Integrity checks & 70-query runner
│   ├── export_reports.py               # Power BI CSV & dashboard payload exporter
│   ├── benchmark_indexes.py            # EXPLAIN & EXPLAIN ANALYZE runner
│   ├── generate_insights.py            # Live business insights generator
│   └── generate_er_diagram.py          # ER_Diagram.svg generator
├── powerbi/                            # Power BI CSV export target folder
├── reports/
│   └── dashboard.html                  # Local dark-blue interactive dashboard
├── diagrams/
│   ├── ER_Diagram.mmd
│   └── ER_Diagram.svg
├── tests/
│   └── test_retailiq.py                # 27 automated pytest test categories
├── docs/
│   ├── project_overview.md
│   ├── database_design.md
│   ├── data_dictionary.md
│   ├── execution_guide.md
│   ├── powerbi_guide.md
│   ├── performance_benchmarks.md
│   ├── business_insights.md
│   ├── testing_report.md
│   └── interview_questions.md
├── .env.example
├── .gitignore
├── requirements.txt
├── setup.bat
├── PROJECT_STATUS.md
└── FINAL_PROJECT_REPORT.md
```

---

## 6. Key Features & SQL Concepts Demonstrated

- **Basic & Intermediate SQL:** `SELECT`, `DISTINCT`, `WHERE`, `BETWEEN`, `IN`, `LIKE`, `GROUP BY ... WITH ROLLUP`, `HAVING`, `CASE`, `INNER/LEFT/RIGHT/SELF/CROSS JOIN`, `FULL OUTER JOIN` simulation via `UNION`, correlated subqueries, `EXISTS` / `NOT EXISTS`, `UNION ALL`.
- **Advanced Analytics:** `WITH` CTEs, `WITH RECURSIVE` calendar date/month spines, `ROW_NUMBER()`, `RANK()`, `DENSE_RANK()`, `LAG()`, `LEAD()`, `NTILE(4/5/10)`, `SUM() OVER()`, 7-day moving average (`ROWS BETWEEN 6 PRECEDING AND CURRENT ROW`), quarterly cohort retention, market-basket pairs, ABC classification, and Pareto 80/20 analysis.
- **Stored Procedures (`07_stored_procedures.sql`):** `AddCustomer`, `AddProduct`, `PlaceOrder`, `CancelOrder`, `ProcessReturn`, `UpdateInventory`, `RestockProduct`, `GetCustomerOrderHistory`, `GetMonthlySalesReport`, `GetTopSellingProducts`, `GetLowStockProducts`, `GetCategoryProfit`, `GetCustomerLifetimeValue`.
- **Stored Functions (`09_functions.sql`):** `CalculateProductProfit`, `CalculateProfitMargin`, `GetCustomerTotalSpending`, `CalculateDiscountedPrice`, `GetStockStatus`.
- **Inventory Automation & ACID Safety (`08_triggers.sql`):**
  - Automatic deduction once per `Order_Items` insert (`PURCHASE_DEDUCTION`), rejecting insufficient stock via `SELECT ... FOR UPDATE` and `SIGNAL SQLSTATE '45000'`.
  - Automatic single-execution restoration on `Orders` cancellation (`ORDER_CANCELLATION`) and `Product_Returns` approval (`RETURN_RESTOCK`), guarded by `NOT EXISTS` idempotency checks.
  - Negative inventory prevention, cumulative return caps, and `Audit_Logs` recording.
  - `@DISABLE_RETAILIQ_TRIGGERS = 1` session guard during bulk seed loading to prevent double-counting.

---

## 7. Installation & Quick Start (Windows / MySQL Workbench)

### Method 1: Automated Setup (`setup.bat`)
1. Ensure **MySQL Server 8.0+** is running on `127.0.0.1:3306`.
2. Double-click `setup.bat` (or run `setup.bat` in Command Prompt).
3. Enter your local MySQL credentials when prompted (saved locally to `.env`, excluded from Git).
4. `setup.bat` creates `.venv`, initializes `retailiq_db`, validates all 70 queries, exports Power BI CSVs, generates insights & `EXPLAIN ANALYZE` benchmarks, and runs `pytest`.

### Method 2: Manual Execution in MySQL Workbench
1. Open **MySQL Workbench** and connect to `localhost`.
2. Run [database/00_master_workbench_setup.sql](database/00_master_workbench_setup.sql) via **File -> Run SQL Script...** (or execute `01` through `09` in numerical order).
3. Open any script in `queries/` and execute individual queries or the full module.

See [docs/execution_guide.md](docs/execution_guide.md) for detailed screenshots-free step-by-step instructions and troubleshooting tips.

---

## 8. Power BI & Local Dashboard
- Follow [docs/powerbi_guide.md](docs/powerbi_guide.md) for the 4-page Power BI specification, star-schema relationships, and DAX measures.
- After running `setup.bat` (or `python scripts/export_reports.py`), open `reports/dashboard.html` in any browser for an interactive local overview backed by `retailiq_db`.

---

## 9. Verified Results, Benchmarks & Interview Assets
- **Verified Live Execution:** All **104** SQL statements (`validate_database.py`) passed with **0 integrity failures**, and **20/20** automated `pytest` tests (covering all **27** test categories, including 5-thread concurrent ordering, triggers, rollbacks, and exact revenue reconciliation) passed in **19.16s** ([docs/testing_report.md](docs/testing_report.md)).
- **Key Verified Insights (Synthetic 2023–2025 Dataset):** **8,795** recognized orders generated **₹152,758,397.92** net revenue and **₹23,865,244.72** gross profit (**15.62%** margin); **Electronics** led revenue (**₹57.44M**); **Nov 2025** was the peak festive month (**₹18.61M**); **UPI** led checkout share (**4,399** attempts, **₹69.08M** settled); **86.75%** repeat buyer retention ([docs/business_insights.md](docs/business_insights.md)).
- **Index Benchmarks (`EXPLAIN ANALYZE`):** Up to **10.3x** speedup on covering index range scans (`Order_Items`: `8.89 ms -> 0.866 ms`, `Orders`: `9.56 ms -> 3.61 ms`), alongside honest selectivity/small-table trade-off analysis ([docs/performance_benchmarks.md](docs/performance_benchmarks.md)).
- **Interview Prep:** 75 SQL & project Q&As plus 30s/1m/2m pitches and resume bullets in [docs/interview_questions.md](docs/interview_questions.md).

---

## 10. Future Enhancements
- Range-partition `Orders` and `Inventory_Transactions` by year for multi-million-row scaling.
- Add scheduled MySQL Event / ETL summary tables for sub-second Power BI DirectQuery performance.
- Connect a FastAPI / REST microservice over `PlaceOrder`, `CancelOrder`, and `ProcessReturn`.

---

## Author
Prepared as an end-to-end SQL Developer, Data Analyst, and Database Engineering portfolio project.
