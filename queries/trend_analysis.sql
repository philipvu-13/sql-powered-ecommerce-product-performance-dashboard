-- Phase 3 trend layer.
-- Compares the latest 30-day window against the prior 30-day window,
-- then combines momentum and margin into a final recommendation.
CREATE OR REPLACE VIEW trend_analysis AS
WITH date_bounds AS (
  SELECT
    MAX(o.order_date)::DATE AS anchor_date,
    (MAX(o.order_date)::DATE - INTERVAL '29 days')::DATE AS current_period_start,
    (MAX(o.order_date)::DATE - INTERVAL '59 days')::DATE AS prior_period_start,
    (MAX(o.order_date)::DATE - INTERVAL '30 days')::DATE AS prior_period_end
  FROM orders o
),
period_rollup AS (
  SELECT
    pm.product_id,
    SUM(o.quantity * o.unit_price) FILTER (
      WHERE o.refunded = FALSE
        AND o.order_date BETWEEN db.current_period_start AND db.anchor_date
    ) AS current_revenue,
    SUM(o.quantity * o.unit_price) FILTER (
      WHERE o.refunded = FALSE
        AND o.order_date BETWEEN db.prior_period_start AND db.prior_period_end
    ) AS prior_revenue,
    SUM(o.quantity) FILTER (
      WHERE o.refunded = FALSE
        AND o.order_date BETWEEN db.current_period_start AND db.anchor_date
    ) AS current_units,
    SUM(o.quantity) FILTER (
      WHERE o.refunded = FALSE
        AND o.order_date BETWEEN db.prior_period_start AND db.prior_period_end
    ) AS prior_units
  FROM product_metrics pm
  CROSS JOIN date_bounds db
  LEFT JOIN orders o
    ON o.product_id = pm.product_id
  GROUP BY pm.product_id
),
trend_base AS (
  SELECT
    pm.product_id,
    pm.product_name,
    pm.category,
    db.anchor_date,
    db.current_period_start,
    db.prior_period_start,
    db.prior_period_end,
    pm.gross_revenue,
    pm.total_cost,
    pm.gross_profit,
    pm.profit_margin_pct,
    pm.units_sold,
    pm.refund_rate_pct,
    COALESCE(pr.current_revenue, 0)::NUMERIC(12, 2) AS current_revenue,
    COALESCE(pr.prior_revenue, 0)::NUMERIC(12, 2) AS prior_revenue,
    COALESCE(pr.current_units, 0) AS current_units,
    COALESCE(pr.prior_units, 0) AS prior_units,
    CASE
      WHEN COALESCE(pr.prior_revenue, 0) = 0 THEN NULL
      ELSE ROUND(
        ((COALESCE(pr.current_revenue, 0) - pr.prior_revenue) / pr.prior_revenue) * 100,
        1
      )
    END AS revenue_change_pct,
    CASE
      WHEN COALESCE(pr.prior_units, 0) = 0 THEN NULL
      ELSE ROUND(
        ((COALESCE(pr.current_units, 0) - pr.prior_units)::NUMERIC / pr.prior_units) * 100,
        1
      )
    END AS unit_change_pct
  FROM product_metrics pm
  CROSS JOIN date_bounds db
  LEFT JOIN period_rollup pr
    ON pr.product_id = pm.product_id
),
classified AS (
  SELECT
    tb.*,
    CASE
      WHEN COALESCE(tb.profit_margin_pct, 0) >= 40 THEN 'high'
      WHEN COALESCE(tb.profit_margin_pct, 0) >= 20 THEN 'mid'
      ELSE 'low'
    END AS margin_class,
    CASE
      WHEN tb.revenue_change_pct IS NULL THEN 'unknown'
      WHEN tb.revenue_change_pct > 15 THEN 'growing'
      WHEN tb.revenue_change_pct < -15 THEN 'declining'
      WHEN ABS(tb.revenue_change_pct) > 5
        AND ABS(tb.revenue_change_pct) < 15
        AND COALESCE(tb.prior_units, 0) > 0
        AND tb.revenue_change_pct < 0
        AND COALESCE(tb.unit_change_pct, 0) < -10
        THEN 'declining'
      ELSE 'stable'
    END AS trend_class
  FROM trend_base tb
),
recommended AS (
  SELECT
    c.*,
    CASE
      WHEN c.margin_class = 'high' AND c.trend_class = 'growing' THEN 'SCALE NOW'
      WHEN c.margin_class = 'high' AND c.trend_class = 'stable' THEN 'SCALE'
      WHEN c.trend_class = 'growing' AND c.margin_class IN ('low', 'mid') THEN 'INVESTIGATE'
      WHEN c.margin_class = 'low' AND c.trend_class IN ('declining', 'stable') THEN 'CUT'
      ELSE 'MONITOR'
    END AS final_label,
    (COALESCE(c.profit_margin_pct, 0) >= 40 AND COALESCE(c.current_units, 0) < 10) AS hidden_gem
  FROM classified c
)
SELECT
  r.product_id,
  r.product_name,
  r.category,
  r.anchor_date,
  r.current_period_start,
  r.prior_period_start,
  r.prior_period_end,
  r.gross_revenue,
  r.total_cost,
  r.gross_profit,
  r.profit_margin_pct,
  r.margin_class,
  r.units_sold,
  r.refund_rate_pct,
  r.current_revenue,
  r.prior_revenue,
  r.current_units,
  r.prior_units,
  r.revenue_change_pct,
  r.unit_change_pct,
  r.trend_class,
  r.final_label,
  r.hidden_gem,
  CASE
    WHEN r.revenue_change_pct IS NULL
      THEN CONCAT(
        r.product_name,
        ' has insufficient prior-period revenue data and a ',
        COALESCE(r.profit_margin_pct, 0),
        '% margin - ',
        r.final_label,
        '.'
      )
    WHEN r.trend_class = 'growing'
      THEN CONCAT(
        r.product_name,
        ' grew ',
        r.revenue_change_pct,
        '% in revenue over the last 30 days and has a ',
        COALESCE(r.profit_margin_pct, 0),
        '% margin - ',
        r.final_label,
        CASE WHEN r.hidden_gem THEN ' (Hidden Gem).' ELSE '.' END
      )
    WHEN r.trend_class = 'declining'
      THEN CONCAT(
        r.product_name,
        ' declined ',
        ABS(r.revenue_change_pct),
        '% in revenue over the last 30 days and has a ',
        COALESCE(r.profit_margin_pct, 0),
        '% margin - ',
        r.final_label,
        CASE WHEN r.hidden_gem THEN ' (Hidden Gem).' ELSE '.' END
      )
    ELSE CONCAT(
      r.product_name,
      ' was stable at ',
      COALESCE(r.revenue_change_pct, 0),
      '% revenue change over the last 30 days and has a ',
      COALESCE(r.profit_margin_pct, 0),
      '% margin - ',
      r.final_label,
      CASE WHEN r.hidden_gem THEN ' (Hidden Gem).' ELSE '.' END
    )
  END AS recommendation_summary
FROM recommended r
ORDER BY
  CASE r.final_label
    WHEN 'SCALE NOW' THEN 1
    WHEN 'SCALE' THEN 2
    WHEN 'INVESTIGATE' THEN 3
    WHEN 'MONITOR' THEN 4
    ELSE 5
  END,
  r.gross_profit DESC,
  r.product_id;
