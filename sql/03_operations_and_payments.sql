-- ============================================================================
-- 03_operations_and_payments.sql
-- Business Questions 13 to 18: Delivery SLA, Reviews, States & Payment Mix
-- ============================================================================

-- Q13: Impact of Delivery Delay on Customer Review Score
WITH delivery_perf AS (
    SELECT
        o.order_id,
        CAST(julianday(o.delivered_date) - julianday(o.estimated_delivery_date) AS INTEGER) AS delay_days,
        r.review_score
    FROM orders o
    JOIN reviews r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered' AND o.delivered_date IS NOT NULL
)
SELECT
    CASE
        WHEN delay_days <= 0 THEN 'On-Time / Early'
        WHEN delay_days BETWEEN 1 AND 3 THEN 'Slight Delay (1-3d)'
        ELSE 'Late (>3d)'
    END AS delivery_bucket,
    COUNT(*) AS total_orders,
    ROUND(AVG(review_score), 2) AS avg_review_score,
    ROUND(SUM(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS low_rating_pct
FROM delivery_perf
GROUP BY 1
ORDER BY avg_review_score DESC;

-- Q14: State-Level Revenue, Order Volume, and Late Delivery Rate
SELECT
    c.customer_state,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(p.payment_value), 2) AS total_revenue,
    ROUND(AVG(julianday(o.delivered_date) - julianday(o.order_purchase_date)), 1) AS avg_delivery_days,
    ROUND(
        SUM(CASE WHEN julianday(o.delivered_date) > julianday(o.estimated_delivery_date) THEN 1 ELSE 0 END) * 100.0
        / COUNT(*),
        2
    ) AS late_delivery_pct
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
JOIN payments p ON o.order_id = p.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY total_revenue DESC;

-- Q15: Payment Method Mix, Average Installments, and Revenue Share
SELECT
    p.payment_type,
    COUNT(*) AS transactions,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS txn_share_pct,
    ROUND(SUM(p.payment_value), 2) AS total_payment_value,
    ROUND(AVG(p.payment_value), 2) AS avg_payment_value,
    ROUND(AVG(p.payment_installments), 2) AS avg_installments
FROM payments p
JOIN orders o ON p.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY p.payment_type
ORDER BY total_payment_value DESC;

-- Q16: Order Cancellation & Non-Delivery Rate by Month
SELECT
    strftime('%Y-%m', order_purchase_date) AS year_month,
    COUNT(*) AS total_orders,
    SUM(CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END) AS canceled_orders,
    ROUND(SUM(CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS cancel_rate_pct
FROM orders
GROUP BY 1
ORDER BY 1;

-- Q17: Freight Cost as a Percentage of Product Price by Category
SELECT
    pr.category_name,
    ROUND(AVG(oi.price), 2) AS avg_item_price,
    ROUND(AVG(oi.freight_value), 2) AS avg_freight,
    ROUND(SUM(oi.freight_value) * 100.0 / SUM(oi.price), 2) AS freight_to_price_pct
FROM order_items oi
JOIN orders o ON oi.order_id = o.order_id
JOIN products pr ON oi.product_id = pr.product_id
WHERE o.order_status = 'delivered'
GROUP BY pr.category_name
ORDER BY freight_to_price_pct DESC;

-- Q18: High-Value States Ranked by Customer Density & Revenue per Customer
SELECT
    c.customer_state,
    COUNT(DISTINCT c.customer_id) AS unique_customers,
    ROUND(SUM(p.payment_value), 2) AS total_revenue,
    ROUND(SUM(p.payment_value) / COUNT(DISTINCT c.customer_id), 2) AS revenue_per_customer,
    DENSE_RANK() OVER (ORDER BY SUM(p.payment_value) DESC) AS revenue_rank
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
JOIN payments p ON o.order_id = p.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY revenue_rank;
