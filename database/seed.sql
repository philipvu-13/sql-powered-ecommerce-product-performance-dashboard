BEGIN;

CREATE TEMP TABLE staging_orders (
  order_id TEXT,
  order_date TEXT,
  product_id TEXT,
  product_name TEXT,
  category TEXT,
  quantity TEXT,
  unit_price TEXT,
  cost_of_goods TEXT,
  refunded TEXT
);

-- Usage:
-- 1) docker compose cp orders.csv db:/tmp/orders.csv
-- 2) Get-Content database/schema.sql | docker compose exec -T db psql -U postgres -d shopify_db
-- 3) Get-Content database/seed.sql   | docker compose exec -T db psql -U postgres -d shopify_db
COPY staging_orders FROM '/tmp/orders.csv' WITH (FORMAT csv, HEADER true);

TRUNCATE TABLE orders;

INSERT INTO orders (
  order_id,
  order_date,
  product_id,
  product_name,
  category,
  quantity,
  unit_price,
  cost_of_goods,
  refunded
)
SELECT
  order_id,
  order_date::DATE,
  product_id,
  product_name,
  category,
  quantity::INTEGER,
  unit_price::NUMERIC(10, 2),
  cost_of_goods::NUMERIC(10, 2),
  CASE
    WHEN LOWER(refunded) IN ('yes', 'y', 'true', 't', '1') THEN TRUE
    WHEN LOWER(refunded) IN ('no', 'n', 'false', 'f', '0') THEN FALSE
    ELSE NULL
  END AS refunded
FROM staging_orders;

COMMIT;
