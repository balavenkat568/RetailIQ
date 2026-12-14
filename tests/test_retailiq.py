"""
RetailIQ – Comprehensive Automated Test Suite (Stage 12)
Covers all 27 test categories using isolated test records that clean up
or roll back so the demonstration dataset stays completely intact.
"""

import concurrent.futures
from decimal import Decimal
from pathlib import Path
import pytest
import mysql.connector

import sys
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
from db_config import get_connection  # noqa: E402

BASE_DIR = Path(__file__).resolve().parent.parent
QUERIES_DIR = BASE_DIR / "queries"


@pytest.fixture(scope="module")
def db():
    conn = get_connection(include_db=True)
    yield conn
    conn.close()


def test_01_database_exists(db):
    cur = db.cursor()
    cur.execute("SELECT DATABASE()")
    assert cur.fetchone()[0] == "retailiq_db"
    cur.close()


def test_02_tables_created(db):
    cur = db.cursor()
    cur.execute("SHOW TABLES")
    tables = {r[0].lower() for r in cur.fetchall()}
    expected = {
        "customers", "categories", "suppliers", "products",
        "orders", "order_items", "payments", "inventory",
        "product_returns", "inventory_transactions", "audit_logs",
    }
    assert expected.issubset(tables)
    cur.close()


def test_03_primary_key_constraints(db):
    cur = db.cursor()
    cur.execute("""
        SELECT TABLE_NAME
        FROM information_schema.TABLE_CONSTRAINTS
        WHERE TABLE_SCHEMA = 'retailiq_db'
          AND CONSTRAINT_TYPE = 'PRIMARY KEY'
    """)
    pk_tables = {r[0].lower() for r in cur.fetchall()}
    assert len(pk_tables) >= 11
    cur.close()


def test_04_foreign_key_constraints(db):
    cur = db.cursor()
    cur.execute("""
        SELECT CONSTRAINT_NAME
        FROM information_schema.TABLE_CONSTRAINTS
        WHERE TABLE_SCHEMA = 'retailiq_db'
          AND CONSTRAINT_TYPE = 'FOREIGN KEY'
    """)
    fks = [r[0] for r in cur.fetchall()]
    assert len(fks) >= 9
    cur.close()


def test_05_duplicate_customer_prevention(db):
    cur = db.cursor()
    cur.execute("SELECT email, phone FROM Customers LIMIT 1")
    email, phone = cur.fetchone()
    with pytest.raises(mysql.connector.Error):
        cur.execute(
            """
            INSERT INTO Customers (
                first_name, last_name, email, phone, gender,
                date_of_birth, city, state, country, registration_date
            ) VALUES (
                'Dup', 'User', %s, '+91-9999999990', 'Male',
                '1995-01-01', 'Hyderabad', 'Telangana', 'India', '2025-01-01'
            )
            """,
            (email,),
        )
    db.rollback()
    with pytest.raises(mysql.connector.Error):
        cur.callproc(
            "AddCustomer",
            ("Dup", "User", email, phone, "Male", "1995-01-01", "Hyderabad", "Telangana", "India", "2025-01-01", 0),
        )
    db.rollback()
    cur.close()


def test_06_invalid_price_prevention(db):
    cur = db.cursor()
    with pytest.raises(mysql.connector.Error):
        cur.execute(
            """
            INSERT INTO Products (
                product_name, sku, category_id, supplier_id,
                cost_price, selling_price, product_status
            ) VALUES ('Bad Cost', 'RIQ-TEST-NEG', 1, 1, -10.00, 100.00, 'Active')
            """
        )
    db.rollback()
    with pytest.raises(mysql.connector.Error):
        cur.execute(
            """
            INSERT INTO Products (
                product_name, sku, category_id, supplier_id,
                cost_price, selling_price, product_status
            ) VALUES ('Bad Price', 'RIQ-TEST-ZERO', 1, 1, 10.00, 0.00, 'Active')
            """
        )
    db.rollback()
    cur.close()


