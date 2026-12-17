# LSM Village/Workday Status Acceptance

Date: 2026-07-18

Status: remote field-team target/workday slice passed; pause for review

## Result

The target-level field management projection is live on remote
`datarun_meta`:

```text
lsm_work.lsm_village_workday_status_source
lsm_work.lsm_village_workday_status
```

Its grain is one field assignment + target location + configured workday. It
starts from accepted target-list membership, so a target with no report remains
present. All accepted repeated production reports for a key contribute; no
latest-only choice occurs.

The materialization completed in 7.4 seconds and produced:

| measure | count |
| --- | ---: |
| target/workday rows | 53,826 |
| assignments and target locations | 8,971 |
| field teams | 87 |
| operational supervisors | 10 |
| configured workdays | 6 |
| production field submissions | 4,728 |
| breeding-source inspections | 4,054 |
| campaign locations reached through observed workdays | 4,353 |
| campaign locations not yet reached | 4,618 |

All 8,971 locations were in both the Campaign Start and Current Target Lists at
acceptance time. No outside-target observation was present.

## Current Operational Status

Across the first three observed workdays:

| reporting status | target/workday rows |
| --- | ---: |
| Reported — No Breeding Sources | 2,500 |
| Reported — Sources With Inspections | 1,768 |
| Reported — Sources Without Inspection Details | 72 |
| Multiple Reports — Mixed Source Answers | 21 |

Configured future workdays remain truthful `Not Reported` zero states. A
reported-no-sources row has zero inspections and null positivity/intervention
ratios rather than a fabricated 0%.

Current field outputs include 624 larval-positive inspections and 3,783
inspections with a recorded intervention. Temphos remains millilitres and
growth regulator remains grams.

## Acceptance

[`25_check_lsm_village_workday_status.sql`](../scripts/25_check_lsm_village_workday_status.sql) completed in approximately five
seconds. All 14 blocking checks returned zero:

- active field event and canonical-value source/fact conservation;
- unique target/workday grain and target-list zero-state conservation;
- exact repeated-report aggregation;
- root and inspection total conservation;
- reporting-status truth table;
- no-source and zero-state semantics;
- ratio and cumulative-reached calculations;
- target-derived geography and the five field management dimensions;
- absence of general quality/audit columns; and
- isolation from pivot and other domain work schemas.

The repository-owned manual refresh now rebuilds, in order:

```text
team identity
-> field event fact
-> village/workday status
-> existing metric serving projections
```

The parked optional controller also requires the compact target/workday
acceptance before acknowledging a source signature.

No supervisor event fact, Superset dataset, chart, native filter, dashboard
layout, or user edit changed. Those are intentionally parked while the
field-team and target surfaces are reviewed.
