"""
RetailIQ - Database Validation & Reconciliation Script
Verifies object counts, row counts, referential integrity, inventory ledger
reconciliation, order total math, and executes all 70 business queries.
"""

import re
import sys
from pathlib import Path
import mysql.connector
from db_config import get_connection

BASE_DIR = Path(__file__).resolve().parent.parent
QUERIES_DIR = BASE_DIR / "queries"


def split_queries(sql_text: str) -> list[str]:
    stmts = []
    buf = []
    for line in sql_text.splitlines():
        s = line.strip()
        if not s or s.startswith("--"):
            continue
        buf.append(line)
        if s.endswith(";"):
            stmt = "\n".join(buf).strip()[:-1].strip()
            if stmt and not stmt.upper().startswith("USE "):
                stmts.append(stmt)
            buf = []
    return stmts


def main():
    conn = get_connection(include_db=True)
    cur = conn.cursor(dictionary=True)

    print("=== 1. TABLE ROW COUNTS ===")
    tables = [
        "Customers", "Categories", "Suppliers", "Products",
        "Orders", "Order_Items", "Payments", "Inventory",
        "Product_Returns", "Inventory_Transactions", "Audit_Logs",
    ]
    for t in tables:
        cur.execute(f"SELECT COUNT(*) AS cnt FROM {t}")
        print(f"  {t:<24}: {cur.fetchone()['cnt']}")

    print("\n=== 2. DATABASE OBJECTS ===")
    cur.execute("SELECT COUNT(*) AS cnt FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_TYPE = 'BASE TABLE'")
    print(f"  Tables           : {cur.fetchone()['cnt']}")
    cur.execute("SELECT COUNT(*) AS cnt FROM information_schema.VIEWS WHERE TABLE_SCHEMA = DATABASE()")
    print(f"  Views            : {cur.fetchone()['cnt']}")
    cur.execute("SELECT COUNT(*) AS cnt FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = DATABASE() AND ROUTINE_TYPE = 'PROCEDURE'")
    print(f"  Stored Procedures: {cur.fetchone()['cnt']}")
    cur.execute("SELECT COUNT(*) AS cnt FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = DATABASE() AND ROUTINE_TYPE = 'FUNCTION'")
    print(f"  Stored Functions : {cur.fetchone()['cnt']}")
    cur.execute("SELECT COUNT(*) AS cnt FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA = DATABASE()")
    print(f"  Triggers         : {cur.fetchone()['cnt']}")

    print("\n=== 3. DATA INTEGRITY & RECONCILIATION CHECKS ===")
    checks = {
        "Orphan Orders (invalid customer_id)": """
            SELECT COUNT(*) AS cnt FROM Orders o
            LEFT JOIN Customers c ON o.customer_id = c.customer_id
            WHERE c.customer_id IS NULL
        """,
        "Orders placed before registration": """
            SELECT COUNT(*) AS cnt FROM Orders o
            INNER JOIN Customers c ON o.customer_id = c.customer_id
            WHERE DATE(o.order_date) < c.registration_date
        """,
        "Deliveries before order_date": """
            SELECT COUNT(*) AS cnt FROM Orders
            WHERE delivery_date IS NOT NULL AND delivery_date < DATE(order_date)
        """,
        "Returns before delivery_date": """
            SELECT COUNT(*) AS cnt FROM Product_Returns pr
            INNER JOIN Order_Items oi ON pr.order_item_id = oi.order_item_id
            INNER JOIN Orders o ON oi.order_id = o.order_id
            WHERE o.delivery_date IS NULL OR DATE(pr.return_date) < o.delivery_date
        """,
        "Excessive return quantities": """
            SELECT COUNT(*) AS cnt FROM (
                SELECT oi.order_item_id, oi.quantity,
                       COALESCE(SUM(CASE WHEN pr.return_status <> 'Rejected' THEN pr.quantity_returned ELSE 0 END), 0) AS ret_qty
                FROM Order_Items oi
                LEFT JOIN Product_Returns pr ON oi.order_item_id = pr.order_item_id
                GROUP BY oi.order_item_id, oi.quantity
                HAVING ret_qty > oi.quantity
            ) t
        """,
        "Order total math mismatches": """
            SELECT COUNT(*) AS cnt FROM (
                SELECT o.order_id, o.total_amount,
                       ROUND(SUM(oi.subtotal) + o.shipping_cost - o.discount_amount, 2) AS expected_total
                FROM Orders o
                INNER JOIN Order_Items oi ON o.order_id = oi.order_id
                GROUP BY o.order_id, o.total_amount, o.shipping_cost, o.discount_amount
                HAVING ABS(o.total_amount - expected_total) > 0.01
            ) t
        """,
        "Inventory balance vs Inventory_Transactions mismatches": """
            SELECT COUNT(*) AS cnt FROM (
                SELECT i.product_id, i.quantity_available, COALESCE(SUM(it.quantity_change), 0) AS ledger_sum
                FROM Inventory i
                LEFT JOIN Inventory_Transactions it ON i.product_id = it.product_id
                GROUP BY i.product_id, i.quantity_available
                HAVING i.quantity_available <> ledger_sum
            ) t
        """,
        "Negative inventory records": """
            SELECT COUNT(*) AS cnt FROM Inventory WHERE quantity_available < 0
        """,
    }

    failures = 0
    for name, sql in checks.items():
        cur.execute(sql)
        cnt = cur.fetchone()["cnt"]
        status = "PASS" if cnt == 0 else "FAIL"
        if cnt != 0:
            failures += 1
        print(f"  [{status}] {name}: {cnt}")

    print("\n=== 4. EXECUTING ALL SQL QUERY MODULES ===")
    query_files = sorted(QUERIES_DIR.glob("*.sql"))
    total_stmts = 0
    for qf in query_files:
        stmts = split_queries(qf.read_text(encoding="utf-8"))
        for idx, stmt in enumerate(stmts, start=1):
            cur.execute(stmt)
            if cur.with_rows:
                _ = cur.fetchall()
            try:
                while cur.nextset():
                    if cur.with_rows:
                        _ = cur.fetchall()
            except mysql.connector.InterfaceError:
                pass
            total_stmts += 1
        print(f"  [PASS] {qf.name} ({len(stmts)} statements)")

    cur.close()
    conn.close()
    print(f"\nValidation complete. Total SQL statements executed: {total_stmts}, Integrity failures: {failures}")
    sys.exit(1 if failures > 0 else 0)


if __name__ == "__main__":
    main()