def test_07_negative_stock_prevention(db):
    cur = db.cursor()
    with pytest.raises(mysql.connector.Error):
        cur.execute("UPDATE Inventory SET quantity_available = -5 WHERE product_id = 1")
    db.rollback()
    with pytest.raises(mysql.connector.Error):
        cur.callproc("UpdateInventory", (1, -1, 10, "Negative test"))
    db.rollback()
    cur.close()


def test_08_to_14_order_cancel_return_workflow(db):
    """
    Tests 8-14 in isolated synthetic records:
    AddCustomer -> AddProduct -> PlaceOrder -> Inventory deduction ->
    CancelOrder -> Inventory restoration -> New PlaceOrder -> Deliver ->
    ProcessReturn -> Refund calc -> Duplicate return prevention.
    Cleans up created test records at the end.
    """
    cur = db.cursor()
    created_cust = None
    created_prod = None
    created_orders = []
    created_returns = []

    try:
        # Add isolated test customer
        args = cur.callproc(
            "AddCustomer",
            ("Test", "Buyer", "isolated.test.buyer@retailiq.in", "+91-9111122223",
             "Female", "1996-03-15", "Hyderabad", "Telangana", "India", "2025-01-01", 0),
        )
        created_cust = args[10]
        assert created_cust > 0

        # Add isolated test product with stock = 100
        pargs = cur.callproc(
            "AddProduct",
            ("Test Widget Isolated", "RIQ-ISO-9999", 1, 1, Decimal("500.00"), Decimal("1000.00"),
             "Isolated test product", 100, 10, 0),
        )
        created_prod = pargs[9]
        assert created_prod > 0

        # PlaceOrder qty = 5 -> stock should become 95 (Tests 8 & 9)
        oargs1 = cur.callproc(
            "PlaceOrder",
            (created_cust, created_prod, 5, Decimal("100.00"), Decimal("0.00"),
             "10 Test Lane", "Hyderabad", "UPI", 0),
        )
        oid1 = oargs1[8]
        created_orders.append(oid1)

        cur.execute("SELECT quantity_available FROM Inventory WHERE product_id = %s", (created_prod,))
        assert cur.fetchone()[0] == 95

        # CancelOrder -> stock restored to 100 (Tests 10 & 11)
        cur.callproc("CancelOrder", (oid1,))
        cur.execute("SELECT quantity_available FROM Inventory WHERE product_id = %s", (created_prod,))
        assert cur.fetchone()[0] == 100

        # Duplicate CancelOrder must fail
        with pytest.raises(mysql.connector.Error):
            cur.callproc("CancelOrder", (oid1,))
        db.rollback()

        # Place second order qty = 4, mark Delivered, process partial return of 2 (Tests 12, 13)
        oargs2 = cur.callproc(
            "PlaceOrder",
            (created_cust, created_prod, 4, Decimal("0.00"), Decimal("0.00"),
             "10 Test Lane", "Hyderabad", "Credit Card", 0),
        )
        oid2 = oargs2[8]
        created_orders.append(oid2)

        cur.execute("SELECT quantity_available FROM Inventory WHERE product_id = %s", (created_prod,))
        assert cur.fetchone()[0] == 96

        cur.execute("UPDATE Orders SET order_status = 'Delivered', delivery_date = CURDATE() WHERE order_id = %s", (oid2,))
        db.commit()

        cur.execute("SELECT order_item_id FROM Order_Items WHERE order_id = %s", (oid2,))
        oi_id = cur.fetchone()[0]

        rargs = cur.callproc("ProcessReturn", (oi_id, 2, "Defective Product", "Refunded", 0, Decimal("0.00")))
        ret_id = rargs[4]
        refund_amt = Decimal(str(rargs[5]))
        created_returns.append(ret_id)
        assert refund_amt == Decimal("2000.00")

        # Stock restored from 96 -> 98
        cur.execute("SELECT quantity_available FROM Inventory WHERE product_id = %s", (created_prod,))
        assert cur.fetchone()[0] == 98

        # Duplicate/excessive return (already returned 2 of 4, trying to return 3) must fail (Test 14)
        with pytest.raises(mysql.connector.Error):
            cur.callproc("ProcessReturn", (oi_id, 3, "Defective Product", "Approved", 0, Decimal("0.00")))
        db.rollback()

    finally:
        # Clean up isolated test data safely
        cur.execute("SET @DISABLE_RETAILIQ_TRIGGERS = 1")
        for rid in created_returns:
            cur.execute("DELETE FROM Inventory_Transactions WHERE transaction_type = 'RETURN_RESTOCK' AND reference_id = %s", (rid,))
            cur.execute("DELETE FROM Product_Returns WHERE return_id = %s", (rid,))
        for oid in created_orders:
            cur.execute("DELETE FROM Payments WHERE order_id = %s", (oid,))
            cur.execute("DELETE FROM Inventory_Transactions WHERE reference_id = %s", (oid,))
            cur.execute("DELETE FROM Orders WHERE order_id = %s", (oid,))
        if created_prod:
            cur.execute("DELETE FROM Audit_Logs WHERE table_name IN ('Inventory','Products','Orders','Product_Returns') AND changed_at >= DATE_SUB(NOW(), INTERVAL 10 MINUTE)")
            cur.execute("DELETE FROM Inventory_Transactions WHERE product_id = %s", (created_prod,))
            cur.execute("DELETE FROM Inventory WHERE product_id = %s", (created_prod,))
            cur.execute("DELETE FROM Products WHERE product_id = %s", (created_prod,))
        if created_cust:
            cur.execute("DELETE FROM Customers WHERE customer_id = %s", (created_cust,))
        cur.execute("SET @DISABLE_RETAILIQ_TRIGGERS = 0")
        db.commit()
        cur.close()


