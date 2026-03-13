-- This view explains the Scale / Monitor / Cut recommendation in more detail.
-- It uses the product_metrics view as input, then adds a reason, priority,
-- and suggested next action for each product.
CREATE OR REPLACE VIEW scale_cut_logic AS
WITH recommendation_base AS (
  SELECT
    pm.product_id,
    pm.product_name,
    pm.category,
    pm.gross_revenue,
    pm.total_cost,
    pm.gross_profit,
    pm.profit_margin_pct,
    pm.units_sold,
    pm.refund_rate_pct,
    CASE
      WHEN COALESCE(pm.profit_margin_pct, 0) >= 40
        AND pm.units_sold >= 20
        THEN 'Scale'
      WHEN COALESCE(pm.profit_margin_pct, 0) < 20
        OR pm.units_sold < 5
        THEN 'Cut'
      WHEN COALESCE(pm.profit_margin_pct, 0) >= 20
        AND COALESCE(pm.profit_margin_pct, 0) < 40
        THEN 'Monitor'
      ELSE 'Monitor'
    END AS recommendation
  FROM product_metrics pm
)
SELECT
  rb.product_id,
  rb.product_name,
  rb.category,
  rb.gross_revenue,
  rb.total_cost,
  rb.gross_profit,
  rb.profit_margin_pct,
  rb.units_sold,
  rb.refund_rate_pct,
  rb.recommendation,
  CASE
    WHEN rb.recommendation = 'Scale' AND rb.refund_rate_pct >= 15
      THEN 'High profit and demand, but refund rate needs attention'
    WHEN rb.recommendation = 'Scale'
      THEN 'High margin and strong sales volume'
    WHEN rb.recommendation = 'Cut' AND rb.profit_margin_pct < 20
      THEN 'Low profit margin'
    WHEN rb.recommendation = 'Cut' AND rb.units_sold < 5
      THEN 'Very low sales volume'
    WHEN rb.recommendation = 'Cut' AND rb.refund_rate_pct >= 20
      THEN 'Refund rate is too high'
    ELSE 'Mixed performance signals'
  END AS recommendation_reason,
  CASE
    WHEN rb.recommendation = 'Scale' AND rb.refund_rate_pct >= 15
      THEN 'Medium'
    WHEN rb.recommendation = 'Scale'
      THEN 'High'
    WHEN rb.recommendation = 'Cut'
      THEN 'High'
    ELSE 'Medium'
  END AS action_priority,
  CASE
    WHEN rb.recommendation = 'Scale' AND rb.refund_rate_pct >= 15
      THEN 'Increase budget carefully and review refund causes'
    WHEN rb.recommendation = 'Scale'
      THEN 'Increase inventory or marketing support'
    WHEN rb.recommendation = 'Cut' AND rb.profit_margin_pct < 20
      THEN 'Review pricing, supplier cost, or discontinue'
    WHEN rb.recommendation = 'Cut' AND rb.units_sold < 5
      THEN 'Reduce inventory and reassess demand'
    WHEN rb.recommendation = 'Cut' AND rb.refund_rate_pct >= 20
      THEN 'Investigate product quality or listing accuracy'
    ELSE 'Monitor performance before making changes'
  END AS suggested_action
FROM recommendation_base rb
ORDER BY rb.gross_profit DESC, rb.product_id;
