"""Execute all 18 SQL business analysis queries and generate insight charts."""
from __future__ import annotations

import os
import re
import sqlite3
import matplotlib.pyplot as plt
import matplotlib.ticker as mticker
import numpy as np
import pandas as pd
import seaborn as sns

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DB_PATH = os.path.join(BASE_DIR, "data", "ecommerce_olist.db")
SQL_DIR = os.path.join(BASE_DIR, "sql")
ASSETS_DIR = os.path.join(BASE_DIR, "assets")
os.makedirs(ASSETS_DIR, exist_ok=True)

sns.set_theme(style="whitegrid")
plt.rcParams.update({"figure.dpi": 150, "axes.titleweight": "bold", "axes.titlesize": 13})


def extract_queries(sql_path: str) -> list[tuple[str, str]]:
    with open(sql_path, "r", encoding="utf-8") as f:
        text = f.read()
    blocks = re.split(r"(?=-- Q\d+:)", text)
    queries = []
    for block in blocks:
        m = re.match(r"-- (Q\d+:[^\n]+)\n(.*)", block.strip(), re.DOTALL)
        if m:
            title = m.group(1).strip()
            sql = m.group(2).strip().rstrip(";")
            queries.append((title, sql))
    return queries


def main() -> None:
    results: dict[str, pd.DataFrame] = {}
    with sqlite3.connect(DB_PATH) as conn:
        for fname in sorted(os.listdir(SQL_DIR)):
            if not fname.endswith(".sql"):
                continue
            for title, sql in extract_queries(os.path.join(SQL_DIR, fname)):
                df = pd.read_sql_query(sql, conn)
                qkey = title.split(":")[0]
                results[qkey] = df
                print(f"\n=== {title} ===")
                print(df.head(8).to_string(index=False))

    # Chart 1: Monthly Revenue & MoM Growth %
    q2 = results["Q2"]
    fig, ax1 = plt.subplots(figsize=(13, 5.2))
    x = np.arange(len(q2))
    ax1.bar(x, q2["monthly_revenue"], color="#2b7bba", alpha=0.85, label="Monthly Revenue")
    ax1.yaxis.set_major_formatter(mticker.StrMethodFormatter("${x:,.0f}"))
    ax1.set_ylabel("Monthly Revenue ($)", color="#2b7bba")
    step = max(1, len(q2) // 12)
    ax1.set_xticks(x[::step])
    ax1.set_xticklabels(q2["year_month"].iloc[::step], rotation=30, ha="right")

    ax2 = ax1.twinx()
    ax2.plot(x, q2["mom_growth_pct"], color="#d62728", marker="o", linewidth=1.8, label="MoM Growth %")
    ax2.axhline(0, color="#666666", linestyle="--", linewidth=0.9)
    ax2.set_ylabel("MoM Growth (%)", color="#d62728")
    ax1.set_title("Monthly Revenue Trend & Month-over-Month Growth % (SQL Window LAG)")
    fig.tight_layout()
    fig.savefig(os.path.join(ASSETS_DIR, "01_monthly_revenue_mom_growth.png"), bbox_inches="tight")
    plt.close(fig)

    # Chart 2: Cohort Retention Heatmap (Q10)
    q10 = results["Q10"]
    pivot = q10.pivot(index="cohort_quarter", columns="qtr_offset", values="active_customers").fillna(0)
    retention = pivot.div(pivot[0], axis=0) * 100
    fig, ax = plt.subplots(figsize=(11, 6.2))
    sns.heatmap(retention.iloc[:10], annot=True, fmt=".1f", cmap="YlGnBu", ax=ax, cbar_kws={"label": "Retention %"})
    ax.set_title("Quarterly Customer Cohort Retention Matrix (%)")
    ax.set_xlabel("Quarters Since First Purchase")
    ax.set_ylabel("Acquisition Cohort")
    fig.tight_layout()
    fig.savefig(os.path.join(ASSETS_DIR, "02_cohort_retention_heatmap.png"), bbox_inches="tight")
    plt.close(fig)

    # Chart 3: Top Categories Pareto (Q4)
    q4 = results["Q4"]
    fig, ax1 = plt.subplots(figsize=(12, 5.2))
    xc = np.arange(len(q4))
    ax1.bar(xc, q4["product_revenue"], color="#4c72b0")
    ax1.set_xticks(xc)
    ax1.set_xticklabels(q4["category_name"], rotation=25, ha="right")
    ax1.yaxis.set_major_formatter(mticker.StrMethodFormatter("${x:,.0f}"))
    ax1.set_ylabel("Product Revenue ($)")

    ax2 = ax1.twinx()
    ax2.plot(xc, q4["cumulative_share_pct"], color="#ff7f0e", marker="D", linewidth=2.2)
    ax2.axhline(80, color="red", linestyle="--", linewidth=1)
    ax2.set_ylim(0, 108)
    ax2.set_ylabel("Cumulative Revenue Share (%)")
    ax1.set_title("Category Revenue & 80/20 Pareto Cumulative Share (SQL Window SUM)")
    fig.tight_layout()
    fig.savefig(os.path.join(ASSETS_DIR, "03_top_categories_pareto.png"), bbox_inches="tight")
    plt.close(fig)

    # Chart 4: Delivery SLA vs Review Score (Q13)
    q13 = results["Q13"]
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(12.5, 4.8))
    colors = ["#2ca02c", "#ff7f0e", "#d62728"]
    ax1.bar(q13["delivery_bucket"], q13["avg_review_score"], color=colors[:len(q13)])
    ax1.set_ylim(0, 5.2)
    ax1.set_title("Average Review Score by Delivery SLA")
    ax1.set_ylabel("Avg Review Score (1-5)")
    for i, v in enumerate(q13["avg_review_score"]):
        ax1.text(i, v + 0.1, f"{v:.2f}", ha="center", fontweight="bold")

    ax2.bar(q13["delivery_bucket"], q13["low_rating_pct"], color=colors[:len(q13)])
    ax2.set_title("1-2 Star Review Rate (%) by Delivery SLA")
    ax2.set_ylabel("Low Rating Rate (%)")
    for i, v in enumerate(q13["low_rating_pct"]):
        ax2.text(i, v + 1.0, f"{v:.1f}%", ha="center", fontweight="bold")
    fig.tight_layout()
    fig.savefig(os.path.join(ASSETS_DIR, "04_delivery_delay_vs_review.png"), bbox_inches="tight")
    plt.close(fig)


if __name__ == "__main__":
    main()
