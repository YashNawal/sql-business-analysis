# SQL Business Analysis — E-Commerce Revenue, Retention & Operations

## Problem Statement
Growing e-commerce marketplaces need SQL-driven visibility into revenue momentum, customer retention, churn risk, and fulfillment bottlenecks. This project answers **18 core business questions** using pure SQL (CTEs, Window Functions, Cohort Analysis, and Pareto Ranking) on a 6-table relational e-commerce database.

## Dataset Source
- **Database**: [`data/ecommerce_olist.db`](data/ecommerce_olist.db) (SQLite) + CSV exports in `data/`
- **Tables**: `customers` (2,200), `orders` (6,500), `order_items`, `products` (180 across 8 categories), `payments`, `reviews`
- **Schema**: Modeled after the Olist Brazilian E-Commerce relational dataset (2023–2025), generated via [`data/generate_ecommerce_db.py`](data/generate_ecommerce_db.py).

## Tools Used
- **SQL (SQLite)**: CTEs (`WITH`), Window Functions (`LAG()`, `LEAD()`, `ROW_NUMBER()`, `DENSE_RANK()`, `SUM() OVER()`), Date Arithmetic (`julianday`, `strftime`), Cohort Grouping
- **Python**: `sqlite3`, `pandas`, `matplotlib`, `seaborn` (for query execution and chart rendering)

## Key Insights (18 SQL Questions)

### 1. Revenue Scale & Month-over-Month Growth (`LAG()`)
- **Total Delivered Orders**: **6,031** across **1,657** active customers
- **Total Revenue**: **$2,310,164.94** | **Average Order Value (AOV)**: **$383.05**
- Using `LAG()` in [`sql/01_revenue_and_trends.sql`](sql/01_revenue_and_trends.sql), monthly revenue scales steadily from 2023 into 2024–2025, with 2024 Q4 reaching **$260,728.71** (+372.41% YoY).

![Monthly Revenue and MoM Growth](assets/01_monthly_revenue_mom_growth.png)

### 2. Cohort Retention & Churn Risk (`LEAD()`, `ROW_NUMBER()`)
- **Active Customers (<=90 days)**: **669** (**40.37%**)
- **At-Risk (91–180 days)**: **364** (**21.97%**)
- **Churned (>180 days)**: **624** (**37.66%**)
- Quarterly cohort retention heatmaps highlight where repeat engagement drops off after Q+1, guiding win-back campaigns.

![Cohort Retention Heatmap](assets/02_cohort_retention_heatmap.png)

### 3. Category 80/20 Pareto Contribution (`SUM() OVER()`)
- **Top 5 Categories** (`electronics` 26.04%, `computers_accessories` 16.58%, `furniture_decor` 14.80%, `sports_leisure` 13.20%, `watches_gifts` 10.69%) generate **81.32%** of total product revenue.
- Meanwhile, `housewares` carries the highest freight-to-price ratio (**20.88%** vs **4.41%** for `electronics`).

![Category Pareto Chart](assets/03_top_categories_pareto.png)

### 4. Delivery SLA Impact on Customer Reviews
- **On-Time / Early** deliveries (4,552 orders) average **4.42 / 5.0** stars with only **5.78%** low ratings (1–2 stars).
- **Slight Delay (1–3 days)** drops average rating to **3.53** (**21.97%** low ratings).
- **Late (>3 days)** collapses satisfaction to **2.25 / 5.0** with **64.06%** 1–2 star reviews.

![Delivery Delay vs Review Score](assets/04_delivery_delay_vs_review.png)

## Folder Structure
```text
sql-business-analysis/
├── assets/                          # 4 SQL-backed insight charts
├── data/
│   ├── generate_ecommerce_db.py     # Relational SQLite & CSV generator
│   ├── ecommerce_olist.db           # SQLite database
│   └── *.csv                        # 6 normalized CSV tables
├── notebooks/
│   └── run_sql_analysis.py          # Executes all 18 SQL queries & builds charts
├── sql/
│   ├── 01_revenue_and_trends.sql    # Q1–Q6: Revenue, MoM/YoY, Pareto, Top-N
│   ├── 02_customer_retention_churn.sql # Q7–Q12: LTV, Cohorts, Churn, LEAD/ROW_NUMBER
│   └── 03_operations_and_payments.sql  # Q13–Q18: Delivery SLA, States, Payments
└── README.md
```

## How to Run
```bash
# 1. Generate SQLite database & CSV tables
python data/generate_ecommerce_db.py

# 2. Execute all 18 SQL queries and regenerate insight charts
python notebooks/run_sql_analysis.py
```
