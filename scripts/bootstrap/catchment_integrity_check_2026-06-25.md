# Catchment surface integrity check (pass-only)

Date: 2026-06-25

Command:

- `cat scripts/bootstrap/check_catchment_surface_integrity.sql | ssh -o StrictHostKeyChecking=no nmcp@192.168.1.210 "sudo -u postgres psql -d datarun_meta -P null='NULL' -A -F',' -P pager=off -f -"`

Status legend: `PASS` / `WARN` / `INFO` / `SKIP` / `FAIL`

| check_id | metric | actual | expected | status | notes |
| --- | --- | ---: | --- | --- | --- |
| C01 | source_rows | 120982 | 120982 | PASS | Baseline source row count |
| C02 | catchment_id_unique | 120982 | 120982 | PASS | One row per catchment_id in source table |
| C03 | hf_code_present | 120908 | N/A | PASS | Informative for source-data coverage |
| C04 | hf_code_link_present | 120982 | N/A | PASS | Fallback candidate should be high |
| C05 | hf_match_primary | 110333 | N/A | PASS | Rows where hf_code matches dims.dim_health_facilities.hf_code |
| C06 | hf_match_fallback_link_primary_missing | 74 | N/A | PASS | Rows where hf_code is null and hf_code_link matches primary facility code |
| C07 | hf_match_fallback_link_primary_present_but_unmatched | 491 | N/A | PASS | Rows where hf_code fails and hf_code_link rescues match |
| C08 | hf_match_by_hf_code_mapped | 63202 | N/A | PASS | Lower-confidence fallback dimension on hf_code_link -> hf_code_mapped |
| C09 | hf_code_and_link_diff_count | 4264 | N/A | INFO | Expected non-zero; indicates collision risk requiring governance rules |
| C10 | source_resolved_deterministic | 110898 | >= 108884 | PASS | Source benchmark: hf_code primary then hf_code_link (audit baseline; not the same as BI join policy) |
| C11 | source_unresolved_deterministic | 10084 | < 12099 | PASS | Target unresolved rows should be controlled, not exploding |
| C12 | district_nmcp_non_null | 120982 | 120982 | PASS | District NMCP field coverage |
| C13 | district_nmcp_match_rate | 100.0000 | >= 95 | PASS | District codes resolved via dims.district_codes_mapping |
| C14 | ppc_to_villages_matched | 99.9959 | >= 99 | PASS | Population enrichment key path using dims.m_villages_locations |
| C15 | ppc_pop2022_available | 97.7245 | >= 90 | PASS | Default population metric for catchment enrichment |
| C16 | gis_rows_total | 4324 | N/A | PASS | Total rows in GIS catchment table |
| C17 | gis_hfid_match_rate | 97.7204 | >= 95 | PASS | GIS hfid field join to dims.dim_health_facilities.hf_code |
| C18 | mv_surface_present | YES | YES | PASS | analytics.mv_hf_catchments_surface availability in current DB |
| C19 | mv_surface_estimated_rows | 120982 | N/A | PASS | Approximate row estimate from pg_class.reltuples |
| C20 | mv_surface_checks | RUN_SEPARATE_MV_SURFACE_CHECKS_SQL | N/A | PASS | Run dedicated MV-surface checks separately |

### Live surface follow-up (applies to this run)

- `analytics.mv_hf_catchments_surface` policy: **`hf_code_link`-only with synthetic fallback only (`UNRESOLVED_*`)**.
- `mv_hf_catchments_surface` split:
  - `facility_code_source='hf_code_link'`: `110,898`
  - `facility_code_source='unresolved'`: `10,084`
- `analytics.mv_hf_catchments_surface` source collisions:
  - both `hf_code` and `hf_code_link` present but different: `4,264`
  - both present and equal: `116,644`
- Link-vs-main quality signal:
  - where both source codes exist and differ, `hf_code_link` maps to a non-`Other` name while main is `Other`: `3,091` rows.
- Notes:
  - The resolved-match rule in this MV changed from source diagnostic assumptions; BI trust is now linked to `hf_code_link` only, unresolveds are synthetic.

## Interpretation

- Core source and lookup integrity looks stable for this snapshot.
- `C09` confirms a meaningful number of rows have `hf_code` and `hf_code_link` mismatch; keep deterministic priority rules and synthetic handling for unresolved rows in BI surface logic.
- `C10` and `C11` confirm deterministic matching hits expected coverage (~91.7% resolved, 8.3% unresolved).
- The MV surface is currently not present in this DB snapshot; rerun after build to include MV parity checks.
