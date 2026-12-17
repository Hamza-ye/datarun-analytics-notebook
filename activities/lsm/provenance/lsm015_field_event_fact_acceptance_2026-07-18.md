# LSM Field Event Fact Acceptance

Date: 2026-07-18

Status: remote field-event-fact slice passed

## Result

The Step 18 field event fact is live on remote `datarun_meta`:

```text
lsm_work.lsm_field_event_fact_source
lsm_work.lsm_field_event_fact
```

The materialized fact contains one row per active July 2026 field submission
UID + active event ID. It keeps `submission_root` and
`breeding_source_inspection` roles separate and preserves every canonical value
inside its owning event.

Current accepted counts were:

| measure | count |
| --- | ---: |
| active field submissions | 4,735 |
| active field events | 8,795 |
| root events | 4,735 |
| inspection events | 4,060 |
| canonical values | 64,335 |
| production root submissions | 4,728 |
| repeated team/target/workday groups | 212 |
| maximum submissions in one group | 12 |

Production root answers contained 2,574 reports of no breeding sources and
2,154 reports of breeding sources. Of the latter, 2,010 had at least one
preserved inspection event. These are source observations for the next
village/workday status slice, not hardcoded counts or thresholds.

## Acceptance

[`23_check_lsm_field_event_fact.sql`](../scripts/23_check_lsm_field_event_fact.sql) snapshots the active field source once into
temporary indexed tables. It does not repeatedly expand the live observed
views. The materialization query completed in 18.1 seconds and the full
acceptance completed in approximately 11 seconds.

All blocking checks returned zero:

- active event and canonical-value conservation;
- unique fact and submission/event keys;
- one root per active field submission;
- exact canonical event-value payload equality;
- exact known wide-field equality;
- root/inspection separation;
- recorded assignment/team/target and creator identity;
- current supervisor responsibility;
- target-derived governorate/district/subdistrict;
- campaign-start/current target membership;
- workday-date derivation; and
- isolation from pivot and other domain work schemas.

All 3,704 selected intervention items resolved to current stable options.
Current person enrichment preserved every event; multiple occupants remained
delimiter-joined rather than duplicating fact rows.

No existing metric projection, Superset dataset, chart, filter, dashboard
layout, or manual user edit changed in this slice.
