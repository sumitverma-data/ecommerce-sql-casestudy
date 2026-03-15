-- QUERY 1: Total Revenue & Key Metrics
SELECT 
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT o.customer_id) AS total_customers,
    ROUND(SUM(p.payment_value), 2) AS total_revenue,
    ROUND(AVG(p.payment_value), 2) AS avg_order_value
FROM orders o
JOIN payments p ON o.order_id = p.order_id
WHERE o.order_status = 'delivered';

-- QUERY 2: Top 10 Product Categories by Revenue
SELECT 
    p.product_category_name AS category,
    COUNT(DISTINCT oi.order_id) AS total_orders,
    ROUND(SUM(oi.price), 2) AS total_revenue,
    ROUND(AVG(oi.price), 2) AS avg_price
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
WHERE p.product_category_name IS NOT NULL
GROUP BY p.product_category_name
ORDER BY total_revenue DESC
LIMIT 10;

-- QUERY 3: Top 10 Customers by Lifetime Value
SELECT 
    o.customer_id,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(p.payment_value), 2) AS lifetime_value,
    ROUND(AVG(p.payment_value), 2) AS avg_order_value
FROM orders o
JOIN payments p ON o.order_id = p.order_id
WHERE o.order_status = 'delivered'
GROUP BY o.customer_id
ORDER BY lifetime_value DESC
LIMIT 10;

-- QUERY 4: Monthly Revenue Trend
SELECT 
    strftime('%Y-%m', o.order_purchase_timestamp) AS month,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(p.payment_value), 2) AS monthly_revenue
FROM orders o
JOIN payments p ON o.order_id = p.order_id
WHERE o.order_status = 'delivered'
GROUP BY month
ORDER BY month;

-- QUERY 5: Pareto Analysis — Revenue by Category
WITH category_revenue AS (
    SELECT 
        p.product_category_name AS category,
        ROUND(SUM(oi.price), 2) AS revenue
    FROM order_items oi
    JOIN products p ON oi.product_id = p.product_id
    WHERE p.product_category_name IS NOT NULL
    GROUP BY category
),
total AS (
    SELECT SUM(revenue) AS total_revenue FROM category_revenue
),
ranked AS (
    SELECT 
        category,
        revenue,
        ROUND(revenue * 100.0 / (SELECT total_revenue FROM total), 2) AS revenue_pct,
        ROUND(SUM(revenue) OVER (ORDER BY revenue DESC) * 100.0 / 
              (SELECT total_revenue FROM total), 2) AS cumulative_pct
    FROM category_revenue
    ORDER BY revenue DESC
)
SELECT * FROM ranked
WHERE cumulative_pct <= 80
ORDER BY revenue DESC;

-- QUERY 6: Revenue by Payment Method
SELECT 
    payment_type,
    COUNT(*) AS total_transactions,
    ROUND(SUM(payment_value), 2) AS total_revenue,
    ROUND(AVG(payment_value), 2) AS avg_payment
FROM payments
GROUP BY payment_type
ORDER BY total_revenue DESC;

-- QUERY 7: Average Delivery Time by State
SELECT 
    c.customer_state,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(AVG(julianday(o.order_delivered_customer_date) - 
              julianday(o.order_purchase_timestamp)), 1) AS avg_delivery_days
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_delivered_customer_date IS NOT NULL
AND o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY avg_delivery_days ASC
LIMIT 10;

-- QUERY 8: Repeat vs One-time Customers
SELECT 
    CASE 
        WHEN order_count = 1 THEN 'One-time Customer'
        WHEN order_count = 2 THEN 'Twice'
        ELSE 'Loyal (3+ orders)'
    END AS customer_type,
    COUNT(*) AS customer_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS percentage
FROM (
    SELECT 
        customer_id,
        COUNT(DISTINCT order_id) AS order_count
    FROM orders
    WHERE order_status = 'delivered'
    GROUP BY customer_id
) customer_orders
GROUP BY customer_type
ORDER BY customer_count DESC;

-- QUERY 9: Late Delivery Analysis
SELECT 
    c.customer_state,
    COUNT(*) AS total_orders,
    SUM(CASE 
        WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date 
        THEN 1 ELSE 0 
    END) AS late_deliveries,
    ROUND(SUM(CASE 
        WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date 
        THEN 1 ELSE 0 
    END) * 100.0 / COUNT(*), 2) AS late_delivery_pct
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_delivered_customer_date IS NOT NULL
AND o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY late_delivery_pct DESC
LIMIT 10;

-- QUERY 10: Revenue Ranking with Window Functions
WITH monthly_revenue AS (
    SELECT 
        strftime('%Y-%m', o.order_purchase_timestamp) AS month,
        ROUND(SUM(p.payment_value), 2) AS revenue
    FROM orders o
    JOIN payments p ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY month
)
SELECT 
    month,
    revenue,
    ROUND(AVG(revenue) OVER (
        ORDER BY month 
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2) AS rolling_3m_avg,
    RANK() OVER (ORDER BY revenue DESC) AS revenue_rank,
    ROUND((revenue - LAG(revenue) OVER (ORDER BY month)) * 100.0 / 
          LAG(revenue) OVER (ORDER BY month), 2) AS mom_growth_pct
FROM monthly_revenue
ORDER BY month;

