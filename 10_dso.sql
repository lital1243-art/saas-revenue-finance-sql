-- =====================================================================
-- 10 · Days Sales Outstanding (DSO) by quarter
-- Business question (Finance): On average, how many days does it take to collect cash after we bill?
-- DSO = accounts receivable at quarter end ÷ billings in the quarter × days in the quarter
-- =====================================================================
WITH quarters AS (
    SELECT CAST(gs AS DATE)                                      AS q_start,
           CAST(gs + INTERVAL 3 MONTH - INTERVAL 1 DAY AS DATE)  AS q_end
    FROM generate_series(DATE '2024-01-01', DATE '2025-10-01', INTERVAL 3 MONTH) AS t (gs)
),
ar AS (
    SELECT q.q_start,
           SUM(i.amount) - COALESCE(SUM(p.paid_by_q_end), 0) AS ar_balance
    FROM quarters q
    JOIN invoices i ON i.invoice_date <= q.q_end
    LEFT JOIN LATERAL (
        SELECT SUM(pm.amount) AS paid_by_q_end
        FROM payments pm
        WHERE pm.invoice_id = i.invoice_id AND pm.payment_date <= q.q_end
    ) p ON TRUE
    GROUP BY q.q_start
),
billings AS (
    SELECT q.q_start, q.q_end, SUM(i.amount) AS billings
    FROM quarters q
    JOIN invoices i ON i.invoice_date BETWEEN q.q_start AND q.q_end
    GROUP BY q.q_start, q.q_end
)
SELECT CAST(YEAR(b.q_start) AS VARCHAR) || '-Q' || CAST(QUARTER(b.q_start) AS VARCHAR) AS quarter,
       ROUND(b.billings, 0)                                                              AS billings,
       ROUND(a.ar_balance, 0)                                                            AS ar_at_quarter_end,
       ROUND(a.ar_balance / b.billings * (b.q_end - b.q_start + 1), 1)                   AS dso_days
FROM billings b
JOIN ar a USING (q_start)
ORDER BY b.q_start;
