# LSM Target Management/Export Surface

Date: 2026-07-18

Status: remote Step 19B boundary correction passed; no Superset asset changed

## Result

`lsm_work.lsm_village_workday_status` remains the one target/workday
materialization and now supports both unreported targets and reported field
outputs in the same management/export row. No additional composition surface
was added.

The exact submitted evidence and typed-value resolution remain canonical in
`lsm_work.lsm_field_event_fact`. The target/workday build derives only these
additive inputs from that fact:

- reported breeding sources;
- larval-result inspections and positive inspections;
- inspections recording an intervention;
- positive inspections recording an intervention;
- Temphos-applied inspections and reported millilitres; and
- growth-regulator-applied inspections and reported grams.

The existing breeding-source inspection count supplies the all-inspection
denominator. Positivity and intervention percentages are not stored in SQL;
they are ratio-of-sums metrics on the direct Superset dataset. A not-reported
or reported-no-sources target has zero additive inputs and a null ratio because
the applicable denominator is zero.

## Acceptance

The repository SQL passed a rollback-only remote rebuild and all checks before
the identical build was committed atomically.

| measure | accepted result |
| --- | ---: |
| target/workday rows | 53,826 |
| accepted targets | 8,971 |
| field teams | 87 |
| operational supervisors | 10 |
| production submissions | 4,728 |
| breeding-source inspections | 4,054 |
| positive inspections | 624 |
| inspections recording an intervention | 3,783 |
| campaign targets reached | 4,353 |
| campaign targets not yet reached | 4,618 |

All 16 blocking checks passed. They prove the target/workday key, target
population, repeated-report status, planned workday, source-event and
canonical-value conservation, exact additive rollup, zero-state semantics,
absence of stored ratio columns, and absence of generic audit fields.

No dashboard, chart, dataset, native filter, layout, ownership, publication,
horizontal filter orientation, or chart height changed.

The next bounded slice is
[Step 19C](../LSM_2026_OPERATIONAL_ANALYTICS_WORK_SEQUENCE.md#19c---install-the-three-direct-superset-datasets).
