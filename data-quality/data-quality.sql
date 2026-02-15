-- Comprehensive Data Quality Audit
-- Business Goal: Identify data quality issues for remediation
-- Techniques: Multiple validation checks, aggregations, conditional logic

-- Check 1: Identify duplicate customer records
WITH duplicate_customers AS (
    SELECT 
        email,
        COUNT(*) AS duplicate_count
    FROM customers
    GROUP BY email
    HAVING COUNT(*) > 1
),

-- Check 2: Orders with missing or invalid data
data_quality_issues AS (
    SELECT 
        'Missing Customer ID' AS issue_type,
        COUNT(*) AS issue_count
    FROM orders
    WHERE customer_id IS NULL
    
    UNION ALL
    
    SELECT 
        'Negative Order Amount' AS issue_type,
        COUNT(*) AS issue_count
    FROM orders
    WHERE order_amount < 0
    
    UNION ALL
    
    SELECT 
        'Future Order Dates' AS issue_type,
        COUNT(*) AS issue_count
    FROM orders
    WHERE order_date > CURRENT_DATE
    
    UNION ALL
    
    SELECT 
        'Orphaned Orders (No Customer)' AS issue_type,
        COUNT(*) AS issue_count
    FROM orders o
    LEFT JOIN customers c ON o.customer_id = c.customer_id
    WHERE c.customer_id IS NULL
    
    UNION ALL
    
    SELECT 
        'Duplicate Email Addresses' AS issue_type,
        COUNT(*) AS issue_count
    FROM duplicate_customers
),

-- Check 3: Summary statistics
summary_stats AS (
    SELECT 
        COUNT(*) AS total_orders,
        COUNT(DISTINCT customer_id) AS unique_customers,
        SUM(CASE WHEN order_status = 'completed' THEN 1 ELSE 0 END) AS completed_orders,
        SUM(CASE WHEN order_status = 'cancelled' THEN 1 ELSE 0 END) AS cancelled_orders,
        ROUND(AVG(order_amount), 2) AS avg_order_value,
        MIN(order_date) AS earliest_order,
        MAX(order_date) AS latest_order
    FROM orders
)

-- Output results
SELECT 
    'Data Quality Issues' AS report_section,
    issue_type,
    issue_count,
    CASE 
        WHEN issue_count = 0 THEN 'PASS'
        WHEN issue_count < 10 THEN 'WARNING'
        ELSE 'CRITICAL'
    END AS severity
FROM data_quality_issues

UNION ALL

SELECT 
    'Summary Statistics' AS report_section,
    'Total Records' AS issue_type,
    total_orders AS issue_count,
    'INFO' AS severity
FROM summary_stats

ORDER BY 
    CASE report_section 
        WHEN 'Data Quality Issues' THEN 1 
        ELSE 2 
    END,
    issue_count DESC;