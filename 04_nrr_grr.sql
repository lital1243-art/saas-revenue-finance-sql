-- =====================================================================
-- 04 · Net Revenue Retention (NRR) and Gross Revenue Retention (GRR), trailing 12 months
-- Business question: If we stopped selling to new customers, would revenue from existing customers grow or shrink?
-- NRR = MRR today from customers who were paying 12 months ago ÷ their MRR 12 months ago (includes upsell)
-- GRR = same, but each customer is capped at their old MRR (only losses count)
-- =====================================================================
WITH base AS (
    SELECT cm_then.month                                AS base_month,
           CAST(cm_then.month + INTERVAL 12 MONTH AS DATE) AS month,
           cm_then.customer_id,
           cm_then.mrr                                  AS mrr_then,
           COALESCE(cm_now.mrr, 0)                      AS mrr_now
    FROM customer_month_mrr cm_then
    LEFT JOIN customer_month_mrr cm_now
      ON cm_now.customer_id = cm_then.customer_id
     AND cm_now.month = CAST(cm_then.month + INTERVAL 12 MONTH AS DATE)
    WHERE cm_then.month <= DATE '2024-12-01'
)
SELECT month,
       COUNT(*)                                                         AS customers_12m_ago,
       ROUND(100.0 * SUM(mrr_now) / SUM(mrr_then), 1)                   AS nrr_pct,
       ROUND(100.0 * SUM(LEAST(mrr_now, mrr_then)) / SUM(mrr_then), 1)  AS grr_pct,
       ROUND(100.0 * COUNT(*) FILTER (WHERE mrr_now > 0) / COUNT(*), 1) AS logo_retention_pct
FROM base
GROUP BY month
ORDER BY month;
