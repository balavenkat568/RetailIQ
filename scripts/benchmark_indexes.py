"""
RetailIQ - Real Index & Query Performance Benchmark (Stage 9)
Executes EXPLAIN and EXPLAIN ANALYZE on 5 representative analytical queries
with and without secondary indexes (temporarily dropping non-FK secondary
indexes and immediately restoring them) to capture real MySQL 8.0 measurements.
"""

import re
import time
from pathlib import Path
from db_config import get_connection

BASE_DIR = Path(__file__).resolve().parent.parent
OUT_DOC = BASE_DIR / "docs" / "performance_benchmarks.md"

BENCHMARKS = [
    {
        "title": "1. Date-Range & Status Sales Aggregation",
        "table": "Orders",
        "index_name": "idx_orders_status_date",
        "index_ddl": "CREATE INDEX idx_orders_status_date ON Orders (order_status, order_date, total_amount)",
        "sql": """
            SELECT DATE_FORMAT(order_date, '%Y-%m') AS ym, COUNT(*) AS orders, SUM(total_amount) AS rev
            FROM Orders
            WHERE order_status = 'Delivered'
              AND order_date BETWEEN '2025-10-01 00:00:00' AND '2025-12-31 23:59:59'
            GROUP BY ym
        """,
    },
    {
        "title": "2. Category + Status + Price Range Product Filter",
        "table": "Products",
        "index_name": "idx_products_category_status_price",
        "index_ddl": "CREATE INDEX idx_products_category_status_price ON Products (category_id, product_status, selling_price)",
        "sql": """
            SELECT product_id, sku, product_name, selling_price
            FROM Products
            WHERE category_id = 1 AND product_status = 'Active' AND selling_price > 5000.00
            ORDER BY selling_price DESC
        """,
    },
    {
        "title": "3. Payment Method & Status Revenue Breakdown",
        "table": "Payments",
        "index_name": "idx_payments_status_method_date",
        "index_ddl": "CREATE INDEX idx_payments_status_method_date ON Payments (payment_status, payment_method, payment_date)",
        "sql": """
            SELECT payment_method, COUNT(*) AS cnt, SUM(payment_amount) AS amt
            FROM Payments
            WHERE payment_status = 'Paid'
              AND payment_date >= '2025-01-01 00:00:00'
            GROUP BY payment_method
        """,
    },
    {
        "title": "4. Product Sales Summary via Order_Items Covering Index",
        "table": "Order_Items",
        "index_name": "idx_order_items_product_order",
        "index_ddl": "CREATE INDEX idx_order_items_product_order ON Order_Items (product_id, order_id, subtotal)",
        "sql": """
            SELECT product_id, COUNT(*) AS line_cnt, SUM(subtotal) AS total_sub
            FROM Order_Items
            WHERE product_id BETWEEN 10 AND 50
            GROUP BY product_id
        """,
    },
    {
        "title": "5. Low-Stock Inventory Alert Scan",
        "table": "Inventory",
        "index_name": "idx_inventory_stock_reorder",
        "index_ddl": "CREATE INDEX idx_inventory_stock_reorder ON Inventory (quantity_available, reorder_level)",
        "sql": """
            SELECT product_id, quantity_available, reorder_level
            FROM Inventory
            WHERE quantity_available <= 15
            ORDER BY quantity_available ASC
        """,
    },
    {
        "title": "6. City-Based Customer Filtering",
        "table": "Customers",
        "index_name": "idx_customers_city",
        "index_ddl": "CREATE INDEX idx_customers_city ON Customers (city)",
        "sql": """
            SELECT customer_id, first_name, last_name, registration_date
            FROM Customers
            WHERE city = 'Hyderabad'
        """,
    },
]


def run_explain(cur, sql):
    cur.execute(f"EXPLAIN {sql}")
    cols = [d[0] for d in cur.description]
    rows = cur.fetchall()
    return cols, rows


def run_explain_analyze(cur, sql):
    cur.execute(f"EXPLAIN ANALYZE {sql}")
    lines = [r[0] for r in cur.fetchall()]
    text = "\n".join(lines)
    m = re.search(r"actual time=([0-9.]+)\.\.([0-9.]+)\s+rows=([0-9]+)", text)
    time_ms = float(m.group(2)) if m else None
    rows_out = int(m.group(3)) if m else None
    return text, time_ms, rows_out


