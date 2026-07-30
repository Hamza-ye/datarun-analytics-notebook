# Analytics Surface Context (session-safe, no re-scan)

Last updated: `2026-06-25`
Scope: only tables from `provenance/repository-bootstrap/initial-info.md` plus `analytics.mv_malaria_pre_2023_wide`.

## 1) `analytics.mv_malaria_pre_2023_wide` reality check

- Relation kind: `materialized view` in schema `analytics`
- Current rows: `183,054`
- Current columns: `102`
- Join lineage in definition:
  - `external.malaria_data_pre_2023 n`
  - `JOIN dims.district_codes_mapping dm ON dm.district_code_nmcp::text = n.district_id_nmcp::text`
  - `JOIN dims.dim_health_facilities hf ON hf.hf_code::text = n.hf_code_link::text`
  - `JOIN external.m_data_classes dc ON dc.data_class_category::text = n.class_name_short::text`
- Grouping grain in MV:
  - `n.year`
  - `n.week`
  - `dm.nmcp_unit_en`
  - `dm.district_code_nmcp`
  - `dm.gov_name_en`
  - `dm.district_name_en`
  - `hf.hf_code`
  - `hf.hf_name`
  - `hf.hf_type`
  - `hf.hf_owner`
  - `hf.hf_code_eidews`
  - `hf.hf_code_mapped`
- MV has no PK/UK constraints.

## 2) FK surface and join safety

- No foreign key constraints are defined in-schema for the scope set when restricted to `provenance/repository-bootstrap/initial-info.md` tables plus `analytics.mv_malaria_pre_2023_wide`.
- Joins in the MV are type-normalized by text casts.
- Join integrity checks (current snapshot):
  - `district_id_nmcp` joined to `district_code_nmcp`: `0` unresolved keys out of `780,471`
  - `hf_code_link` joined to `hf_code`: `0` unresolved keys out of `780,471`
  - `class_name_short` joined to `data_class_category`: `0` unresolved keys out of `780,471`
- Join key cardinality check:
  - each source join key maps to exactly 1 distinct dimension key row (no 1-to-many in these joins).
- Important issue:
  - `external.malaria_data_pre_2023` is a pre-aggregated/dirty grain and is not one row per MV group. This causes many duplicates before grouping.

## 3) Key/uniqueness matrix (session baseline)

`table | rows | unique constraint`
`analytics.mv_malaria_pre_2023_wide | 183,054 | none`
`dims.dim_calendar | 14,975 | PRIMARY KEY(date_actual)`
`dims.dim_chv_list | 200 | PRIMARY KEY(chv_code)`
`dims.dim_health_facilities | 6,809 | PRIMARY KEY(hf_id); UNIQUE(hf_code), UNIQUE(hf_code_eidews), UNIQUE(hf_code_mapped)`
`dims.district_codes_mapping | 333 | UNIQUE(org_unit_uid)`
`dims.hfs_catchments | 120,982 | PRIMARY KEY(catchment_id)`
`dims.m_villages_locations | 107,991 | PRIMARY KEY(location_ppc_code)`
`external.m_data_classes | 9 | PRIMARY KEY(data_class_id); UNIQUE(data_class_name)`
`external.malaria_data_post_2023 | 196,562 | PRIMARY KEY(disease_id), UNIQUE(disease_id), UNIQUE(year, week, hf_code)`
`external.malaria_data_pre_2023 | 780,471 | none`
`pivot.fact_chv_monthly_data_tfc | 1,154 | none`
`pivot.fact_iccm_awarness_sessions | 584 | none`
`pivot.fact_iccm_cases_register | 3,110 | none`
`pivot.fact_iccm_stock_consumption | 1,271 | none`
`pivot.fact_iccm_supervision_502 | 6,729 | none`
`pivot.fact_iccm_supporting_supervision_501 | 811 | none`
`public.activity | 59 | none`
`public.assignment | 209,031 | none`
`public.data_template | 49 | none`
`public.org_unit | 117,374 | none`
`public.team | 6,615 | none`
`public.team_managed_teams | 1,807 | none`
`junction_relations.junction_team_user | 6,709 | none`
`iccm.chv_malaria_data | 105,056 | UNIQUE(chv_code, year, month)`
`iccm.dim_chv_list | 200 | PRIMARY KEY(chv_code)`

