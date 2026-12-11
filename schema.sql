-- Stock Book database schema for Neon (PostgreSQL)
-- Run this once in: Neon console > SQL Editor > paste > Run.
-- It is safe to run again: nothing is deleted or changed if the table exists.

CREATE TABLE IF NOT EXISTS docs (
  id         TEXT        PRIMARY KEY,
  data       JSONB       NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- What the app stores here:
--   id 'stock/main'     -> all items (products) and the last backup time
--   id 'tx/YYYY-MM'     -> all stock in / stock out entries of that month

-- Optional check after using the app (shows one row per saved document):
-- SELECT id, updated_at FROM docs ORDER BY id;
