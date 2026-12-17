# Catchments Trust Surface Snapshot (2026-06-25)

Scope: `dims.hfs_catchments` -> `analytics.mv_hf_catchments_surface` -> `analytics.mv_hf_facility_surface` -> `analytics.mv_malaria_case_facts_enriched`.

Decision enforced: **`hf_code_link` only** as the facility key for catchment facility resolution.

## Baseline checks
- `analytics.mv_hf_catchments_surface` rows: `120,982`
  - `facility_code_source='hf_code_link'`: `110,898`
  - `facility_code_source='unresolved'`: `10,084`
- Source integrity (raw `hfs_catchments`):
  - `hf_code` present: `120,908`
  - `hf_code_link` present: `120,982`
  - `hf_code` and `hf_code_link` different: `4,264`
  - both equal when both present: `116,644`
- Quality signal:
  - in differing-code rows where both main/link map, main label is `Other` and link label is not `Other`: `3,091`
  - implies link code usually has less collision with generic facility names.

## Malaria fact surface impact
- `analytics.mv_malaria_case_facts_enriched`: `468,789` rows
- Current surface match (`facility_has_catchment_surface = true`): `303,506` (`64.74%`)
- Unmatched:
  - total: `165,283`
  - synthetic: `7,519`
  - non-synthetic: `157,764`
- Alternative `hf_code`-only matching on district+`hf_code` (from `dims.hfs_catchments`): `304,823` (`65.02%`)
- Match-state delta (current vs `hf_code`-only lookup):
  - only current surface: `3,383`
  - only `hf_code`-only: `4,700`
  - both: `300,123`
  - neither: `160,583`

## Districts with highest unresolved catchments
- `1522`: `1,635`
- `1514`: `1,626`
- `1508`: `1,096`
- `1521`: `1,095`
- `1510`: `911`

## Files updated by this pass
- [`provenance/hf_catchments_analytics_surface.sql`](hf_catchments_analytics_surface.sql) (policy in current DB)
- [`provenance/catchment_integrity_check_2026-06-25.md`](catchment_integrity_check_2026-06-25.md)
- [`provenance/catchment_integrity_check_2026-06-25_mv-present.md`](catchment_integrity_check_2026-06-25_mv-present.md)
- [`provenance/malaria_analytics_fact_surface_build_2026-06-25.md`](malaria_analytics_fact_surface_build_2026-06-25.md)

## Command that produced this snapshot
- `ssh -o StrictHostKeyChecking=no nmcp@192.168.1.210 "sudo -u postgres psql -d datarun_meta -f -"` with the local SQL probes stored under `/tmp/*_validation*.sql` in this session.
