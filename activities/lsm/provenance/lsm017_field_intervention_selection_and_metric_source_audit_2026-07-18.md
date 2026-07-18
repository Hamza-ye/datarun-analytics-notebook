# LSM Field Intervention Selection And Metric-Source Audit

Date: 2026-07-18

Status: remote field-only slice passed; no Superset assets changed

## Result

The remote field path now includes:

```text
lsm_work.lsm_field_event_fact
-> lsm_work.lsm_field_intervention_selection

lsm_work.lsm_field_event_fact
-> lsm_work.lsm_village_workday_status
```

`lsm_field_intervention_selection` has one row per production inspection plus
distinct selected intervention choice. It carries the common field dimensions,
stable option identity and English/Arabic names when metadata is available,
and only `selected_inspection_count = 1`. It carries no habitat, positivity,
submission, Temphos, or growth-regulator measure that a multi-select expansion
could multiply.

Current accepted counts are:

| intervention code | selected inspections |
| --- | ---: |
| `permanent` | 783 |
| `temporary` | 1,199 |
| `larviciding` | 1,716 |
| **total selections** | **3,698** |
| **distinct inspections selecting a type** | **3,552** |

All seven grain, conservation, dimension, label, measure-isolation, and
existing-metric equivalence checks passed. A newly submitted raw choice remains
visible under a deterministic code if option metadata has not synced yet; it
resolves on a later refresh rather than blocking current field data.

The first equivalence run found 19 more selections in the field fact than in
the old field-risk materialization. Canonical submission/event counts already
matched the fact; the old materialization was simply one source advance behind.
After refreshing that one comparison surface, intervention counts and all
field-risk groups matched exactly.

## Current Field Metric Sources

The read-only profile proved zero mismatches between the event fact and every
measure currently stored in `lsm_field_risk_response_workday`, including
inspection, reported-source, positivity, intervention, product-application,
distinct-submission, and latest operational-time values.

The following current visuals can use ordinary Superset metrics over the field
event fact:

| visuals | direct fact metrics |
| --- | --- |
| `F04 Field Workload And Reported Outputs` | inspection count, reported source total, indoor LSM count, sample-collected count, larval-result count, larval-positive count |
| `FR01–FR04` | inspection count, positivity ratio of sums, positive-with-intervention ratio of sums, larval-positive count by supervisor dimension and source type |
| `FR06–FR10` | Temphos mL, growth-regulator grams, larval numerator/denominator, intervention numerator/denominator, and product-applied inspection counts |
| field-only freshness | latest field submission time and hours since that time from root events |
| field-only reporting | production submissions and distinct reporting field teams from root events |

The formulas remain event-role constrained:

- root-event metrics filter `event_role = 'submission_root'`;
- inspection metrics filter `event_role = 'breeding_source_inspection'`;
- intervention-recorded means a selected type or positive Temphos/growth-
  regulator quantity;
- positivity and intervention coverage remain ratios of summed numerators and
  denominators; and
- grams and millilitres remain separate.

`FR05 Intervention Types By Workday` uses
`SUM(selected_inspection_count)` from the intervention-selection companion.
That companion is also the correct scalar Intervention Type filter source.

The field event fact is the path to promote for field management analytics.
The existing field-progress, field-risk, intervention JSON rollup, size
calculation, and campaign compositions are later paths to demote after their
useful metrics and presentations are reproduced and checked. The
intervention-selection companion remains the correct bridge for selected-type
breakdowns because multi-select expansion necessarily changes the row grain;
it does not replace the event fact.

`FR11 Breeding Sources By Length And Width` can count applicable inspection
rows from the event fact. Its ordered categorical axis labels still need either
the existing thin size presentation projection or stable option sort/axis
metadata added to a thin view. This is a presentation projection, not a
separate metric calculation path.

## Complete Target/Workday Fact

The proposed “empty target rows that change status when reports arrive” pattern
is already calculated in `lsm_village_workday_status`. It contains one row for
every target assignment and configured workday before a submission exists,
then the same grain exposes the applicable reporting status and measures after
refresh. It currently supports:

| visuals | target/workday metrics |
| --- | --- |
| `O01–O04` | campaign reached ratio/count, latest-day reached count, field-team reporting coverage |
| `O07–O09` | daily and cumulative reached, campaign-start target count, remaining targets |
| `T01` | daily locations reached by team and workday, including zero-state cells |
| target drill | reported/not-reported/no-sources/sources-with-inspections statuses, repeated-report totals, first/latest report times, and target membership |

The next field-management pass will use both accepted inputs:

```text
event/transaction fact
  one row per submitted root or inspection event

periodic target/workday status fact
  one row per expected target and workday, including zero state
```

The promoted event-facing analytical path will include the complete
target/workday zero state with explicit record roles for target status,
submission root, and breeding-source inspection. Metrics will declare their
applicable role, while old aggregate paths are demoted after equivalence. The
target/workday materialization remains a checked construction input rather than
a competing source exposed beside the promoted fact for the same metric.

This opens a simpler field BI path:

```text
field event fact + complete target/workday status
  -> promoted target-complete field analytical fact

intervention selection
  -> intervention-type metrics and category filtering

old field progress/risk/size/campaign aggregates
  -> demoted after metric, filter, query and presentation equivalence
```

Representative remote query execution times were:

| query | execution time |
| --- | ---: |
| event-fact field-risk metrics by source type | 32 ms |
| intervention selections by workday/type | 16 ms |
| complete target/workday campaign pulse | 478 ms |

The old field-risk materialization took roughly two minutes to refresh in this
comparison because it recalculated the older authority path and multi-select
rollup. Its live measures are fully reproducible from the promoted field fact
and selection bridge, so a later rebase may remove that repeated calculation
after each chart passes exact saved-query and filter acceptance.

## Metrics That Do Not Belong To These Field Facts

- `R02 Reporting Teams By Form And Workday` spans all operational forms.
  Its field observed numerator can come from the event fact, but its full
  configured/observed form comparison needs the cross-form readiness surface.
- `O06` and `O10` currently combine field and supervisor report times. Their
  field-only values come from root events; the current combined claims remain
  a later composition decision.
- `O05` and `S01–S08` use supervisor-form reporting or supervisor-only
  management/community measures and remain parked.
- `L02`, `L04`, and `L05` belong to larvicide movement forms.
- `E01–E04` belong to entomology forms.
- `Q01–Q02` belong to the separate quality/lineage surface.

For later supervisor work, direct field progress, risks, interventions, and
product use remain canonical from the field facts. A supervisor-reported value
must remain a labelled comparison or a supervisor-only measure; it must not be
coalesced into missing field evidence or summed with it.

The newly populated assignment planned-day field is intentionally outside this
accepted slice. The next targeted pass will profile `assignment.start_day`,
preserve its planned-day label, derive a date from the activity start date and
accepted day order, and add planned-versus-actual workday analysis before the
field-source rebase.

No dataset, chart, native filter, dashboard layout, horizontal filter
orientation, or manual dashboard edit changed in this slice.
