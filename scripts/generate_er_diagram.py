"""
Generates a clean, high-resolution, recruiter-ready ER_Diagram.svg for RetailIQ
showing all 11 tables, columns, PK/FK/UK keys, and Crow's Foot cardinalities.
"""

from pathlib import Path
from xml.sax.saxutils import escape

BASE_DIR = Path(__file__).resolve().parent.parent
SVG_PATH = BASE_DIR / "diagrams" / "ER_Diagram.svg"

TABLES = [
    ("Categories", 60, 70, [
        ("PK", "category_id", "INT"),
        ("UK", "category_name", "VARCHAR(100)"),
        ("", "description", "VARCHAR(500)"),
    ]),
    ("Suppliers", 60, 260, [
        ("PK", "supplier_id", "INT"),
        ("UK", "supplier_name", "VARCHAR(150)"),
        ("", "contact_person", "VARCHAR(100)"),
        ("UK", "email", "VARCHAR(150)"),
        ("", "phone", "VARCHAR(20)"),
        ("", "city / state / country", "VARCHAR"),
    ]),
    ("Products", 400, 100, [
        ("PK", "product_id", "INT"),
        ("", "product_name", "VARCHAR(180)"),
        ("UK", "sku", "VARCHAR(40)"),
        ("FK", "category_id", "INT"),
        ("FK", "supplier_id", "INT"),
        ("", "cost_price", "DECIMAL(12,2)"),
        ("", "selling_price", "DECIMAL(12,2)"),
        ("", "product_status", "ENUM"),
        ("", "created_at", "TIMESTAMP"),
    ]),
    ("Inventory", 400, 420, [
        ("PK", "inventory_id", "INT"),
        ("FK,UK", "product_id", "INT (1:1)"),
        ("", "quantity_available", "INT >= 0"),
        ("", "reorder_level", "INT >= 0"),
        ("", "last_restock_date", "DATE"),
        ("", "last_updated", "TIMESTAMP"),
    ]),
    ("Inventory_Transactions", 400, 640, [
        ("PK", "transaction_id", "INT"),
        ("FK", "product_id", "INT"),
        ("", "transaction_type", "ENUM"),
        ("", "quantity_change", "INT <> 0"),
        ("", "reference_id", "INT"),
        ("", "transaction_date", "DATETIME"),
        ("", "description", "VARCHAR(255)"),
    ]),
    ("Customers", 1120, 70, [
        ("PK", "customer_id", "INT"),
        ("", "first_name / last_name", "VARCHAR(60)"),
        ("UK", "email", "VARCHAR(150)"),
        ("UK", "phone", "VARCHAR(20)"),
        ("", "gender / date_of_birth", "ENUM / DATE"),
        ("", "city / state / country", "VARCHAR"),
        ("", "registration_date", "DATE"),
        ("", "created_at", "TIMESTAMP"),
    ]),
    ("Orders", 760, 100, [
        ("PK", "order_id", "INT"),
        ("FK", "customer_id", "INT"),
        ("", "order_date", "DATETIME"),
        ("", "order_status", "ENUM"),
        ("", "shipping_address / city", "VARCHAR"),
        ("", "shipping_cost", "DECIMAL(10,2)"),
        ("", "discount_amount", "DECIMAL(12,2)"),
        ("", "total_amount", "DECIMAL(12,2)"),
        ("", "delivery_date", "DATE"),
    ]),
    ("Order_Items", 760, 410, [
        ("PK", "order_item_id", "INT"),
        ("FK,UK", "order_id", "INT (M:N)"),
        ("FK,UK", "product_id", "INT (M:N)"),
        ("", "quantity", "INT > 0"),
        ("", "unit_price", "DECIMAL(12,2)"),
        ("", "unit_cost", "DECIMAL(12,2)"),
        ("", "discount_amount", "DECIMAL(12,2)"),
        ("", "subtotal", "DECIMAL(12,2)"),
    ]),
    ("Payments", 1120, 380, [
        ("PK", "payment_id", "INT"),
        ("FK", "order_id", "INT"),
        ("", "payment_date", "DATETIME"),
        ("", "payment_method", "ENUM"),
        ("", "payment_status", "ENUM"),
        ("", "payment_amount", "DECIMAL(12,2)"),
        ("UK", "transaction_reference", "VARCHAR(100)"),
    ]),
    ("Product_Returns", 760, 690, [
        ("PK", "return_id", "INT"),
        ("FK", "order_item_id", "INT"),
        ("", "return_date", "DATETIME"),
        ("", "return_reason", "ENUM"),
        ("", "quantity_returned", "INT > 0"),
        ("", "refund_amount", "DECIMAL(12,2)"),
        ("", "return_status", "ENUM"),
    ]),
    ("Audit_Logs", 1120, 660, [
        ("PK", "audit_id", "BIGINT"),
        ("", "table_name", "VARCHAR(60)"),
        ("", "record_id", "INT"),
        ("", "action_type", "ENUM"),
        ("", "old_value / new_value", "VARCHAR(500)"),
        ("", "changed_by / changed_at", "VARCHAR / TS"),
    ]),
]

