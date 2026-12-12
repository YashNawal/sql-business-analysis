"""Generate a normalized Olist-style E-Commerce SQLite database & CSVs."""
from __future__ import annotations

import os
import sqlite3
from datetime import datetime, timedelta
import numpy as np
import pandas as pd


def generate_db(base_dir: str, seed: int = 101) -> None:
    rng = np.random.default_rng(seed)
    data_dir = os.path.join(base_dir, "data")
    os.makedirs(data_dir, exist_ok=True)

    states = ["SP", "RJ", "MG", "RS", "PR", "BA", "SC", "GO"]
    state_w = [0.38, 0.16, 0.14, 0.08, 0.07, 0.06, 0.06, 0.05]

    # 1. Customers (2,200 unique customers)
    n_cust = 2200
    customers = pd.DataFrame({
        "customer_id": [f"CUST-{10000 + i}" for i in range(n_cust)],
        "customer_name": [f"Customer_{i:04d}" for i in range(n_cust)],
        "customer_state": rng.choice(states, size=n_cust, p=state_w),
        "signup_date": [
            (datetime(2023, 1, 1) + timedelta(days=int(rng.integers(0, 900)))).strftime("%Y-%m-%d")
            for _ in range(n_cust)
        ],
    })

    # 2. Products (180 products across 8 categories)
    categories = {
        "electronics": (120, 950),
        "health_beauty": (25, 220),
        "bed_bath_table": (35, 280),
        "sports_leisure": (45, 420),
        "computers_accessories": (60, 680),
        "furniture_decor": (80, 550),
        "watches_gifts": (75, 490),
        "housewares": (20, 190),
    }
    prod_rows = []
    cat_list = list(categories.keys())
    for i in range(180):
        cat = cat_list[i % len(cat_list)]
        lo, hi = categories[cat]
        prod_rows.append({
            "product_id": f"PROD-{2000 + i}",
            "category_name": cat,
            "unit_price": round(float(rng.uniform(lo, hi)), 2),
        })
    products = pd.DataFrame(prod_rows)

    # 3. Orders (6,500 orders from 2023-01-01 to 2025-11-30)
    # Power-law repeat behavior: ~35% of customers place multiple orders
    cust_weights = rng.pareto(1.8, size=n_cust) + 0.3
    cust_weights /= cust_weights.sum()

    n_orders = 6500
    order_rows = []
    item_rows = []
    payment_rows = []
    review_rows = []

    pay_types = ["credit_card", "boleto", "voucher", "debit_card"]
    pay_w = [0.68, 0.18, 0.08, 0.06]
    end_dt = datetime(2025, 11, 30)

    for i in range(n_orders):
        oid = f"ORD-{50000 + i}"
        cid = rng.choice(customers["customer_id"], p=cust_weights)
        signup_dt = datetime.strptime(customers.loc[customers["customer_id"] == cid, "signup_date"].iloc[0], "%Y-%m-%d")
        max_days = max(1, (end_dt - signup_dt).days)
        order_dt = signup_dt + timedelta(days=int(rng.integers(0, max_days)))
        # Slight growth trend over time
        if order_dt.year == 2023 and rng.random() < 0.25:
            order_dt = order_dt + timedelta(days=365)
        if order_dt > end_dt:
            order_dt = end_dt - timedelta(days=int(rng.integers(0, 60)))

        status = rng.choice(["delivered", "shipped", "canceled"], p=[0.93, 0.04, 0.03])
        est_days = int(rng.integers(6, 14))
        est_delivery = order_dt + timedelta(days=est_days)
        actual_days = est_days + int(rng.choice([-3, -2, -1, 0, 1, 3, 7, 12], p=[0.18, 0.22, 0.20, 0.15, 0.10, 0.07, 0.05, 0.03]))
        actual_days = max(2, actual_days)
        delivered_dt = (order_dt + timedelta(days=actual_days)).strftime("%Y-%m-%d") if status == "delivered" else None

        order_rows.append({
            "order_id": oid,
            "customer_id": cid,
            "order_status": status,
            "order_purchase_date": order_dt.strftime("%Y-%m-%d"),
            "estimated_delivery_date": est_delivery.strftime("%Y-%m-%d"),
            "delivered_date": delivered_dt,
        })

        n_items = int(rng.choice([1, 2, 3], p=[0.74, 0.20, 0.06]))
        chosen_prods = products.sample(n=n_items, random_state=int(rng.integers(0, 100000)))
        order_total = 0.0
        for item_seq, (_, p) in enumerate(chosen_prods.iterrows(), start=1):
            freight = round(float(rng.uniform(10, 38)), 2)
            price = float(p["unit_price"])
            order_total += price + freight
            item_rows.append({
                "order_id": oid,
                "order_item_seq": item_seq,
                "product_id": p["product_id"],
                "price": price,
                "freight_value": freight,
            })

        ptype = rng.choice(pay_types, p=pay_w)
        installments = int(rng.choice([1, 2, 3, 6, 10], p=[0.45, 0.20, 0.15, 0.12, 0.08])) if ptype == "credit_card" else 1
        payment_rows.append({
            "order_id": oid,
            "payment_type": ptype,
            "payment_installments": installments,
            "payment_value": round(order_total, 2),
        })

        if status == "delivered":
            delay = actual_days - est_days
            if delay <= 0:
                score = int(rng.choice([5, 4, 3, 2, 1], p=[0.62, 0.24, 0.08, 0.04, 0.02]))
            elif delay <= 3:
                score = int(rng.choice([5, 4, 3, 2, 1], p=[0.28, 0.30, 0.22, 0.12, 0.08]))
            else:
                score = int(rng.choice([5, 4, 3, 2, 1], p=[0.08, 0.12, 0.20, 0.28, 0.32]))
            review_rows.append({
                "order_id": oid,
                "review_score": score,
            })

    orders = pd.DataFrame(order_rows)
    order_items = pd.DataFrame(item_rows)
    payments = pd.DataFrame(payment_rows)
    reviews = pd.DataFrame(review_rows)

    customers.to_csv(os.path.join(data_dir, "customers.csv"), index=False)
    products.to_csv(os.path.join(data_dir, "products.csv"), index=False)
    orders.to_csv(os.path.join(data_dir, "orders.csv"), index=False)
    order_items.to_csv(os.path.join(data_dir, "order_items.csv"), index=False)
    payments.to_csv(os.path.join(data_dir, "payments.csv"), index=False)
    reviews.to_csv(os.path.join(data_dir, "reviews.csv"), index=False)

    db_path = os.path.join(data_dir, "ecommerce_olist.db")
    if os.path.exists(db_path):
        os.remove(db_path)
    with sqlite3.connect(db_path) as conn:
        customers.to_sql("customers", conn, index=False)
        products.to_sql("products", conn, index=False)
        orders.to_sql("orders", conn, index=False)
        order_items.to_sql("order_items", conn, index=False)
        payments.to_sql("payments", conn, index=False)
        reviews.to_sql("reviews", conn, index=False)
    print(f"Created SQLite DB at {db_path} ({len(orders)} orders, {len(customers)} customers)")


if __name__ == "__main__":
    base = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    generate_db(base)