## 4) Join key cardinality checks (raw)

`external.malaria_data_pre_2023`

- `district_id_nmcp`: rows `780,471`, distinct `328`, duplicates `780,143`
- `hf_code_link`: rows `780,471`, distinct `4,269`, duplicates `776,202`
- `class_name_short`: rows `780,471`, distinct `9`, duplicates `780,462`

`lookup/reference`

- `dims.district_codes_mapping.district_code_nmcp`: rows `336`, distinct `336`, duplicates `0`
- `dims.dim_health_facilities.hf_code`: rows `6,927`, distinct `6,927`, duplicates `0`
- `external.m_data_classes.data_class_category`: rows `9`, distinct `9`, duplicates `0`

## 5) Grain issues to carry forward

- The MV join inputs do not fail referentially, but source grain is wide (`year/week/hf/class/district` duplicates heavily).
- Directly replacing joins with FK assumptions is unsafe unless explicit constraints are created.
- Use this explicit grouped grain as the non-redundant event grain for downstream MVs:
  - `external.malaria_data_pre_2023`
  - grouped by `year`, `week`, `hf_code_link`, `class_name_short`, `district_id_nmcp`
  - then join to dims/classes.
- For a fresh session, start by reusing this file and rerun only targeted checks when needed.

## 6) Cross-table pre/post merge target (`provenance/merge_malaria_post_pre_2023.sql`)

- Target artifact: `analytics.mv_malaria_post_pre_2023_wide`
- Merge grain:
  - `year`, `week`, `hf_code` plus facility/district descriptors
  - `period_type` added to disambiguate source periods:
    - `M` for `external.malaria_data_pre_2023` rows where `year <= 2016` (`month` path)
    - `W` for `external.malaria_data_pre_2023` rows where `year >= 2017` (`week` path) and all `external.malaria_data_post_2023` rows
- Source status in this DB snapshot:
  - `external.malaria_data_pre_2023` total rows: `780,471`
  - `external.malaria_data_pre_2023` pre/post periods: `338,802` monthly rows, `441,669` weekly rows
  - `external.malaria_data_post_2023` total rows: `196,562`
  - `external.malaria_data_post_2023` rows for years 2011-2022: `0`
  - `external.malaria_data_post_2023` rows without matching `dims.dim_health_facilities` `hf_code_eidews` (using `p.hf_code -> hf.hf_code_eidews`): `7,519`
- Merge semantics in script:
  - pre: join `external.malaria_data_pre_2023` -> `dims.district_codes_mapping`, `dims.dim_health_facilities`, `external.m_data_classes` then pivot classes
  - post: strict map `external.malaria_data_post_2023` -> `dims.dim_health_facilities` by `hf_code -> hf_code_eidews`
  - unresolved post rows are assigned synthetic keys in `analytics.mv_malaria_post_pre_2023_post_facility_bridge` and still land in the merged MV (single surface) as synthetic facilities.
  - `UNION ALL` pre + post and one final `GROUP BY` for dedupe/unique output
  - post matching is intentionally strict: only `post.hf_code -> hf.hf_code_eidews`, no mapped/name/district fallback.
  - `post_facility_bridge` assigns synthetic facility keys deterministically for unmatched rows (e.g., `UNRESOLVED_<dis_code>_<hf_code>_<hf_name>`-sanitised), so merged MV remains fully populated.
- Output constraint:
  - `CREATE UNIQUE INDEX mv_malaria_post_pre_2023_wide_uniq (period_type, year, week, hf_code)`
  - unmatched surface artifacts:
    - `analytics.mv_malaria_post_pre_2023_post_unmatched_rows`
    - `analytics.mv_malaria_post_pre_2023_post_unmatched_district_summary`
  - synthetic facility artifacts:
    - `analytics.mv_malaria_post_pre_2023_post_facility_bridge`
    - `analytics.mv_malaria_post_pre_2023_post_synthetic_facility_surface`
- Build command:
  - `cat provenance/merge_malaria_post_pre_2023.sql | ssh -o StrictHostKeyChecking=no nmcp@192.168.1.210 "sudo -u postgres psql -d datarun_meta"`