BOX_W = 280
HDR_H = 34
ROW_H = 22


def box_bounds(name):
    for tname, x, y, cols in TABLES:
        if tname == name:
            h = HDR_H + len(cols) * ROW_H + 10
            return x, y, BOX_W, h
    raise KeyError(name)


def draw_connector(x1, y1, x2, y2, label):
    mx = (x1 + x2) / 2
    path = f"M {x1} {y1} C {mx} {y1}, {mx} {y2}, {x2} {y2}"
    lx = (x1 + x2) / 2
    ly = (y1 + y2) / 2 - 6
    return (
        f'<path d="{path}" fill="none" stroke="#3b82f6" stroke-width="2" marker-end="url(#arrow)" />\n'
        f'<rect x="{lx - 26}" y="{ly - 11}" width="52" height="16" rx="4" fill="#0f172a" stroke="#334155" stroke-width="1"/>\n'
        f'<text x="{lx}" y="{ly + 1}" text-anchor="middle" font-size="10" font-weight="600" fill="#93c5fd">{escape(label)}</text>\n'
    )


def main():
    SVG_PATH.parent.mkdir(parents=True, exist_ok=True)
    w, h = 1460, 920
    parts = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" font-family="Segoe UI, Arial, sans-serif">',
        '<defs>',
        '<marker id="arrow" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">',
        '<path d="M 0 1 L 10 5 L 0 9 z" fill="#3b82f6"/>',
        '</marker>',
        '</defs>',
        f'<rect width="{w}" height="{h}" fill="#0b132b"/>',
        '<text x="40" y="38" font-size="22" font-weight="700" fill="#ffffff">RetailIQ – Entity Relationship Diagram (3NF Relational Schema)</text>',
        '<text x="40" y="56" font-size="12" fill="#94a3b8">MySQL 8.0 InnoDB | 11 Tables | 1:1 (Products-Inventory), 1:N, and M:N (Orders-Products via Order_Items)</text>',
    ]

    # Connectors
    edges = [
        ("Categories", "Products", "1 : N", "right", "left"),
        ("Suppliers", "Products", "1 : N", "right", "left"),
        ("Products", "Inventory", "1 : 1", "bottom", "top"),
        ("Inventory", "Inventory_Transactions", "1 : N (Prod)", "bottom", "top"),
        ("Customers", "Orders", "1 : N", "left", "right"),
        ("Orders", "Order_Items", "1 : N", "bottom", "top"),
        ("Products", "Order_Items", "1 : N", "right", "left"),
        ("Orders", "Payments", "1 : N", "right", "left"),
        ("Order_Items", "Product_Returns", "1 : N", "bottom", "top"),
    ]
    for src, dst, lbl, s_side, d_side in edges:
        sx, sy, sw, sh = box_bounds(src)
        dx, dy, dw, dh = box_bounds(dst)
        pt = lambda x, y, bw, bh, side: {
            "left": (x, y + bh / 2),
            "right": (x + bw, y + bh / 2),
            "top": (x + bw / 2, y),
            "bottom": (x + bw / 2, y + bh),
        }[side]
        x1, y1 = pt(sx, sy, sw, sh, s_side)
        x2, y2 = pt(dx, dy, dw, dh, d_side)
        parts.append(draw_connector(x1, y1, x2, y2, lbl))

    # Draw Table Boxes
    for tname, x, y, cols in TABLES:
        bh = HDR_H + len(cols) * ROW_H + 10
        parts.append(f'<rect x="{x}" y="{y}" width="{BOX_W}" height="{bh}" rx="8" fill="#1e293b" stroke="#475569" stroke-width="1.5"/>')
        parts.append(f'<path d="M {x} {y+8} Q {x} {y} {x+8} {y} L {x+BOX_W-8} {y} Q {x+BOX_W} {y} {x+BOX_W} {y+8} L {x+BOX_W} {y+HDR_H} L {x} {y+HDR_H} Z" fill="#1d4ed8"/>')
        parts.append(f'<text x="{x + 12}" y="{y + 22}" font-size="14" font-weight="700" fill="#ffffff">{escape(tname)}</text>')
        for idx, (badge, col, dtype) in enumerate(cols):
            ry = y + HDR_H + 18 + idx * ROW_H
            if badge:
                bcolor = "#f59e0b" if "PK" in badge else ("#38bdf8" if "FK" in badge else "#a78bfa")
                parts.append(f'<text x="{x + 10}" y="{ry}" font-size="10" font-weight="700" fill="{bcolor}">{escape(badge)}</text>')
            parts.append(f'<text x="{x + 54}" y="{ry}" font-size="11.5" fill="#e2e8f0">{escape(col)}</text>')
            parts.append(f'<text x="{x + BOX_W - 10}" y="{ry}" text-anchor="end" font-size="10.5" fill="#94a3b8">{escape(dtype)}</text>')

    parts.append('</svg>')
    SVG_PATH.write_text("\n".join(parts), encoding="utf-8")
    print(f"Generated {SVG_PATH}")


if __name__ == "__main__":
    main()
