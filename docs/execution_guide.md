# RetailIQ – Beginner-Friendly Execution Guide (Windows & MySQL Workbench)

You can set up and run the entire RetailIQ SQL project using **either** the automated Windows batch script (`Method 1`) **or** step-by-step manually inside MySQL Workbench (`Method 2`).

---

## Prerequisites
1. **MySQL Server 8.0.16+** running on `localhost` (`127.0.0.1:3306`).
2. **MySQL Workbench** installed.
3. **Python 3.10+** (only required for `Method 1` or regenerating datasets/Power BI CSVs).

---

## Method 1: Automatic Execution Using `setup.bat` (Recommended)

1. Open the `RetailIQ` project folder in Windows Explorer.
2. *(Optional)* Copy `.env.example` to `.env` and fill in your `DB_PASSWORD`. If you skip this step, `setup.bat` will prompt you safely for your MySQL host, port, user, and password and save `.env` locally (`.env` is excluded from Git).
3. Double-click `setup.bat` (or run `setup.bat` from Command Prompt / PowerShell inside `RetailIQ`).
4. `setup.bat` automatically:
   - Checks Python and MySQL availability.
   - Creates a local `.venv` virtual environment and installs dependencies (`Faker`, `mysql-connector-python`, `python-dotenv`, `pytest`).
   - Generates the synthetic dataset if not already present.
   - Creates `retailiq_db`, tables, constraints, indexes, loads seed data (skipping re-insert if already loaded so existing data is never destroyed), and creates all views, procedures, triggers, and functions.
   - Validates referential integrity and executes all 70 business queries.
   - Exports the 10 Power BI CSVs into `powerbi/` and dashboard JSON into `reports/`.
   - Runs the automated `pytest` suite.

---

## Method 2: Manual Execution Using MySQL Workbench

### Step 1: Open MySQL Workbench & Connect to `localhost`
1. Launch **MySQL Workbench**.
2. Under **MySQL Connections**, click your local connection (e.g., `Local instance MySQL80` at `127.0.0.1:3306`).
3. Enter your MySQL root password and click **OK**.

### Step 2: Run the Database Setup Scripts
You have two options inside MySQL Workbench:

#### Option A – Single Master Script (Fastest in Workbench)
1. Click **File -> Run SQL Script...** (or **File -> Open SQL Script...**).
2. Select `RetailIQ/database/00_master_workbench_setup.sql`.
3. Click **Run** (or press `Ctrl + Shift + Enter`).
4. Wait ~15–30 seconds for the 10,000 orders and ~28,000 order items to load cleanly.

#### Option B – Individual Scripts (Strict Numerical Order)
Open and execute each file via **File -> Open SQL Script...** -> Lightning Bolt icon (`Ctrl + Shift + Enter`):
1. `database/01_create_database.sql`
2. `database/02_create_tables.sql`
3. `database/03_constraints.sql`
4. `database/04_indexes.sql`
5. `database/05_insert_data.sql`
6. `database/06_views.sql`
7. `database/07_stored_procedures.sql`
8. `database/08_triggers.sql`
9. `database/09_functions.sql`

### Step 3: Refresh Schemas & View Tables
1. In the left **Navigator -> Schemas** panel, click the **Refresh** icon (two curved arrows).
2. Expand **`retailiq_db` -> `Tables`**, **`Views`**, **`Stored Procedures`**, and **`Functions`**.
3. Right-click any table (e.g., `Orders`) -> **Select Rows - Limit 1000** to inspect the data.

### Step 4: Select Default Database & Execute Business Queries
1. Double-click `retailiq_db` in the Schemas panel (it turns **bold**), or run `USE retailiq_db;`.
2. Open any file from `RetailIQ/queries/` (e.g., `04_sales_analysis.sql`).
3. Highlight a single query and click the **Execute Selection** icon (lightning bolt with cursor `I`), or press `Ctrl + Shift + Enter` to run the entire file.
4. Inspect results in the **Result Grid** below.

### Step 5: Call Stored Procedures & Functions
Open `queries/09_crud_operations.sql` or run in a new query tab:
```sql
USE retailiq_db;
CALL GetMonthlySalesReport(2025);
CALL GetTopSellingProducts(10);
CALL GetLowStockProducts();
SELECT CalculateProfitMargin(400.00, 500.00) AS margin_pct;
```

### Step 6: Test Inventory Automation Triggers Safely
```sql
USE retailiq_db;
-- Check current stock of Product #1
SELECT product_id, quantity_available FROM Inventory WHERE product_id = 1;

-- Place a test order for 2 units (stock decreases automatically by 2)
CALL PlaceOrder(1, 1, 2, 0.00, 0.00, '12 MG Road', 'Hyderabad', 'UPI', @test_order_id);
SELECT @test_order_id AS created_order_id;
SELECT product_id, quantity_available FROM Inventory WHERE product_id = 1;

-- Cancel that order (stock restores automatically by 2)
CALL CancelOrder(@test_order_id);
SELECT product_id, quantity_available FROM Inventory WHERE product_id = 1;
```

### Step 7: Troubleshooting Common Errors
- **`Error Code: 1046. No database selected`**: Run `USE retailiq_db;` or double-click `retailiq_db` in the Schemas panel.
- **`Error Code: 1146. Table doesn't exist`**: Ensure scripts `01` through `04` ran without errors before `05`.
- **`Error Code: 2013. Lost connection to MySQL server during query`** while loading `05_insert_data.sql`: In Workbench go to **Edit -> Preferences -> SQL Editor**, increase **DBMS connection read timeout interval** to `120`, and re-run.
- **`Access denied for user 'root'@'localhost'`**: Double-check your password in `.env` or Workbench connection settings.
- **`Duplicate entry` when re-running `05_insert_data.sql`**: `05_insert_data.sql` is intended for initial seeding. Use `setup.bat` or `scripts/setup_database.py`, which automatically detects existing data and skips re-seeding safely.