def test_15_transaction_rollback(db):
    cur = db.cursor()
    cur.execute("SELECT COUNT(*) FROM Customers")
    before = cur.fetchone()[0]
    db.rollback()
    db.start_transaction()
    cur.execute(
        """
        INSERT INTO Customers (
            first_name, last_name, email, phone, gender,
            date_of_birth, city, state, country, registration_date
        ) VALUES (
            'Rollback', 'User', 'rollback.test@retailiq.in', '+91-9000000999', 'Other',
            '1999-01-01', 'Pune', 'Maharashtra', 'India', '2025-01-01'
        )
        """
    )
    db.rollback()
    cur.execute("SELECT COUNT(*) FROM Customers")
    after = cur.fetchone()[0]
    db.rollback()
    assert before == after
    cur.close()


def test_16_stored_procedures_exist_and_run(db):
    cur = db.cursor()
    cur.execute("SELECT ROUTINE_NAME FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = 'retailiq_db' AND ROUTINE_TYPE = 'PROCEDURE'")
    procs = {r[0] for r in cur.fetchall()}
    expected = {
        "AddCustomer", "AddProduct", "PlaceOrder", "CancelOrder", "ProcessReturn",
        "UpdateInventory", "RestockProduct", "GetCustomerOrderHistory",
        "GetMonthlySalesReport", "GetTopSellingProducts", "GetLowStockProducts",
        "GetCategoryProfit", "GetCustomerLifetimeValue",
    }
    assert expected.issubset(procs)
    cur.callproc("GetTopSellingProducts", (5,))
    for res in cur.stored_results():
        rows = res.fetchall()
        assert len(rows) == 5
    cur.close()


