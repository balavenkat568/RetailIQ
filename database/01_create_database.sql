-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- Script: 01_create_database.sql
-- Purpose: Create the dedicated retailiq_db database with UTF8MB4 encoding.
-- Note: Safe to run repeatedly; preserves existing data if already created.
-- ============================================================================

CREATE DATABASE IF NOT EXISTS retailiq_db
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;

USE retailiq_db;
