-- Adopt the already-imported customer population CSV raw table into the
-- canonical surveillance schema.
--
-- This is an initial migration script. Future refreshes should use
-- 02_refresh_surveillance_canonical.sql after the raw table is already present.

BEGIN;

CREATE SCHEMA IF NOT EXISTS surveillance;
CREATE SCHEMA IF NOT EXISTS surveillance_audit;

COMMENT ON SCHEMA surveillance IS
  'Canonical malaria surveillance BI-facing analytical surfaces.';

COMMENT ON SCHEMA surveillance_audit IS
  'Surveillance source-normalized, denominator, patch, and QA rebuild tables.';

CREATE TABLE IF NOT EXISTS surveillance_audit.population_villages_2026_raw (
  raw_row_id bigint PRIMARY KEY,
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

TRUNCATE TABLE surveillance_audit.population_villages_2026_raw;

INSERT INTO surveillance_audit.population_villages_2026_raw
SELECT
  raw_row_id,
  source_file,
  source_file_sha256,
  imported_at,
  objectid,
  shape,
  gov_c,
  gov_da,
  district_c,
  district_da,
  subdistrict_c,
  subdistrict_da,
  village_c,
  subvillage_c,
  city_da,
  hai_da,
  hara_da,
  urb_rur_c,
  urb_rur_da,
  no_male,
  no_fem,
  no_houses,
  no_fam,
  village_da,
  subvilage_da,
  t_m_f,
  ppc_code,
  city_c,
  hai_c,
  hara_c,
  settlement_type,
  ppd,
  id_code,
  pop_2020,
  grwoth_rate,
  pop_2021,
  pop_2022,
  pop_2023,
  pop_2024,
  pop_2025,
  pop_2026
FROM gis.population_villages_2026_raw;

COMMENT ON TABLE surveillance_audit.population_villages_2026_raw IS
  'Raw import of customer Population_village_2026.csv. Values intentionally text; validate and curate before analytics use.';

CREATE INDEX IF NOT EXISTS population_villages_2026_raw_ppc_norm_idx
  ON surveillance_audit.population_villages_2026_raw ((NULLIF(trim(ppc_code), '')));

CREATE INDEX IF NOT EXISTS population_villages_2026_raw_id_norm_idx
  ON surveillance_audit.population_villages_2026_raw ((NULLIF(trim(id_code), '')));

CREATE TABLE IF NOT EXISTS surveillance_audit.population_village_year_patch (
  patch_id bigserial PRIMARY KEY,
  ppc_code text NOT NULL,
  year integer NOT NULL,
  patched_population_value numeric NOT NULL,
  patch_reason text NOT NULL,
  approved_by text,
  approved_at timestamptz,
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (year BETWEEN 1900 AND 2100),
  CHECK (patched_population_value > 0)
);

INSERT INTO surveillance_audit.population_village_year_patch (
  patch_id,
  ppc_code,
  year,
  patched_population_value,
  patch_reason,
  approved_by,
  approved_at,
  active,
  created_at
)
SELECT
  patch_id,
  ppc_code,
  year,
  patched_population_value,
  patch_reason,
  approved_by,
  approved_at,
  active,
  created_at
FROM analytics.population_village_year_patch
ON CONFLICT (patch_id) DO NOTHING;

SELECT setval(
  pg_get_serial_sequence('surveillance_audit.population_village_year_patch', 'patch_id'),
  COALESCE((SELECT max(patch_id) FROM surveillance_audit.population_village_year_patch), 1),
  (SELECT count(*) > 0 FROM surveillance_audit.population_village_year_patch)
);

CREATE INDEX IF NOT EXISTS population_village_year_patch_active_idx
  ON surveillance_audit.population_village_year_patch (ppc_code, year, active, created_at DESC);

COMMIT;
