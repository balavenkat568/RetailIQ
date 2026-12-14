# RetailIQ – Project Overview

## 1. Executive Summary
**RetailIQ** is an end-to-end **Sales, Inventory, and Customer Analytics System** built on **MySQL 8.0** for a simulated multi-category Indian e-commerce platform (`retailiq_db`). It combines transactional OLTP integrity (3NF schema, atomic stored procedures, row-level locking, and automated inventory triggers) with analytical OLAP-style reporting (70 business queries, 12 SQL views, cohort/RFM/Pareto/ABC analytics, Power BI exports, and a local interactive HTML dashboard).

## 2. Problem Statement
Growing e-commerce teams often struggle with three connected data problems:
1. **Fragmented operational vs. analytical logic:** Revenue numbers inflate when 1:N payment retries or returns are joined carelessly, or when discounts are double-counted across orders and line items.
2. **Inventory overselling and stock discrepancies:** Without row-level locking (`SELECT ... FOR UPDATE`) and an immutable movement ledger (`Inventory_Transactions`), concurrent purchases or order cancellations lead to negative stock and phantom inventory.
3. **Lack of actionable visibility:** Merchandising, finance, and operations teams need unified metrics on category gross margin, loss-making SKUs, slow-moving stock, return reasons, and customer retention.

## 3. Business Objectives
- Enforce **3NF relational integrity** with explicit PK, FK, UNIQUE, CHECK, and NOT NULL constraints.
- Preserve **historical unit prices and costs** at purchase time inside `Order_Items`.
- Automate **single-execution inventory updates** (deduction on order placement, restoration on cancellation or approved return) with full audit logging.
- Deliver **70 documented business analytics queries** covering basic exploration, sales growth, customer RFM/cohorts, inventory turnover, gross profitability, returns, payments, and market-basket pairs.
- Provide **Power BI-ready exports** and beginner-friendly Windows / MySQL Workbench execution.

## 4. Architecture Overview
1. **Relational Core (`database/`):** 11 InnoDB UTF8MB4 tables, 12 views, 13 stored procedures, 5 stored functions, 9 triggers, and targeted single/composite indexes.
2. **Synthetic Data Engine (`scripts/generate_data.py`):** Deterministic (`seed = 42`) Indian e-commerce generator producing 3 complete calendar years (`2023-01-01` to `2025-12-31`) with seasonal festival spikes, weekend uplift, partial/full returns, failed payment retries, and exact inventory ledger reconciliation.
3. **Analytics Layer (`queries/`):** 9 SQL modules covering 70 business questions plus CRUD, joins, CTEs, window functions, and ACID transactions.
4. **BI & Validation Layer (`scripts/`, `powerbi/`, `reports/`, `tests/`):** Automated pytest suite, `EXPLAIN ANALYZE` index benchmarks, 10 Power BI CSVs, and a local dark-blue HTML analytics dashboard.
