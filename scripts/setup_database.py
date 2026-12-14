"""
RetailIQ - Idempotent Database Setup Script
Executes SQL scripts 01 through 09 cleanly, safely skipping table/constraint
re-creation or data re-seeding if retailiq_db is already populated.
Also builds database/00_master_workbench_setup.sql for one-click Workbench use.
"""

import re
import sys
from pathlib import Path
import mysql.connector
from db_config import get_connection, get_db_config

BASE_DIR = Path(__file__).resolve().parent.parent
DB_DIR = BASE_DIR / "database"


def parse_sql_statements(sql_text: str) -> list[str]:
    """Parse MySQL script handling DELIMITER changes cleanly."""
    statements = []
    delimiter = ";"
    buf = []

    for raw_line in sql_text.splitlines():
        stripped = raw_line.strip()
        if not stripped or stripped.startswith("--"):
            continue
        m = re.match(r"^DELIMITER\s+(.+)$", stripped, re.IGNORECASE)
        if m:
            delimiter = m.group(1).strip()
            continue

        buf.append(raw_line)
        joined = "\n".join(buf)
        if joined.rstrip().endswith(delimiter):
            stmt = joined.rstrip()[: -len(delimiter)].strip()
            if stmt:
                statements.append(stmt)
            buf = []

    leftover = "\n".join(buf).strip()
    if leftover:
        statements.append(leftover)
    return statements


def execute_sql_file(cursor, path: Path):
    sql_text = path.read_text(encoding="utf-8")
    stmts = parse_sql_statements(sql_text)
    for stmt in stmts:
        cursor.execute(stmt)


def build_master_workbench_script():
    """Assemble 00_master_workbench_setup.sql for MySQL Workbench File -> Run SQL Script."""
    master_path = DB_DIR / "00_master_workbench_setup.sql"
    ordered_files = [
        "01_create_database.sql",
        "02_create_tables.sql",
        "03_constraints.sql",
        "04_indexes.sql",
        "05_insert_data.sql",
        "06_views.sql",
        "07_stored_procedures.sql",
        "08_triggers.sql",
        "09_functions.sql",
    ]
    with open(master_path, "w", encoding="utf-8") as out:
        out.write("-- ============================================================================\n")
        out.write("-- RetailIQ – Master MySQL Workbench Setup Script\n")
        out.write("-- Generated automatically from scripts 01 through 09.\n")
        out.write("-- Run on a fresh retailiq_db instance via MySQL Workbench -> File -> Run SQL Script.\n")
        out.write("-- ============================================================================\n\n")
        for fname in ordered_files:
            p = DB_DIR / fname
            if p.exists():
                out.write(f"\n-- >>> BEGIN {fname} <<<\n")
                out.write(p.read_text(encoding="utf-8"))
                out.write(f"\n-- >>> END {fname} <<<\n")
    return master_path


def main():
    master_path = build_master_workbench_script()
    print(f"Built master Workbench script: {master_path.name}")

    cfg = get_db_config(include_db=False)
    db_name = get_db_config(include_db=True)["database"]

    try:
        conn = get_connection(include_db=False)
    except mysql.connector.Error as exc:
        print(f"ERROR: Could not connect to MySQL at {cfg['host']}:{cfg['port']} as '{cfg['user']}': {exc}")
        sys.exit(1)

    conn.autocommit = True
    cur = conn.cursor()

    # 1. Create database
    print("Running 01_create_database.sql...")
    execute_sql_file(cur, DB_DIR / "01_create_database.sql")
    cur.execute(f"USE `{db_name}`")

    # Check existing tables
    cur.execute("SHOW TABLES")
    existing_tables = {row[0].lower() for row in cur.fetchall()}

    if "customers" not in existing_tables:
        print("Running 02_create_tables.sql...")
        execute_sql_file(cur, DB_DIR / "02_create_tables.sql")
        print("Running 03_constraints.sql...")
        execute_sql_file(cur, DB_DIR / "03_constraints.sql")
        print("Running 04_indexes.sql...")
        execute_sql_file(cur, DB_DIR / "04_indexes.sql")
    else:
        print("Tables already exist; skipping 02_create_tables.sql, 03_constraints.sql, 04_indexes.sql.")

    # Check if data is already seeded
    cur.execute("SELECT COUNT(*) FROM Categories")
    cat_count = cur.fetchone()[0]
    if cat_count == 0:
        seed_path = DB_DIR / "05_insert_data.sql"
        if not seed_path.exists():
            print("ERROR: 05_insert_data.sql not found. Run scripts/generate_data.py first.")
            sys.exit(1)
        print("Running 05_insert_data.sql (loading dataset)...")
        execute_sql_file(cur, seed_path)
    else:
        print(f"Dataset already seeded ({cat_count} categories); skipping 05_insert_data.sql to preserve data.")

    # Always refresh views, functions, procedures, triggers idempotently
    for fname in ["06_views.sql", "09_functions.sql", "07_stored_procedures.sql", "08_triggers.sql"]:
        print(f"Running {fname}...")
        execute_sql_file(cur, DB_DIR / fname)

    cur.close()
    conn.close()
    print("RetailIQ database setup completed successfully.")


if __name__ == "__main__":
    main()
