from datetime import datetime, timedelta
import random

import pandas as pd


def generate_orders(num_orders: int = 500, output_file: str = "orders.csv") -> None:
    products = [
        {
            "product_id": "P001",
            "product_name": "Aurora Hoodie",
            "category": "Apparel",
            "unit_price": 59.99,
            "cost_of_goods": 24.00,
        },
        {
            "product_id": "P002",
            "product_name": "Summit Water Bottle",
            "category": "Accessories",
            "unit_price": 19.99,
            "cost_of_goods": 7.50,
        },
        {
            "product_id": "P003",
            "product_name": "Trail Running Shoes",
            "category": "Footwear",
            "unit_price": 119.00,
            "cost_of_goods": 58.00,
        },
        {
            "product_id": "P004",
            "product_name": "Core Yoga Mat",
            "category": "Fitness",
            "unit_price": 39.50,
            "cost_of_goods": 16.25,
        },
        {
            "product_id": "P005",
            "product_name": "Everyday Backpack",
            "category": "Bags",
            "unit_price": 74.00,
            "cost_of_goods": 31.00,
        },
        {
            "product_id": "P006",
            "product_name": "Wave Bluetooth Earbuds",
            "category": "Electronics",
            "unit_price": 89.00,
            "cost_of_goods": 42.00,
        },
        {
            "product_id": "P007",
            "product_name": "Lite Running Cap",
            "category": "Accessories",
            "unit_price": 25.00,
            "cost_of_goods": 21.25,
        },
        {
            "product_id": "P008",
            "product_name": "Flex Training Socks",
            "category": "Apparel",
            "unit_price": 18.00,
            "cost_of_goods": 14.80,
        },
        {
            "product_id": "P009",
            "product_name": "Commuter Laptop Sleeve",
            "category": "Bags",
            "unit_price": 34.00,
            "cost_of_goods": 28.20,
        },
        {
            "product_id": "P010",
            "product_name": "Recovery Foam Roller Pro",
            "category": "Fitness",
            "unit_price": 79.00,
            "cost_of_goods": 37.00,
        },
        {
            "product_id": "P011",
            "product_name": "Titanium Camp Mug",
            "category": "Accessories",
            "unit_price": 49.00,
            "cost_of_goods": 22.00,
        },
    ]
    product_weights = [22, 20, 16, 12, 14, 10, 10, 9, 8, 0.25, 0.2]

    rows = []
    today = datetime.today()

    for i in range(1, num_orders + 1):
        product = random.choices(products, weights=product_weights, k=1)[0]
        quantity = random.randint(1, 5)
        order_date = today - timedelta(days=random.randint(0, 90))
        refunded = "yes" if random.random() < 0.12 else "no"

        rows.append(
            {
                "order_id": f"O{i:04d}",
                "order_date": order_date.strftime("%Y-%m-%d"),
                "product_id": product["product_id"],
                "product_name": product["product_name"],
                "category": product["category"],
                "quantity": quantity,
                "unit_price": product["unit_price"],
                "cost_of_goods": product["cost_of_goods"],
                "refunded": refunded,
            }
        )

    pd.DataFrame(rows).to_csv(output_file, index=False)
    print(f"✅ Generated {len(rows)} orders → saved to {output_file}")


if __name__ == "__main__":
    generate_orders()
