-- =====================================================================
-- 07 · Customer acquisition cost (CAC) and payback by channel
-- Business question: Which channel brings customers that pay back their cost fastest?
-- CAC            = sales & marketing spend ÷ new customers
-- Payback months = CAC ÷ (first-month MRR × gross margin). Gross margin assumed 80% (typical SaaS).
-- =====================================================================
WITH spend AS (
    SELECT channel, SUM(spend) AS spend FROM marketing_spend GROUP BY channel
),
first_mrr AS (
    SELECT s.customer_id, s.mrr
    FROM subscriptions s
    JOIN customers c USING (customer_id)
    WHERE s.start_date = c.signup_date
),
retention AS (                                   -- still paying 12 months after signup (2024 signups only)
    SELECT c.acquisition_channel,
           AVG(CASE WHEN cm.customer_id IS NOT NULL THEN 1.0 ELSE 0 END) AS retained_12m
    FROM customers c
    LEFT JOIN customer_month_mrr cm
      ON cm.customer_id = c.customer_id
     AND cm.month = CAST(DATE_TRUNC('month', c.signup_date) + INTERVAL 12 MONTH AS DATE)
    WHERE c.signup_date < DATE '2025-01-01'
    GROUP BY c.acquisition_channel
)
SELECT c.acquisition_channel                                   AS channel,
       COUNT(*)                                                AS new_customers,
       ROUND(sp.spend, 0)                                      AS spend,
       ROUND(sp.spend / COUNT(*), 0)                           AS cac,
       ROUND(AVG(f.mrr), 0)                                    AS avg_first_mrr,
       ROUND(sp.spend / COUNT(*) / (AVG(f.mrr) * 0.80), 1)     AS payback_months,
       ROUND(100.0 * r.retained_12m, 1)                        AS retained_12m_pct
FROM customers c
JOIN first_mrr f USING (customer_id)
JOIN spend sp     ON sp.channel = c.acquisition_channel
JOIN retention r  ON r.acquisition_channel = c.acquisition_channel
GROUP BY c.acquisition_channel, sp.spend, r.retained_12m
ORDER BY payback_months;
