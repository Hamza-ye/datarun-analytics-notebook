# LSM Management Story Completion Checkpoint

Date: 2026-07-17

## Scope

This checkpoint records completion of Step 16's unblocked management-language,
progress, intervention, community-action, and Superset presentation work. It
also records the final manual refresh and acceptance against advancing campaign
data. It changes no operational source, canonical/reference contract, metric
grain, unit rule, PostgreSQL/Superset resource, timeout/cache/async setting, or
automated refresh schedule.

## Locked Intervention Meaning

The active field option `breedingsources.lsm_type` resolves three
`Intervention Type` values:

| source code | operational presentation |
| --- | --- |
| `temporary` | Temporary Source Management (Drainage) |
| `permanent` | Permanent Source Management (Filling/Removal) |
| `larviciding` | Larvicide Application |

`Intervention Recorded` is intentionally broader: one selected intervention
type, a positive Temphos quantity, or a positive growth-regulator quantity is
sufficient. Supervisor-reported temporary/permanent, initiative,
local-authority, community-team, participant, and tire totals remain
workday-level supervision outputs. They are not merged with inspection-level
intervention types and are not expected to reconcile one-for-one.

The visible dashboard vocabulary now uses campaign start/current target lists,
campaign locations, field-team reports/progress, breeding-source inspections,
entomology observations, movement records, affected source records, and
interventions. Technical `go_live`, `snapshot`, `direct`, `detail`, and
`response` identifiers remain only where required for internal SQL lineage or
historical asset evidence.

## Serving And Metadata Result

The checked `lsm_work` SQL retains the existing grains and adds the accepted
management measures:

- campaign and field-team start locations, reached locations, remaining
  locations, and reached percentage;
- exact field-team, supervisor, and latest operational report times;
- larval-positivity numerator and denominator counts;
- intervention-recorded and positive-with-intervention counts;
- comparable Temphos-applied and growth-regulator-applied inspection counts,
  with mL and gram quantities still separate; and
- supervisor-reported source-management, community-support, participant, and
  tire outputs through the existing supervision grain.

Dataset metadata `185` through `194` preserves the nine accepted dataset
contracts. Native heatmaps use readable saved-metric aliases whose expressions
are identical to the checked metrics; no copied serving view or weaker chart
was introduced.

## Superset Result

Published dashboard `194`, `LSM July 2026 - Daily Operations`, remains owned by
`admin` and contains 38 charts exactly once under the same seven deferred tabs:

1. Campaign Overview;
2. Supervisor Progress;
3. Team Progress;
4. Breeding Sources And Field Interventions;
5. Entomology Signals;
6. Larvicide Supply And Movements; and
7. Data Quality And Lineage.

The same five operational filters remain: Governorate, District, Operational
Supervisor, Team, and Workday. The principal supervisor and team tables remain
full-width, no dashboard markdown or instruction component exists, and no
presentation was weakened for automation.

Nine saved charts were added:

| ID | title |
| ---: | --- |
| 661 | Larval Positivity Counts By Breeding Source |
| 662 | Intervention Counts By Breeding Source |
| 663 | Product-Applied Inspections By Workday |
| 664 | Campaign Start Locations |
| 665 | Campaign Locations Remaining |
| 666 | Latest Operational Report Time |
| 667 | Supervisor-Reported Breeding-Source Management |
| 668 | Community Support Reported By Supervisor |
| 669 | Tires Collected By Supervisor |

The bounded completion migration, operational-label patch, and native-heatmap
repair each enforced an exact predecessor and now refuse replay. The metadata,
layout, ownership, filter, tab, chart identity, metric label, query-context,
and no-markdown validator passed. All 29 changed or newly created saved chart
queries passed sequential execution, including the two native heatmaps after
their saved-metric repair.

The user increased `Latest Operational Report Time` from height 18 to 22 so its
single value row remains visible. A later Superset layout save expanded four
native filters to all charts/tabs. The bounded scope repair restored only
role-compatible chart/tab scopes and proved `position_json`, all chart state,
and the saved height 22 unchanged. The installed editor keeps Big Number and
native heatmap charts as filter receivers; supported bar, mixed, and table
charts retain explicit cross-filter emission.

## Source-Advance Timing Evidence

The first post-build manual refresh overlapped the final application of an
Airbyte job. Its field-risk projection contained all 2,506 inspection rows,
but 24 rows were temporarily grouped with unresolved workday/source type and
without a larval answer. After the Airbyte job settled, the live authority
surface showed all 2,506 rows with workday, source type, and larval result.

This was cross-table/value application timing, not a required-workday failure,
new-template incompatibility, or excluded submission. The operator waited for
the completed source advance and replayed the full repository-owned sequential
refresh. Record-count equality alone is therefore not treated as proof that an
Airbyte job has finished applying its values.

The accepted replay then passed [`20_check_lsm_management_story.sql`](../scripts/20_check_lsm_management_story.sql) with 1,445
field-risk rows conserving 2,506 inspections, 427 larval-positive inspections,
420 positive inspections with intervention, 127 mL Temphos, and 25,282 g growth
regulator. Current campaign progress is:

| workday | locations reached | campaign start locations | progress | daily locations reached | field teams reporting | teams with supervisor report |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 2026-07-15 | 1,328 | 8,971 | 14.80% | 1,328 | 82 / 87 | 73 / 87 |
| 2026-07-16 | 2,701 | 8,971 | 30.11% | 1,375 | 74 / 87 | 58 / 87 |

The final metadata/layout validator and all 29 changed/new saved chart queries
passed against this refresh. Query durations were approximately 0.18–0.42
seconds in sequential acceptance.

The repository scheduled wrapper now runs the same management conservation
check before acknowledging a source signature. If source advances during a
scheduled refresh, the signature remains pending and a later timer run retries.
The host timer remains loaded but inactive and disabled at this checkpoint.

## Remaining Deliberate Choice

Campaign and team coverage percentage and remaining locations are visible now.
No team is labelled ahead, behind, on track, good, or poor because the source
has no daily team quota. The only remaining Step 16 selection is whether a
future pace measure uses an operations-supplied team/day quota, an explicitly
selected equal campaign-day trajectory, or continues without a status label.
