"""
Shared database configuration loader for RetailIQ.
Reads DB_HOST, DB_PORT, DB_USER, DB_PASSWORD, DB_NAME from .env or environment.
Never hardcodes credentials.
"""

import os
from pathlib import Path
from dotenv import load_dotenv
import mysql.connector

BASE_DIR = Path(__file__).resolve().parent.parent
load_dotenv(BASE_DIR / ".env")


def get_db_config(include_db: bool = True) -> dict:
    host = os.getenv("DB_HOST", "127.0.0.1")
    port = int(os.getenv("DB_PORT", "3306"))
    user = os.getenv("DB_USER", "root")
    password = os.getenv("DB_PASSWORD", os.getenv("MYSQL_PWD", ""))
    db_name = os.getenv("DB_NAME", "retailiq_db")

    cfg = {
        "host": host,
        "port": port,
        "user": user,
        "password": password,
        "charset": "utf8mb4",
        "collation": "utf8mb4_0900_ai_ci",
        "autocommit": False,
    }
    if include_db:
        cfg["database"] = db_name
    return cfg


def get_connection(include_db: bool = True):
    return mysql.connector.connect(**get_db_config(include_db=include_db))
