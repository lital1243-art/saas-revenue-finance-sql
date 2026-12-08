# 💳 SaaS Revenue & Finance Analytics in SQL

SQL analysis of a B2B SaaS business from three angles:

- **Product / growth:** MRR, churn, cohort retention, net revenue retention, payback per channel.
- **Finance:** billings vs. recognized revenue, deferred revenue, accounts receivable aging and DSO.
- **Cost & profitability:** a cost allocation model that splits the general ledger (GL) across customers, reconciles back to the books, and shows margin by segment and plan.

> **Data:** synthetic data for a fictional company, **"Flowly"** — 1,791 customers, 2,208 subscription periods, 10,161 invoices, 9,748 payments, 10,443 support tickets and 168 GL rows, Jan 2024 – Dec 2025. It is created by `generate_data.py` with a fixed seed, so every number below can be reproduced.

---

## 📌 Headline numbers (Dec 2025)

| ARR | Paying customers | ARPA / month | Net revenue retention | Gross revenue retention | DSO |
|-----|------------------|--------------|-----------------------|-------------------------|-----|
| **$9.66M** | **1,383** | **$582** | **93%** | **80%** | **32 days** |

| 2025 revenue | Gross margin | Contribution margin | GL costs allocated to customers | Reconciliation to GL |
|--------------|--------------|---------------------|---------------------------------|----------------------|
| **$6.66M** | **78.9%** | **30.8%** | **64%** ($4.61M of $7.21M) | **✅ 0 difference, 24 months × 7 cost centers** |

---

## ❓ Business questions & 🔑 answers

### 1. Is growth healthy? → Growing fast, but churn is growing faster
![MRR bridge](mrr_bridge.png)

- MRR grew from $317K (Dec 2024) to **$805K (Dec 2025)**.
- In 2025, new customers added $517K of MRR and upsells added $95K, but we **lost $125K** (churn $95K + downgrades $30K).
- **Churned MRR rose 3.7×** in 2025 (from $4.2K in January to $15.5K in December), while new MRR rose only 1.9×. Growth is slowing from ~10% to ~6% a month.

*Queries:* [`01_mrr_arr_trend.sql`](01_mrr_arr_trend.sql) · [`02_mrr_bridge.sql`](02_mrr_bridge.sql)

### 2. Do customers stay? → The big drop happens at the 12-month mark
![Cohort retention](cohort_retention.png)

- About **90% of every cohort still pays after 3 months** and 83–90% after 6 months.
- Retention falls to **64–70% at month 12**. This is when annual contracts come up for renewal.
- **NRR is 93%** — upsells don't fully cover what we lose. Healthy B2B SaaS usually aims for 100%+.

*Queries:* [`03_cohort_retention.sql`](03_cohort_retention.sql) · [`04_nrr_grr.sql`](04_nrr_grr.sql)

### 3. Who leaves? → Monthly SMB customers from Paid Search

| Group | Monthly churn |
|-------|---------------|
| SMB · monthly billing | **5.9%** |
| SMB · annual billing | 2.0% |
| Mid-Market · monthly | 1.5% |
| Mid-Market · annual | 0.5% |
| Enterprise · annual | 0.2% |

| Channel | Monthly churn | CAC | Payback | Still paying after 12 months |
|---------|---------------|-----|---------|------------------------------|
| Content / SEO | 2.9% | $561 | **1.9 months** | 70% |
| Partners | 2.0% | $1,617 | 3.5 months | 79% |
| Paid Search | **4.8%** | $1,339 | 5.9 months | **53%** |
| Outbound Sales | 1.1% | $7,640 | 10.6 months | **85%** |

- **Annual billing cuts SMB churn by 3×** (5.9% → 2.0% a month).
- **Paid Search is the weakest channel:** it brings the most customers (635), but only half are still paying after a year.

*Queries:* [`05_churn_by_segment.sql`](05_churn_by_segment.sql) · [`07_cac_payback.sql`](07_cac_payback.sql)

### 4. Did the Starter price increase ($99 → $129, April 2025) pay off? → Not yet

| Period | Monthly Starter churn |
|--------|-----------------------|
| Jan–Mar 2025 (before) | 3.6% |
| Apr–Jun 2025 (first 3 months after) | **11.9%** |
| Jul–Dec 2025 | 5.7% |

