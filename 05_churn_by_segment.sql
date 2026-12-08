-- =====================================================================
-- 05 · Monthly logo churn rate by segment, billing cycle and channel (2025)
-- Business question: Which customers leave the most?
-- Monthly churn rate = customers who stopped paying this month ÷ customers paying at the end of last month
-- =====================================================================
WITH pairs AS (
    SELECT prev.month                         AS prev_month,
           prev.customer_id,
           prev.billing_cycle,
           (cur.customer_id IS NULL)          AS churned
    FROM customer_month_mrr prev
    LEFT JOIN customer_month_mrr cur
      ON cur.customer_id = prev.customer_id
     AND cur.month = CAST(prev.month + INTERVAL 1 MONTH AS DATE)
    WHERE prev.month BETWEEN DATE '2024-12-01' AND DATE '2025-11-01'
)
SELECT 'Segment × billing' AS cut,
       c.segment || ' · ' || p.billing_cycle AS grp,
       COUNT(*)                                              AS customer_months,
       COUNT(*) FILTER (WHERE p.churned)                     AS churned,
       ROUND(100.0 * COUNT(*) FILTER (WHERE p.churned) / COUNT(*), 2) AS monthly_churn_pct
FROM pairs p JOIN customers c USING (customer_id)
GROUP BY 1, 2
UNION ALL
SELECT 'Acquisition channel',
       c.acquisition_channel,
       COUNT(*),
       COUNT(*) FILTER (WHERE p.churned),
       ROUND(100.0 * COUNT(*) FILTER (WHERE p.churned) / COUNT(*), 2)
FROM pairs p JOIN customers c USING (customer_id)
GROUP BY 1, 2
ORDER BY cut, monthly_churn_pct DESC;
