# LSM Slim Target/Workday Status

Date: 2026-07-18

Status: remote Step 19B passed; no Superset asset changed

## Result

`lsm_work.lsm_village_workday_status` is now the exclusive target denominator,
zero-state, reporting-status, and progress owner. It keeps:

- Campaign Start and Current Target membership;
- Workday and Planned Workday;
- target geography, Operational Supervisor, and Field Team;
- submission, yes/no source-answer, and inspection counts needed to establish
  reporting status;
- first/latest report and submitter context; and
- daily and cumulative target reach.

The materialization no longer calculates or exposes reported-source totals,
larval positivity, intervention coverage, Temphos, or growth-regulator
measures. Those submitted inspection measures remain exclusively on
`lsm_work.lsm_field_event_fact`, where ordinary aggregations and ratios will
become curated Superset dataset metrics.

## Acceptance

The changed materialization passed a rollback-only remote rebuild before the
same committed SQL was applied atomically with all checks before commit.

The accepted surface retained:

| measure | accepted result |
| --- | ---: |
| target/workday rows | 53,826 |
| accepted targets | 8,971 |
| field teams | 87 |
| operational supervisors | 10 |
| production submissions | 4,728 |
| inspection events used for status | 4,054 |
| campaign targets reached | 4,353 |
| campaign targets not yet reached | 4,618 |

All 15 blocking checks passed. A dedicated schema check proves all 12
duplicated inspection-output/ratio/product columns are absent.

No dashboard, chart, dataset, native filter, layout, ownership, publication,
horizontal filter orientation, or chart height changed.

The next bounded slice is
[Step 19C](../LSM_2026_OPERATIONAL_ANALYTICS_WORK_SEQUENCE.md#19c---install-the-three-direct-superset-datasets).
