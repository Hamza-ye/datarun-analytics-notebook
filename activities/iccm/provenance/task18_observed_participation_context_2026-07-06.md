# Task 18: Observed Participation Context Projection

Date: 2026-07-06
Status: current-path context projection built and checked.

## Purpose

Build the first context projection over the source-faithful ICCM observed
participation surface. This projection adds checked CHV scope, TFC
responsibility, and CHV admin-district context without changing the observed
participation grain or hiding source unresolved rows.

Boundary contract:

- [../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md](../ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md)

## SQL Added

- [../41_build_iccm_observed_participation_context.sql](../scripts/41_build_iccm_observed_participation_context.sql)
- [../42_check_iccm_observed_participation_context.sql](../scripts/42_check_iccm_observed_participation_context.sql)

## Result

`iccm_work.iccm_observed_participation_context` was built at the same grain as
`iccm_work.iccm_observed_participation`.

| measure | value |
| --- | ---: |
| context rows | 7,460 |
| source participation rows | 7,460 |
| source rows missing from context | 0 |
| active root-event rows | 7,445 |
| submission-only unresolved rows | 15 |
| submissions | 7,460 |
| actor teams | 257 |

Context status:

| context status | rows | meaning |
| --- | ---: | --- |
| `valid` | 7,381 | Source row and checked context have no current warning. |
| `valid_with_warning` | 64 | Source row is valid, but checked context carries an assignment/admin/TFC warning. |
| `unresolved` | 15 | Source row has no active root event and no tall values. |

## Context Warnings

Warning rows by lane:

| lane | work type | warning rows | warning reason |
| --- | --- | ---: | --- |
| CHV direct work | awareness | 4 | assignment district mismatch |
| CHV direct work | case register | 51 | assignment district mismatch |
| CHV direct work | stock consumption | 4 | assignment district mismatch |
| TFC monthly support | TFC monthly report | 5 | target CHV has multiple assignment districts |

The 15 unresolved source rows from Task 17 remain unresolved in the context
projection. They are not dropped or converted into warnings.

## Invariant Checks

All checked invariants returned zero issues:

- duplicate context key.
- duplicate observed participation key.
- source rows missing from context.
- source unresolved rows not preserved as unresolved.
- direct CHV rows without current CHV actor.
- direct CHV rows without CHV admin district.
- direct CHV rows joined to target-only identity.
- direct CHV rows with TFC target columns populated.
- TFC rows with observed CHV actor columns populated.
- TFC rows without authority input.

## Work-Schema Disposition

The work-schema disposition check reported:

- unclassified live work-schema objects: 0
- candidate objects: 19
- domain projection candidates: 5
- live removal-bound objects: 0
- database dependencies on removal-bound objects: 0

## Next Step

Profile source value fields for the first `iccm_service_metric_period`
candidate. The field profile must identify exact `tall_canonical` element names
or item names for awareness, case-register, and stock-consumption measures
before any metric table or Superset dataset is created.