- Starter MRR still rose (+28% from March to June), because every remaining customer pays $30 more.
- **Rough estimate:** the higher price adds about **$8.0K MRR** (267 customers × $30), but about 80 extra customers left, which is about **$10.3K MRR** lost. **Net about –$2.3K MRR.**
- It pays off only if churn returns to the old level (3.6%).

*Query:* [`06_price_increase_impact.sql`](06_price_increase_impact.sql)

### 5. Finance: cash vs. revenue → Annual prepaid plans fund growth
![Revenue recognition](revenue_recognition.png)

- 2025 **billings: $8.17M**, **recognized revenue: $6.66M**. The difference is cash collected for service we still owe.
- **Deferred revenue reached $2.69M** in Dec 2025, about **3.4 months of revenue** paid in advance.

*Query:* [`08_revenue_recognition.sql`](08_revenue_recognition.sql)

### 6. Finance: are we collecting? → Faster, but $109K is over 90 days late

| Accounts receivable at 31 Dec 2025 | Amount | Share |
|------------------------------------|--------|-------|
| Not yet due | $727K | 75% |
| 1–30 days late | $116K | 12% |
| 31–90 days late | $15K | 2% |
| **Over 90 days late** | **$109K** | **11%** |

- **DSO improved from 46 to 32 days** (2024-Q1 → 2025-Q4).
- The over-90-days bucket is spread across all segments ($31K SMB, $38K Mid-Market, $40K Enterprise). It is mostly invoices that were never paid (for example, failed card payments).
- **Low single-customer risk:** the top 10 customers are only 3.1% of ARR. The top 20% of customers make 54% of ARR.

*Queries:* [`09_ar_aging.sql`](09_ar_aging.sql) · [`10_dso.sql`](10_dso.sql) · [`11_revenue_concentration.sql`](11_revenue_concentration.sql)

### 7. Cost allocation: where does each dollar of cost go? → 64% reaches customers, and the model ties to the books

The rules are written as a spec first ([`cost_allocation_spec.md`](cost_allocation_spec.md)), then built in SQL. Each cost center is split by the driver that causes it:

| Cost center | 2025 GL | Driver | Allocated to customers |
|-------------|---------|--------|------------------------|
| Cloud hosting | $913K | Compute units | $879K (96%) |
| Support | $461K | Support minutes | $461K (100%) |
| Payment fees | $63K | Estimated fee (card vs. bank transfer) | $63K (100%) |
| Customer success | $792K | MRR, Mid-Market & Enterprise only | $792K (100%) |
| Sales & marketing | $2.42M | New customers per month and channel | $2.42M (100%) |
| R&D, G&A | $2.57M | — | Not allocated (shared cost) |

- **Reconciliation:** for every month and cost center, *GL = allocated + not allocated by rule*. The difference is **$0 in all 168 checks**. Revenue in the model also matches query 08 ($6.66M).
- **Caught before it shipped:** two **internal test accounts** (`INTERNAL-QA`, `INTERNAL-DEMO`) appear in the usage data but are not customers. They used **$44K of hosting** over two years. The model keeps this cost out of customer margins, instead of spreading it silently over real customers.

*Queries:* [`12_cost_allocation.sql`](12_cost_allocation.sql) · [`13_reconciliation.sql`](13_reconciliation.sql)

### 8. Profitability: which customers make us money? → Every plan has a healthy gross margin, but Starter loses money after acquisition cost
![Profitability by plan](profitability_by_plan.png)

| 2025 | Revenue | Gross margin | Contribution margin |
|------|---------|--------------|---------------------|
| Mid-Market | $3.06M | 82.4% | 35.2% |
| Enterprise | $2.24M | 75.4% | 38.8% |
| SMB | $1.36M | 76.9% | **7.7%** |

- **Starter:** 581 customers brought $421K of revenue, but cost **$543K to acquire**. Contribution margin: **–58%**. This is a one-year view (acquisition cost is booked when the customer is won), but with Starter's higher churn, much of that cost is never paid back.
- **Enterprise has the lowest gross margin (75%)**: each Enterprise customer uses about 4× more support than a Mid-Market customer (support is 9.6% of its revenue). It still has the best contribution margin.
- **120 customers have a gross margin under 50%.** 95% of them are SMB. They open **2.4× more support tickets** and their hosting costs 44–54% of their revenue (vs. 12–15% for everyone else). They are only 2% of revenue.

