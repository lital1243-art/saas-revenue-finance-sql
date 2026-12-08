-- =====================================================================
-- 09 · Accounts receivable aging as of 31 Dec 2025
-- Business question (Finance): How much money do customers owe us, and how late is it?
-- =====================================================================
WITH paid AS (
    SELECT invoice_id, SUM(amount) AS paid
    FROM payments
    WHERE payment_date <= DATE '2025-12-31'
    GROUP BY invoice_id
),
open_items AS (
    SELECT i.invoice_id,
           c.segment,
           i.amount - COALESCE(p.paid, 0)            AS open_amount,
           DATE '2025-12-31' - i.due_date            AS days_past_due
    FROM invoices i
    JOIN customers c USING (customer_id)
    LEFT JOIN paid p USING (invoice_id)
    WHERE i.invoice_date <= DATE '2025-12-31'
      AND i.amount - COALESCE(p.paid, 0) > 0
),
bucketed AS (
    SELECT segment,
           open_amount,
           CASE WHEN days_past_due <= 0  THEN '1. Not yet due'
                WHEN days_past_due <= 30 THEN '2. 1–30 days late'
                WHEN days_past_due <= 60 THEN '3. 31–60 days late'
                WHEN days_past_due <= 90 THEN '4. 61–90 days late'
                ELSE                          '5. Over 90 days late'
           END AS bucket
    FROM open_items
)
SELECT bucket,
       COUNT(*)                                                            AS open_invoices,
       ROUND(SUM(open_amount), 0)                                          AS open_amount,
       ROUND(100.0 * SUM(open_amount) / SUM(SUM(open_amount)) OVER (), 1)  AS pct_of_ar,
       ROUND(SUM(open_amount) FILTER (WHERE segment = 'SMB'), 0)           AS smb,
       ROUND(SUM(open_amount) FILTER (WHERE segment = 'Mid-Market'), 0)    AS mid_market,
       ROUND(SUM(open_amount) FILTER (WHERE segment = 'Enterprise'), 0)    AS enterprise
FROM bucketed
GROUP BY bucket
ORDER BY bucket;
