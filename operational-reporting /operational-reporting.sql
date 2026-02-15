-- Daily Operations Dashboard
-- Business Goal: Monitor key operational KPIs for management reporting
-- Techniques: Multiple CTEs, Complex joins, Status tracking, Performance metrics

WITH order_fulfillment AS (
    SELECT 
        DATE_TRUNC('day', order_date) AS report_date,
        COUNT(*) AS total_orders,
        SUM(CASE WHEN order_status = 'pending' THEN 1 ELSE 0 END) AS pending_orders,
        SUM(CASE WHEN order_status = 'processing' THEN 1 ELSE 0 END) AS processing_orders,
        SUM(CASE WHEN order_status = 'shipped' THEN 1 ELSE 0 END) AS shipped_orders,
        SUM(CASE WHEN order_status = 'delivered' THEN 1 ELSE 0 END) AS delivered_orders,
        SUM(CASE WHEN order_status = 'cancelled' THEN 1 ELSE 0 END) AS cancelled_orders,
        -- Calculate average fulfillment time
        AVG(
            CASE 
                WHEN shipped_date IS NOT NULL 
                THEN EXTRACT(EPOCH FROM (shipped_date - order_date)) / 3600 
            END
        ) AS avg_fulfillment_hours
    FROM orders
    WHERE order_date >= CURRENT_DATE - INTERVAL '30 days'
    GROUP BY 1
),

inventory_status AS (
    SELECT 
        CURRENT_DATE AS report_date,
        COUNT(*) AS total_products,
        SUM(CASE WHEN stock_quantity = 0 THEN 1 ELSE 0 END) AS out_of_stock_items,
        SUM(CASE WHEN stock_quantity < reorder_threshold THEN 1 ELSE 0 END) AS low_stock_items,
        SUM(CASE WHEN stock_quantity > reorder_threshold * 3 THEN 1 ELSE 0 END) AS overstock_items,
        SUM(stock_quantity * unit_cost) AS total_inventory_value
    FROM products
),

customer_service_metrics AS (
    SELECT 
        DATE_TRUNC('day', ticket_created_date) AS report_date,
        COUNT(*) AS total_tickets,
        SUM(CASE WHEN ticket_status = 'open' THEN 1 ELSE 0 END) AS open_tickets,
        SUM(CASE WHEN ticket_status = 'resolved' THEN 1 ELSE 0 END) AS resolved_tickets,
        AVG(
            CASE 
                WHEN resolved_date IS NOT NULL 
                THEN EXTRACT(EPOCH FROM (resolved_date - ticket_created_date)) / 3600 
            END
        ) AS avg_resolution_hours,
        -- Calculate first response time
        AVG(
            CASE 
                WHEN first_response_date IS NOT NULL 
                THEN EXTRACT(EPOCH FROM (first_response_date - ticket_created_date)) / 3600 
            END
        ) AS avg_first_response_hours
    FROM support_tickets
    WHERE ticket_created_date >= CURRENT_DATE - INTERVAL '30 days'
    GROUP BY 1
),

workflow_efficiency AS (
    SELECT 
        DATE_TRUNC('day', order_date) AS report_date,
        -- Orders per hour (assuming 8-hour workday)
        COUNT(*) / 8.0 AS orders_per_hour,
        -- Revenue per employee (assuming 50 employees - adjust as needed)
        SUM(order_amount) / 50.0 AS revenue_per_employee,
        -- Calculate processing bottlenecks
        COUNT(CASE 
            WHEN EXTRACT(EPOCH FROM (shipped_date - order_date)) / 3600 > 48 
            THEN 1 
        END) AS delayed_shipments
    FROM orders
    WHERE order_date >= CURRENT_DATE - INTERVAL '30 days'
      AND order_status IN ('shipped', 'delivered')
    GROUP BY 1
)

-- Combine all operational metrics
SELECT 
    of.report_date,
    
    -- Order Fulfillment KPIs
    of.total_orders,
    of.pending_orders,
    of.processing_orders,
    of.shipped_orders,
    of.delivered_orders,
    of.cancelled_orders,
    ROUND((of.delivered_orders::NUMERIC / NULLIF(of.total_orders, 0)) * 100, 2) AS delivery_rate_pct,
    ROUND((of.cancelled_orders::NUMERIC / NULLIF(of.total_orders, 0)) * 100, 2) AS cancellation_rate_pct,
    ROUND(of.avg_fulfillment_hours, 2) AS avg_fulfillment_hours,
    
    -- Inventory KPIs (only shows current snapshot, not daily)
    COALESCE(inv.total_products, 0) AS total_products,
    COALESCE(inv.out_of_stock_items, 0) AS out_of_stock_items,
    COALESCE(inv.low_stock_items, 0) AS low_stock_items,
    COALESCE(inv.overstock_items, 0) AS overstock_items,
    COALESCE(ROUND(inv.total_inventory_value, 2), 0) AS total_inventory_value,
    
    -- Customer Service KPIs
    COALESCE(cs.total_tickets, 0) AS support_tickets,
    COALESCE(cs.open_tickets, 0) AS open_tickets,
    COALESCE(cs.resolved_tickets, 0) AS resolved_tickets,
    ROUND(COALESCE(cs.avg_resolution_hours, 0), 2) AS avg_resolution_hours,
    ROUND(COALESCE(cs.avg_first_response_hours, 0), 2) AS avg_first_response_hours,
    
    -- Workflow Efficiency KPIs
    ROUND(COALESCE(we.orders_per_hour, 0), 2) AS orders_per_hour,
    ROUND(COALESCE(we.revenue_per_employee, 0), 2) AS revenue_per_employee,
    COALESCE(we.delayed_shipments, 0) AS delayed_shipments,
    
    -- Performance Indicators
    CASE 
        WHEN of.avg_fulfillment_hours > 48 THEN 'SLOW'
        WHEN of.avg_fulfillment_hours > 24 THEN 'MODERATE'
        ELSE 'FAST'
    END AS fulfillment_speed,
    
    CASE 
        WHEN (of.cancelled_orders::NUMERIC / NULLIF(of.total_orders, 0)) > 0.10 THEN 'HIGH RISK'
        WHEN (of.cancelled_orders::NUMERIC / NULLIF(of.total_orders, 0)) > 0.05 THEN 'MODERATE RISK'
        ELSE 'HEALTHY'
    END AS cancellation_health,
    
    CASE 
        WHEN COALESCE(inv.out_of_stock_items, 0) > 10 THEN 'CRITICAL'
        WHEN COALESCE(inv.out_of_stock_items, 0) > 5 THEN 'WARNING'
        ELSE 'NORMAL'
    END AS inventory_health

FROM order_fulfillment of
LEFT JOIN inventory_status inv ON inv.report_date = CURRENT_DATE
LEFT JOIN customer_service_metrics cs ON cs.report_date = of.report_date
LEFT JOIN workflow_efficiency we ON we.report_date = of.report_date

ORDER BY of.report_date DESC
LIMIT 30;  -- Last 30 days