-- =====================================================================
-- 02 · MRR bridge (waterfall): New, Expansion, Contraction, Churn
-- Business question: Where does MRR growth come from, and what do we lose each month?
-- Skills: CROSS JOIN to build every customer × month, LAG over a partition, CASE classification
-- =====================================================================
WITH months AS (
    SELECT DISTINCT month FROM customer_month_mrr
),
grid AS (                                   -- every customer for every month since signup
    SELECT c.customer_id, m.month
    FROM customers c
    CROSS JOIN months m
    WHERE m.month >= DATE_TRUNC('month', c.signup_date)
),
filled AS (
    SELECT g.customer_id,
           g.month,
           COALESCE(cm.mrr, 0) AS mrr
    FROM grid g
    LEFT JOIN customer_month_mrr cm
      ON cm.customer_id = g.customer_id AND cm.month = g.month
),
changes AS (
    SELECT customer_id,
           month,
           mrr,
           COALESCE(LAG(mrr) OVER (PARTITION BY customer_id ORDER BY month), 0) AS prev_mrr
    FROM filled
),
classified AS (
    SELECT month,
           CASE
               WHEN prev_mrr = 0 AND mrr > 0       THEN 'new'
               WHEN prev_mrr > 0 AND mrr = 0       THEN 'churn'
               WHEN mrr > prev_mrr                 THEN 'expansion'
               WHEN mrr < prev_mrr                 THEN 'contraction'
           END              AS movement,
           mrr - prev_mrr   AS delta
    FROM changes
    WHERE mrr <> prev_mrr
)
SELECT month,
       ROUND(SUM(delta) FILTER (WHERE movement = 'new'), 0)         AS new_mrr,
       ROUND(SUM(delta) FILTER (WHERE movement = 'expansion'), 0)   AS expansion_mrr,
       ROUND(SUM(delta) FILTER (WHERE movement = 'contraction'), 0) AS contraction_mrr,
       ROUND(SUM(delta) FILTER (WHERE movement = 'churn'), 0)       AS churned_mrr,
       ROUND(SUM(delta), 0)                                         AS net_new_mrr
FROM classified
GROUP BY month
ORDER BY month;
