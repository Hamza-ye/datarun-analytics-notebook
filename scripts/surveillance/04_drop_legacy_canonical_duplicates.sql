-- Remove duplicate canonical objects that were created during bootstrap in
-- analytics/gis after the surveillance schema has been validated.
--
-- This intentionally does not drop current upstream staging surfaces:
-- - analytics.mv_hf_catchments_surface
-- - analytics.mv_malaria_post_pre_2023_wide

BEGIN;

DROP MATERIALIZED VIEW IF EXISTS analytics.mv_malaria_hf_period_facts;
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_district_population_year;
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_hf_population_year;
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_ppc_hf_population_year;
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_population_village_year_effective;

DROP TABLE IF EXISTS analytics.population_village_year_canonical;
DROP TABLE IF EXISTS analytics.population_village_year_patch;
DROP TABLE IF EXISTS gis.population_villages_2026_raw;

COMMIT;