## 7) How to verify `analytics.mv_malaria_pre_2023_wide` is correct (session-safe checks)

Use these checks in order.

1. Join completeness: pre `COUNT(*)` failures for `district_id_nmcp -> district_code_nmcp`, `hf_code_link -> hf_code`, `class_name_short -> data_class_category` (target all `0`); post `COUNT(*)` failures for `hf_code -> hf_code_eidews` (snapshot `7,519`).
2. Source grouping check: run `SELECT count(*) FROM (SELECT year, week, dm.nmcp_unit_en, dm.district_code_nmcp, dm.gov_name_en, dm.district_name_en, hf.hf_code, hf.hf_code_eidews, hf.hf_code_mapped, dc.data_class_id FROM external.malaria_data_pre_2023 n JOIN dims.district_codes_mapping dm ON dm.district_code_nmcp::text = n.district_id_nmcp::text JOIN dims.dim_health_facilities hf ON hf.hf_code::text = n.hf_code_link::text JOIN external.m_data_classes dc ON dc.data_class_category::text = n.class_name_short::text GROUP BY year, week, dm.nmcp_unit_en, dm.district_code_nmcp, dm.gov_name_en, dm.district_name_en, hf.hf_code, hf.hf_code_eidews, hf.hf_code_mapped, dc.data_class_id HAVING 1=1) d`; target `183,054` is the MV baseline.
3. MV uniqueness: run `SELECT count(*) FROM (SELECT year, week, hf_code FROM analytics.mv_malaria_pre_2023_wide GROUP BY year, week, hf_code HAVING count(*) > 1) d`; target `0`.
4. Full parity check: recompute the MV CTE from source joins/pivots and compare with `src EXCEPT mv` plus `mv EXCEPT src`; both should be empty.
5. Sum parity: `SELECT SUM(pos_rdt), SUM(pos_mic), SUM(probable_cases), SUM(total_addmision), SUM(total_death_of_addmision) ...` in source aggregate and MV by year, plus wide buckets (`mls5_*`, `mgt5_*`, `fls5_*`, `fgt5_*`, `tf_*`, `pf_*`), must match year by year.

## 8) Unresolved `external.malaria_data_post_2023` by facility code (strict match surface)

Primary match is strictly `hf_code -> hf_code_eidews` only (`7,519` unmatched rows at snapshot time).
No secondary/fallback matching is applied because verified code collisions are considered unsafe for analytics quality.

Surface query artifacts now are the source of truth for unresolved rows:

- `analytics.mv_malaria_post_pre_2023_post_facility_bridge` (one row per post row; includes `hf_code`/`hf_code_eidews` synthetic assignment, `is_synthetic`)
- `analytics.mv_malaria_post_pre_2023_post_unmatched_rows` (all unmatched source rows, one row each, including `dis_name`, `hf_code`, `hf_name`, full post metrics)
- `analytics.mv_malaria_post_pre_2023_post_unmatched_district_summary` (per-district row/case totals for unresolved rows)
- `analytics.mv_malaria_post_pre_2023_post_synthetic_facility_surface` (one row per synthetic facility with surface metrics/metadata)

Artifacts generated from prior explorations are kept for history only:

- [activities/surveillance/provenance/source-analysis/post_unresolved_district_summary_districtsafe.csv](/home/hamza/datarun_analytics/activities/surveillance/provenance/source-analysis/post_unresolved_district_summary_districtsafe.csv)
- [activities/surveillance/provenance/source-analysis/post_unresolved_facility_list_districtsafe.csv](/home/hamza/datarun_analytics/activities/surveillance/provenance/source-analysis/post_unresolved_facility_list_districtsafe.csv)
- [activities/surveillance/provenance/source-analysis/post_unresolved_district_summary.csv](/home/hamza/datarun_analytics/activities/surveillance/provenance/source-analysis/post_unresolved_district_summary.csv)
- [activities/surveillance/provenance/source-analysis/post_unresolved_facility_list.csv](/home/hamza/datarun_analytics/activities/surveillance/provenance/source-analysis/post_unresolved_facility_list.csv)

Suggested next curation flow:

