# LSM Planned Workday Field Context

Date: 2026-07-18

Status: remote Step 19A passed; no Superset asset changed

## Result

The three checked field materializations now carry the assignment's planned
campaign day alongside the team-selected actual Workday:

- `lsm_work.lsm_field_event_fact`;
- `lsm_work.lsm_village_workday_status`; and
- `lsm_work.lsm_field_intervention_selection`.

`public.assignment.start_day` is an integer day order from 1 through 6.
`planned_workday_date` is derived from `activity.start_date::date` plus that
order minus one. All 8,971 accepted field target assignments resolve exactly
one planned day. The six target/workday rows per target remain a campaign
timeline rather than six expected reports.

The atomic field fact also carries stable option sort order for submitted
length, width, and depth categories. These additions do not change its
submission UID + event ID grain or move any calculation from the submitted
event.

## Acceptance

The committed build was first exercised in a rollback-only remote transaction,
then applied atomically with all blocking checks before commit.

Accepted remote counts were:

| surface | accepted rows |
| --- | ---: |
| field event fact | 8,795 |
| canonical values conserved | 64,335 |
| production field submissions | 4,728 |
| production inspection events | 4,054 |
| target/workday rows | 53,826 |
| accepted target assignments | 8,971 |
| intervention selections | 3,698 |

All 16 field-event, 15 target/workday, and 7 intervention-selection blocking
checks returned zero failures. Planned-day derivation, size-option ordering,
event and value conservation, target zero state, reporting status, repeated
reports, cumulative reach, shared dimensions, and multi-select isolation all
passed.

No dashboard, chart, dataset, native filter, layout, horizontal filter
orientation, chart height, ownership, or publication state changed.

The next bounded slice is
[Step 19B](../LSM_2026_OPERATIONAL_ANALYTICS_WORK_SEQUENCE.md#19b---slim-the-targetworkday-materialization).
