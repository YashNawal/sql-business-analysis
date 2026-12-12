-- ============================================================================
-- 02_customer_retention_churn.sql
-- Business Questions 7 to 12: LTV, Repeat Rate, Cohorts, Retention & Churn
-- ============================================================================

-- Q7: Top 15 Customers by Lifetime Value (LTV) and Order Frequency
SELECT
    c.customer_id,
    c.customer_state,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(p.payment_value), 2) AS lifetime_value,
    ROUND(AVG(p.payment_value), 2) AS avg_order_value,
    MIN(o.order_purchase_date) AS first_order_date,
    MAX(o.order_purchase_date) AS last_order_date
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
JOIN payments p ON o.order_id = p.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_id, c.customer_state
ORDER BY lifetime_value DESC
LIMIT 15;

-- Q8: One-Time vs Repeat Customer Distribution & Revenue Contribution
WITH cust_orders AS (
    SELECT
        o.customer_id,
        COUNT(DISTINCT o.order_id) AS order_count,
        SUM(p.payment_value) AS total_spent
    FROM orders o
    JOIN payments p ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY o.customer_id
)
SELECT
    CASE
        WHEN order_count = 1 THEN '1 Order (One-Time)'
        WHEN order_count BETWEEN 2 AND 3 THEN '2-3 Orders (Repeat)'
        ELSE '4+ Orders (Loyal)'
    END AS customer_tier,
    COUNT(*) AS customer_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS customer_pct,
    ROUND(SUM(total_spent), 2) AS tier_revenue,
    ROUND(SUM(total_spent) * 100.0 / SUM(SUM(total_spent)) OVER (), 2) AS revenue_pct
FROM cust_orders
GROUP BY 1
ORDER BY tier_revenue DESC;

-- Q9: Average Days Between Consecutive Orders per Repeat Customer using LEAD()
WITH ordered_purchases AS (
    SELECT
        customer_id,
        order_id,
        order_purchase_date,
        LEAD(order_purchase_date) OVER (
            PARTITION BY customer_id
            ORDER BY order_purchase_date
        ) AS next_order_date
    FROM orders
    WHERE order_status = 'delivered'
)
SELECT
    ROUND(AVG(julianday(next_order_date) - julianday(order_purchase_date)), 1) AS avg_days_between_orders,
    MIN(CAST(julianday(next_order_date) - julianday(order_purchase_date) AS INTEGER)) AS min_days,
    MAX(CAST(julianday(next_order_date) - julianday(order_purchase_date) AS INTEGER)) AS max_days
FROM ordered_purchases
WHERE next_order_date IS NOT NULL;

-- Q10: Quarterly Cohort Retention Matrix (Cohort Quarter vs Quarters Since First Order)
WITH first_orders AS (
    SELECT
        customer_id,
        MIN(order_purchase_date) AS first_date
    FROM orders
    WHERE order_status = 'delivered'
    GROUP BY customer_id
),
cohort_base AS (
    SELECT
        o.customer_id,
        strftime('%Y', f.first_date) || '-Q' || (((CAST(strftime('%m', f.first_date) AS INTEGER) - 1) / 3) + 1) AS cohort_quarter,
        (CAST(strftime('%Y', o.order_purchase_date) AS INTEGER) - CAST(strftime('%Y', f.first_date) AS INTEGER)) * 4
        + (((CAST(strftime('%m', o.order_purchase_date) AS INTEGER) - 1) / 3) - ((CAST(strftime('%m', f.first_date) AS INTEGER) - 1) / 3)) AS qtr_offset
    FROM orders o
    JOIN first_orders f ON o.customer_id = f.customer_id
    WHERE o.order_status = 'delivered'
)
SELECT
    cohort_quarter,
    qtr_offset,
    COUNT(DISTINCT customer_id) AS active_customers
FROM cohort_base
WHERE qtr_offset BETWEEN 0 AND 5
GROUP BY cohort_quarter, qtr_offset
ORDER BY cohort_quarter, qtr_offset;

-- Q11: Customer Churn Status (Active <= 90 days, At-Risk 91-180 days, Churned > 180 days)
WITH max_dt AS (
    SELECT MAX(order_purchase_date) AS ref_date FROM orders
),
cust_recency AS (
    SELECT
        o.customer_id,
        MAX(o.order_purchase_date) AS last_purchase,
        CAST(julianday((SELECT ref_date FROM max_dt)) - julianday(MAX(o.order_purchase_date)) AS INTEGER) AS recency_days
    FROM orders o
    WHERE o.order_status = 'delivered'
    GROUP BY o.customer_id
)
SELECT
    CASE
        WHEN recency_days <= 90 THEN 'Active (<=90d)'
        WHEN recency_days <= 180 THEN 'At-Risk (91-180d)'
        ELSE 'Churned (>180d)'
    END AS churn_segment,
    COUNT(*) AS customer_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_customers
FROM cust_recency
GROUP BY 1
ORDER BY customer_count DESC;

-- Q12: First vs Second Order Value Comparison using ROW_NUMBER()
WITH numbered_orders AS (
    SELECT
        o.customer_id,
        o.order_id,
        p.payment_value,
        ROW_NUMBER() OVER (PARTITION BY o.customer_id ORDER BY o.order_purchase_date) AS order_seq
    FROM orders o
    JOIN payments p ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered'
)
SELECT
    order_seq,
    COUNT(*) AS orders_count,
    ROUND(AVG(payment_value), 2) AS avg_order_value
FROM numbered_orders
WHERE order_seq IN (1, 2, 3, 4)
GROUP BY order_seq
ORDER BY order_seq;
