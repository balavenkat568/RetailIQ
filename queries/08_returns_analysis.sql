-- ============================================================================
-- RetailIQ – Sales, Inventory and Customer Analytics System
-- File: queries/08_returns_analysis.sql
-- Scope: Queries 55 to 62 (Returns, Refunds, Payments & Cancellations)
-- ============================================================================

USE retailiq_db;
SET @reporting_cutoff = '2025-12-31';

-- ----------------------------------------------------------------------------
-- Query 55
-- Business Question: Identify the most frequently returned products (by return events & qty).
-- SQL Concept Used: JOIN, GROUP BY, HAVING, ORDER BY
-- Short Explanation: Aggregates Product_Returns by product (excluding Rejected
--                    returns for unit impact, while also showing total requests).
-- Business Importance: Highlights quality defects, misleading listings, or sizing
--                      issues requiring immediate product page fixes.
-- ----------------------------------------------------------------------------
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    COUNT(pr.return_id) AS return_requests,
    SUM(CASE WHEN pr.return_status IN ('Approved', 'Refunded') THEN pr.quantity_returned ELSE 0 END) AS approved_units_returned,
    ROUND(SUM(CASE WHEN pr.return_status IN ('Approved', 'Refunded') THEN pr.refund_amount ELSE 0.00 END), 2) AS total_refunded_inr
FROM Product_Returns pr
INNER JOIN Order_Items oi ON pr.order_item_id = oi.order_item_id
INNER JOIN Products p ON oi.product_id = p.product_id
INNER JOIN Categories c ON p.category_id = c.category_id
GROUP BY p.product_id, p.sku, p.product_name, c.category_name
HAVING return_requests >= 2
ORDER BY approved_units_returned DESC, return_requests DESC
LIMIT 20;

-- ----------------------------------------------------------------------------
-- Query 56
-- Business Question: Calculate product return rate % (for products with >= 20 units sold).
-- SQL Concept Used: View Querying / HAVING, NULLIF(), ORDER BY
-- Short Explanation: Filters statistically meaningful volume (>= 20 units sold)
--                    and ranks products by return_rate_pct descending.
-- Business Importance: Prevents low-volume noise while surfacing true high-return SKUs.
-- ----------------------------------------------------------------------------
SELECT
    product_id,
    sku,
    product_name,
    category_name,
    units_sold,
    units_returned,
    return_rate_pct,
    total_refunds
FROM vw_product_performance
WHERE units_sold >= 20
ORDER BY return_rate_pct DESC, units_returned DESC
LIMIT 20;

-- ----------------------------------------------------------------------------
-- Query 57
-- Business Question: Calculate category-wise return rates and refund impact.
-- SQL Concept Used: View Querying, ORDER BY DESC
-- Short Explanation: Summarizes units sold, units returned, return rate %, and
--                    total refunds per category.
-- Business Importance: Identifies categories (e.g., Clothing, Footwear) needing
--                      size guides or stricter QC before dispatch.
-- ----------------------------------------------------------------------------
SELECT
    category_id,
    category_name,
    total_units_sold,
    total_units_returned,
    return_rate_pct,
    total_refunds,
    net_revenue
FROM vw_category_performance
ORDER BY return_rate_pct DESC, total_refunds DESC;

-- ----------------------------------------------------------------------------
-- Query 58
-- Business Question: Find the most common return reasons and their share of refunds.
-- SQL Concept Used: GROUP BY, COUNT(), SUM() OVER(), Window Percentage
-- Short Explanation: Aggregates Product_Returns by return_reason to rank root causes.
-- Business Importance: Directs operations teams toward packaging improvements vs.
--                      supplier quality enforcement.
-- ----------------------------------------------------------------------------
SELECT
    return_reason,
    COUNT(*) AS return_count,
    SUM(quantity_returned) AS total_units_returned,
    ROUND(SUM(refund_amount), 2) AS total_refund_inr,
    ROUND((COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0)) * 100, 2) AS share_of_returns_pct
FROM Product_Returns
GROUP BY return_reason
ORDER BY return_count DESC;

