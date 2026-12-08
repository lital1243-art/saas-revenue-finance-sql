-- =====================================================================
-- 06 · Impact of the Starter price increase ($99 → $129 on 1 Apr 2025)
-- Business question: Did the price increase pay off, or did we lose too many customers?
-- =====================================================================
WITH starter AS (
    SELECT month, customer_id, mrr
    FROM customer_month_mrr
    WHERE plan_id = 'P1' AND billing_cycle = 'monthly'
),
monthly AS (
    SELECT prev.month                                                   AS prev_month,
           CAST(prev.month + INTERVAL 1 MONTH AS DATE)                 AS month,
           COUNT(*)                                                     AS starter_customers_start,
           COUNT(*) FILTER (WHERE cur.customer_id IS NULL)              AS churned
    FROM starter prev
    LEFT JOIN customer_month_mrr cur
      ON cur.customer_id = prev.customer_id
     AND cur.month = CAST(prev.month + INTERVAL 1 MONTH AS DATE)
    WHERE prev.month BETWEEN DATE '2024-12-01' AND DATE '2025-11-01'
    GROUP BY prev.month
)
SELECT m.month,
       CASE WHEN m.month <  DATE '2025-04-01' THEN '1. Before'
            WHEN m.month <  DATE '2025-07-01' THEN '2. First 3 months after'
            ELSE '3. Later' END                                         AS period,
       m.starter_customers_start,
       m.churned,
       ROUND(100.0 * m.churned / m.starter_customers_start, 1)           AS churn_pct,
       ROUND((SELECT SUM(mrr) FROM starter s WHERE s.month = m.month), 0) AS starter_mrr
FROM monthly m
ORDER BY m.month;
