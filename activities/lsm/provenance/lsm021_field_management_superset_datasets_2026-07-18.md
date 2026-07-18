# LSM Direct Field-Management Superset Datasets

Date: 2026-07-18

Status: remote Step 19C passed; no chart or dashboard asset changed

## Result

Three Superset datasets now read the promoted materialized sources directly:

| dataset | Superset ID | physical columns | repository-managed metrics |
| --- | ---: | ---: | ---: |
| `lsm_field_event_fact` | 200 | 133 | 24 |
| `lsm_village_workday_status` | 201 | 72 | 34 |
| `lsm_field_intervention_selection` | 202 | 56 | 2 |

Each dataset is physical, uses the active `datarun_meta` database and
`lsm_work` schema, is owned by `admin`, and has `workday_date` as its primary
datetime. Every physical or calculated column has a readable label and
description. The stated metric counts exclude Superset's automatic built-in
`count` metric.

The intervention-selection dataset preserves the raw English and Arabic
option values and adds one Superset calculated presentation dimension:

- `temporary` -> `Temporary Source Management (Drainage)`;
- `permanent` -> `Permanent Source Management (Filling/Removal)`; and
- `larviciding` -> `Larvicide Application`.

No raw value was overwritten.

## Metric boundary

The exact field-event dataset applies explicit production plus root/inspection
role predicates. It owns inspection-grain risk, positivity, intervention,
product, size-band, and exact field-report metrics.

The target/workday dataset exposes one complete management/export row for
reported and unreported targets. Its positivity and intervention percentages
are curated ratio-of-sums metrics over the additive numerator and denominator
columns accepted in
[lsm020](lsm020_target_management_export_surface_2026-07-18.md); no ratio is
stored in SQL.

The intervention bridge exposes only selected-intervention counts and distinct
inspections with a selected type. It carries no inspection outputs or product
quantities that could multiply across multi-select choices.

## Acceptance

The database-source validator passed all six blocking checks:

- three direct materialized sources;
- exact target/export additive conservation;
- field-to-target common-dimension compatibility;
- intervention-to-field common-dimension compatibility;
- null-safe target ratios; and
- absence of stored target ratio columns.

Representative grouped database queries completed in approximately 3 to
152 milliseconds. Superset MCP then listed all three exact datasets and
executed bounded target, event, and intervention queries successfully,
including the saved ratio and distinct-count expression shapes.

The read-only Superset metadata validator confirmed:

- physical rather than virtual datasets;
- exact database/schema/name boundaries;
- `admin` ownership;
- 133/72/56 columns;
- 24/34/2 repository-managed metrics plus the built-in `count`;
- complete datetime configuration; and
- no missing repository-owned column or metric metadata.

The full 133-column dataset exceeds MCP's single-response display limit, so
full metadata acceptance runs inside the Superset application context while
MCP performs the compact listing and query boundary checks. The dataset was
not trimmed to satisfy the retrieval limit.

No chart, dashboard, native filter, layout, publication state, saved query,
horizontal filter orientation, or chart height changed.

The next bounded slice is
[Step 19D](../LSM_2026_OPERATIONAL_ANALYTICS_WORK_SEQUENCE.md#19d---rebase-field-output-and-risk).
