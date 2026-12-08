-- =====================================================================
-- 12 · Cost allocation model
-- Business question (Finance): How much of each cost center belongs to each customer?
-- Builds two views that queries 13–15 use:
--   customer_month_revenue  = recognized revenue per customer per month (same rule as query 08)
--   cost_allocation         = allocated cost per customer, month and cost center
-- The rules are in allocation_rules.csv and explained in cost_allocation_spec.md.
-- Method for every rule: customer cost = cost center amount in the GL × customer's share of the driver.
-- =====================================================================
CREATE OR REPLACE VIEW customer_month_revenue AS
WITH months AS (
    SELECT CAST(gs AS DATE) AS month
    FROM generate_series(DATE '2024-01-01', DATE '2025-12-01', INTERVAL 1 MONTH) AS t (gs)
),
inv AS (
    SELECT customer_id,
           amount,
           DATE_TRUNC('month', service_start) AS first_m,
           DATE_TRUNC('month', service_end)   AS last_m,
           DATE_DIFF('month', DATE_TRUNC('month', service_start), DATE_TRUNC('month', service_end)) + 1 AS n_months
    FROM invoices
)
SELECT m.month, i.customer_id, SUM(i.amount / i.n_months) AS revenue
FROM months m
JOIN inv i ON m.month BETWEEN i.first_m AND i.last_m
GROUP BY m.month, i.customer_id;

CREATE OR REPLACE VIEW cost_allocation AS
WITH gl AS (
    SELECT month, cost_center, SUM(amount) AS gl_amount
    FROM gl_expenses
    GROUP BY month, cost_center
),
-- One row per (month, account, cost center, driver value). Each block is one rule.
drivers AS (
    -- CC-100: compute units. Internal test accounts are kept in the total, so their share stays unallocated.
    SELECT month, account_id AS customer_id, 'CC-100 Infrastructure' AS cost_center, compute_units AS driver
    FROM usage

    UNION ALL
    -- CC-200: support handling minutes
    SELECT DATE_TRUNC('month', created_date), customer_id, 'CC-200 Support', SUM(handle_minutes)
    FROM support_tickets
    GROUP BY 1, 2

    UNION ALL
    -- CC-300: estimated payment fee (card for monthly SMB, bank transfer for everyone else)
    SELECT DATE_TRUNC('month', p.payment_date), i.customer_id, 'CC-300 Finance Ops',
           SUM(CASE WHEN i.billing_cycle = 'monthly' AND c.segment = 'SMB'
                    THEN p.amount * 0.029 + 0.30
                    ELSE p.amount * 0.005 END)
    FROM payments p
    JOIN invoices  i USING (invoice_id)
    JOIN customers c ON c.customer_id = i.customer_id
    GROUP BY 1, 2

    UNION ALL
    -- CC-400: MRR, Mid-Market and Enterprise only
    SELECT cm.month, cm.customer_id, 'CC-400 Customer Success', cm.mrr
    FROM customer_month_mrr cm
    JOIN customers c USING (customer_id)
    WHERE c.segment IN ('Mid-Market', 'Enterprise')

    UNION ALL
    -- CC-500: each new customer counts 1 inside its signup month and channel (see channel split below)
    SELECT DATE_TRUNC('month', signup_date), customer_id, 'CC-500 Sales & Marketing', 1
    FROM customers
),
shares AS (
    SELECT d.*,
           d.driver / SUM(d.driver) OVER (PARTITION BY d.month, d.cost_center) AS share
    FROM drivers d
    WHERE d.cost_center <> 'CC-500 Sales & Marketing'
),
sm AS (   -- Sales & Marketing: spend of the month and channel ÷ customers won in that month and channel
    SELECT DATE_TRUNC('month', c.signup_date) AS month,
           c.customer_id,
           ms.spend / COUNT(*) OVER (PARTITION BY ms.month, ms.channel) AS allocated_cost
    FROM customers c
    JOIN marketing_spend ms
      ON ms.month = DATE_TRUNC('month', c.signup_date)
     AND ms.channel = c.acquisition_channel
)
SELECT s.month,
       s.customer_id,
       s.cost_center,
       g.gl_amount * s.share AS allocated_cost
FROM shares s
JOIN gl g USING (month, cost_center)
JOIN customers c ON c.customer_id = s.customer_id        -- internal test accounts drop out here, on purpose
UNION ALL
SELECT month, customer_id, 'CC-500 Sales & Marketing', allocated_cost
FROM sm;

-- Result: 2025 cost by cost center, and how much of it reached customers
SELECT r.cost_center,
       r.cost_type,
       r.driver,
       ROUND(SUM(g.amount), 0)                                              AS gl_amount_2025,
       ROUND(COALESCE(MAX(a.allocated), 0), 0)                              AS allocated_to_customers,
       ROUND(100.0 * COALESCE(MAX(a.allocated), 0) / SUM(g.amount), 1)      AS pct_allocated
FROM allocation_rules r
JOIN gl_expenses g USING (cost_center)
LEFT JOIN (
    SELECT cost_center, SUM(allocated_cost) AS allocated
    FROM cost_allocation
    WHERE month >= DATE '2025-01-01'
    GROUP BY cost_center
) a USING (cost_center)
WHERE g.month >= DATE '2025-01-01'
GROUP BY r.cost_center, r.cost_type, r.driver
ORDER BY r.cost_center;
