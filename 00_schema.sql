-- =====================================================================
-- 00 · Schema, data load and a helper view
-- Dialect: DuckDB (also runs on PostgreSQL with small changes)
-- =====================================================================

CREATE TABLE plans (
    plan_id         VARCHAR PRIMARY KEY,
    plan_name       VARCHAR,
    list_price      DECIMAL(10,2),
    target_segment  VARCHAR
);

CREATE TABLE customers (
    customer_id          VARCHAR PRIMARY KEY,
    company_name         VARCHAR,
    segment              VARCHAR,      -- SMB / Mid-Market / Enterprise
    region               VARCHAR,
    industry             VARCHAR,
    acquisition_channel  VARCHAR,
    signup_date          DATE
);

-- One row per period with the same plan and price. A plan or price change closes one row and opens a new one.
CREATE TABLE subscriptions (
    subscription_id  VARCHAR PRIMARY KEY,
    customer_id      VARCHAR REFERENCES customers (customer_id),
    plan_id          VARCHAR REFERENCES plans (plan_id),
    billing_cycle    VARCHAR,          -- monthly / annual
    mrr              DECIMAL(10,2),    -- monthly recurring revenue of this period
    start_date       DATE,
    end_date         DATE              -- NULL = still active
);

CREATE TABLE invoices (
    invoice_id     VARCHAR PRIMARY KEY,
    customer_id    VARCHAR REFERENCES customers (customer_id),
    invoice_date   DATE,
    due_date       DATE,
    amount         DECIMAL(12,2),
    billing_cycle  VARCHAR,
    service_start  DATE,               -- period the invoice pays for
    service_end    DATE
);

CREATE TABLE payments (
    payment_id    VARCHAR PRIMARY KEY,
    invoice_id    VARCHAR REFERENCES invoices (invoice_id),
    payment_date  DATE,
    amount        DECIMAL(12,2)
);

CREATE TABLE marketing_spend (
    month    DATE,
    channel  VARCHAR,
    spend    DECIMAL(12,2)
);

-- ---------- Cost data (cost allocation & profitability, queries 12–15) ----------

-- Compute units used per account per month. account_id is a customer_id, or an internal test account.
CREATE TABLE usage (
    month          DATE,
    account_id     VARCHAR,
    compute_units  DECIMAL(12,1)
);

CREATE TABLE support_tickets (
    ticket_id       VARCHAR PRIMARY KEY,
    customer_id     VARCHAR REFERENCES customers (customer_id),
    created_date    DATE,
    handle_minutes  INTEGER
);

-- General ledger: what the books say each cost center spent each month.
CREATE TABLE gl_expenses (
    month         DATE,
    gl_account    VARCHAR,
    account_name  VARCHAR,
    cost_center   VARCHAR,
    amount        DECIMAL(12,2)
);

-- One rule per cost center: is it allocated to customers, and by which driver.
CREATE TABLE allocation_rules (
    cost_center  VARCHAR PRIMARY KEY,
    cost_type    VARCHAR,          -- COGS / OpEx
    allocated    VARCHAR,          -- yes / no
    driver       VARCHAR,
    rule         VARCHAR
);

COPY plans           FROM 'plans.csv'           (HEADER);
COPY customers       FROM 'customers.csv'       (HEADER);
COPY subscriptions   FROM 'subscriptions.csv'   (HEADER);
COPY invoices        FROM 'invoices.csv'        (HEADER);
COPY payments        FROM 'payments.csv'        (HEADER);
COPY marketing_spend FROM 'marketing_spend.csv' (HEADER);
COPY usage            FROM 'usage.csv'            (HEADER);
COPY support_tickets  FROM 'support_tickets.csv'  (HEADER);
COPY gl_expenses      FROM 'gl_expenses.csv'      (HEADER);
COPY allocation_rules FROM 'allocation_rules.csv' (HEADER);

-- Helper view: each customer's MRR at the end of every month (Jan 2024 – Dec 2025).
CREATE VIEW customer_month_mrr AS
WITH months AS (
    SELECT CAST(gs AS DATE)                                           AS month_start,
           CAST(gs + INTERVAL 1 MONTH - INTERVAL 1 DAY AS DATE)       AS month_end
    FROM generate_series(DATE '2024-01-01', DATE '2025-12-01', INTERVAL 1 MONTH) AS t (gs)
)
SELECT m.month_start AS month,
       s.customer_id,
       s.plan_id,
       s.billing_cycle,
       s.mrr
FROM months m
JOIN subscriptions s
  ON s.start_date <= m.month_end
 AND (s.end_date IS NULL OR s.end_date >= m.month_end);
