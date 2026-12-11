-- Stock Book: schema update for Neon (PostgreSQL)
-- Run once in: Neon console > SQL Editor > paste > Run.
-- Safe to run again. It never deletes or changes your data.
--
-- Part 1 makes sure the table the app uses exists.
-- Part 2 adds read-only report views so you can see your items, stock,
-- entries and party totals with simple SELECT queries in Neon.
-- The app does not need these views to work.

BEGIN;

-- Part 1: main table (same as schema.sql)
CREATE TABLE IF NOT EXISTS docs (
  id         TEXT        PRIMARY KEY,
  data       JSONB       NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Part 2: report views
-- All items. low_below is 50 when an item has no custom limit.
CREATE OR REPLACE VIEW stock_products AS
SELECT
  p->>'pid'  AS pid,
  p->>'name' AS name,
  NULLIF(p->>'note', '') AS note,
  COALESCE((p->>'buy')::numeric, 0)  AS buy_rate,
  COALESCE((p->>'sell')::numeric, 0) AS sell_rate,
  COALESCE(NULLIF((p->>'min')::numeric, 0), 50) AS low_below
FROM docs, jsonb_array_elements(data->'p') AS p
WHERE docs.id = 'stock/main';

-- Every stock in / stock out entry.
CREATE OR REPLACE VIEW stock_entries AS
SELECT
  e->>'id' AS entry_id,
  CASE WHEN e->>'date' ~ '^\d{4}-\d{2}-\d{2}$' THEN (e->>'date')::date END AS entry_date,
  e->>'pid'  AS pid,
  e->>'type' AS entry_type,
  COALESCE((e->>'qty')::numeric, 0) AS qty,
  NULLIF(e->>'party', '') AS party,
  NULLIF(e->>'note', '')  AS note
FROM docs, jsonb_array_elements(data->'list') AS e
WHERE docs.id LIKE 'tx/%';

-- Current stock of every item, with a status.
CREATE OR REPLACE VIEW stock_levels AS
SELECT
  p.pid,
  p.name,
  COALESCE(SUM(CASE e.entry_type WHEN 'in' THEN e.qty WHEN 'out' THEN -e.qty END), 0) AS in_stock,
  p.low_below,
  CASE
    WHEN COALESCE(SUM(CASE e.entry_type WHEN 'in' THEN e.qty WHEN 'out' THEN -e.qty END), 0) < 0 THEN 'below zero'
    WHEN COALESCE(SUM(CASE e.entry_type WHEN 'in' THEN e.qty WHEN 'out' THEN -e.qty END), 0) = 0 THEN 'empty'
    WHEN COALESCE(SUM(CASE e.entry_type WHEN 'in' THEN e.qty WHEN 'out' THEN -e.qty END), 0) < p.low_below THEN 'low'
    ELSE 'ok'
  END AS status
FROM stock_products p
LEFT JOIN stock_entries e ON e.pid = p.pid
GROUP BY p.pid, p.name, p.low_below;

-- Stock out per party per month.
CREATE OR REPLACE VIEW stock_out_by_party AS
SELECT
  date_trunc('month', entry_date)::date AS month,
  COALESCE(party, 'No party') AS party,
  SUM(qty) AS total_out
FROM stock_entries
WHERE entry_type = 'out'
GROUP BY 1, 2;

COMMIT;

-- Try these after running the update (remove the leading -- to run):
-- SELECT * FROM stock_levels ORDER BY in_stock;
-- SELECT * FROM stock_levels WHERE status <> 'ok';
-- SELECT * FROM stock_out_by_party ORDER BY month DESC, total_out DESC;
-- SELECT * FROM stock_entries ORDER BY entry_date DESC LIMIT 50;
