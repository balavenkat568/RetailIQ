@echo off
setlocal enabledelayedexpansion

echo ============================================================================
echo   RetailIQ - Sales, Inventory and Customer Analytics System (Windows Setup)
echo ============================================================================
echo.

cd /d "%~dp0"

REM 1. Check Python availability
python --version >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Python is not installed or not on PATH. Install Python 3.10+ and retry.
    pause
    exit /b 1
)
echo [OK] Python detected.

REM 2. Check MySQL CLI availability (informational)
where mysql >nul 2>&1
if errorlevel 1 (
    echo [WARN] mysql.exe not found in PATH. Python connector will still connect over TCP.
) else (
    echo [OK] MySQL CLI detected.
)

REM 3. Create virtual environment if missing
if not exist ".venv\Scripts\python.exe" (
    echo [INFO] Creating local Python virtual environment .venv...
    python -m venv .venv
    if errorlevel 1 (
        echo [ERROR] Failed to create virtual environment.
        pause
        exit /b 1
    )
)
echo [OK] Virtual environment ready.

REM 4. Install dependencies
echo [INFO] Installing Python dependencies from requirements.txt...
".venv\Scripts\python.exe" -m pip install --quiet -r requirements.txt
if errorlevel 1 (
    echo [ERROR] Failed to install dependencies.
    pause
    exit /b 1
)
echo [OK] Dependencies installed.

REM 5. Load or create .env securely
if not exist ".env" (
    echo [INFO] .env file not found. Creating local .env ^(excluded from Git^)...
    echo.
    echo Using default MySQL target: 127.0.0.1:3306 ^(user: root, db: retailiq_db^)
    set /p INPUT_PASS="Enter your MySQL root password: "
    > ".env" (
        echo DB_HOST=127.0.0.1
        echo DB_PORT=3306
        echo DB_USER=root
        echo DB_PASSWORD=!INPUT_PASS!
        echo DB_NAME=retailiq_db
    )
    echo [OK] Saved credentials to .env.
) else (
    echo [OK] Using existing .env configuration.
)

REM 6. Generate datasets if missing
if not exist "database\05_insert_data.sql" (
    echo [INFO] Generating synthetic Indian e-commerce datasets...
    ".venv\Scripts\python.exe" scripts\generate_data.py
    if errorlevel 1 (
        echo [ERROR] Dataset generation failed.
        pause
        exit /b 1
    )
) else (
    echo [OK] Synthetic datasets already present.
)

REM 7. Setup MySQL database, schema, seed, views, procedures, triggers, functions
echo [INFO] Initializing MySQL database retailiq_db...
".venv\Scripts\python.exe" scripts\setup_database.py
if errorlevel 1 (
    echo [ERROR] Database setup failed. Verify MySQL is running and .env credentials are valid.
    pause
    exit /b 1
)

REM 8. Validate database and run all 70 business queries
echo [INFO] Validating database integrity and executing 70 business queries...
".venv\Scripts\python.exe" scripts\validate_database.py
if errorlevel 1 (
    echo [ERROR] Database validation reported issues.
    pause
    exit /b 1
)

REM 9. Export Power BI CSVs and dashboard JSON
echo [INFO] Exporting Power BI reports...
".venv\Scripts\python.exe" scripts\export_reports.py
if errorlevel 1 (
    echo [ERROR] Report export failed.
    pause
    exit /b 1
)

REM 9b. Generate verified business insights & index benchmarks
echo [INFO] Generating business insights and index benchmarks...
".venv\Scripts\python.exe" scripts\generate_insights.py
".venv\Scripts\python.exe" scripts\benchmark_indexes.py

REM 10. Run automated pytest suite
echo [INFO] Running automated pytest suite...
".venv\Scripts\pytest.exe" tests -v
if errorlevel 1 (
    echo [WARN] Some tests failed or were skipped. Check tests output above.
) else (
    echo [OK] All automated tests passed.
)

echo.
echo ============================================================================
echo   RetailIQ Setup Complete!
echo   - Database : retailiq_db
echo   - Power BI : powerbi\*.csv
echo   - Reports  : reports\dashboard.html
echo ============================================================================
pause