- Keep strict `hf_code -> hf_code_eidews` forever in the production MV logic.
- Resolve unmatched rows only through governed dimension maintenance (add/repair dim entries), never via heuristic/secondary joins.
- Use `analytics.mv_malaria_post_pre_2023_post_unmatched_rows` + `..._district_summary` to manage and track outstanding misses.

## 9) Sanity run (2026-06-25) — merge integrity after script refresh

Executed `provenance/merge_malaria_post_pre_2023.sql` and ran parity checks against source tables.

- Base counts:
  - `external.malaria_data_pre_2023`: `780,471`
  - `external.malaria_data_post_2023`: `196,562`
  - `analytics.mv_malaria_post_pre_2023_wide`: `468,789`
  - `analytics.mv_malaria_post_pre_2023_wide` pre slice (`year <= 2022`): `272,227`
  - `analytics.mv_malaria_post_pre_2023_wide` post slice (`year >= 2024`): `196,562`
  - `analytics.mv_malaria_post_pre_2023_post_facility_bridge`: `196,562`
  - `analytics.mv_malaria_post_pre_2023_post_facility_bridge` distinct `disease_id`: `196,562`
  - `analytics.mv_malaria_post_pre_2023_post_unmatched_rows`: `7,519`
  - `analytics.mv_malaria_post_pre_2023_post_synthetic_facility_surface`: `215`
- Bridge integrity:
  - `bridge` coverage gap (`source left join bridge on disease_id`): `0`
  - unmatched source rows preserved in `post_unmatched_rows`: `7,519` vs source unmatched (`7,519`)
  - synthetic unmatched totals in bridge and merged wide match:
    - `pos_rdt` diff `0`
    - `pos_mic` diff `0`
- Pre parity (aggregated source reconstruction -> mv, years 2011-2022):
  - group row count match: `272,227` vs `272,227`
  - row-set parity diff: `0`
  - metric diffs:
    - `pos_rdt`: `0`
    - `pos_mic`: `0`
    - `probable_cases`: `0`
    - `total_addmision`: `0`
    - `total_death_of_addmision`: `0`
- Post parity (source rows via bridge-normalized keys -> mv, years from post table range 2024-2026):
  - group row count match: `196,562` vs `196,562`
  - row-set parity diff: `0`
  - metric diffs:
    - `pos_rdt`: `0`
    - `pos_mic`: `0`
    - `probable_cases`: `0`
    - `total_addmision`: `0`
    - `total_death_of_addmision`: `0`

District-key note (critical for cross-slice joins):

- `external.malaria_data_pre_2023` uses `dims.district_codes_mapping.district_code_nmcp` (NMCP domain).
- `external.malaria_data_post_2023` uses `dims.district_codes_mapping.district_code_heram_who_` (HERAM domain).
- In `analytics.mv_malaria_post_pre_2023_wide`, post rows now normalize `district_code` to `district_code_nmcp` when a row-level mapping exists.
- Unresolved post rows are preserved as `district_code = UNRESOLVED_DH_<dis_code>` (sanitised), so they stay in the single merged surface and are still trackable.
- `gov_name` and `district_name` in post rows use mapped NMCP names when available; otherwise they fall back to source names.
- `112` `post` rows still have unmatched HERAMS `dis_code` values in this snapshot (sample: `1421`, `2216`); these are data-quality gaps in `dims.district_codes_mapping`, not merge arithmetic.

## 10) Surface checkpoint: hfs_catchments / villages / GIS (scope for next phase)

Scope table set:

- `dims.dim_health_facilities`
- `dims.district_codes_mapping`
- `dims.hfs_catchments`
- `dims.m_villages_locations`
- `gis.yem_geo_hf_catchments`

Observed snapshot (2026-06-25):

- `dims.hfs_catchments`: `120,982` rows, `catchment_id` is unique (`120,982` distinct), no duplicate catchment IDs.
- `dims.hfs_catchments`:
  - `hf_code` rows: `120,908` non-null (`74` null)
  - `hf_code_link` rows: `120,982` non-null
- `dims.m_villages_locations`: `107,991` rows, `location_ppc_code` unique.
- `gis.yem_geo_hf_catchments`: `4,324` rows; `25` rows have null/blank `hfid`.

Join evidence and key choice:

