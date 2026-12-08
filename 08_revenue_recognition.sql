-- =====================================================================
-- 08 · Billings vs. recognized revenue vs. deferred revenue
-- Business question (Finance): How much cash did we bill, how much revenue did we earn, and how much do we still owe as service?
-- Rule: a monthly invoice is earned in its month; an annual invoice is earned 1/12 each month of its service period.
-- Deferred revenue = billed but not yet earned (a liability on the balance sheet).
-- =====================================================================
WITH months AS (
    SELECT CAST(gs AS DATE) AS month
    FROM generate_series(DATE '2024-01-01', DATE '2025-12-01', INTERVAL 1 MONTH) AS t (gs)
),
inv AS (
    SELECT invoice_id,
           invoice_date,
           amount,
           billing_cycle,
           DATE_TRUNC('month', service_start)                                             AS svc_first_month,
           DATE_TRUNC('month', service_end)                                               AS svc_last_month,
           DATE_DIFF('month', DATE_TRUNC('month', service_start), DATE_TRUNC('month', service_end)) + 1 AS svc_months
    FROM invoices
),
recognized AS (
    SELECT m.month, SUM(i.amount / i.svc_months) AS recognized_revenue
    FROM months m
    JOIN inv i ON m.month BETWEEN i.svc_first_month AND i.svc_last_month
    GROUP BY m.month
),
billed AS (
    SELECT DATE_TRUNC('month', invoice_date) AS month,
           SUM(amount)                                            AS billings,
           SUM(amount) FILTER (WHERE billing_cycle = 'annual')    AS annual_billings
    FROM invoices
    GROUP BY 1
)
SELECT m.month,
       ROUND(b.billings, 0)                                                   AS billings,
       ROUND(b.annual_billings, 0)                                            AS annual_prepaid_billings,
       ROUND(r.recognized_revenue, 0)                                         AS recognized_revenue,
       ROUND(SUM(b.billings - r.recognized_revenue) OVER (ORDER BY m.month), 0) AS deferred_revenue_balance
FROM months m
JOIN billed b     ON b.month = m.month
JOIN recognized r ON r.month = m.month
ORDER BY m.month;
