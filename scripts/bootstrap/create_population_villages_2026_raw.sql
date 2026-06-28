-- Raw landing table for customer-provided Population_village_2026.csv.
-- Keep source values as text so malformed rows (#VALUE!, blanks, sentinels)
-- are preserved for validation instead of being rejected during import.

BEGIN;

CREATE TABLE IF NOT EXISTS gis.population_villages_2026_raw (
  raw_row_id bigserial PRIMARY KEY,
  source_file text NOT NULL DEFAULT 'Population_village_2026.csv',
  source_file_sha256 text NOT NULL DEFAULT '8445cdcafaed07477866e5b11093b9c7d353b2f66f67e24497a41e80ee1340fe',
  imported_at timestamptz NOT NULL DEFAULT now(),
  objectid text,
  shape text,
  gov_c text,
  gov_da text,
  district_c text,
  district_da text,
  subdistrict_c text,
  subdistrict_da text,
  village_c text,
  subvillage_c text,
  city_da text,
  hai_da text,
  hara_da text,
  urb_rur_c text,
  urb_rur_da text,
  no_male text,
  no_fem text,
  no_houses text,
  no_fam text,
  village_da text,
  subvilage_da text,
  t_m_f text,
  ppc_code text,
  city_c text,
  hai_c text,
  hara_c text,
  settlement_type text,
  ppd text,
  id_code text,
  pop_2020 text,
  grwoth_rate text,
  pop_2021 text,
  pop_2022 text,
  pop_2023 text,
  pop_2024 text,
  pop_2025 text,
  pop_2026 text
);

TRUNCATE TABLE gis.population_villages_2026_raw RESTART IDENTITY;

COMMENT ON TABLE gis.population_villages_2026_raw IS
  'Raw import of customer Population_village_2026.csv. Values intentionally text; validate and curate before analytics use.';

CREATE INDEX IF NOT EXISTS population_villages_2026_raw_ppc_norm_idx
  ON gis.population_villages_2026_raw ((NULLIF(trim(ppc_code), '')));

CREATE INDEX IF NOT EXISTS population_villages_2026_raw_id_norm_idx
  ON gis.population_villages_2026_raw ((NULLIF(trim(id_code), '')));

COMMIT;
