# Analytics Surface Context (session-safe, no re-scan)

Last updated: `2026-06-25`
Scope: only tables from `initial-info.md` plus `analytics.mv_malaria_pre_2023_wide`.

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

- No foreign key constraints are defined in-schema for the scope set when restricted to `initial-info.md` tables plus `analytics.mv_malaria_pre_2023_wide`.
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
`public.team_user | 6,709 | none`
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

## 6) Cross-table pre/post merge target (`scripts/bootstrap/merge_malaria_post_pre_2023.sql`)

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
  - post: map `external.malaria_data_post_2023` directly to `dims.dim_health_facilities`, keep wide columns as-is
  - `UNION ALL` pre + post and one final `GROUP BY` for dedupe/unique output
  - current script uses `LEFT JOIN` on post->`dims.dim_health_facilities`; switch to `INNER JOIN` only if you want strict enrichment and are okay dropping unmatched rows.
- Output constraint:
  - `CREATE UNIQUE INDEX mv_malaria_post_pre_2023_wide_uniq (period_type, year, week, hf_code)`
- Build command:
  - `cat scripts/bootstrap/merge_malaria_post_pre_2023.sql | ssh -o StrictHostKeyChecking=no nmcp@192.168.1.210 "sudo -u postgres psql -d datarun_meta"`

## 7) How to verify `analytics.mv_malaria_pre_2023_wide` is correct (session-safe checks)

Use these checks in order.

1. Join completeness: pre `COUNT(*)` failures for `district_id_nmcp -> district_code_nmcp`, `hf_code_link -> hf_code`, `class_name_short -> data_class_category` (target all `0`); post `COUNT(*)` failures for `hf_code -> hf_code_eidews` (snapshot `7,519`).
2. Source grouping check: run `SELECT count(*) FROM (SELECT year, week, dm.nmcp_unit_en, dm.district_code_nmcp, dm.gov_name_en, dm.district_name_en, hf.hf_code, hf.hf_code_eidews, hf.hf_code_mapped, dc.data_class_id FROM external.malaria_data_pre_2023 n JOIN dims.district_codes_mapping dm ON dm.district_code_nmcp::text = n.district_id_nmcp::text JOIN dims.dim_health_facilities hf ON hf.hf_code::text = n.hf_code_link::text JOIN external.m_data_classes dc ON dc.data_class_category::text = n.class_name_short::text GROUP BY year, week, dm.nmcp_unit_en, dm.district_code_nmcp, dm.gov_name_en, dm.district_name_en, hf.hf_code, hf.hf_code_eidews, hf.hf_code_mapped, dc.data_class_id HAVING 1=1) d`; target `183,054` is the MV baseline.
3. MV uniqueness: run `SELECT count(*) FROM (SELECT year, week, hf_code FROM analytics.mv_malaria_pre_2023_wide GROUP BY year, week, hf_code HAVING count(*) > 1) d`; target `0`.
4. Full parity check: recompute the MV CTE from source joins/pivots and compare with `src EXCEPT mv` plus `mv EXCEPT src`; both should be empty.
5. Sum parity: `SELECT SUM(pos_rdt), SUM(pos_mic), SUM(probable_cases), SUM(total_addmision), SUM(total_death_of_addmision) ...` in source aggregate and MV by year, plus wide buckets (`mls5_*`, `mgt5_*`, `fls5_*`, `fgt5_*`, `tf_*`, `pf_*`), must match year by year.

## 8) Unresolved `external.malaria_data_post_2023` by facility code (using `hf_code -> hf_code_eidews`)

Current snapshot of post rows not resolved by `hf_code_eidews` (with `hf_code` null-safe-trimmed matching):

- Total unmatched rows: `7,519`
- Total unique source hf codes: `161`
- Unique district+hf_code combinations: `164`
- Category by source code behavior (among the 7,519 unmatched rows):
  - `in_master_hf_code_only`: `4,505`
  - `in_master_hf_code_and_mapped`: `826`
  - `in_master_hf_code` combined total: `5,331`
  - `in_master_hf_code_mapped_only`: `28`
  - `no_match` (not found in either): `2,160`
- Case totals from unmatched set:
  - `pos_rdt = 4,818`
  - `pos_mic = 3,988`
  - `probable_cases = 1,046`
  - `total_addmision = 3`
  - `total_death_of_addmision = 1`
- Case totals for pure `no_match` rows (`not in hf_code` and `not in hf_code_mapped`):
  - `pos_rdt = 498`
  - `pos_mic = 564`
  - `probable_cases = 619`
  - `total_addmision = 1`
  - `total_death_of_addmision = 0`

Artifacts generated for reuse (single source of truth for these sessions):

- [post_unresolved_district_summary.csv](/home/hamza/datarun_analytics/post_unresolved_district_summary.csv)
- [post_unresolved_facility_list.csv](/home/hamza/datarun_analytics/post_unresolved_facility_list.csv)

Suggested next curation flow:

- Keep `hf_code -> hf_code_eidews` as primary match for inner-join-safe MV output.
- Auto-resolve rows in `hf_code`/`hf_code_mapped` buckets.
- Quarantine `no_match` rows in a side table/view with a synthetic facility key.
- Union strict + quarantined sets so BI can still use strict keys while preserving district-level and total-case completeness.
