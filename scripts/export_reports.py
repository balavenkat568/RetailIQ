"""
RetailIQ - Power BI & Reporting CSV Exporter
Queries live MySQL views/analytics and writes the 10 Power BI-ready CSVs into powerbi/
and a JSON payload for the local interactive HTML dashboard into reports/.
"""

import csv
import json
from decimal import Decimal
from datetime import date, datetime
from pathlib import Path
from db_config import get_connection

BASE_DIR = Path(__file__).resolve().parent.parent
POWERBI_DIR = BASE_DIR / "powerbi"
REPORTS_DIR = BASE_DIR / "reports"


def serialize_val(val):
    if isinstance(val, Decimal):
        return float(val)
    if isinstance(val, (datetime, date)):
        return val.isoformat()
    return val


def export_query(cur, sql: str, out_csv: Path) -> list[dict]:
    cur.execute(sql)
    rows = cur.fetchall()
    if not rows:
        out_csv.write_text("", encoding="utf-8")
        return []
    fieldnames = list(rows[0].keys())
    with open(out_csv, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        for r in rows:
            writer.writerow({k: serialize_val(v) for k, v in r.items()})
    return [{k: serialize_val(v) for k, v in r.items()} for r in rows]


def main():
    POWERBI_DIR.mkdir(parents=True, exist_ok=True)
    REPORTS_DIR.mkdir(parents=True, exist_ok=True)

    conn = get_connection(include_db=True)
    cur = conn.cursor(dictionary=True)

    exports = {
        "sales_summary.csv": """
            SELECT
                order_id, customer_id, order_date, order_day, order_month, order_year,
                day_of_week, day_type, order_status, shipping_city, total_items,
                shipping_cost, order_discount, refunded_amount,
                recognized_net_revenue, recognized_gross_profit
            FROM vw_sales_dashboard
            ORDER BY order_date ASC
        """,
        "monthly_revenue.csv": """
            SELECT
                sales_month, sales_year, sales_month_num, month_label,
                total_orders, unique_customers, total_units_sold,
                gross_sales, total_discounts, total_refunds, net_revenue,
                total_shipping_collected, total_cogs, gross_profit, avg_order_value
            FROM vw_monthly_sales
            ORDER BY sales_month ASC
        """,
        "yearly_revenue.csv": """
            SELECT
                sales_year, total_orders, total_units_sold,
                gross_sales, total_discounts, total_refunds,
                net_revenue, total_cogs, gross_profit, gross_margin_pct
            FROM vw_yearly_sales
            ORDER BY sales_year ASC
        """,
        "customer_analysis.csv": """
            SELECT
                customer_id, customer_name, email, phone, gender,
                city, state, registration_date, total_orders,
                gross_merchandise_spend, total_refunds, lifetime_net_spend,
                avg_order_value, first_order_date, last_order_date, customer_segment
            FROM vw_customer_summary
            ORDER BY lifetime_net_spend DESC
        """,
        "product_performance.csv": """
            SELECT
                product_id, sku, product_name, category_id, category_name,
                supplier_id, supplier_name, cost_price, selling_price, product_status,
                units_sold, units_returned, net_units_sold, gross_sales,
                item_discounts, net_sales_before_returns, total_refunds,
                net_revenue, net_cogs, gross_profit, gross_margin_pct, return_rate_pct
            FROM vw_product_performance
            ORDER BY net_revenue DESC
        """,
        "inventory_status.csv": """
            SELECT
                inventory_id, product_id, sku, product_name, category_name,
                supplier_name, product_status, cost_price, selling_price,
                quantity_available, reorder_level, inventory_cost_value,
                inventory_retail_value, stock_status, last_restock_date
            FROM vw_inventory_status
            ORDER BY quantity_available ASC, product_id ASC
        """,
        "category_profit.csv": """
            SELECT
                category_id, category_name, total_products, total_units_sold,
                total_units_returned, gross_sales, total_item_discounts,
                total_refunds, net_revenue, net_cogs, gross_profit,
                gross_margin_pct, return_rate_pct
            FROM vw_category_performance
            ORDER BY gross_profit DESC
        """,
        "returns_analysis.csv": """
            SELECT
                return_id, return_date, return_month, return_reason,
                return_status, quantity_returned, refund_amount,
                order_item_id, order_id, order_date, delivery_date,
                days_after_delivery, product_id, sku, product_name,
                category_name, customer_id, customer_name, customer_city
            FROM vw_return_analysis
            ORDER BY return_date DESC
        """,
        "payment_analysis.csv": """
            SELECT
                payment_method, total_attempts, successful_payments,
                failed_payments, pending_payments, failure_rate_pct,
                total_settled_amount
            FROM vw_payment_summary
            ORDER BY total_settled_amount DESC
        """,
        "customer_segmentation.csv": """
            WITH rfm_base AS (
                SELECT
                    customer_id,
                    customer_name,
                    city,
                    state,
                    DATEDIFF('2025-12-31', last_order_date) AS recency_days,
                    total_orders AS frequency,
                    lifetime_net_spend AS monetary,
                    customer_segment AS value_tier
                FROM vw_customer_summary
                WHERE total_orders > 0
            ),
            rfm_scores AS (
                SELECT
                    *,
                    NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
                    NTILE(5) OVER (ORDER BY frequency ASC, monetary ASC) AS f_score,
                    NTILE(5) OVER (ORDER BY monetary ASC) AS m_score
                FROM rfm_base
            )
            SELECT
                customer_id, customer_name, city, state, value_tier,
                recency_days, frequency, monetary,
                r_score, f_score, m_score,
                CONCAT(r_score, f_score, m_score) AS rfm_cell,
                CASE
                    WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
                    WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal Customers'
                    WHEN r_score >= 4 AND f_score <= 2 THEN 'Recent Promising'
                    WHEN r_score <= 2 AND f_score >= 3 AND m_score >= 3 THEN 'At Risk High-Value'
                    WHEN r_score <= 2 AND f_score <= 2 THEN 'Hibernating / Lost'
                    ELSE 'Needs Attention'
                END AS rfm_segment
            FROM rfm_scores
            ORDER BY monetary DESC
        """,
    }

    exported_data = {}
    for filename, sql in exports.items():
        data = export_query(cur, sql, POWERBI_DIR / filename)
        exported_data[filename] = data
        print(f"Exported powerbi/{filename}: {len(data)} rows")

    # Also store compact dashboard summary JSON for reports/dashboard_data.json
    dashboard_payload = {
        "yearly": exported_data["yearly_revenue.csv"],
        "monthly": exported_data["monthly_revenue.csv"],
        "categories": exported_data["category_profit.csv"],
        "payments": exported_data["payment_analysis.csv"],
        "top_products": exported_data["product_performance.csv"][:15],
        "loss_products": [p for p in exported_data["product_performance.csv"] if p["gross_profit"] < 0][:15],
        "low_stock": [i for i in exported_data["inventory_status.csv"] if i["quantity_available"] <= i["reorder_level"] and i["product_status"] == "Active"][:25],
        "top_customers": exported_data["customer_analysis.csv"][:15],
        "rfm_segments": exported_data["customer_segmentation.csv"],
        "returns": exported_data["returns_analysis.csv"],
        "sales_orders": exported_data["sales_summary.csv"],
    }
    with open(REPORTS_DIR / "dashboard_data.json", "w", encoding="utf-8") as f:
        json.dump(dashboard_payload, f)
    with open(REPORTS_DIR / "dashboard_data.js", "w", encoding="utf-8") as f:
        f.write("window.RETAILIQ_DATA = ")
        json.dump(dashboard_payload, f)
        f.write(";\n")
    print("Exported reports/dashboard_data.json and reports/dashboard_data.js")

    cur.close()
    conn.close()


if __name__ == "__main__":
    main()
