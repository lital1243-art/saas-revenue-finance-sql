-- =====================================================================
-- 14 · Profitability by segment and by plan (2025)
-- Business question (Finance): Which customers make us money once their costs are counted?
--   Gross profit          = revenue − hosting − support − payment fees          (COGS)
--   Contribution          = gross profit − customer success − sales & marketing
--   R&D and G&A are not allocated (see query 12), so they are not in these margins.
-- Plan = the plan the customer had at the end of 2025, or the last plan before they left.
-- =====================================================================
WITH last_plan AS (
    SELECT customer_id, plan_id
    FROM subscriptions
    QUALIFY ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY start_date DESC) = 1
),
rev AS (
    SELECT customer_id, SUM(revenue) AS revenue
    FROM customer_month_revenue
    WHERE month >= DATE '2025-01-01'
    GROUP BY customer_id
),
cost AS (
    SELECT customer_id,
           SUM(allocated_cost) FILTER (WHERE cost_center = 'CC-100 Infrastructure')    AS hosting,
           SUM(allocated_cost) FILTER (WHERE cost_center = 'CC-200 Support')           AS support,
           SUM(allocated_cost) FILTER (WHERE cost_center = 'CC-300 Finance Ops')       AS payment_fees,
           SUM(allocated_cost) FILTER (WHERE cost_center = 'CC-400 Customer Success')  AS customer_success,
           SUM(allocated_cost) FILTER (WHERE cost_center = 'CC-500 Sales & Marketing') AS sales_marketing
    FROM cost_allocation
    WHERE month >= DATE '2025-01-01'
    GROUP BY customer_id
),
cust AS (
    SELECT c.segment,
           p.plan_name,
           COALESCE(r.revenue, 0)                                                     AS revenue,
           COALESCE(k.hosting, 0) + COALESCE(k.support, 0) + COALESCE(k.payment_fees, 0) AS cogs,
           COALESCE(k.customer_success, 0)                                            AS cs,
           COALESCE(k.sales_marketing, 0)                                             AS sm
    FROM customers c
    JOIN last_plan lp USING (customer_id)
    JOIN plans p      USING (plan_id)
    LEFT JOIN rev r   USING (customer_id)
    LEFT JOIN cost k  USING (customer_id)
    WHERE r.revenue IS NOT NULL OR k.customer_id IS NOT NULL
)
SELECT CASE WHEN GROUPING(segment) = 0   THEN 'Segment'
            WHEN GROUPING(plan_name) = 0 THEN 'Plan'
            ELSE 'Total' END                                         AS view_by,
       COALESCE(segment, plan_name, 'All customers')                 AS name,
       COUNT(*)                                                      AS customers,
       ROUND(SUM(revenue), 0)                                        AS revenue,
       ROUND(SUM(cogs), 0)                                           AS cogs,
       ROUND(100.0 * (SUM(revenue) - SUM(cogs)) / SUM(revenue), 1)   AS gross_margin_pct,
       ROUND(SUM(cs), 0)                                             AS customer_success,
       ROUND(SUM(sm), 0)                                             AS sales_marketing,
       ROUND(SUM(revenue) - SUM(cogs) - SUM(cs) - SUM(sm), 0)        AS contribution,
       ROUND(100.0 * (SUM(revenue) - SUM(cogs) - SUM(cs) - SUM(sm)) / SUM(revenue), 1) AS contribution_margin_pct
FROM cust
GROUP BY GROUPING SETS ((segment), (plan_name), ())
ORDER BY CASE view_by WHEN 'Segment' THEN 1 WHEN 'Plan' THEN 2 ELSE 3 END, revenue DESC;
