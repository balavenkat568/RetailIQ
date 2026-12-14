# RetailIQ – Verified Business Insights Report

> **Data Provenance Note:** All metrics below are generated directly from live SQL queries executed against the **synthetic Indian e-commerce dataset** in `retailiq_db` (2023–2025, `seed = 42`).

## 1. Overall Portfolio Scale & Gross Margin
- **SQL Query Reference:** Query 11 & Query 48
- **Actual Query Result:** Across 8795 recognized orders, net revenue reached ₹152,758,397.92 with gross profit of ₹23,865,244.72 (15.62% gross margin) after ₹11,034,722.35 in discounts and ₹3,768,928.67 in refunds.
- **Interpretation:** Healthy core merchandising margin indicates strong baseline pricing power.
- **Business Recommendation:** Protect core full-price margin while trimming loss-making clearance discounts.

## 2. Highest Revenue-Generating Category
- **SQL Query Reference:** Query 49 & Query 69
- **Actual Query Result:** Electronics led all categories with ₹57,441,529.72 net revenue and ₹5,247,851.76 gross profit (9.14% margin).
- **Interpretation:** High-ticket Electronics/Appliances or high-frequency essentials drive top-line concentration.
- **Business Recommendation:** Prioritize Class-A SKU availability and supplier volume rebates in the top category.

## 3. Most Profitable Category
- **SQL Query Reference:** Query 49
- **Actual Query Result:** Electronics generated the highest absolute gross profit of ₹5,247,851.76 at a 9.14% margin.
- **Interpretation:** Category profit leadership does not always match revenue leadership when margins vary.
- **Business Recommendation:** Shift performance ad spend toward high-margin categories rather than gross GMV alone.

## 4. Top Revenue & Most Profitable Product
- **SQL Query Reference:** Query 16 & Query 51
- **Actual Query Result:** Top revenue SKU: Prime Bluetooth ANC Headphones Classic #037 (RIQ-ELE-0037) at ₹11,174,440.99. Most profitable SKU: Apex Ultrabook Laptop Lite #457 (RIQ-ELE-0457) with ₹1,414,987.65 profit.
- **Interpretation:** A small tier of flagship SKUs generates disproportionate earnings.
- **Business Recommendation:** Set higher safety-stock reorder thresholds for top-10 profit SKUs.

## 5. Loss-Making SKU Leakage
- **SQL Query Reference:** Query 52
- **Actual Query Result:** 14 products generated negative cumulative gross profit totaling ₹-1,547,608.94.
- **Interpretation:** Below-cost clearance pricing combined with stacked discounts erodes unit economics.
- **Business Recommendation:** Enforce minimum margin guardrails in checkout promotions and reprice negative-margin SKUs.

## 6. Strongest vs. Weakest Sales Month
- **SQL Query Reference:** Query 19 & Query 20
- **Actual Query Result:** Peak month was Nov 2025 (₹18,607,134.50, 1070 orders); lowest month was Jun 2023 (₹501,300.09, 45 orders).
- **Interpretation:** Festive seasonality (Oct–Nov) creates sharp demand peaks compared to off-season troughs.
- **Business Recommendation:** Pre-build buffer stock 45 days before Q4 festivals and run targeted clearance bundles in low months.

## 7. Multi-Year Revenue Trajectory
- **SQL Query Reference:** Query 13 & Query 22
- **Actual Query Result:** 2023: ₹13,768,880.22 (852 orders), 2024: ₹33,745,341.26 (2104 orders), 2025: ₹105,244,176.44 (5839 orders).
- **Interpretation:** Consistent year-over-year expansion across all 3 full calendar years.
- **Business Recommendation:** Scale regional fulfillment capacity in line with annual growth rate.

## 8. Weekend vs. Weekday Shopping Lift
- **SQL Query Reference:** Query 24
- **Actual Query Result:** Weekend avg daily revenue was ₹177,743.78 vs. ₹132,932.84 on weekdays.
- **Interpretation:** Indian e-commerce shoppers exhibit significantly higher weekend conversion.
- **Business Recommendation:** Schedule flash deals and customer support peak staffing for Friday evening–Sunday.

## 9. Highest-Spending Customer
- **SQL Query Reference:** Query 26
- **Actual Query Result:** Wahab Manne (Hyderabad) spent ₹852,229.86 across 36 orders.
- **Interpretation:** Repeat VIP buyers anchor stable recurring cash flow.
- **Business Recommendation:** Launch VIP early-access tiers and dedicated retention perks for top decile spenders.

## 10. Customer Retention & Zero-Order Opportunity
- **SQL Query Reference:** Query 27 & Query 33
- **Actual Query Result:** Out of 928 active buyers, 805 placed 2+ orders (86.75% repeat retention); 72 registered customers never ordered.
- **Interpretation:** Strong repeat conversion among buyers, with an untapped pool of signed-up non-buyers.
- **Business Recommendation:** Trigger automated first-purchase welcome coupons for zero-order accounts.

## 11. Top Geographic Market
- **SQL Query Reference:** Query 25
- **Actual Query Result:** Bengaluru led city-wise revenue with ₹24,522,538.81 across 1403 orders.
- **Interpretation:** Metro hubs account for the highest order density and basket value.
- **Business Recommendation:** Locate forward micro-fulfillment inventory near top metro hubs for faster SLAs.

## 12. Inventory Shortage Risks
- **SQL Query Reference:** Query 38, 39 & 43
- **Actual Query Result:** 25 products are out of stock (0 units) and 55 are at/below reorder level, while total stock value stands at ₹297,997,984.10.
- **Interpretation:** Stockouts on active SKUs directly cause lost conversion while capital sits in slow movers.
- **Business Recommendation:** Execute immediate POs via GetLowStockProducts() and discount slow-moving quartiles.

## 13. Product & Category Return Risk
- **SQL Query Reference:** Query 56, 57 & 58
- **Actual Query Result:** Highest return-rate SKU (>=20 sold): Veda Ashwagandha Capsules Plus #426 (16.00%). Highest return category: Home Appliances (3.38%). Top reason: 'Defective Product' (204 returns, ₹1,141,979.67).
- **Interpretation:** Sizing/fit and defect issues drive reverse-logistics cost and margin erosion.
- **Business Recommendation:** Add detailed sizing charts and stricter pre-dispatch QC for high-return categories.

## 14. Payment Method Dominance
- **SQL Query Reference:** Query 60 & Query 61
- **Actual Query Result:** UPI was the #1 payment rail with 4399 attempts, 10.34% failure rate, and ₹69,079,174.84 settled.
- **Interpretation:** UPI dominates Indian digital checkout volume; even small failure rates represent recoverable GMV.
- **Business Recommendation:** Add instant UPI fallback/retry prompts when a primary gateway fails.

## 15. Order Cancellation Rate & Discount Erosion
- **SQL Query Reference:** Query 54 & Query 62
- **Actual Query Result:** Overall order cancellation rate is 9.27%. Margin across discount bands: 0% (Full Price): 22.43%; 1-10% Discount: 13.42%; 10-20% Discount: 5.71%; >20% Discount: -3.76%.
- **Interpretation:** Pre-dispatch cancellations tie up reserved stock temporarily, while >20% discounts compress margins sharply.
- **Business Recommendation:** Cap automatic coupon stacking and introduce order-confirmation nudges for COD orders.

