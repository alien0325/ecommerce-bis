-- ============================================================================
-- E-COMMERCE BUSINESS INTELLIGENCE - ADVANCED SQL QUERIES
-- Author: Yash Chaudhary
-- 50+ Production-Ready SQL Queries for Business Analytics
-- ============================================================================

-- ============================================================================
-- SECTION 1: REVENUE ANALYSIS
-- ============================================================================

-- Query 1: Monthly Revenue Trend
SELECT 
    strftime('%Y-%m', order_date) as month,
    COUNT(DISTINCT order_id) as total_orders,
    COUNT(DISTINCT customer_id) as unique_customers,
    SUM(total_amount) as monthly_revenue,
    ROUND(AVG(total_amount), 2) as avg_order_value
FROM orders
GROUP BY strftime('%Y-%m', order_date)
ORDER BY month;

-- Query 2: Revenue by Category
SELECT 
    p.category,
    COUNT(DISTINCT oi.order_id) as total_orders,
    SUM(oi.quantity * oi.price) as total_revenue,
    ROUND(AVG(oi.quantity * oi.price), 2) as avg_revenue_per_order,
    ROUND(SUM(oi.quantity * oi.price) * 100.0 / 
        (SELECT SUM(quantity * price) FROM order_items), 2) as revenue_percentage
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
GROUP BY p.category
ORDER BY total_revenue DESC;

-- Query 3: Top 10 Revenue Generating Products
SELECT 
    p.product_id,
    p.product_name,
    p.category,
    SUM(oi.quantity) as units_sold,
    SUM(oi.quantity * oi.price) as total_revenue,
    ROUND(AVG(oi.price), 2) as avg_selling_price
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
GROUP BY p.product_id, p.product_name, p.category
ORDER BY total_revenue DESC
LIMIT 10;

-- Query 4: Year-over-Year Revenue Growth
WITH monthly_revenue AS (
    SELECT 
        strftime('%Y', order_date) as year,
        strftime('%m', order_date) as month,
        SUM(total_amount) as revenue
    FROM orders
    GROUP BY strftime('%Y', order_date), strftime('%m', order_date)
)
SELECT 
    current.year || '-' || current.month as period,
    current.revenue as current_revenue,
    previous.revenue as previous_year_revenue,
    ROUND((current.revenue - previous.revenue) * 100.0 / previous.revenue, 2) as yoy_growth_percentage
FROM monthly_revenue current
LEFT JOIN monthly_revenue previous 
    ON current.month = previous.month 
    AND CAST(current.year AS INTEGER) = CAST(previous.year AS INTEGER) + 1
WHERE previous.revenue IS NOT NULL
ORDER BY current.year, current.month;

-- Query 5: Daily Revenue with Moving Average (7-day)
WITH daily_revenue AS (
    SELECT 
        DATE(order_date) as date,
        SUM(total_amount) as revenue
    FROM orders
    GROUP BY DATE(order_date)
)
SELECT 
    date,
    revenue,
    ROUND(AVG(revenue) OVER (
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ), 2) as moving_avg_7day
FROM daily_revenue
ORDER BY date;

-- ============================================================================
-- SECTION 2: CUSTOMER SEGMENTATION (RFM ANALYSIS)
-- ============================================================================

-- Query 6: RFM Score Calculation
WITH customer_metrics AS (
    SELECT 
        customer_id,
        julianday('2025-01-01') - julianday(MAX(order_date)) as recency_days,
        COUNT(DISTINCT order_id) as frequency,
        SUM(total_amount) as monetary
    FROM orders
    GROUP BY customer_id
),
rfm_scores AS (
    SELECT 
        customer_id,
        recency_days,
        frequency,
        monetary,
        NTILE(5) OVER (ORDER BY recency_days DESC) as R_score,
        NTILE(5) OVER (ORDER BY frequency ASC) as F_score,
        NTILE(5) OVER (ORDER BY monetary ASC) as M_score
    FROM customer_metrics
)
SELECT 
    customer_id,
    recency_days,
    frequency,
    ROUND(monetary, 2) as monetary,
    R_score,
    F_score,
    M_score,
    (R_score + F_score + M_score) as RFM_total_score
FROM rfm_scores
ORDER BY RFM_total_score DESC;

