-- ============================================================================
-- 01_revenue_and_trends.sql
-- Business Questions 1 to 6: Revenue, Growth, Seasonality & Category Mix
-- ============================================================================

-- Q1: Overall Business KPIs (Orders, Revenue, AOV, Active Customers)
SELECT
    COUNT(DISTINCT o.order_id) AS total_delivered_orders,
    COUNT(DISTINCT o.customer_id) AS active_customers,
    ROUND(SUM(p.payment_value), 2) AS total_revenue,
    ROUND(SUM(p.payment_value) / COUNT(DISTINCT o.order_id), 2) AS avg_order_value
FROM orders o
JOIN payments p ON o.order_id = p.order_id
WHERE o.order_status = 'delivered';

-- Q2: Monthly Revenue, Order Count, and Month-over-Month (MoM) Growth % using LAG()
WITH monthly_rev AS (
    SELECT
        strftime('%Y-%m', o.order_purchase_date) AS year_month,
        COUNT(DISTINCT o.order_id) AS total_orders,
        ROUND(SUM(p.payment_value), 2) AS monthly_revenue
    FROM orders o
    JOIN payments p ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
)
SELECT
    year_month,
    total_orders,
    monthly_revenue,
    LAG(monthly_revenue) OVER (ORDER BY year_month) AS prev_month_revenue,
    ROUND(
        (monthly_revenue - LAG(monthly_revenue) OVER (ORDER BY year_month)) * 100.0
        / NULLIF(LAG(monthly_revenue) OVER (ORDER BY year_month), 0),
        2
    ) AS mom_growth_pct
FROM monthly_rev
ORDER BY year_month;

-- Q3: Running Cumulative Revenue by Year using Window Frame
WITH monthly_rev AS (
    SELECT
        strftime('%Y', o.order_purchase_date) AS order_year,
        strftime('%Y-%m', o.order_purchase_date) AS year_month,
        ROUND(SUM(p.payment_value), 2) AS monthly_revenue
    FROM orders o
    JOIN payments p ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1, 2
)
SELECT
    order_year,
    year_month,
    monthly_revenue,
    ROUND(SUM(monthly_revenue) OVER (
        PARTITION BY order_year
        ORDER BY year_month
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ), 2) AS ytd_cumulative_revenue
FROM monthly_rev
ORDER BY year_month;

-- Q4: Top Product Categories by Revenue, Units Sold, and Cumulative Pareto Share %
WITH cat_rev AS (
    SELECT
        pr.category_name,
        COUNT(*) AS units_sold,
        ROUND(SUM(oi.price), 2) AS product_revenue
    FROM order_items oi
    JOIN orders o ON oi.order_id = o.order_id
    JOIN products pr ON oi.product_id = pr.product_id
    WHERE o.order_status = 'delivered'
    GROUP BY pr.category_name
)
SELECT
    category_name,
    units_sold,
    product_revenue,
    ROUND(product_revenue * 100.0 / SUM(product_revenue) OVER (), 2) AS revenue_share_pct,
    ROUND(
        SUM(product_revenue) OVER (ORDER BY product_revenue DESC) * 100.0
        / SUM(product_revenue) OVER (),
        2
    ) AS cumulative_share_pct
FROM cat_rev
ORDER BY product_revenue DESC;

-- Q5: Quarterly Revenue & Year-over-Year (YoY) Comparison
WITH qtr_rev AS (
    SELECT
        CAST(strftime('%Y', o.order_purchase_date) AS INTEGER) AS yr,
        ((CAST(strftime('%m', o.order_purchase_date) AS INTEGER) - 1) / 3) + 1 AS qtr,
        ROUND(SUM(p.payment_value), 2) AS revenue
    FROM orders o
    JOIN payments p ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1, 2
)
SELECT
    yr,
    'Q' || qtr AS quarter,
    revenue,
    LAG(revenue) OVER (PARTITION BY qtr ORDER BY yr) AS prev_year_qtr_revenue,
    ROUND(
        (revenue - LAG(revenue) OVER (PARTITION BY qtr ORDER BY yr)) * 100.0
        / NULLIF(LAG(revenue) OVER (PARTITION BY qtr ORDER BY yr), 0),
        2
    ) AS yoy_growth_pct
FROM qtr_rev
ORDER BY yr, qtr;

-- Q6: Top 3 Revenue-Generating Products within Each Category using DENSE_RANK()
WITH prod_rev AS (
    SELECT
        pr.category_name,
        pr.product_id,
        COUNT(*) AS units_sold,
        ROUND(SUM(oi.price), 2) AS total_revenue
    FROM order_items oi
    JOIN orders o ON oi.order_id = o.order_id
    JOIN products pr ON oi.product_id = pr.product_id
    WHERE o.order_status = 'delivered'
    GROUP BY pr.category_name, pr.product_id
),
ranked AS (
    SELECT
        *,
        DENSE_RANK() OVER (PARTITION BY category_name ORDER BY total_revenue DESC) AS rev_rank
    FROM prod_rev
)
SELECT category_name, product_id, units_sold, total_revenue, rev_rank
FROM ranked
WHERE rev_rank <= 3
ORDER BY category_name, rev_rank;
