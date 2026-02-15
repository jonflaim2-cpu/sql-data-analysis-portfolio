-- Customer Segmentation using RFM Analysis
-- Business Goal: Identify high-value customers and at-risk segments
-- Techniques: CTEs, Window Functions, CASE statements, Percentile calculations

WITH customer_metrics AS (
    SELECT 
        customer_id,
        MAX(order_date) AS last_purchase_date,
        CURRENT_DATE - MAX(order_date) AS days_since_purchase,
        COUNT(DISTINCT order_id) AS purchase_frequency,
        SUM(order_amount) AS total_spent
    FROM orders
    WHERE order_status = 'completed'
    GROUP BY customer_id
),

rfm_scores AS (
    SELECT 
        customer_id,
        days_since_purchase,
        purchase_frequency,
        total_spent,
        NTILE(5) OVER (ORDER BY days_since_purchase DESC) AS recency_score,
        NTILE(5) OVER (ORDER BY purchase_frequency) AS frequency_score,
        NTILE(5) OVER (ORDER BY total_spent) AS monetary_score
    FROM customer_metrics
),

customer_segments AS (
    SELECT 
        customer_id,
        days_since_purchase,
        purchase_frequency,
        total_spent,
        recency_score,
        frequency_score,
        monetary_score,
        (recency_score + frequency_score + monetary_score) / 3.0 AS avg_rfm_score,
        CASE 
            WHEN recency_score >= 4 AND frequency_score >= 4 AND monetary_score >= 4 THEN 'VIP Champions'
            WHEN recency_score >= 3 AND frequency_score >= 3 AND monetary_score >= 3 THEN 'Loyal Customers'
            WHEN recency_score >= 4 AND frequency_score <= 2 THEN 'New Customers'
            WHEN recency_score <= 2 AND frequency_score >= 3 THEN 'At Risk'
            WHEN recency_score <= 2 AND frequency_score <= 2 THEN 'Lost Customers'
            ELSE 'Potential Loyalists'
        END AS customer_segment
    FROM rfm_scores
)

SELECT 
    customer_segment,
    COUNT(*) AS customer_count,
    ROUND(AVG(total_spent), 2) AS avg_lifetime_value,
    ROUND(AVG(purchase_frequency), 2) AS avg_purchase_frequency,
    ROUND(AVG(days_since_purchase), 0) AS avg_days_since_purchase,
    ROUND(SUM(total_spent), 2) AS segment_total_revenue,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_customers
FROM customer_segments
GROUP BY customer_segment
ORDER BY segment_total_revenue DESC;