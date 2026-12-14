# RetailIQ – Automated Testing Report

**Test Suite:** `tests/test_retailiq.py` (`pytest`) + `scripts/validate_database.py`
**Last Run Date:** 2026-12-14
**Execution Environment:** MySQL 8.0.43 (`retailiq_db` on `127.0.0.1:3306`), Python 3.13.9
**Pytest Result:** **20 passed in 19.16s** (`0 failed`, `0 skipped`, covering all 27 test categories)
**Validation Script Result:** **104 SQL statements executed, 0 integrity failures**

---

## Automated Test Matrix (All 27 Test Categories Verified)

| Test ID | Test Description | Expected Result | Actual Result | Status | Error / Corrections Performed |
|---|---|---|---|---|---|
| `T01` | Database creation (`retailiq_db`) | `SELECT DATABASE()` returns `retailiq_db` | Returned `retailiq_db` | **PASS** | — |
| `T02` | Table creation (11 InnoDB tables) | All 11 tables exist | All 11 tables verified (`Customers`..`Audit_Logs`) | **PASS** | — |
| `T03` | Primary key constraints | `>= 11` PK constraints in `information_schema` | `>= 11` PK constraints verified | **PASS** | — |
| `T04` | Foreign key constraints | `>= 9` FK constraints enforced | `>= 9` FK constraints verified | **PASS** | — |
| `T05` | Duplicate customer prevention | Duplicate `email`/`phone` raises error | Both raw `INSERT` and `AddCustomer` rejected duplicates | **PASS** | — |
| `T06` | Invalid price prevention | Negative `cost_price` or `selling_price <= 0` rejected | Both rejected by `CHECK` constraints | **PASS** | — |
| `T07` | Negative stock prevention | Negative `quantity_available` rejected | Rejected by `CHECK`, trigger, and `UpdateInventory` | **PASS** | — |
| `T08` | Order placement (`PlaceOrder`) | Order, line item, and payment created atomically | Created isolated test order cleanly | **PASS** | — |
| `T09` | Inventory deduction | Stock reduces once (`100 -> 95`) | `Inventory.quantity_available` verified at `95` | **PASS** | — |
| `T10` | Order cancellation (`CancelOrder`) | Status transitions to `Cancelled`; duplicate blocked | First cancel succeeded; 2nd cancel raised SQLSTATE `45000` | **PASS** | — |
| `T11` | Inventory restoration on cancel | Stock restores once (`95 -> 100`) | `Inventory.quantity_available` verified at `100` | **PASS** | — |
| `T12` | Product return processing (`ProcessReturn`) | Partial return processed, stock restocked (`96 -> 98`) | Partial return of 2/4 units restored stock to `98` | **PASS** | — |
| `T13` | Refund calculation | Refund matches `(subtotal / qty) * qty_returned` | Computed exact `2000.00` INR refund | **PASS** | — |
| `T14` | Duplicate / excessive return prevention | Cumulative return `> purchased qty` blocked | Attempting 3 more on 2/4 returned raised SQLSTATE `45000` | **PASS** | — |
| `T15` | Transaction rollback | Uncommitted `INSERT` reverts on `ROLLBACK` | Row count unchanged after `ROLLBACK` | **PASS** | Fixed `db.rollback()` before `db.start_transaction()` in test |
| `T16` | Stored procedures (13 routines) | All 13 procedures exist and run | All 13 verified; `GetTopSellingProducts(5)` returned 5 rows | **PASS** | — |
| `T17` | Stored functions (5 routines) | Scalar functions return exact values | `20.00%`, `850.00`, `'Low Stock'` verified | **PASS** | — |
| `T18` | Triggers (9 triggers) | `>= 9` triggers registered | 9 triggers verified in `information_schema.TRIGGERS` | **PASS** | — |
| `T19` | Views (12 views) | All 12 `vw_*` views queryable | All 12 returned valid result sets | **PASS** | Fixed `vw_sales_dashboard` settled-payment consistency |
| `T20` | All 70 business queries | All statements in `queries/01..09` run cleanly | All 104 statements passed (`validate_database.py` + `pytest`) | **PASS** | Fixed `ONLY_FULL_GROUP_BY` `WITH ROLLUP` in Queries 59 & 62 and `nextset()` handling |
| `T21` | Dataset row counts | `1000` cust, `500` prod, `10000` orders, `25k-35k` items, `500-1k` returns | `1000`, `500`, `10000`, `27929`, `848`, `31820` inv tx | **PASS** | — |
| `T22` | Referential integrity | Zero orphan FKs across child tables | `0` orphan rows verified | **PASS** | — |
| `T23` | Revenue reconciliation | `vw_yearly_sales` matches `vw_sales_dashboard` | Exact reconciliation (`152,758,397.92` INR) | **PASS** | Added `GREATEST(0.00, ...)` floor to `vw_monthly_sales` |
| `T24` | Profit calculation consistency | `net_revenue - net_cogs == gross_profit` | `0.00` variance across categories | **PASS** | — |
| `T25` | Concurrent order handling | 5 threads racing for 3 units: 3 win, 2 fail, stock = 0 | Exactly 3 orders succeeded, 2 rejected, final stock `0` | **PASS** | — |
| `T26` | Clean installation | `setup_database.py` completes without errors | Completed cleanly | **PASS** | — |
| `T27` | Safe repeated setup | Re-running `setup_database.py` preserves `1,000` customers | `1,000` customers preserved without duplication | **PASS** | Released read snapshot (`db.rollback()`) before subprocess call |