-- ----------------------------------------------------------------------------
-- Query 59
-- Business Question: Calculate total refunds issued by return status and by year.
-- SQL Concept Used: YEAR(), GROUP BY WITH ROLLUP, Conditional SUM()
-- Short Explanation: Breaks down total refund amounts across Requested, Approved,
--                    Refunded, and Rejected statuses per year.
-- Business Importance: Reconciles reverse-logistics liability and cash outflows.
-- ----------------------------------------------------------------------------
WITH returns_with_year AS (
    SELECT
        YEAR(return_date) AS ret_yr,
        return_status,
        quantity_returned,
        refund_amount
    FROM Product_Returns
    WHERE DATE(return_date) <= @reporting_cutoff
)
SELECT
    COALESCE(CAST(ret_yr AS CHAR), 'ALL YEARS') AS return_year,
    COUNT(*) AS total_return_records,
    SUM(CASE WHEN return_status = 'Refunded' THEN quantity_returned ELSE 0 END) AS refunded_units,
    ROUND(SUM(CASE WHEN return_status = 'Refunded' THEN refund_amount ELSE 0.00 END), 2) AS refunded_inr,
    ROUND(SUM(CASE WHEN return_status = 'Approved' THEN refund_amount ELSE 0.00 END), 2) AS approved_pending_payout_inr,
    ROUND(SUM(CASE WHEN return_status = 'Requested' THEN refund_amount ELSE 0.00 END), 2) AS requested_exposure_inr,
    SUM(CASE WHEN return_status = 'Rejected' THEN 1 ELSE 0 END) AS rejected_requests
FROM returns_with_year
GROUP BY ret_yr WITH ROLLUP;

-- ----------------------------------------------------------------------------
-- Query 60
-- Business Question: Analyse payment method popularity by attempts and settled volume.
-- SQL Concept Used: View Querying, SUM() OVER() share calculation
-- Short Explanation: Shows transaction share and settled INR value for UPI, Cards,
--                    COD, Wallet, and Net Banking.
-- Business Importance: Informs checkout UX ordering and payment gateway fee negotiations.
-- ----------------------------------------------------------------------------
SELECT
    payment_method,
    total_attempts,
    successful_payments,
    failed_payments,
    pending_payments,
    failure_rate_pct,
    total_settled_amount,
    ROUND((total_attempts / NULLIF(SUM(total_attempts) OVER (), 0)) * 100, 2) AS attempt_share_pct,
    ROUND((total_settled_amount / NULLIF(SUM(total_settled_amount) OVER (), 0)) * 100, 2) AS value_share_pct
FROM vw_payment_summary
ORDER BY total_settled_amount DESC;

-- ----------------------------------------------------------------------------
-- Query 61
-- Business Question: Calculate overall and method-wise failed payment rate.
-- SQL Concept Used: Conditional Aggregation, NULLIF(), GROUP BY WITH ROLLUP
-- Short Explanation: Computes failed payment attempts divided by total attempts
--                    across each payment method plus overall total.
-- Business Importance: Pinpoints flaky payment gateways to recover lost checkout conversion.
-- ----------------------------------------------------------------------------
SELECT
    COALESCE(payment_method, 'ALL PAYMENT METHODS') AS payment_method,
    COUNT(*) AS total_attempts,
    SUM(CASE WHEN payment_status = 'Failed' THEN 1 ELSE 0 END) AS failed_attempts,
    ROUND((SUM(CASE WHEN payment_status = 'Failed' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0)) * 100, 2) AS failed_payment_rate_pct
FROM Payments
WHERE DATE(payment_date) <= @reporting_cutoff
GROUP BY payment_method WITH ROLLUP;

-- ----------------------------------------------------------------------------
-- Query 62
-- Business Question: Calculate overall and yearly order cancellation rate.
-- SQL Concept Used: Conditional Aggregation, GROUP BY WITH ROLLUP, NULLIF()
-- Short Explanation: Computes % of all placed orders that ended in Cancelled status.
-- Business Importance: Monitors fulfillment reliability and pre-dispatch friction.
-- ----------------------------------------------------------------------------
WITH orders_with_year AS (
    SELECT
        YEAR(order_date) AS ord_yr,
        order_status
    FROM Orders
    WHERE DATE(order_date) <= @reporting_cutoff
)
SELECT
    COALESCE(CAST(ord_yr AS CHAR), 'ALL YEARS') AS order_year,
    COUNT(*) AS total_orders_placed,
    SUM(CASE WHEN order_status = 'Cancelled' THEN 1 ELSE 0 END) AS cancelled_orders,
    SUM(CASE WHEN order_status = 'Delivered' THEN 1 ELSE 0 END) AS delivered_orders,
    SUM(CASE WHEN order_status = 'Returned' THEN 1 ELSE 0 END) AS returned_orders,
    ROUND((SUM(CASE WHEN order_status = 'Cancelled' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0)) * 100, 2) AS cancellation_rate_pct
FROM orders_with_year
GROUP BY ord_yr WITH ROLLUP;
