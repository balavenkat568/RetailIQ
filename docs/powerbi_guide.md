# RetailIQ – Power BI Dashboard Specification & Connection Guide

## 1. Ready-to-Use Exports (`powerbi/`)
1. `sales_summary.csv` (from `vw_sales_dashboard`)
2. `monthly_revenue.csv` (from `vw_monthly_sales`)
3. `yearly_revenue.csv` (from `vw_yearly_sales`)
4. `customer_analysis.csv` (from `vw_customer_summary`)
5. `product_performance.csv` (from `vw_product_performance`)
6. `inventory_status.csv` (from `vw_inventory_status`)
7. `category_profit.csv` (from `vw_category_performance`)
8. `returns_analysis.csv` (from `vw_return_analysis`)
9. `payment_analysis.csv` (from `vw_payment_summary`)
10. `customer_segmentation.csv` (RFM & Value Tiers)

*(Note: Power BI Desktop `.pbix` files are proprietary binary archives; per project standards, no synthetic `.pbix` is fabricated. Follow Section 5 below to connect directly to `retailiq_db` or the CSVs in under 5 minutes.)*

---

## 2. Semantic Data Model Relationships
When connecting directly to MySQL (`retailiq_db`) or importing the CSVs:
- `Customers[customer_id]` (`1`) → (`*`) `sales_summary[customer_id]`
- `Categories[category_id]` (`1`) → (`*`) `product_performance[category_id]`
- `product_performance[product_id]` (`1`) → (`1`) `inventory_status[product_id]`
- `product_performance[product_id]` (`1`) → (`*`) `returns_analysis[product_id]`
- `sales_summary[order_id]` (`1`) → (`*`) `returns_analysis[order_id]`
- Create a dedicated `Calendar` table (`Date`, `Year`, `Month`, `Quarter`, `DayType`) linked to `sales_summary[order_day]`.

---

## 3. Core DAX Measures
```dax
Total Net Revenue =
SUMX(
    FILTER(sales_summary, sales_summary[order_status] IN {"Confirmed", "Shipped", "Delivered", "Returned"}),
    sales_summary[recognized_net_revenue]
)

Total Gross Profit =
SUMX(
    FILTER(sales_summary, sales_summary[order_status] IN {"Confirmed", "Shipped", "Delivered", "Returned"}),
    sales_summary[recognized_gross_profit]
)

Gross Margin % =
DIVIDE([Total Gross Profit], [Total Net Revenue], 0)

Total Recognized Orders =
CALCULATE(
    DISTINCTCOUNT(sales_summary[order_id]),
    sales_summary[order_status] IN {"Confirmed", "Shipped", "Delivered", "Returned"}
)

Average Order Value =
DIVIDE([Total Net Revenue], [Total Recognized Orders], 0)

Repeat Customer Rate % =
DIVIDE(
    CALCULATE(COUNTROWS(customer_analysis), customer_analysis[total_orders] >= 2),
    CALCULATE(COUNTROWS(customer_analysis), customer_analysis[total_orders] >= 1),
    0
)

Total Inventory Cost Value =
SUM(inventory_status[inventory_cost_value])

Return Rate % =
DIVIDE(
    SUM(product_performance[units_returned]),
    SUM(product_performance[units_sold]),
    0
)
```

---

## 4. Four-Page Dashboard Layout Specification

### Page 1 – Executive Overview
- **KPI Cards (Top Row):** Total Net Revenue (INR), Total Gross Profit (INR), Gross Margin %, Total Recognized Orders, Total Registered Customers, Average Order Value.
- **Line/Area Chart:** Monthly Revenue & Gross Profit Trend (`month_label` on X-axis).
- **Clustered Bar Chart:** Net Revenue by Category (`category_name`).
- **Horizontal Bar Chart / Table:** Top 10 Products by Net Revenue (`product_performance`).
- **Slicers:** Year (`2023`, `2024`, `2025`), Shipping City, Day Type (`Weekday`/`Weekend`).

### Page 2 – Customer Analytics
- **Donut / Bar Chart:** Customer Distribution by Value Tier & RFM Segment (`customer_segmentation.csv`).
- **KPI Cards:** Repeat Customers, Repeat Retention %, Active Buyers.
- **Map / Bar Chart:** City-wise Net Revenue (`shipping_city` across India).
- **Line Chart:** Monthly New Customer Acquisition (`registration_date`).
- **Table:** Top 15 VIP Customers (`customer_name`, `city`, `total_orders`, `lifetime_net_spend`).

### Page 3 – Inventory Analytics
- **KPI Cards:** Total Inventory Cost Value, Total Retail Value, Out-of-Stock SKUs, Low-Stock Active SKUs.
- **Stacked Bar Chart:** Stock Health Breakdown (`Out of Stock`, `Low Stock`, `Adequate`, `Overstocked`) by Category.
- **Scatter Plot:** Units Sold vs. Current Stock (`quantity_available`) to highlight Fast-Moving Shortage Risks vs. Slow-Moving Overstock.
- **Action Table:** Low-Stock & Out-of-Stock Procurement List with Supplier Name and Reorder Level.

### Page 4 – Profit and Returns
- **KPI Cards:** Overall Gross Margin %, Total Refunds Issued (INR), Overall Unit Return Rate %, Loss-Making SKU Count.
- **Combo Chart (Bar + Line):** Category-wise Gross Profit vs. Gross Margin %.
- **Bar Chart:** Top Return Reasons (`return_reason`) by Count & Refund Amount.
- **Conditional Table:** Loss-Making Products (`gross_profit < 0`) and High-Return Products (`return_rate_pct`).

---

## 5. Step-by-Step Power BI Connection Guide

### Option A: Connect via CSV Exports (Zero Driver Setup)
1. Open **Power BI Desktop** -> **Get Data** -> **Text/CSV**.
2. Browse to `RetailIQ/powerbi/` and load the 10 CSV files.
3. Click **Transform Data** to confirm `DECIMAL` / `Currency` types (INR `₹`) and `DATE` columns, then click **Close & Apply**.

### Option B: Connect Directly to MySQL (`retailiq_db`)
1. Ensure **MySQL Connector/NET** is installed on Windows.
2. Open **Power BI Desktop** -> **Get Data** -> **Database** -> **MySQL database**.
3. Server: `127.0.0.1:3306` | Database: `retailiq_db`.
4. Select the 12 `vw_*` views in Navigator and click **Load**.
