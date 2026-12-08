"""Draws the README charts from the CSV files in ./results.  Run after run_all.py."""
import os

import matplotlib.pyplot as plt
import pandas as pd

HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(HERE)
os.makedirs("charts", exist_ok=True)
plt.rcParams.update({"font.size": 10, "axes.spines.top": False, "axes.spines.right": False})
BLUE, GREEN, RED, ORANGE, GREY = "#0052CC", "#10B981", "#E11D48", "#F59E0B", "#94A3B8"

# 1 · MRR bridge
b = pd.read_csv("results/02_mrr_bridge.csv", parse_dates=["month"]).fillna(0)
t = pd.read_csv("results/01_mrr_arr_trend.csv", parse_dates=["month"])
fig, ax = plt.subplots(figsize=(10, 4.5))
x = b["month"].dt.strftime("%b %y")
ax.bar(x, b.new_mrr / 1e3, color=BLUE, label="New")
ax.bar(x, b.expansion_mrr / 1e3, bottom=b.new_mrr / 1e3, color=GREEN, label="Expansion")
ax.bar(x, b.contraction_mrr / 1e3, color=ORANGE, label="Contraction")
ax.bar(x, b.churned_mrr / 1e3, bottom=b.contraction_mrr / 1e3, color=RED, label="Churn")
ax.axhline(0, color="#334155", lw=0.8)
ax.set_ylabel("MRR change ($K)")
ax.set_title("Monthly MRR movements — churn is growing faster than new MRR in late 2025", loc="left", fontsize=11)
ax2 = ax.twinx()
ax2.plot(x, t.mrr / 1e3, color="#0F172A", lw=2, marker="o", ms=3, label="Total MRR (right)")
ax2.set_ylabel("Total MRR ($K)")
ax2.spines["top"].set_visible(False)
h1, l1 = ax.get_legend_handles_labels()
h2, l2 = ax2.get_legend_handles_labels()
ax.legend(h1 + h2, l1 + l2, loc="upper left", ncol=5, frameon=False, fontsize=9)
plt.setp(ax.get_xticklabels(), rotation=45, ha="right")
fig.tight_layout()
fig.savefig("charts/mrr_bridge.png", dpi=150)

# 2 · Cohort retention
c = pd.read_csv("results/03_cohort_retention.csv", parse_dates=["cohort_quarter"])
c["cohort"] = c.cohort_quarter.dt.year.astype(str) + "-Q" + c.cohort_quarter.dt.quarter.astype(str)
m = c.set_index("cohort")[["m3_pct", "m6_pct", "m12_pct", "m18_pct"]]
m.columns = ["Month 3", "Month 6", "Month 12", "Month 18"]
fig, ax = plt.subplots(figsize=(7, 4.5))
im = ax.imshow(m.values, cmap="Blues", vmin=50, vmax=100, aspect="auto")
for i in range(m.shape[0]):
    for j in range(m.shape[1]):
        v = m.values[i, j]
        if pd.notna(v):
            ax.text(j, i, f"{v:.0f}%", ha="center", va="center", color="white" if v > 80 else "#0F172A", fontsize=9)
ax.set_xticks(range(m.shape[1]), m.columns)
ax.set_yticks(range(m.shape[0]), [f"{k} (n={n})" for k, n in zip(m.index, c.cohort_size)])
ax.set_title("Customers still paying, by signup quarter — the big drop is at month 12", loc="left", fontsize=11)
for s in ax.spines.values():
    s.set_visible(False)
fig.tight_layout()
fig.savefig("charts/cohort_retention.png", dpi=150)

# 3 · Billings vs recognized vs deferred
r = pd.read_csv("results/08_revenue_recognition.csv", parse_dates=["month"])
fig, ax = plt.subplots(figsize=(10, 4.2))
x = r["month"].dt.strftime("%b %y")
ax.bar(x, r.billings / 1e3, color=GREY, label="Billings (invoiced)")
ax.plot(x, r.recognized_revenue / 1e3, color=BLUE, lw=2.2, marker="o", ms=3, label="Recognized revenue (earned)")
ax.plot(x, r.deferred_revenue_balance / 1e3, color=GREEN, lw=2.2, ls="--", label="Deferred revenue balance")
ax.set_ylabel("$K")
ax.set_title("Annual prepaid plans bring cash before revenue — deferred revenue reached $2.7M", loc="left", fontsize=11)
ax.legend(frameon=False, loc="upper left")
plt.setp(ax.get_xticklabels(), rotation=45, ha="right")
fig.tight_layout()
fig.savefig("charts/revenue_recognition.png", dpi=150)

print("charts saved")
