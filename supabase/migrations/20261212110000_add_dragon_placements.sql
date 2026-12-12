-- Per-dragon placement (position + size) inside the habitat.
--
-- Shape: { "<dragonId>": { "x": 0..1, "y": 0..1, "scale": 0.5..1.6 } }
-- x/y are the dragon's center normalized to the habitat size so the layout
-- restores correctly on any screen. A missing key means "default placement"
-- (centered, scale 1).
--
-- Additive and idempotent. Existing RLS policies and the table-level
-- SELECT/UPDATE grants on public."Users" already cover new columns.

ALTER TABLE public."Users"
  ADD COLUMN IF NOT EXISTS dragon_placements jsonb NOT NULL DEFAULT '{}'::jsonb;