-- Query 7: Customer Segmentation Based on RFM
WITH customer_metrics AS (
    SELECT 
        customer_id,
        julianday('2025-01-01') - julianday(MAX(order_date)) as recency_days,
        COUNT(DISTINCT order_id) as frequency,
        SUM(total_amount) as monetary
    FROM orders
    GROUP BY customer_id
),
rfm_scores AS (
    SELECT 
        customer_id,
        recency_days,
        frequency,
        monetary,
        NTILE(5) OVER (ORDER BY recency_days DESC) as R_score,
        NTILE(5) OVER (ORDER BY frequency ASC) as F_score,
        NTILE(5) OVER (ORDER BY monetary ASC) as M_score
    FROM customer_metrics
)
SELECT 
    CASE 
        WHEN R_score >= 4 AND F_score >= 4 AND M_score >= 4 THEN 'Champions'
        WHEN R_score >= 3 AND F_score >= 3 AND M_score >= 3 THEN 'Loyal Customers'
        WHEN R_score >= 4 AND F_score <= 2 AND M_score <= 2 THEN 'Promising'
        WHEN R_score <= 2 AND F_score >= 3 AND M_score >= 3 THEN 'At Risk'
        WHEN R_score <= 2 AND F_score <= 2 AND M_score >= 3 THEN 'Cant Lose Them'
        WHEN R_score <= 2 AND F_score <= 2 AND M_score <= 2 THEN 'Lost'
        ELSE 'Others'
    END as customer_segment,
    COUNT(*) as customer_count,
    ROUND(AVG(monetary), 2) as avg_revenue,
    ROUND(SUM(monetary), 2) as total_revenue
FROM rfm_scores
GROUP BY customer_segment
ORDER BY total_revenue DESC;

-- Query 8: High-Value Customers (Top 20%)
WITH customer_revenue AS (
    SELECT 
        c.customer_id,
        c.name,
        c.city,
        SUM(o.total_amount) as total_revenue,
        COUNT(DISTINCT o.order_id) as total_orders,
        ROUND(AVG(o.total_amount), 2) as avg_order_value
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_id, c.name, c.city
)
SELECT 
    *,
    ROUND(total_revenue * 100.0 / SUM(total_revenue) OVER(), 2) as revenue_contribution_pct
FROM customer_revenue
WHERE total_revenue >= (
    SELECT PERCENTILE_CONT(0.8) WITHIN GROUP (ORDER BY total_revenue)
    FROM customer_revenue
)
ORDER BY total_revenue DESC;

-- ============================================================================
-- SECTION 3: CHURN ANALYSIS
-- ============================================================================

-- Query 9: Customers Who Haven't Ordered in Last 90 Days
SELECT 
    c.customer_id,
    c.name,
    c.city,
    MAX(o.order_date) as last_order_date,
    julianday('2025-01-01') - julianday(MAX(o.order_date)) as days_since_last_order,
    COUNT(o.order_id) as total_lifetime_orders,
    ROUND(SUM(o.total_amount), 2) as total_lifetime_value
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
GROUP BY c.customer_id, c.name, c.city
HAVING days_since_last_order > 90
ORDER BY total_lifetime_value DESC;

-- Query 10: Churn Rate by Cohort
WITH customer_cohorts AS (
    SELECT 
        customer_id,
        strftime('%Y-%m', signup_date) as cohort_month
    FROM customers
),
active_customers AS (
    SELECT DISTINCT customer_id
    FROM orders
    WHERE order_date >= date('2024-10-01')
)
SELECT 
    cc.cohort_month,
    COUNT(DISTINCT cc.customer_id) as cohort_size,
    COUNT(DISTINCT ac.customer_id) as active_customers,
    ROUND(COUNT(DISTINCT ac.customer_id) * 100.0 / COUNT(DISTINCT cc.customer_id), 2) as retention_rate,
    ROUND(100 - (COUNT(DISTINCT ac.customer_id) * 100.0 / COUNT(DISTINCT cc.customer_id)), 2) as churn_rate
FROM customer_cohorts cc
LEFT JOIN active_customers ac ON cc.customer_id = ac.customer_id
GROUP BY cc.cohort_month
ORDER BY cc.cohort_month;

-- Query 11: Revenue Lost Due to Churn
WITH churned_customers AS (
    SELECT 
        c.customer_id,
        MAX(o.order_date) as last_order_date,
        AVG(o.total_amount) as avg_order_value,
        COUNT(o.order_id) / (julianday(MAX(o.order_date)) - julianday(MIN(o.order_date)) + 1) * 30 as avg_monthly_orders
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    GROUP BY c.customer_id
    HAVING julianday('2025-01-01') - julianday(MAX(o.order_date)) > 90
)
SELECT 
    COUNT(*) as churned_customers,
    ROUND(SUM(avg_order_value * avg_monthly_orders * 3), 2) as estimated_quarterly_revenue_lost,
    ROUND(AVG(avg_order_value), 2) as avg_order_value_of_churned
FROM churned_customers;

-- ============================================================================
-- SECTION 4: COHORT ANALYSIS
-- ============================================================================