- `hfs_catchments.hf_code -> dim_health_facilities.hf_code`:
  - matched: `110,333` (`91.2537%` of rows with non-null `hf_code`).
- `hfs_catchments.hf_code_link -> dim_health_facilities.hf_code`:
  - matched: `110,898` (`91.6649%`).
- Unresolved after deterministic rule (`hf_code` then `hf_code_link`): `10,084` rows (`120,982 - 110,898`).
- `hfs_catchments.hf_code_link -> dim_health_facilities.hf_code_mapped`:
  - matched: `63,202` (`52.2408%`) — lower than `hf_code`.
- Deterministic fallback rule (`hf_code` primary, `hf_code_link` secondary) reaches `110,898` matches:
  - `110,333` via primary `hf_code`
  - `74` where `hf_code` is null and `hf_code_link` matches
  - `491` where `hf_code` is present but doesn't map and `hf_code_link` does
- `hf_code` vs `hf_code_link` alignment:
  - `4,264` rows have both columns present but different values.
  - The majority of mismatches are in rows where `hf_code_link` is the only value that maps.
- `health_facility_uid` does **not** match `dim_health_facilities` in current tests.

District/province lineage:

- In `hfs_catchments`, all `district_id_nmcp`, `district_id_herams`, `district_id_who` values resolve via `district_codes_mapping` in this snapshot.
- `yem_geo_hf_catchments.adm2code` matches NMCP district in `4,281` non-null rows (`4,299` non-null total); mostly misses are `NULL` or code `1927`.

Population/settlement enrichment:

- `hfs_catchments.ppc_code -> m_villages_locations.location_ppc_code`: `120,977` matches (`99.9959%`), only `5` misses.
- `m_villages_locations.location_pop2022` non-null: `103,409` (`95.7571%`), so 2022 population is largely usable as a default pop metric.

GIS/stratification surface quality:

- `gis.hfid -> dim_health_facilities.hf_code` matches `4,201` rows out of `4,299` non-null hfid (`97.7204%`).
- unmatched non-null `hfid` should be surfaced for cleanup rather than dropped.

Minimal analytics contract (implemented):

- One MV only: `analytics.mv_hf_catchments_surface`
  - built by: `provenance/hf_catchments_analytics_surface.sql`
  - one row per `catchment_id` (keeps source row grain)
  - deterministic facility resolution:
    - primary: `hf_code`
    - fallback: `hf_code_link`
    - unresolved: `UNRESOLVED_HF_<catchment_id>` marker
  - canonical district key: `district_code_nmcp`
  - adds minimal BI attributes only:
    - resolved facility fields + source of resolution + match flag
    - district/gov names
    - `ppc_code` and population (`location_pop2004`, `location_pop2022`)
- Why this shape:
  - tables are mostly stable
  - unmatched HFs are known and controlled
  - avoids extra bridging/unresolved artifact tables until CHV workstream is started

## 11) CHV/public/iccm scan pass (no-MV pass artifact)

- Scope used for later CHV work (captured from DB metadata scan):
- `pivot.fact_chv_monthly_data_tfc` (~1,154 rows)
- `pivot.fact_iccm_awarness_sessions` (~584 rows)
- `pivot.fact_iccm_cases_register` (~3,110 rows)
- `pivot.fact_iccm_stock_consumption` (~1,271 rows)
- `pivot.fact_iccm_supervision_502` (~6,729 rows)
- `pivot.fact_iccm_supporting_supervision_501` (~811 rows)
  - `public.activity` (~59 rows)
  - `public.assignment` (~209,031 rows)
  - `public.data_template` (~49 rows)
  - `public.org_unit` (~117,374 rows)
  - `public.team` (~6,615 rows)
  - `public.team_managed_teams` (~1,807 rows)
  - `junction_relations.junction_team_user` (~6,709 rows)
  - `iccm.chv_malaria_data` (~105,056 rows)
  - `iccm.dim_chv_list` (~200 rows): a legacy CHV directory from the 2018-2025 period.
    CHV operational identity in ICCM is now expressed through `public.team.code` and
    `public.org_unit.code` (often `9<chv_code>`), with the numeric suffix as the
    working CHV code.