*Queries:* [`14_profitability_by_segment.sql`](14_profitability_by_segment.sql) · [`15_margin_buckets.sql`](15_margin_buckets.sql)

---

## 💡 Recommendations

1. **Push SMB customers to annual billing** (e.g., 2 months free). It cuts their churn by 3× and brings cash earlier.
2. **Move budget from Paid Search to Content and Partners.** They pay back in 2–3.5 months and keep more customers.
3. **Start renewal work 90 days before month 12** — that is where most customers are lost.
4. **Review the Starter price.** Test $119, or keep $129 but add value, and track churn monthly until it is back near 3.6%.
5. **Collections:** retry failed cards automatically, and review the $109K over 90 days for collection or write-off.
6. **Cut acquisition cost for Starter.** Stop paid campaigns that bring Starter customers, and let them sign up on their own (content, free trial).
7. **Add usage limits for heavy SMB users,** or move them to the Growth plan. 120 customers cost almost as much to serve as they pay.
8. **Keep internal test accounts out of the usage data,** or tag them at the source, so cost reports stay clean.

---

## 🧠 SQL skills shown

| Skill | Where |
|-------|-------|
| CTEs, multi-table JOINs, `CROSS JOIN` grids | all queries, `02` |
| Window functions: `LAG`, `ROW_NUMBER`, running `SUM() OVER`, `% of total` | `01`, `02`, `08`, `09`, `11` |
| Conditional aggregation with `FILTER` and `CASE` | `02`, `03`, `05`, `09` |
| Date logic: `generate_series`, `DATE_TRUNC`, `DATE_DIFF`, intervals | `00`, `03`, `08`, `10` |
| `LATERAL` join | `10` |
| Cohort analysis, NRR / GRR, MRR bridge | `02`, `03`, `04` |
| Finance logic: revenue recognition, deferred revenue, AR aging, DSO | `08`, `09`, `10` |
| Cost allocation by driver, `PARTITION BY` shares, `UNION ALL` of rules, reusable views | `12` |
| Reconciliation to the GL with a pass / fail check | `13` |
| `GROUPING SETS`, `GROUPING()`, `QUALIFY` | `14` |
| Margin buckets with `CASE`, unit economics per customer | `15` |

## 🗂️ Data model

```
customers ──< subscriptions >── plans
    │
    ├──< invoices ──< payments            marketing_spend (month × channel)
    ├──< support_tickets
    └──< usage (also internal test accounts)

gl_expenses (month × GL account × cost center) ──> allocation_rules (one rule per cost center)
```

- `subscriptions`: one row per period with the same plan and price. An upgrade, downgrade or price change closes a row and opens a new one.
- `customer_month_mrr` (view): each customer's MRR at every month end. Most queries build on it.
- `cost_allocation` (view, built in `12`): allocated cost per customer, month and cost center. Queries `13`–`15` build on it.

## ▶️ How to run

```bash
pip install duckdb pandas matplotlib
python generate_data.py   # creates the data CSV files
python run_all.py         # runs every query, saves the result CSV files
python make_charts.py     # draws the chart PNG files
```

The SQL is written for **DuckDB** and is close to PostgreSQL.

## 📂 Repository

| Files | What they are |
|-------|---------------|
| `00_schema.sql` | Tables, data load and helper view |
| `01_…sql` – `15_…sql` | One business question per file |
| `cost_allocation_spec.md` | Cost allocation rules, assumptions and checks (the spec for queries 12–15) |
| `customers.csv`, `subscriptions.csv`, `invoices.csv`, `payments.csv`, `plans.csv`, `marketing_spend.csv`, `usage.csv`, `support_tickets.csv`, `gl_expenses.csv`, `allocation_rules.csv` | Sample data |
| `01_…csv` – `15_…csv` | Query results |
| `*.png` | README charts |
| `generate_data.py`, `run_all.py`, `make_charts.py` | Scripts to rebuild everything |