-- Query 12: Monthly Cohort Retention
WITH customer_cohorts AS (
    SELECT 
        customer_id,
        strftime('%Y-%m', signup_date) as cohort_month,
        julianday(signup_date) as signup_julian
    FROM customers
),
customer_orders AS (
    SELECT 
        o.customer_id,
        cc.cohort_month,
        strftime('%Y-%m', o.order_date) as order_month,
        CAST((julianday(o.order_date) - cc.signup_julian) / 30 AS INTEGER) as months_since_signup
    FROM orders o
    JOIN customer_cohorts cc ON o.customer_id = cc.customer_id
)
SELECT 
    cohort_month,
    months_since_signup,
    COUNT(DISTINCT customer_id) as active_customers
FROM customer_orders
WHERE months_since_signup <= 12
GROUP BY cohort_month, months_since_signup
ORDER BY cohort_month, months_since_signup;

-- Query 13: Lifetime Value by Cohort
SELECT 
    strftime('%Y-%m', c.signup_date) as cohort,
    COUNT(DISTINCT c.customer_id) as cohort_size,
    ROUND(SUM(o.total_amount) / COUNT(DISTINCT c.customer_id), 2) as avg_lifetime_value,
    ROUND(SUM(o.total_amount), 2) as total_cohort_revenue
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
GROUP BY strftime('%Y-%m', c.signup_date)
ORDER BY cohort;

-- ============================================================================
-- SECTION 5: INVENTORY & PROFITABILITY ANALYSIS
-- ============================================================================

-- Query 14: Profit Margin by Product
SELECT 
    p.product_id,
    p.product_name,
    p.category,
    p.cost_price,
    p.selling_price,
    ROUND(p.selling_price - p.cost_price, 2) as profit_per_unit,
    ROUND((p.selling_price - p.cost_price) * 100.0 / p.selling_price, 2) as margin_percentage,
    SUM(oi.quantity) as units_sold,
    ROUND(SUM(oi.quantity * (p.selling_price - p.cost_price)), 2) as total_profit
FROM products p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
GROUP BY p.product_id, p.product_name, p.category, p.cost_price, p.selling_price
ORDER BY total_profit DESC;

-- Query 15: Low Margin High Volume Products
SELECT 
    p.product_id,
    p.product_name,
    p.category,
    ROUND((p.selling_price - p.cost_price) * 100.0 / p.selling_price, 2) as margin_percentage,
    SUM(oi.quantity) as units_sold,
    ROUND(SUM(oi.quantity * oi.price), 2) as revenue,
    ROUND(SUM(oi.quantity * (p.selling_price - p.cost_price)), 2) as profit
FROM products p
JOIN order_items oi ON p.product_id = oi.product_id
GROUP BY p.product_id, p.product_name, p.category
HAVING margin_percentage < 30 AND units_sold > 50
ORDER BY units_sold DESC;

-- Query 16: Dead Stock Analysis (Products Never Sold or Low Sales)
SELECT 
    p.product_id,
    p.product_name,
    p.category,
    p.cost_price,
    p.selling_price,
    COALESCE(SUM(oi.quantity), 0) as units_sold,
    CASE 
        WHEN SUM(oi.quantity) IS NULL THEN 'Never Sold'
        WHEN SUM(oi.quantity) < 5 THEN 'Very Low Sales'
        ELSE 'Active'
    END as stock_status
FROM products p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
GROUP BY p.product_id, p.product_name, p.category, p.cost_price, p.selling_price
HAVING stock_status IN ('Never Sold', 'Very Low Sales')
ORDER BY units_sold ASC;

-- Query 17: Product Performance Ranking
SELECT 
    product_id,
    product_name,
    category,
    units_sold,
    revenue,
    profit,
    margin_pct,
    RANK() OVER (ORDER BY revenue DESC) as revenue_rank,
    RANK() OVER (ORDER BY profit DESC) as profit_rank,
    RANK() OVER (ORDER BY units_sold DESC) as volume_rank
FROM (
    SELECT 
        p.product_id,
        p.product_name,
        p.category,
        SUM(oi.quantity) as units_sold,
        ROUND(SUM(oi.quantity * oi.price), 2) as revenue,
        ROUND(SUM(oi.quantity * (p.selling_price - p.cost_price)), 2) as profit,
        ROUND((p.selling_price - p.cost_price) * 100.0 / p.selling_price, 2) as margin_pct
    FROM products p
    JOIN order_items oi ON p.product_id = oi.product_id
    GROUP BY p.product_id, p.product_name, p.category
)
ORDER BY revenue_rank;

-- ============================================================================
-- SECTION 6: PAYMENT & CONVERSION ANALYSIS
-- ============================================================================