def main():
    conn = get_connection(include_db=True)
    conn.autocommit = True
    cur = conn.cursor()

    results = []
    for b in BENCHMARKS:
        # Measure WITH index first
        _, exp_after = run_explain(cur, b["sql"])
        analyze_after, t_after, _ = run_explain_analyze(cur, b["sql"])

        # Temporarily drop index (if exists) to measure BEFORE index
        cur.execute(
            "SELECT COUNT(*) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA='retailiq_db' AND TABLE_NAME=%s AND INDEX_NAME=%s",
            (b["table"], b["index_name"]),
        )
        existed = cur.fetchone()[0] > 0
        if existed:
            # Ensure another FK index exists if MySQL needs one; for Order_Items(product_id), fk_order_items_product uses this index unless separate
            try:
                cur.execute(f"DROP INDEX {b['index_name']} ON {b['table']}")
                dropped = True
            except Exception:
                dropped = False
        else:
            dropped = False

        if dropped:
            _, exp_before = run_explain(cur, b["sql"])
            analyze_before, t_before, _ = run_explain_analyze(cur, b["sql"])
            # Restore index immediately
            cur.execute(b["index_ddl"])
        else:
            # Use IGNORE INDEX when MySQL FK constraint relies on the same leftmost prefix
            sql_no_idx = b["sql"].replace(f"FROM {b['table']}", f"FROM {b['table']} IGNORE INDEX ({b['index_name']})")
            _, exp_before = run_explain(cur, sql_no_idx)
            analyze_before, t_before, _ = run_explain_analyze(cur, sql_no_idx)

        results.append({
            "bench": b,
            "dropped_mode": dropped,
            "exp_before": exp_before[0] if exp_before else (),
            "exp_after": exp_after[0] if exp_after else (),
            "analyze_before": analyze_before,
            "analyze_after": analyze_after,
            "t_before": t_before,
            "t_after": t_after,
        })

    cur.close()
    conn.close()

    with open(OUT_DOC, "w", encoding="utf-8") as f:
        f.write("# RetailIQ – Index & Query Performance Benchmarks\n\n")
        f.write("All measurements below were captured directly from MySQL 8.0 (`EXPLAIN` and `EXPLAIN ANALYZE`) on `retailiq_db`.\n\n")
        for r in results:
            b = r["bench"]
            eb = r["exp_before"]
            ea = r["exp_after"]
            # EXPLAIN columns: id, select_type, table, partitions, type, possible_keys, key, key_len, ref, rows, filtered, Extra
            f.write(f"## {b['title']}\n\n")
            f.write(f"- **Index Created:** `{b['index_ddl']}`\n")
            f.write(f"- **Measurement Mode:** {'Index dropped & recreated' if r['dropped_mode'] else 'IGNORE INDEX comparison (FK-backed column)'}\n\n")
            f.write("```sql\n" + b["sql"].strip() + "\n```\n\n")
            f.write("| Metric | Before Index | After Index |\n|---|---|---|\n")
            f.write(f"| Access Type (`type`) | `{eb[4] if len(eb)>4 else 'N/A'}` | `{ea[4] if len(ea)>4 else 'N/A'}` |\n")
            f.write(f"| Index Used (`key`) | `{eb[6] if len(eb)>6 else 'NULL'}` | `{ea[6] if len(ea)>6 else 'NULL'}` |\n")
            f.write(f"| Est. Rows Examined | {eb[9] if len(eb)>9 else 'N/A'} | {ea[9] if len(ea)>9 else 'N/A'} |\n")
            f.write(f"| Root Actual Time (ms) | {r['t_before']} | {r['t_after']} |\n\n")
            f.write("<details><summary>EXPLAIN ANALYZE Output</summary>\n\n```text\nBEFORE:\n")
            f.write(r["analyze_before"] + "\n\nAFTER:\n" + r["analyze_after"] + "\n```\n\n</details>\n\n")

    print(f"Wrote real MySQL benchmarks to {OUT_DOC}")


if __name__ == "__main__":
    main()
