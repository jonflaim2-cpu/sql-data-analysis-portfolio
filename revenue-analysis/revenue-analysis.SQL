-- Revenue Analysis with Year-over-Year Comparison
-- Business Goal: Track monthly revenue trends and identify growth patterns
-- Techniques: CTEs, Window Functions, Date Logic, Aggregations

WITH monthly_revenue AS (
    SELECT 
        DATE_TRUNC('month', order_date) AS month,
        EXTRACT(YEAR FROM order_date) AS year,
        SUM(order_amount) AS total_revenue,
        COUNT(DISTINCT order_id) AS order_count,
        COUNT(DISTINCT customer_id) AS unique_customers
    FROM orders
    WHERE order_status = 'completed'
    GROUP BY 1, 2
),

yoy_comparison AS (
    SELECT 
        month,
        year,
        total_revenue,
        order_count,
        unique_customers,
        LAG(total_revenue) OVER (PARTITION BY EXTRACT(MONTH FROM month) ORDER BY year) AS prev_year_revenue,
        ROUND(
            ((total_revenue - LAG(total_revenue) OVER (PARTITION BY EXTRACT(MONTH FROM month) ORDER BY year)) 
            / LAG(total_revenue) OVER (PARTITION BY EXTRACT(MONTH FROM month) ORDER BY year)) * 100, 
            2
        ) AS yoy_growth_pct
    FROM monthly_revenue
)

SELECT 
    month,
    year,
    total_revenue,
    order_count,
    unique_customers,
    ROUND(total_revenue / order_count, 2) AS avg_order_value,
    prev_year_revenue,
    yoy_growth_pct,
    CASE 
        WHEN yoy_growth_pct > 10 THEN 'Strong Growth'
        WHEN yoy_growth_pct > 0 THEN 'Moderate Growth'
        WHEN yoy_growth_pct < 0 THEN 'Decline'
        ELSE 'New Period'
    END AS performance_category
FROM yoy_comparison
ORDER BY month DESC;