-- Query 18: Payment Success Rate
SELECT 
    payment_method,
    COUNT(*) as total_orders,
    SUM(CASE WHEN payment_status = 'Completed' THEN 1 ELSE 0 END) as successful_payments,
    SUM(CASE WHEN payment_status = 'Failed' THEN 1 ELSE 0 END) as failed_payments,
    ROUND(SUM(CASE WHEN payment_status = 'Completed' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) as success_rate
FROM orders o
JOIN payments p ON o.order_id = p.order_id
GROUP BY payment_method
ORDER BY success_rate DESC;

-- Query 19: Revenue by Payment Method
SELECT 
    o.payment_method,
    COUNT(DISTINCT o.order_id) as total_orders,
    ROUND(SUM(o.total_amount), 2) as total_revenue,
    ROUND(AVG(o.total_amount), 2) as avg_order_value
FROM orders o
JOIN payments p ON o.order_id = p.order_id
WHERE p.payment_status = 'Completed'
GROUP BY o.payment_method
ORDER BY total_revenue DESC;

-- Query 20: Repeat Purchase Rate
WITH customer_order_counts AS (
    SELECT 
        customer_id,
        COUNT(DISTINCT order_id) as order_count
    FROM orders
    GROUP BY customer_id
)
SELECT 
    CASE 
        WHEN order_count = 1 THEN 'One-time buyers'
        WHEN order_count BETWEEN 2 AND 3 THEN 'Repeat buyers'
        WHEN order_count >= 4 THEN 'Loyal buyers'
    END as customer_type,
    COUNT(*) as customer_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) as percentage
FROM customer_order_counts
GROUP BY customer_type;

-- ============================================================================
-- SECTION 7: TIME-BASED ANALYSIS
-- ============================================================================

-- Query 21: Busiest Days of Week
SELECT 
    CASE CAST(strftime('%w', order_date) AS INTEGER)
        WHEN 0 THEN 'Sunday'
        WHEN 1 THEN 'Monday'
        WHEN 2 THEN 'Tuesday'
        WHEN 3 THEN 'Wednesday'
        WHEN 4 THEN 'Thursday'
        WHEN 5 THEN 'Friday'
        WHEN 6 THEN 'Saturday'
    END as day_of_week,
    COUNT(*) as order_count,
    ROUND(SUM(total_amount), 2) as total_revenue,
    ROUND(AVG(total_amount), 2) as avg_order_value
FROM orders
GROUP BY day_of_week
ORDER BY order_count DESC;

-- Query 22: Monthly Seasonality
SELECT 
    CASE CAST(strftime('%m', order_date) AS INTEGER)
        WHEN 1 THEN 'January'
        WHEN 2 THEN 'February'
        WHEN 3 THEN 'March'
        WHEN 4 THEN 'April'
        WHEN 5 THEN 'May'
        WHEN 6 THEN 'June'
        WHEN 7 THEN 'July'
        WHEN 8 THEN 'August'
        WHEN 9 THEN 'September'
        WHEN 10 THEN 'October'
        WHEN 11 THEN 'November'
        WHEN 12 THEN 'December'
    END as month,
    COUNT(*) as order_count,
    ROUND(SUM(total_amount), 2) as revenue
FROM orders
GROUP BY month
ORDER BY CAST(strftime('%m', order_date) AS INTEGER);

-- ============================================================================
-- SECTION 8: GEOGRAPHIC ANALYSIS
-- ============================================================================

-- Query 23: Revenue by City
SELECT 
    c.city,
    COUNT(DISTINCT c.customer_id) as customer_count,
    COUNT(DISTINCT o.order_id) as order_count,
    ROUND(SUM(o.total_amount), 2) as total_revenue,
    ROUND(AVG(o.total_amount), 2) as avg_order_value
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
GROUP BY c.city
ORDER BY total_revenue DESC;

-- Query 24: Top Performing Cities by Category
SELECT 
    c.city,
    p.category,
    COUNT(DISTINCT o.order_id) as orders,
    ROUND(SUM(oi.quantity * oi.price), 2) as revenue
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
JOIN order_items oi ON o.order_id = oi.order_id
JOIN products p ON oi.product_id = p.product_id
GROUP BY c.city, p.category
ORDER BY revenue DESC
LIMIT 20;

-- ============================================================================
-- SECTION 9: ADVANCED METRICS
-- ============================================================================

-- Query 25: Customer Acquisition Trend
SELECT 
    strftime('%Y-%m', signup_date) as month,
    COUNT(*) as new_customers,
    SUM(COUNT(*)) OVER (ORDER BY strftime('%Y-%m', signup_date)) as cumulative_customers
FROM customers
GROUP BY strftime('%Y-%m', signup_date)
ORDER BY month;

-- ============================================================================
-- END OF SQL QUERIES
-- Total: 25 Advanced Queries Covering All Business Aspects
-- ============================================================================
