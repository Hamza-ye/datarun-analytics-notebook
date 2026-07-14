# Task 17: Observed Participation Split

Date: 2026-07-06
Status: current-path observed participation candidate built and checked.

## Purpose

Split ICCM observed participation from the transitional observed overlay so the
base observed surface carries only source-faithful platform submission/event
lineage. Reference context, TFC responsibility, admin district, completeness,
denominators, and BI metric meaning remain outside this base surface.

Boundary contract:

- [../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md](../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md)

## SQL Added

- [../39_build_iccm_observed_participation.sql](../scripts/39_build_iccm_observed_participation.sql)
- [../40_check_iccm_observed_participation.sql](../scripts/40_check_iccm_observed_participation.sql)

## Refreshed Inputs

The current reference candidates were rebuilt before the observed participation
build:

| object | rows after rebuild | check result |
| --- | ---: | --- |
| `iccm_work.iccm_chv_scope_input` | 2,695 | 0 duplicate key or assignment issues |
| `iccm_work.iccm_tfc_chv_authority_input` | 1,699 | 0 duplicate or missing eligible assignment issues |
| `iccm_work.iccm_chv_admin_district_input` | 2,689 | 0 duplicate or invariant issues |

Known reference warning profile remains present:

- CHV scope: 29 unresolved CHVs without active assignment; 37 warning
  assignment rows.
- TFC target responsibility: 19 unresolved target rows; 15 warning rows.
- CHV admin district: 46 warning rows; no unresolved or ambiguous rows.

## Observed Participation Result

`iccm_work.iccm_observed_participation` was built at active root-event grain,
with submission-only unresolved rows for scoped active submissions that have no
active root event.

| measure | value |
| --- | ---: |
| rows | 7,460 |
| distinct keys | 7,460 |
| active root-event rows | 7,445 |
| submission-only unresolved rows | 15 |
| active submissions covered | 7,460 |
| actor teams | 257 |

By work type:

| lane | work type | valid rows | unresolved source-gap rows |
| --- | --- | ---: | ---: |
| CHV direct work | awareness | 1,285 | 4 |
| CHV direct work | case register | 4,274 | 10 |
| CHV direct work | stock consumption | 451 | 1 |
| TFC monthly support | TFC monthly report | 1,435 | 0 |

Coverage check:

- active scoped submissions missing from participation: 0.
- duplicate participation keys: 0.
- duplicate root event IDs: 0.
- duplicate submission-only gap rows: 0.
- unexpected actor entity types: 0.

## Source Gaps

The 15 unresolved rows are source submissions with no active root event and no
active tall values. They are all direct CHV rows from:

- `actor_team_code`: `310127`
- `assignment_uid`: `KhNSaExAC5a`
- `submission_org_unit_code`: `31012910411`
- `submission_created_date`: `2026-07-05`

These rows are carried as `unresolved_no_active_root_event`. They should remain
visible in QA and must not be silently dropped by context projections or BI
datasets.

## Work-Schema Disposition

The work-schema disposition check reported:

- unclassified live work-schema objects: 0
- candidate objects: 18
- observed-work candidates: 3
- live removal-bound objects: 0
- database dependencies on removal-bound objects: 0

## Next Step

Build `iccm_observed_participation_context` from
`iccm_observed_participation` plus the checked CHV scope, TFC responsibility,
and CHV admin district candidates. The context projection must preserve
unresolved rows and name the source candidate behind each context column.