def test_17_stored_functions_exist_and_run(db):
    cur = db.cursor()
    cur.execute("SELECT CalculateProfitMargin(400.00, 500.00), CalculateDiscountedPrice(1000.00, 15.00), GetStockStatus(5, 15)")
    margin, disc_price, stock_status = cur.fetchone()
    assert Decimal(str(margin)) == Decimal("20.00")
    assert Decimal(str(disc_price)) == Decimal("850.00")
    assert stock_status == "Low Stock"
    cur.close()


def test_18_triggers_exist(db):
    cur = db.cursor()
    cur.execute("SELECT COUNT(*) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA = 'retailiq_db'")
    assert cur.fetchone()[0] >= 9
    cur.close()


def test_19_views_exist_and_queryable(db):
    cur = db.cursor()
    views = [
        "vw_customer_summary", "vw_product_performance", "vw_monthly_sales",
        "vw_yearly_sales", "vw_category_performance", "vw_inventory_status",
        "vw_low_stock_products", "vw_profit_analysis", "vw_return_analysis",
        "vw_payment_summary", "vw_sales_dashboard", "vw_supplier_performance",
    ]
    for v in views:
        cur.execute(f"SELECT COUNT(*) FROM {v}")
        assert cur.fetchone()[0] >= 0
    cur.close()


def test_20_all_business_queries_execute(db):
    cur = db.cursor()
    for qf in sorted(QUERIES_DIR.glob("*.sql")):
        buf = []
        for line in qf.read_text(encoding="utf-8").splitlines():
            s = line.strip()
            if not s or s.startswith("--"):
                continue
            buf.append(line)
            if s.endswith(";"):
                stmt = "\n".join(buf).strip()[:-1].strip()
                buf = []
                if stmt and not stmt.upper().startswith("USE "):
                    cur.execute(stmt)
                    if cur.with_rows:
                        cur.fetchall()
                    try:
                        while cur.nextset():
                            if cur.with_rows:
                                cur.fetchall()
                    except mysql.connector.InterfaceError:
                        pass
    db.rollback()
    cur.close()


def test_21_dataset_row_counts(db):
    cur = db.cursor()
    counts = {}
    for t in ["Customers", "Categories", "Suppliers", "Products", "Inventory", "Orders", "Order_Items", "Product_Returns"]:
        cur.execute(f"SELECT COUNT(*) FROM {t}")
        counts[t] = cur.fetchone()[0]
    assert counts["Customers"] == 1000
    assert counts["Categories"] == 15
    assert counts["Suppliers"] == 50
    assert counts["Products"] == 500
    assert counts["Inventory"] == 500
    assert counts["Orders"] == 10000
    assert 25000 <= counts["Order_Items"] <= 35000
    assert 500 <= counts["Product_Returns"] <= 1000
    cur.close()


def test_22_referential_integrity(db):
    cur = db.cursor()
    cur.execute("""
        SELECT COUNT(*) FROM Order_Items oi
        LEFT JOIN Orders o ON oi.order_id = o.order_id
        LEFT JOIN Products p ON oi.product_id = p.product_id
        WHERE o.order_id IS NULL OR p.product_id IS NULL
    """)
    assert cur.fetchone()[0] == 0
    cur.close()


def test_23_revenue_reconciliation(db):
    cur = db.cursor()
    cur.execute("""
        SELECT
            (SELECT ROUND(SUM(net_revenue), 2) FROM vw_yearly_sales) AS yearly_rev,
            (SELECT ROUND(SUM(recognized_net_revenue), 2) FROM vw_sales_dashboard
             WHERE order_status IN ('Confirmed','Shipped','Delivered','Returned')) AS dash_rev
    """)
    yearly_rev, dash_rev = cur.fetchone()
    assert abs(Decimal(str(yearly_rev)) - Decimal(str(dash_rev))) <= Decimal("0.05")
    cur.close()


def test_24_profit_calculation_consistency(db):
    cur = db.cursor()
    cur.execute("""
        SELECT
            ROUND(SUM(net_revenue - net_cogs - gross_profit), 2)
        FROM vw_category_performance
    """)
    diff = cur.fetchone()[0]
    assert abs(Decimal(str(diff))) <= Decimal("0.10")
    cur.close()


