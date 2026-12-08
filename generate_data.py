"""
Generates the sample data for the SaaS Revenue & Finance Analytics project.

Fictional company: "Flowly", a B2B SaaS tool sold on monthly or annual plans.
Period: Jan 2024 – Dec 2025. Data as of 2025-12-31.
All data is synthetic and created with a fixed random seed, so results are reproducible.

Run:  python generate_data.py      → writes the CSV files next to this script
"""
import csv
import os
import random
from datetime import date, timedelta

random.seed(42)

AS_OF = date(2025, 12, 31)
MONTHS = [date(2024 + (m // 12), m % 12 + 1, 1) for m in range(24)]
OUT = os.path.dirname(os.path.abspath(__file__))
os.makedirs(OUT, exist_ok=True)

PLANS = [
    # plan_id, plan_name, list_price (per month), segment it targets
    ("P1", "Starter", 99, "SMB"),
    ("P2", "Growth", 299, "SMB"),
    ("P3", "Scale", 899, "Mid-Market"),
    ("P4", "Enterprise", 2500, "Enterprise"),
]
PRICE = {p[0]: p[2] for p in PLANS}
PLAN_ORDER = ["P1", "P2", "P3", "P4"]
STARTER_NEW_PRICE = 129           # Starter price rises from $99 to $129 on 2025-04-01
PRICE_CHANGE = date(2025, 4, 1)
ANNUAL_DISCOUNT = 0.15

SEGMENTS = {
    # share of new customers, plan weights, chance of annual billing, monthly churn base, expansion chance
    "SMB": dict(share=0.62, plans={"P1": 0.6, "P2": 0.4}, annual=0.25, churn=0.040, expand=0.010),
    "Mid-Market": dict(share=0.30, plans={"P2": 0.3, "P3": 0.7}, annual=0.45, churn=0.018, expand=0.022),
    "Enterprise": dict(share=0.08, plans={"P3": 0.3, "P4": 0.7}, annual=0.85, churn=0.006, expand=0.030),
}
CHANNELS = {
    # channel: weight by segment, churn multiplier, target cost to acquire one customer
    "Paid Search": dict(w={"SMB": 0.45, "Mid-Market": 0.20, "Enterprise": 0.05}, churn_x=1.35, cac=1300),
    "Content / SEO": dict(w={"SMB": 0.35, "Mid-Market": 0.25, "Enterprise": 0.10}, churn_x=0.90, cac=550),
    "Partners": dict(w={"SMB": 0.15, "Mid-Market": 0.25, "Enterprise": 0.30}, churn_x=0.70, cac=1600),
    "Outbound Sales": dict(w={"SMB": 0.05, "Mid-Market": 0.30, "Enterprise": 0.55}, churn_x=0.80, cac=7500),
}
REGIONS = {"North America": 0.5, "EMEA": 0.35, "APAC": 0.15}
INDUSTRIES = {"Software": 0.28, "Retail": 0.18, "Healthcare": 0.14, "Finance": 0.14, "Education": 0.12, "Manufacturing": 0.14}


def pick(weights):
    r, acc = random.random(), 0.0
    for k, w in weights.items():
        acc += w
        if r <= acc:
            return k
    return list(weights)[-1]


def month_end(d):
    nxt = date(d.year + (d.month // 12), d.month % 12 + 1, 1)
    return nxt - timedelta(days=1)


def add_months(d, n):
    m = d.month - 1 + n
    y = d.year + m // 12
    m = m % 12 + 1
    day = min(d.day, month_end(date(y, m, 1)).day)
    return date(y, m, day)


def list_price(plan_id, on):
    if plan_id == "P1" and on >= PRICE_CHANGE:
        return STARTER_NEW_PRICE
    return PRICE[plan_id]


def mrr_for(plan_id, cycle, on):
    p = list_price(plan_id, on)
    return round(p * (1 - ANNUAL_DISCOUNT), 2) if cycle == "annual" else float(p)


customers, subscriptions, invoices, payments = [], [], [], []
new_by_month_channel = {}
cust_n = sub_n = inv_n = pay_n = 0


def add_invoice(cust, seg, cycle, inv_date, amount, svc_start, svc_end):
    global inv_n, pay_n
    inv_n += 1
    inv_id = f"INV-{inv_n:06d}"
    terms = 45 if seg == "Enterprise" else 30
    due = inv_date + timedelta(days=terms)
    invoices.append([inv_id, cust, inv_date, due, round(amount, 2), cycle, svc_start, svc_end])
    # Payment behaviour: monthly SMB pay by card (fast, some failures); annual and big customers pay by bank transfer.
    if cycle == "monthly" and seg == "SMB":
        if random.random() < 0.025:
            return  # card failed, never paid
        days = random.choice([0, 0, 0, 1, 2, 3, 5, 9])
    elif seg == "Enterprise":
        days = int(random.gauss(52, 15))
        if random.random() < 0.01:
            return
    else:
        days = int(random.gauss(26, 12))
        if random.random() < 0.012:
            return
    days = max(0, days)
    pay_date = inv_date + timedelta(days=days)
    if pay_date <= AS_OF:
        pay_n += 1
        payments.append([f"PAY-{pay_n:06d}", inv_id, pay_date, round(amount, 2)])


for mi, m in enumerate(MONTHS):
    # New customers per month grow from ~45 to ~105
    n_new = int(45 + mi * 2.6 + random.gauss(0, 5))
    for _ in range(max(20, n_new)):
        cust_n += 1
        cid = f"C{cust_n:05d}"
        seg = pick({k: v["share"] for k, v in SEGMENTS.items()})
        S = SEGMENTS[seg]
        ch_sum = sum(v["w"][seg] for v in CHANNELS.values())
        ch = pick({k: v["w"][seg] / ch_sum for k, v in CHANNELS.items()})
        signup = m + timedelta(days=random.randint(0, month_end(m).day - 1))
        customers.append([cid, f"Company {cust_n}", seg, pick(REGIONS), pick(INDUSTRIES), ch, signup])
        new_by_month_channel[(m, ch)] = new_by_month_channel.get((m, ch), 0) + 1

        plan = pick(S["plans"])
        cycle = "annual" if random.random() < S["annual"] else "monthly"
        churn_x = CHANNELS[ch]["churn_x"]
        start = signup
        cur_mrr = mrr_for(plan, cycle, signup)
        term_start = signup
        periods = []
        ended = None

        # first invoice
        if cycle == "annual":
            add_invoice(cid, seg, cycle, signup, cur_mrr * 12, signup, add_months(signup, 12) - timedelta(days=1))
        else:
            add_invoice(cid, seg, cycle, signup, cur_mrr, signup, month_end(signup))

        k = MONTHS.index(m) + 1
        while k < len(MONTHS):
            mo = MONTHS[k]
            renew_now = cycle == "annual" and add_months(term_start, 12) <= month_end(mo) and add_months(term_start, 12) >= mo
            change_ok = cycle == "monthly" or renew_now

            # --- churn ---
            if cycle == "monthly":
                p = S["churn"] * churn_x
                # Starter price increase: churn spike in the 3 months after the change
                if plan == "P1" and PRICE_CHANGE <= mo < add_months(PRICE_CHANGE, 3):
                    p *= 2.6
                churned = random.random() < p
            else:
                churned = renew_now and random.random() < min(0.6, S["churn"] * 12 * churn_x * 0.55)
            if churned:
                ended = month_end(MONTHS[k - 1]) if cycle == "monthly" else add_months(term_start, 12) - timedelta(days=1)
                break

            # --- plan changes (start on the 1st of the month; annual only at renewal) ---
            new_plan = plan
            if change_ok:
                r = random.random()
                idx = PLAN_ORDER.index(plan)
                if r < S["expand"] and idx < 3:
                    new_plan = PLAN_ORDER[idx + 1]
                elif r < S["expand"] + 0.006 and idx > 0:
                    new_plan = PLAN_ORDER[idx - 1]
            change_day = add_months(term_start, 12) if renew_now else mo
            new_mrr = mrr_for(new_plan, cycle, change_day)
            if new_plan != plan or new_mrr != cur_mrr:
                periods.append((plan, cycle, cur_mrr, start, change_day - timedelta(days=1)))
                plan, cur_mrr, start = new_plan, new_mrr, change_day

            # --- billing ---
            if cycle == "monthly":
                add_invoice(cid, seg, cycle, mo, cur_mrr, mo, month_end(mo))
            elif renew_now:
                term_start = add_months(term_start, 12)
                add_invoice(cid, seg, cycle, term_start, cur_mrr * 12, term_start, add_months(term_start, 12) - timedelta(days=1))
            k += 1

        periods.append((plan, cycle, cur_mrr, start, ended))
        for pl, cy, mr, s_, e_ in periods:
            sub_n += 1
            subscriptions.append([f"S{sub_n:06d}", cid, pl, cy, mr, s_, e_ if e_ else ""])

# Marketing & sales spend per month and channel (spend ≈ customers won × channel cost, with noise)
spend = []
for (m, ch), n in sorted(new_by_month_channel.items()):
    spend.append([m, ch, round(n * CHANNELS[ch]["cac"] * random.uniform(0.85, 1.2), 0)])


def write(name, header, rows):
    with open(os.path.join(OUT, name), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)


write("plans.csv", ["plan_id", "plan_name", "list_price", "target_segment"], PLANS)
write("customers.csv", ["customer_id", "company_name", "segment", "region", "industry", "acquisition_channel", "signup_date"], customers)
write("subscriptions.csv", ["subscription_id", "customer_id", "plan_id", "billing_cycle", "mrr", "start_date", "end_date"], subscriptions)
write("invoices.csv", ["invoice_id", "customer_id", "invoice_date", "due_date", "amount", "billing_cycle", "service_start", "service_end"], invoices)
write("payments.csv", ["payment_id", "invoice_id", "payment_date", "amount"], payments)
write("marketing_spend.csv", ["month", "channel", "spend"], spend)

print(f"customers={len(customers)} subscriptions={len(subscriptions)} invoices={len(invoices)} payments={len(payments)} spend_rows={len(spend)}")


# =====================================================================
# Cost data (for the cost allocation & profitability part)
# Uses its own random generator, so the data above does not change.
# =====================================================================
rng = random.Random(7)

# Which plan each customer is on at every month end (same rule as the customer_month_mrr view)
active = {}   # month -> list of (customer_id, plan_id, cycle, mrr)
for sid, cid, pl, cy, mr, s_, e_ in subscriptions:
    for mo in MONTHS:
        me = month_end(mo)
        if s_ <= me and (e_ == "" or e_ >= me):
            active.setdefault(mo, []).append((cid, pl, cy, mr))

seg_of = {c[0]: c[2] for c in customers}
# About 10% of SMB customers are "power users": much more usage and many more support tickets
power = {c[0] for c in customers if c[2] == "SMB" and rng.random() < 0.10}

BASE_UNITS = {"P1": 25, "P2": 70, "P3": 220, "P4": 700}         # compute units per month
TICKETS = {"SMB": 0.25, "Mid-Market": 0.7, "Enterprise": 2.2}    # tickets per customer per month
MINUTES = {"SMB": 28, "Mid-Market": 40, "Enterprise": 55}        # handling minutes per ticket


def poisson(lam):
    k, p, L = 0, 1.0, pow(2.718281828, -lam)
    while True:
        p *= rng.random()
        if p <= L:
            return k
        k += 1


usage, tickets = [], []
t_n = 0
for mo in MONTHS:
    for cid, pl, cy, mr in active.get(mo, []):
        seg = seg_of[cid]
        heavy = cid in power
        units = BASE_UNITS[pl] * rng.lognormvariate(0, 0.35) * (4.5 if heavy else 1)
        usage.append([mo, cid, round(units, 1)])
        for _ in range(poisson(TICKETS[seg] * (5 if heavy else 1))):
            t_n += 1
            day = mo + timedelta(days=rng.randint(0, month_end(mo).day - 1))
            tickets.append([f"T{t_n:06d}", cid, day, max(5, int(rng.gauss(MINUTES[seg], 12)))])
    # internal test accounts also use the platform (not customers)
    tot = sum(u[2] for u in usage if u[0] == mo)
    for acc in ("INTERNAL-QA", "INTERNAL-DEMO"):
        usage.append([mo, acc, round(tot * rng.uniform(0.015, 0.025), 1)])

# General ledger: what the books say each cost center spent each month
gl = []
inv_by_id = {i[0]: i for i in invoices}
for mi, mo in enumerate(MONTHS):
    units = sum(u[2] for u in usage if u[0] == mo)
    minutes = sum(t[3] for t in tickets if t[2].year == mo.year and t[2].month == mo.month)
    fees = 0.0
    for p in payments:
        if p[2].year == mo.year and p[2].month == mo.month:
            inv = inv_by_id[p[1]]
            card = inv[5] == "monthly" and seg_of[inv[1]] == "SMB"
            fees += p[3] * 0.029 + 0.30 if card else p[3] * 0.005
    spend_m = sum(s[2] for s in spend if s[0] == mo)
    rows = [
        ("5100", "Cloud Hosting", "CC-100 Infrastructure", units * 0.42 * rng.uniform(0.97, 1.03)),
        ("5200", "Customer Support", "CC-200 Support", minutes * 1.05 + 9000),
        ("5300", "Payment Processing Fees", "CC-300 Finance Ops", fees * rng.uniform(0.98, 1.02)),
        ("6100", "Customer Success", "CC-400 Customer Success", 38000 + mi * 1600),
        ("6200", "Sales & Marketing", "CC-500 Sales & Marketing", spend_m),
        ("6300", "Research & Development", "CC-600 R&D", 110000 + mi * 2500 + rng.uniform(-5000, 5000)),
        ("6400", "General & Administrative", "CC-700 G&A", 45000 + mi * 800 + rng.uniform(-2500, 2500)),
    ]
    for acc, name, cc, amt in rows:
        gl.append([mo, acc, name, cc, round(amt, 2)])

RULES = [
    # cost_center, cost_type, allocated, driver, rule
    ("CC-100 Infrastructure", "COGS", "yes", "compute units", "Split by each customer's share of compute units used in the month. Internal test accounts keep their share (not allocated)."),
    ("CC-200 Support", "COGS", "yes", "support minutes", "Split by each customer's share of support handling minutes in the month."),
    ("CC-300 Finance Ops", "COGS", "yes", "estimated payment fee", "Split by estimated fee per payment: card 2.9% + $0.30 (monthly SMB), bank transfer 0.5% (all others)."),
    ("CC-400 Customer Success", "OpEx", "yes", "MRR of Mid-Market & Enterprise", "Only Mid-Market and Enterprise customers have a success manager. Split by their MRR in the month."),
    ("CC-500 Sales & Marketing", "OpEx", "yes", "new customers per channel", "Spend of each month and channel is split evenly across the customers won in that month and channel."),
    ("CC-600 R&D", "OpEx", "no", "-", "Shared cost that no single customer drives. Kept at company level."),
    ("CC-700 G&A", "OpEx", "no", "-", "Shared cost that no single customer drives. Kept at company level."),
]

write("usage.csv", ["month", "account_id", "compute_units"], usage)
write("support_tickets.csv", ["ticket_id", "customer_id", "created_date", "handle_minutes"], tickets)
write("gl_expenses.csv", ["month", "gl_account", "account_name", "cost_center", "amount"], gl)
write("allocation_rules.csv", ["cost_center", "cost_type", "allocated", "driver", "rule"], RULES)
print(f"usage_rows={len(usage)} tickets={len(tickets)} gl_rows={len(gl)}")
