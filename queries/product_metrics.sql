-- This report gives one summary row per product.
-- It shows money made, cost, profit, margin, how many units sold,
-- and refund rate for each product.
CREATE OR REPLACE VIEW product_metrics AS
WITH product_rollup AS (
  SELECT
    o.product_id,
    o.product_name,
    o.category,
    -- Revenue from completed (non-refunded) sales only.
    -- Formula: selling price x quantity, then add up per product.
    SUM(o.quantity * o.unit_price) FILTER (WHERE o.refunded = FALSE) AS gross_revenue,
    -- Cost from completed (non-refunded) sales only.
    -- Formula: item cost x quantity, then add up per product.
    SUM(o.quantity * o.cost_of_goods) FILTER (WHERE o.refunded = FALSE) AS total_cost,
    -- Total number of units sold for this product across all orders.
    SUM(o.quantity) AS units_sold,
    -- Total orders for this product (used to calculate refund rate).
    COUNT(*) AS total_orders,
    -- Number of refunded orders for this product.
    COUNT(*) FILTER (WHERE o.refunded = TRUE) AS refunded_orders
  FROM orders o
  GROUP BY o.product_id, o.product_name, o.category
),
final_metrics AS (
  SELECT
    pr.product_id,
    pr.product_name,
    pr.category,
    -- If a product has no valid non-refunded sales, show 0 instead of blank.
    COALESCE(pr.gross_revenue, 0)::NUMERIC(12, 2) AS gross_revenue,
    COALESCE(pr.total_cost, 0)::NUMERIC(12, 2) AS total_cost,
    -- Profit = revenue - cost.
    (COALESCE(pr.gross_revenue, 0) - COALESCE(pr.total_cost, 0))::NUMERIC(12, 2) AS gross_profit,
    -- Profit margin % = (profit / revenue) x 100.
    -- NULLIF avoids division by zero when revenue is 0.
    ROUND(
      (
        (COALESCE(pr.gross_revenue, 0) - COALESCE(pr.total_cost, 0))
        / NULLIF(COALESCE(pr.gross_revenue, 0), 0)
      ) * 100,
      2
    ) AS profit_margin_pct,
    pr.units_sold,
    -- Refund rate % = refunded orders / total orders x 100.
    ROUND((pr.refunded_orders::NUMERIC / NULLIF(pr.total_orders, 0)) * 100, 2) AS refund_rate_pct
  FROM product_rollup pr
)
SELECT
  fm.product_id,
  fm.product_name,
  fm.category,
  fm.gross_revenue,
  fm.total_cost,
  fm.gross_profit,
  fm.profit_margin_pct,
  fm.units_sold,
  fm.refund_rate_pct
FROM final_metrics fm
ORDER BY fm.gross_profit DESC, fm.product_id;
