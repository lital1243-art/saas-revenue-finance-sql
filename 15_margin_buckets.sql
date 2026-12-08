-- =====================================================================
-- 15 · Which customers cost more to serve than they pay? (2025)
-- Business question (Finance): Are there customers with low or negative gross margin, and why?
-- Gross margin per customer = (revenue − hosting − support − payment fees) ÷ revenue.
-- Customers are grouped into margin buckets, and each bucket shows how much support and hosting it uses.
-- =====================================================================
WITH rev AS (
    SELECT customer_id, SUM(revenue) AS revenue, COUNT(*) AS paying_months
    FROM customer_month_revenue
    WHERE month >= DATE '2025-01-01'
    GROUP BY customer_id
),
cogs AS (
    SELECT customer_id,
           SUM(allocated_cost) FILTER (WHERE cost_center = 'CC-100 Infrastructure') AS hosting,
           SUM(allocated_cost) FILTER (WHERE cost_center = 'CC-200 Support')        AS support,
           SUM(allocated_cost) FILTER (WHERE cost_center IN ('CC-100 Infrastructure', 'CC-200 Support', 'CC-300 Finance Ops')) AS cogs
    FROM cost_allocation
    WHERE month >= DATE '2025-01-01'
    GROUP BY customer_id
),
tickets AS (
    SELECT customer_id, COUNT(*) AS tickets
    FROM support_tickets
    WHERE created_date >= DATE '2025-01-01'
    GROUP BY customer_id
),
cust AS (
    SELECT r.customer_id,
           c.segment,
           r.revenue,
           r.paying_months,
           COALESCE(k.hosting, 0)  AS hosting,
           COALESCE(k.support, 0)  AS support,
           COALESCE(k.cogs, 0)     AS cogs,
           COALESCE(t.tickets, 0)  AS tickets,
           (r.revenue - COALESCE(k.cogs, 0)) / r.revenue AS gross_margin
    FROM rev r
    JOIN customers c USING (customer_id)
    LEFT JOIN cogs k    USING (customer_id)
    LEFT JOIN tickets t USING (customer_id)
)
SELECT CASE WHEN gross_margin < 0    THEN '1. Below 0% (lose money)'
            WHEN gross_margin < 0.5  THEN '2. 0% – 50%'
            WHEN gross_margin < 0.75 THEN '3. 50% – 75%'
            ELSE                          '4. 75% and above' END                    AS margin_bucket,
       COUNT(*)                                                                    AS customers,
       ROUND(100.0 * COUNT(*) FILTER (WHERE segment = 'SMB') / COUNT(*), 0)         AS pct_smb,
       ROUND(SUM(revenue), 0)                                                      AS revenue,
       ROUND(SUM(revenue - cogs), 0)                                               AS gross_profit,
       ROUND(SUM(tickets) / SUM(paying_months), 2)                                 AS tickets_per_month,
       ROUND(100.0 * SUM(support) / SUM(revenue), 1)                               AS support_pct_of_revenue,
       ROUND(100.0 * SUM(hosting) / SUM(revenue), 1)                               AS hosting_pct_of_revenue
FROM cust
GROUP BY 1
ORDER BY 1;
