# LSM Breeding-Source Size Profile Pause Checkpoint

Date: 2026-07-17

## Scope

This checkpoint records the exact pause boundary for Step 17 after a power
outage made remote PostgreSQL unavailable. It does not accept the pending
Superset chart or the later daily field-export request.

Behind/on-track remains deferred. The daily large-water-surface export remains
deferred until operations defines `large` and clarifies the follow-up meaning
of intervention date and executing party. The active field form has
`breedingsources.lsm_type` plus an other-parties-participated flag, but no
inspection-level intervention date or executing-party field.

## Accepted Design And Evidence

The dashboard addition is one native heatmap titled
`Breeding Sources By Length And Width`. It counts production
breeding-source inspection rows at each categorical length/width intersection.
It does not calculate area, volume, estimated size, or a large-source count.

The remote rollback-only profile observed:

- 2,574 production field-inspection rows;
- 2,196 rows from nine size-applicable source types, all with length, width,
  and depth bands;
- 236 household water-storage container rows and 142 tire rows with no size
  bands, exactly matching the intentional form branch; and
- one unique proposed size-detail row for every applicable inspection.

The rejected implementation alternative was refining
`lsm_field_risk_response_workday`. Although its additive inspection measures
would conserve, its per-group distinct-submission column is non-additive and
would change meaning under the finer size grain. The accepted companion keeps
the existing field-risk dataset and all existing charts unchanged.

## Repository And Remote State

Tracked plan commit `32af80b` owns the accepted sequence.

The repository work at this checkpoint adds:

- [`21_build_lsm_breeding_source_size_profile.sql`](../scripts/21_build_lsm_breeding_source_size_profile.sql), producing one narrow
  materialized row per size-applicable inspection plus the row-preserving
  dashboard identity composition;
- size applicability and conservation evidence in
  [`18_profile_lsm_management_story.sql`](../scripts/18_profile_lsm_management_story.sql);
- the new projection in the sequential manual refresh; and
- key, applicability, conservation, filter-label, workday, and unrelated-
  measure checks in [`20_check_lsm_management_story.sql`](../scripts/20_check_lsm_management_story.sql).

The rollback-only DDL build passed. An abandoned rollback-test backend left
after an SSH client cancellation was identified explicitly and cancelled; a
subsequent activity check showed no remaining active backend except the check
itself.

The remote build committed
`lsm_work.lsm_breeding_source_size_detail` and its source/dashboard views with
2,196 rows. A settled source signature was observed, then the full sequential
refresh completed with:

| projection | rows |
| --- | ---: |
| breeding source size | 2,196 |
| field risk/response | 1,487 |
| field progress | 606 |
| submission status | 642 |
| supervision progress | 522 |
| larvicide reported | 531 |
| entomology summary | 25 |
| quality issue | 750 |
| team identity | 6,648 |

The first combined check correctly stopped because field risk was stale before
that full refresh. The post-refresh check was not run: its SSH permission retry
coincided with the power outage and the user requested an immediate pause.

## Superset Boundary

No Superset dataset, chart, dashboard layout, native-filter target, or metadata
was changed. Dashboard `194` therefore remains at its prior accepted 38-chart
state. The user's horizontal filter-panel orientation and all other manual
layout edits remain untouched.

When connectivity returns, resume in this exact order:

1. run [`20_check_lsm_management_story.sql`](../scripts/20_check_lsm_management_story.sql);
2. if it passes, create one Superset dataset over
   `lsm_work.lsm_breeding_source_size_detail_dashboard`;
3. create and query-validate the specified native heatmap;
4. read the current live dashboard state and add only that chart while
   preserving the horizontal filter orientation, five filter
   targets/scopes/cascades, existing chart state, ownership, publication, and
   manual layout edits;
5. validate the new chart and confirm existing field-risk assets are
   unchanged; then complete the specification, guides, registry, acceptance
   checkpoint, and final commit.
