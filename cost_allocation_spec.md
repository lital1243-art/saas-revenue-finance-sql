# Cost Allocation Spec — Flowly

This document defines how Flowly's operating costs are split across customers.
It is written as a spec for the data engineer who builds the model, and as a reference for Finance and business owners.
The SQL that follows it is in [`12_cost_allocation.sql`](12_cost_allocation.sql).

## 1. Goal

Show the real profit of each customer, segment, plan and region, after the costs they cause.

## 2. Inputs

| Table | What it holds | Used for |
|-------|---------------|----------|
| `gl_expenses` | Monthly cost per GL account and cost center (the books) | The amounts to allocate |
| `usage` | Compute units per account per month | Hosting driver |
| `support_tickets` | One row per ticket, with handling minutes | Support driver |
| `payments` + `invoices` + `customers` | Payment amount and payment method | Payment fee driver |
| `customer_month_mrr` (view) | MRR per customer per month | Customer Success driver |
| `marketing_spend` + `customers` | Spend and new customers per month and channel | Sales & Marketing driver |
| `allocation_rules` | One row per cost center: allocated or not, driver, rule | Rules in one place |

## 3. Method

For every month and cost center:

```
customer cost = GL amount of the cost center × (customer's driver ÷ total driver)
```

The model runs **month by month**, so a cost is only split among customers that were active and used the service in that month.

## 4. Rules

| Cost center | Type | Allocated? | Driver | Why this driver |
|-------------|------|------------|--------|-----------------|
| CC-100 Infrastructure | COGS | Yes | Compute units | Hosting cost grows with usage |
| CC-200 Support | COGS | Yes | Support handling minutes | Minutes show effort better than ticket count |
| CC-300 Finance Ops | COGS | Yes | Estimated fee per payment: card 2.9% + $0.30 (monthly SMB), bank transfer 0.5% (all others) | Card payments cost far more than bank transfers |
| CC-400 Customer Success | OpEx | Yes | MRR, Mid-Market and Enterprise only | Only these customers have a success manager, and bigger accounts get more time |
| CC-500 Sales & Marketing | OpEx | Yes | New customers per month and channel | Spend is split evenly across the customers that channel won that month |
| CC-600 R&D | OpEx | No | — | Shared cost; no single customer drives it |
| CC-700 G&A | OpEx | No | — | Shared cost; no single customer drives it |

## 5. Assumptions

1. **Internal test accounts** (`INTERNAL-QA`, `INTERNAL-DEMO`) appear in `usage` but are not customers. They stay in the hosting total, so their share of cost is **not** pushed onto customers. It is reported as "not allocated by rule".
2. **Sales & Marketing is booked in the month the customer is won.** A one-year view is therefore hard on new, small customers. Payback over time is in query `07`.
3. **R&D and G&A are not allocated.** Margins in this model are gross margin and contribution margin, not full net profit.
4. **Revenue** per customer per month uses the same recognition rule as query `08`: monthly invoices in their month, annual invoices 1/12 per month.

## 6. Checks before the numbers are used

| Check | Rule | Query |
|-------|------|-------|
| Costs reconcile to the books | For every month and cost center: GL = allocated to customers + not allocated by rule. Difference must be under $1. | `13` |
| Revenue reconciles | Total customer revenue in the model equals recognized revenue in query `08` ($6.66M in 2025). | `14` vs `08` |
| No unknown accounts | Every account in `usage` is a customer or a known internal account. | `13` |

## 7. Outputs

| Output | Query |
|--------|-------|
| Allocated cost per customer, month and cost center (view `cost_allocation`) | `12` |
| Reconciliation to the GL | `13` |
| Gross and contribution margin by segment and plan | `14` |
| Customers grouped by gross margin, with their support and hosting use | `15` |
