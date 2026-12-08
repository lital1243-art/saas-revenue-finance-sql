-- =====================================================================
-- 11 · Revenue concentration (Pareto) at Dec 2025
-- Business question: How dependent are we on our biggest customers?
-- Skills: ranking and running totals with window functions
-- =====================================================================
WITH arr AS (
    SELECT cm.customer_id, c.segment, cm.mrr * 12 AS arr
    FROM customer_month_mrr cm
    JOIN customers c USING (customer_id)
    WHERE cm.month = DATE '2025-12-01'
),
ranked AS (
    SELECT *,
           ROW_NUMBER() OVER (ORDER BY arr DESC)                           AS rnk,
           COUNT(*)    OVER ()                                             AS n_customers,
           SUM(arr)    OVER (ORDER BY arr DESC ROWS UNBOUNDED PRECEDING)   AS running_arr,
           SUM(arr)    OVER ()                                             AS total_arr
    FROM arr
)
SELECT label,
       customers,
       ROUND(arr, 0)                        AS arr,
       ROUND(100.0 * arr / total_arr, 1)    AS pct_of_arr
FROM (
    SELECT 'Top 10 customers' AS label, 10 AS customers, MAX(running_arr) FILTER (WHERE rnk = 10) AS arr, MAX(total_arr) AS total_arr, 1 AS ord FROM ranked
    UNION ALL
    SELECT 'Top 10% of customers', CAST(ROUND(MAX(n_customers) * 0.10) AS INT), MAX(running_arr) FILTER (WHERE rnk = ROUND(n_customers * 0.10)), MAX(total_arr), 2 FROM ranked
    UNION ALL
    SELECT 'Top 20% of customers', CAST(ROUND(MAX(n_customers) * 0.20) AS INT), MAX(running_arr) FILTER (WHERE rnk = ROUND(n_customers * 0.20)), MAX(total_arr), 3 FROM ranked
    UNION ALL
    SELECT 'Enterprise segment', COUNT(*) FILTER (WHERE segment = 'Enterprise'), SUM(arr) FILTER (WHERE segment = 'Enterprise'), MAX(total_arr), 4 FROM ranked
    UNION ALL
    SELECT 'All customers', MAX(n_customers), MAX(total_arr), MAX(total_arr), 5 FROM ranked
) x
ORDER BY ord;
