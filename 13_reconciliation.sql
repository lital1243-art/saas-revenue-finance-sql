-- =====================================================================
-- 13 · Reconciliation: does the model add up to the books?
-- Business question (Finance): Before anyone uses the numbers, does every dollar in the GL
-- end up either with a customer, or in a known "not allocated" bucket?
-- Check, for every month and cost center:
--   GL amount = allocated to customers + not allocated by rule + difference   →   difference must be 0
-- =====================================================================
WITH gl AS (
    SELECT month, cost_center, SUM(amount) AS gl_amount
    FROM gl_expenses
    GROUP BY month, cost_center
),
allocated AS (
    SELECT month, cost_center, SUM(allocated_cost) AS allocated
    FROM cost_allocation
    GROUP BY month, cost_center
),
internal_share AS (   -- hosting used by internal test accounts (found in usage.csv, not in customers)
    SELECT u.month,
           SUM(u.compute_units) FILTER (WHERE c.customer_id IS NULL) / SUM(u.compute_units) AS share
    FROM usage u
    LEFT JOIN customers c ON c.customer_id = u.account_id
    GROUP BY u.month
),
check_rows AS (
    SELECT g.month,
           g.cost_center,
           g.gl_amount,
           COALESCE(a.allocated, 0) AS allocated,
           CASE WHEN r.allocated = 'no'                     THEN g.gl_amount
                WHEN g.cost_center = 'CC-100 Infrastructure' THEN g.gl_amount * i.share
                ELSE 0 END                                   AS not_allocated_by_rule
    FROM gl g
    JOIN allocation_rules r USING (cost_center)
    LEFT JOIN allocated a USING (month, cost_center)
    LEFT JOIN internal_share i USING (month)
)
SELECT cost_center,
       COUNT(*)                                                         AS months_checked,
       ROUND(SUM(gl_amount), 0)                                         AS gl_amount,
       ROUND(SUM(allocated), 0)                                         AS allocated_to_customers,
       ROUND(SUM(not_allocated_by_rule), 0)                             AS not_allocated_by_rule,
       ROUND(MAX(ABS(gl_amount - allocated - not_allocated_by_rule)), 2) AS largest_monthly_difference,
       CASE WHEN MAX(ABS(gl_amount - allocated - not_allocated_by_rule)) < 1
            THEN 'OK' ELSE 'CHECK' END                                  AS status
FROM check_rows
GROUP BY cost_center
ORDER BY cost_center;