def test_25_concurrent_order_handling():
    """Simulate 5 concurrent buyers racing for 3 remaining units of an isolated test product."""
    setup_conn = get_connection(include_db=True)
    scur = setup_conn.cursor()
    cargs = scur.callproc(
        "AddCustomer",
        ("Race", "Tester", "race.tester@retailiq.in", "+91-9222233334",
         "Male", "1995-07-10", "Bengaluru", "Karnataka", "India", "2025-01-01", 0),
    )
    cust_id = cargs[10]
    pargs = scur.callproc(
        "AddProduct",
        ("Limited Stock Item", "RIQ-RACE-0001", 1, 1, Decimal("100.00"), Decimal("200.00"),
         "Concurrency test item", 3, 1, 0),
    )
    prod_id = pargs[9]
    setup_conn.close()

    created_orders = []

    def try_buy(idx):
        c = get_connection(include_db=True)
        cur = c.cursor()
        try:
            res = cur.callproc(
                "PlaceOrder",
                (cust_id, prod_id, 1, Decimal("0.00"), Decimal("0.00"),
                 f"{idx} Race Road", "Bengaluru", "UPI", 0),
            )
            return ("OK", res[8])
        except mysql.connector.Error as err:
            return ("ERR", str(err))
        finally:
            cur.close()
            c.close()

    try:
        with concurrent.futures.ThreadPoolExecutor(max_workers=5) as ex:
            results = list(ex.map(try_buy, range(5)))

        ok_orders = [r[1] for r in results if r[0] == "OK"]
        err_calls = [r[1] for r in results if r[0] == "ERR"]
        created_orders.extend(ok_orders)

        assert len(ok_orders) == 3, f"Expected exactly 3 orders to succeed, got {results}"
        assert len(err_calls) == 2

        chk_conn = get_connection(include_db=True)
        chk_cur = chk_conn.cursor()
        chk_cur.execute("SELECT quantity_available FROM Inventory WHERE product_id = %s", (prod_id,))
        assert chk_cur.fetchone()[0] == 0
        chk_cur.close()
        chk_conn.close()
    finally:
        clean = get_connection(include_db=True)
        ccur = clean.cursor()
        ccur.execute("SET @DISABLE_RETAILIQ_TRIGGERS = 1")
        for oid in created_orders:
            ccur.execute("DELETE FROM Payments WHERE order_id = %s", (oid,))
            ccur.execute("DELETE FROM Inventory_Transactions WHERE reference_id = %s", (oid,))
            ccur.execute("DELETE FROM Orders WHERE order_id = %s", (oid,))
        ccur.execute("DELETE FROM Audit_Logs WHERE table_name = 'Inventory' AND record_id = %s", (prod_id,))
        ccur.execute("DELETE FROM Inventory_Transactions WHERE product_id = %s", (prod_id,))
        ccur.execute("DELETE FROM Inventory WHERE product_id = %s", (prod_id,))
        ccur.execute("DELETE FROM Products WHERE product_id = %s", (prod_id,))
        ccur.execute("DELETE FROM Customers WHERE customer_id = %s", (cust_id,))
        ccur.execute("SET @DISABLE_RETAILIQ_TRIGGERS = 0")
        clean.commit()
        ccur.close()
        clean.close()


def test_26_and_27_idempotent_setup_safe(db):
    """Verify views, procedures, and data survive repeated setup without duplication."""
    import subprocess
    db.rollback()
    res = subprocess.run(
        [sys.executable, str(BASE_DIR / "scripts" / "setup_database.py")],
        capture_output=True, text=True, check=True
    )
    assert "completed successfully" in res.stdout
    cur = db.cursor()
    cur.execute("SELECT COUNT(*) FROM Customers")
    assert cur.fetchone()[0] == 1000
    db.rollback()
    cur.close()
