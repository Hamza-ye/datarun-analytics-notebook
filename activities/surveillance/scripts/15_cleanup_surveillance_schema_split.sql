-- Keep the BI-facing surveillance schema clean after a successful refresh.
--
-- The active surveillance analytical surfaces live in `surveillance`.
-- Rebuild internals, denominator spine, source-normalized tables, patch tables,
-- and QA/audit tables live in `surveillance_audit`.
--
-- District-period, district-year, and district EPI hard tables are paused /
-- demoted. Keep district aggregation in reviewed BI virtual datasets or future
-- accepted SQL surfaces, not stale hard tables.

BEGIN;

CREATE SCHEMA IF NOT EXISTS surveillance;
CREATE SCHEMA IF NOT EXISTS surveillance_audit;

DROP TABLE IF EXISTS surveillance.population_villages_2026_raw;
DROP TABLE IF EXISTS surveillance.population_village_year_patch;
DROP TABLE IF EXISTS surveillance.hf_catchment_bridge;
DROP TABLE IF EXISTS surveillance.malaria_post_facility_bridge;
DROP TABLE IF EXISTS surveillance.malaria_period_source;
DROP TABLE IF EXISTS surveillance.malaria_post_unmatched_rows;
DROP TABLE IF EXISTS surveillance.malaria_post_unmatched_district_summary;
DROP TABLE IF EXISTS surveillance.malaria_post_synthetic_facility_surface;
DROP TABLE IF EXISTS surveillance.population_village_year_base;
DROP TABLE IF EXISTS surveillance.population_village_year;
DROP TABLE IF EXISTS surveillance.population_ppc_hf_year;
DROP TABLE IF EXISTS surveillance.population_hf_year;
DROP TABLE IF EXISTS surveillance.population_district_year;
DROP TABLE IF EXISTS surveillance.malaria_hf_period_semantic_fact;
DROP TABLE IF EXISTS surveillance.malaria_district_period_fact;
DROP TABLE IF EXISTS surveillance.malaria_district_year_fact;
DROP TABLE IF EXISTS surveillance.malaria_epi_district_period;
DROP TABLE IF EXISTS surveillance.malaria_epi_district_year;

COMMIT;
