# Task 9 HF/Catchment Path Assessment

Date: 2026-06-29

Script:

- [15_assess_chv_hf_catchment_path.sql](/home/hamza/datarun_analytics/scripts/iccm/15_assess_chv_hf_catchment_path.sql)

No `iccm_work.chv_hf_catchment_support_slice` object was created during this
assessment step. It was built later in
[task9_chv_hf_catchment_support_slice_2026-06-29.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task9_chv_hf_catchment_support_slice_2026-06-29.md).

## Decision

There is a clean enough path to build a later HF/catchment support slice, but it
must be deduplicated before any CHV metrics are attached.

Best candidate source:

- `surveillance_audit.hf_catchment_bridge`, built from `dims.hfs_catchments`.

Best candidate join:

- `iccm_work.chv_assignment_roster.catchment_org_unit_code`
- to `surveillance_audit.hf_catchment_bridge.ppc_code`

Do not join CHV work directly to raw `surveillance_audit.hf_catchment_bridge`
rows. Some CHV catchments match multiple bridge rows, even though they collapse
to one resolved facility.

## Source Profiles

HF catchment bridge:

| measure | count |
| --- | ---: |
| bridge rows | 120,982 |
| bridge catchments | 120,982 |
| bridge PPC codes | 106,103 |
| bridge facilities | 13,081 |
| resolved facility rows | 110,898 |
| unresolved facility rows | 10,084 |
| rows without PPC code | 0 |

CHV roster:

| measure | count |
| --- | ---: |
| roster assignment rows | 2,699 |
| CHV teams | 2,048 |
| CHV catchment UIDs | 2,406 |
| CHV catchment codes | 2,406 |
| rows without catchment | 29 |
| team-without-assignment rows | 29 |

## Candidate Join Results

| method | tested CHV catchments | matched | unmatched | matched bridge/source rows | matched facilities | CHV catchments with multiple facilities | max facilities per CHV catchment | clean one-facility candidate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| roster code to bridge PPC code | 2,406 | 2,405 | 1 | 2,538 | 2,405 | 0 | 1 | no, because one CHV catchment is unmatched |
| roster digits to bridge PPC digits | 2,406 | 2,405 | 1 | 2,538 | 2,405 | 0 | 1 | no, because one CHV catchment is unmatched |
| roster code to dims GIS location code | 2,406 | 2,404 | 2 | 2,534 | 2,404 | 0 | 1 | no |
| roster digits to dims GIS digits | 2,406 | 2,404 | 2 | 2,534 | 2,404 | 0 | 1 | no |
| roster code to bridge catchment ID | 2,406 | 0 | 2,406 | 0 | 0 | 0 | 0 | no |
| roster digits to bridge catchment digits | 2,406 | 0 | 2,406 | 0 | 0 | 0 | 0 | no |

District-code consistency:

- all 2,538 matched pairs for the PPC-code bridge join have equal district
  codes.
- no matched candidate showed a district-code mismatch.

Supplemental PPC-code bridge behavior:

| section | CHV catchments | matched bridge rows | matched facilities |
| --- | ---: | ---: | ---: |
| one bridge row | 2,350 | 2,350 | 2,350 |
| multiple bridge rows | 55 | 188 | 55 |
| unmatched | 1 | 0 | 0 |

The unmatched CHV catchment code is `17042610500` in district code `1704`.

## Required Build Rule For Later

If this slice is built later, its bridge CTE should collapse the HF bridge to a
unique `ppc_code + facility_code_resolved` relationship before joining to ICCM.

Recommended later grain:

- CHV roster assignment/catchment + resolved HF facility.

Minimum flags:

- `hf_match_status`
- `bridge_rows_collapsed_count`
- `ppc_has_multiple_facilities_flag`
- `unmatched_chv_catchment_flag`

The later slice should remain a support/intersection surface. CHV case,
awareness, stock, and completeness metrics should first be aggregated to
CHV-period or catchment-period grain, then related to HF through the deduplicated
support slice. Do not attach HF directly to atomic CHV source rows.

## Assessment Status

Task 9 was assessed here, then built in
[task9_chv_hf_catchment_support_slice_2026-06-29.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task9_chv_hf_catchment_support_slice_2026-06-29.md).

Clean path:

- yes, through `catchment_org_unit_code = ppc_code`, after deduplication.

Condition resolved during the build:

- the one unmatched CHV catchment remains as a flagged unmatched row in the
  support slice.
