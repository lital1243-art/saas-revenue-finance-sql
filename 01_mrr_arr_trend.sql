-- =====================================================================
-- 01 · MRR, ARR and ARPA by month
-- Business question: Is recurring revenue growing, and how fast?
-- Skills: aggregation, window function LAG for month-over-month growth
-- =====================================================================
WITH monthly AS (
    SELECT month,
           COUNT(DISTINCT customer_id) AS active_customers,
           SUM(mrr)                    AS mrr
    FROM customer_month_mrr
    GROUP BY month
)
SELECT month,
       active_customers,
       ROUND(mrr, 0)                                                      AS mrr,
       ROUND(mrr * 12, 0)                                                 AS arr,
       ROUND(mrr / active_customers, 0)                                   AS arpa,          -- average revenue per account
       ROUND(100.0 * (mrr / LAG(mrr) OVER (ORDER BY month) - 1), 1)       AS mrr_growth_mom_pct
FROM monthly
ORDER BY month;
