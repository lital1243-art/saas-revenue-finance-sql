-- =====================================================================
-- 03 · Customer retention by signup cohort
-- Business question: Of the customers who joined in a given quarter, how many are still paying after 3, 6 and 12 months?
-- Skills: cohort analysis, DATE_DIFF, conditional aggregation with FILTER
-- =====================================================================
WITH cohorts AS (
    SELECT customer_id,
           DATE_TRUNC('quarter', signup_date) AS cohort_quarter,
           DATE_TRUNC('month', signup_date)   AS cohort_month
    FROM customers
),
activity AS (
    SELECT c.cohort_quarter,
           c.customer_id,
           DATE_DIFF('month', c.cohort_month, cm.month) AS months_since_signup
    FROM cohorts c
    JOIN customer_month_mrr cm ON cm.customer_id = c.customer_id
),
sizes AS (
    SELECT cohort_quarter, COUNT(*) AS cohort_size FROM cohorts GROUP BY cohort_quarter
)
SELECT s.cohort_quarter,
       s.cohort_size,
       CASE WHEN s.cohort_quarter + INTERVAL 5 MONTH <= DATE '2025-12-01' THEN
       ROUND(100.0 * COUNT(DISTINCT a.customer_id) FILTER (WHERE a.months_since_signup = 3)  / s.cohort_size, 1) END AS m3_pct,
       CASE WHEN s.cohort_quarter + INTERVAL 8 MONTH <= DATE '2025-12-01' THEN
       ROUND(100.0 * COUNT(DISTINCT a.customer_id) FILTER (WHERE a.months_since_signup = 6)  / s.cohort_size, 1) END AS m6_pct,
       CASE WHEN s.cohort_quarter + INTERVAL 14 MONTH <= DATE '2025-12-01' THEN
       ROUND(100.0 * COUNT(DISTINCT a.customer_id) FILTER (WHERE a.months_since_signup = 12) / s.cohort_size, 1) END AS m12_pct,
       CASE WHEN s.cohort_quarter + INTERVAL 20 MONTH <= DATE '2025-12-01' THEN
       ROUND(100.0 * COUNT(DISTINCT a.customer_id) FILTER (WHERE a.months_since_signup = 18) / s.cohort_size, 1) END AS m18_pct
FROM sizes s
LEFT JOIN activity a ON a.cohort_quarter = s.cohort_quarter
GROUP BY s.cohort_quarter, s.cohort_size
ORDER BY s.cohort_quarter;
-- Empty (NULL) = not enough time has passed yet for every customer in the cohort.