- Core fact/lookup join intent:
  - `pivot.fact_*` rows expose `activity_uid`, `template_uid`, `assigned_team_uid`, `assigned_assignment_uid`, `activity_name`, plus denormalized org-unit/team metadata.
  - `public.activity` is small and shared, with likely shared keys (`uid` and `id` variants).c
  - `public.assignment` appears to be the principal bridge via `team_id`, `activity_id`, and `org_unit_id`.
  - `iccm.dim_chv_list.chv_code` is a useful historical key but not the only CHV anchor in current ICCM pivot work.
- Integrity reality for this phase:
  - Mostly metadata-heavy tables with limited enforced FK constraints in this scope.
  - Potentially non-matching key domains (`uid` vs `code` vs numeric `id`) mean join safety must be validated by coverage/duplicate checks.
  - This pass is intentionally **not materialized**; context is persisted as documentation only.
- Immediate reuse rule:
  - CHV modeling context is now routed through `provenance/repository-bootstrap/initial-info.md` + `activities/iccm/archive/project-context/iccm_project_context.md`, but this section remains as source-structure fallback.
  - Reuse this section instead of re-running metadata scans before operational/supervision split modeling.

## 12) Catchment integrity pass artifact (no-MV)

- Script used:
  - [`provenance/check_catchment_surface_integrity.sql`](/home/hamza/datarun_analytics/provenance/check_catchment_surface_integrity.sql)
- Run result snapshot:
  - [catchment_integrity_check_2026-06-25.md](/home/hamza/datarun_analytics/provenance/catchment_integrity_check_2026-06-25.md) (historical run before MV build)
  - [catchment_integrity_check_2026-06-25_mv-present.md](/home/hamza/datarun_analytics/provenance/catchment_integrity_check_2026-06-25_mv-present.md)
- Latest run highlights:
  - `C02 catchment_id_unique`: PASS (`120,982` rows, unique catchment_id).
  - `C10 source_resolved_deterministic`: PASS (`110,898` resolved).
  - `C11 source_unresolved_deterministic`: PASS (`10,084` unresolved under strict rule).
  - `C09 hf_code_and_link_diff_count`: INFO (`4,264`) — keep collision-aware resolution policy.
  - `C18 mv_surface_present`: PASS (`YES`).
  - `C19 mv_surface_estimated_rows`: `120,982` (matches source row count).

## 13) First BI metric surface (malaria + catchments)

- Script used:
  - [`provenance/build_malaria_analytics_fact_surface.sql`](/home/hamza/datarun_analytics/provenance/build_malaria_analytics_fact_surface.sql)
- Run snapshot:
  - [malaria_analytics_fact_surface_build_2026-06-25.md](/home/hamza/datarun_analytics/provenance/malaria_analytics_fact_surface_build_2026-06-25.md)
- New production MVs:
  - `analytics.mv_hf_facility_surface`
    - one row per resolved facility code from catchments surface
    - columns for catchment coverage and population (for per-capita rates)
  - `analytics.mv_malaria_case_facts_enriched`
    - one-to-one with `analytics.mv_malaria_post_pre_2023_wide`
    - adds quality flags (`facility_is_synthetic`, `facility_has_catchment_surface`, `district_source_is_single`, `district_code_mismatch`) and computed rates
  - `analytics.mv_malaria_case_quantiles`
    - precomputed quartiles/median for `pos_rdt`, `pos_mic`, and `total_addmision`
    - includes both `facility_scope='all_rows'` and `facility_scope='matched_facilities_only'`
- Coherent Superset defaults this enables:
  - Dashboard-level KPIs: totals and trend lines from `mv_malaria_case_facts_enriched`
  - Distribution diagnostics: quartiles from `mv_malaria_case_quantiles`
  - Quality-safe views: add filters on `facility_is_synthetic = false` and `facility_pop2022 IS NOT NULL` before rate-like calculations
- Trust risk to monitor:
  - Many malaria rows have no catchment match yet (`facility_has_catchment_surface = false`), and therefore no stable population denominator.
  - Synthetic facility rows are kept (for case completeness) but should be surfaced as an explicit segment unless intentionally included.

## 14) BI readiness gate (Superset first cut) — what is safe vs. what is risky

Current production surface for dashboards:

- Fact: `analytics.mv_malaria_case_facts_enriched` (1:1 with `analytics.mv_malaria_post_pre_2023_wide`)
- Catchment bridge: `analytics.mv_hf_facility_surface`
- Precomputed distribution: `analytics.mv_malaria_case_quantiles`

Mandatory canonical keys for all BI joins:

- District key: `district_code_nmcp`
- Facility key for malaria facts: `hf_code`
- Period key: `period_start_date` (derived from `period_type` + `week`/`month`)

Trust signals already available on the fact surface:

- `facility_is_synthetic` (true only for unmatched post-2023 HF codes)
- `facility_has_catchment_surface` (true when `hf_code` exists in `mv_hf_facility_surface`)
- `district_code_mismatch` (source district normalized key vs normalized dimension key)
- `facility_pop2022 IS NOT NULL` (required for per-capita rates)
- `district_source_is_single` (from facility surface; true means single NMCP district lineage)

Current hard risks to flag before user-facing dashboards:

- Incomplete facility/catchment context:
  - `facility_has_catchment_surface = false`: `162,376` rows (34.63% of the full fact surface)
  - All synthetic rows are currently unmatched to catchments: `7,519` rows (`facility_is_synthetic = true`)
- Low/no-pop context:
  - `facility_pop2022 IS NULL`: `163,752` rows
- District normalization hygiene:
  - `district_code_mismatch = true`: `12,551` rows (all non-synthetic)
  - These are valid rows but must be treated as quality-suspect in trend comparisons.
- Catchment ambiguity:
  - `district_source_is_single = false` in facility surface: `16` facility keys
  - This is the known collision list you should monitor before aggregating by facility or facility-anchored rates.
- Source data math anomaly:
  - `rdt_examined_total = 0` with positive `rdt_positive_total` occurs in `270` rows.
  - This is a source-level consistency issue; it does not break sums, but it breaks interpretation of positivity rates.
- Unmapped post district codes:
  - `112` post rows map to district codes not present in `district_codes_mapping.district_code_heram_who_` (codes `2216`, `1421`).

Recommended first-layer dashboard defaults (for trust-first analytics):

- KPI + trend layer:
  - Use `facility_has_catchment_surface = true`
  - Use `facility_is_synthetic = false`
  - Use `facility_pop2022 IS NOT NULL` for per-capita style KPIs.
- Completeness layer:
  - Show an explicit “Unmatched / synthetic” segment:
    - `facility_is_synthetic = true`
    - or `facility_has_catchment_surface = false`
- Always filter/label district on `district_code_nmcp` (not raw district text) so pre/post and all future joins use one domain.
- Keep `period_type` in charts:
  - `M` pre 2011-2016
  - `W` pre 2017 onward + post-2023

Small SQL entry points for Superset dataset creation:

- Trusted (default) case set:
  - `SELECT * FROM analytics.mv_malaria_case_facts_enriched WHERE facility_is_synthetic = false AND facility_has_catchment_surface = true;`
- Completeness-inclusive set:
  - `SELECT * FROM analytics.mv_malaria_case_facts_enriched;` with explicit quality legends.
- District-level completeness view:
  - `SELECT district_code_nmcp, district_name, COUNT(*) AS rows, COUNT(*) FILTER (WHERE facility_has_catchment_surface) AS matched_rows FROM analytics.mv_malaria_case_facts_enriched GROUP BY 1,2;`

What to fix first before adding additional metric surfaces:

1. Resolve `district_codes_mapping` for HERAMS codes `2216` and `1421`.
2. Decide policy for districts with very high unmatched rates (catchment miss) and either:
   - fill catchment joins from controlled updates, or
   - mark all derived facility-pop metrics as `trust_gated`.
3. Add district conflict governance around the 16 ambiguous facilities in `analytics.mv_hf_facility_surface` before facility-level KPI cards.

## 15) What is already decided vs. deferred

- Done now:
  - Minimal catchment + case fact surfaces are in place and parity-checked.
  - Synthetic handling is completeness-first and safe (no hidden row drops).
- Deferred:
  - CHV/public/iccm modeling in `pivot`, `public`, and `iccm` schemas, kept out of this first analytics pass as requested.
