# Task 9 CHV HF Catchment Support Slice Build

Date: 2026-06-29

Database object created:

- `iccm_work.chv_hf_catchment_support_slice`

Scripts:

- [15_assess_chv_hf_catchment_path.sql](../archive/2026-07-02_pre_upstream_contract_work/15_assess_chv_hf_catchment_path.sql)
- [16_build_chv_hf_catchment_support_slice.sql](../archive/2026-07-02_pre_upstream_contract_work/16_build_chv_hf_catchment_support_slice.sql)
- [17_check_chv_hf_catchment_support_slice.sql](../archive/2026-07-02_pre_upstream_contract_work/17_check_chv_hf_catchment_support_slice.sql)

## Build Decision

This is a support/intersection slice, not a CHV activity fact.

Sources:

- `iccm_work.chv_assignment_roster`
- `surveillance_audit.hf_catchment_bridge`

Grain:

- CHV roster assignment/catchment + resolved HF facility.

Join path:

- `chv_assignment_roster.catchment_org_unit_code`
- to deduplicated `hf_catchment_bridge.ppc_code`

Rules:

- raw HF bridge rows are collapsed to `ppc_code + facility_code_resolved` before
  joining to ICCM.
- team-without-assignment rows are excluded because they have no catchment to
  bridge.
- the one unmatched CHV catchment is retained with
  `hf_match_status = 'UNMATCHED_CHV_CATCHMENT'`.
- CHV case, awareness, stock, and completeness metrics should be aggregated
  before using this support slice.
- do not join atomic CHV work directly to the raw HF bridge.

## Validation

| measure | count |
| --- | ---: |
| roster assignment/catchment rows | 2,670 |
| support slice rows | 2,670 |
| row delta from expected | 0 |
| roster catchment UIDs | 2,406 |
| slice catchment UIDs | 2,406 |
| roster catchment codes | 2,406 |
| slice catchment codes | 2,406 |
| slice assignment scopes | 2,670 |
| HF codes | 598 |

Integrity checks:

| check | count |
| --- | ---: |
| duplicate assignment + HF grain | 0 |
| rows without assignment scope key | 0 |
| rows without catchment | 0 |
| district-code mismatch rows | 0 |
| rows with multiple-facility PPC | 0 |

Match status:

| status | rows | assignment scopes | catchment UIDs | catchment codes | HF codes |
| --- | ---: | ---: | ---: | ---: | ---: |
| `MATCHED_RESOLVED_HF` | 2,669 | 2,669 | 2,405 | 2,405 | 598 |
| `UNMATCHED_CHV_CATCHMENT` | 1 | 1 | 1 | 1 | 0 |

Bridge-row collapse:

| rows | catchment codes | bridge rows collapsed | bridge catchment count |
| ---: | ---: | ---: | ---: |
| 72 | 55 | 235 | 235 |

The unmatched CHV catchment remains:

| catchment org-unit code | district org-unit code | rows | status |
| --- | --- | ---: | --- |
| `17042610500` | `1704` | 1 | `UNMATCHED_CHV_CATCHMENT` |

## Downstream Rules

- Use this slice only for support/intersection questions involving CHV
  catchments and HFs.
- For cases, awareness, stock, and completeness, aggregate first to
  CHV-period/catchment-period, then use this slice for HF-facing grouping.
- Do not use this slice to define CHV identity, CHV catchment assignment, or
  submitted work completeness.
- If `ppc_has_multiple_facilities_flag` appears in a future refresh, BI queries
  must avoid treating HF rollups as non-duplicating until the relationship is
  reviewed.

## Task 9 Completion

Task 9 is complete.

Next task:

- Task 10: build QA/handoff documentation and refresh-order guidance for the
  ICCM surfaces.
