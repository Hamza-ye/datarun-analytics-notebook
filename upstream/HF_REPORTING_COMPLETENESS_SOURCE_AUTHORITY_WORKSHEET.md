# HF Reporting Completeness Source Authority Worksheet

Date: 2026-07-02

Status: parked third-slice downstream-candidate worksheet under
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

This document applies the generic reference-layer mechanism to expected monthly
HF stocktake reporting. It is evidence for the reusable
identity/scope/observed-participation strategy, not a final `ref_core` design.

## Slice Boundary

Focus on routine HF stocktake reporting:

```text
hf_msr / wh_stocktake_hf_901
```

The slice answers whether a health facility was expected to submit a monthly
stocktake report and whether an active root stocktake report was observed for
that reporting month.

It does not answer:

- stock balance correctness;
- stock movement or inventory reconciliation;
- commodity consumption;
- receipt/dispatch custody;
- campaign temporary storage responsibility;
- facility master-list maintenance beyond explicit bridge quality.

## Domain Semantics

- HF reporting denominator is planned operational scope, sourced from active
  `public.assignment` rows after `assignment.forms` and
  `team.form_permissions` allow `wh_stocktake_hf_901`.
- Health-facility identity comes from `dims.dim_health_facilities` when the
  assignment target org-unit code matches `hf_code`.
- `dims.dim_health_facilities` is not a reporting denominator. It contains the
  wider HF identity universe, including facilities not targeted by supply.
  Supply reporting expectation comes from assignment scope.
- Assignment target org units missing from `dims.dim_health_facilities` can
  stay as `platform_org_unit_code_warning_bridge` warnings until the HF bridge gate
  decides whether to patch `dims` or approve an explicit bridge.
- Observed stocktake submissions/events are numerator evidence only. They do
  not create the denominator.
- The form `DateOnly` value is treated as `reporting_month`, normalized by
  `date_trunc('month', business_date)`. It is not treated as the physical day
  the stock was counted.
- Observed pre-2026 reports remain in
  `supply_work.supply_hf_reporting_observed_overlay`. They are not discarded.
- Generated expected/missing denominator rows use the current active assignment
  scope across the declared current monitoring reporting-month window. For now
  that starts at 2026-01.
- Pre-2026 observed reporting months remain in the observed overlay as
  back-entry/source evidence, but they do not generate expected/missing rows in
  the current monitoring surface.
- `assignment.created_date` is platform record setup evidence, not reporting
  effectivity. In this data, 1,496 of 1,512 active eligible assignments were
  created on 2026-01-21, and later-created assignment rows can already have
  observed reports for earlier reporting months.
- `assignment.start_day` is not used for this HF monthly reporting slice. It
  can matter for campaign mechanics, but it has no reporting-month effectivity
  meaning here.
- A deleted or inactive assignment can still have observed historical work, but
  it is outside the current denominator.
- Late entry is not a reporting warning here. A late/back-entered stocktake can
  still be valid evidence for the selected reporting month if the selected
  month is parseable and in range.
- Stocktake dates and receipt dates matter later for inventory/consumption
  reconciliation. This surface intentionally does not decide stock balance or
  consumption truth.

## Generated Candidate Inputs

- [../supply/27_profile_supply_hf_reporting_completeness_slice.sql](/home/hamza/datarun_analytics/activities/supply/scripts/27_profile_supply_hf_reporting_completeness_slice.sql)
- [../supply/28_build_supply_hf_reporting_completeness_mvp.sql](/home/hamza/datarun_analytics/activities/supply/scripts/28_build_supply_hf_reporting_completeness_mvp.sql)
- [../supply/29_check_supply_hf_reporting_completeness_mvp.sql](/home/hamza/datarun_analytics/activities/supply/scripts/29_check_supply_hf_reporting_completeness_mvp.sql)

Generated objects:

- `ref_core.target_list` with
  `source_authority_key = 'supply_hf_stocktake_reporting_scope'`
- `supply_work.supply_hf_reporting_observed_overlay`
- `supply_work.supply_hf_reporting_completeness_month_mvp`

The `_mvp` suffix remains only because the month surface is a temporary parked
downstream completeness candidate. It is not an inventory, ledger, product, or
accepted BI contract.

Removed/replaced object:

- `supply_work.supply_hf_reporting_scope_input` is removal-bound. The build
  drops it and reads the denominator target list from `ref_core.target_list`.

Current build result after the migration:

- `supply_work.supply_hf_reporting_scope_input` does not exist.
- `ref_core.target_list` is the denominator source for this slice.
- completeness rows are 10,584 for 2026-01 through 2026-07.
- complete-month denominator rows are 9,072.
- complete-month reported rows are 4,587 and missing rows are 4,485.
- current-month pending rows for July 2026 are 1,503.
- invariant checks returned 0 issues.

## Evidence Snapshot

| evidence | result |
| --- | ---: |
| active `hf_msr` assignments | 1,512 |
| form-eligible `hf_msr` assignments | 1,512 |
| eligible teams | 1,505 |
| eligible target org units | 1,512 |
| assignments bridged through `dims.dim_health_facilities` | 1,461 |
| assignments using platform org-unit-code warning bridge | 51 |
| unresolved target-list rows | 0 |
| current scope min/max assignment created date | 2026-01-21 / 2026-06-25 |
| active stocktake root events / submissions | 6,051 |
| active stocktake detail events | 36,573 |
| active stocktake tall rows | 127,839 |
| observed reporting months in overlay | 21, including future-dated warnings |
| declared current monitoring window | 2026-01 through 2026-07 |
| active assignments created on 2026-01-21 | 1,496 of 1,512 |
| active assignments created after 2026-01-21 | 16 |
| expected rows, 2026-01 through 2026-07 | 10,584 |
| complete-month denominator rows, 2026-01 through 2026-06 | 9,072 |
| complete-month reported rows | 4,587 |
| complete-month missing rows | 4,485 |
| current-month pending rows, July 2026 | 1,503 |
| observed roots inside monitoring window outside current scope | 1 |

## Fillable Source-Authority Declarations

| domain question | candidate authority | current candidate decision | quality state | next fill |
| --- | --- | --- | --- | --- |
| Which HFs are expected to submit routine stocktake reports? | active `public.assignment` rows for `hf_msr`, after assignment form and team permission eligibility | use as current target-list/denominator authority across the declared reporting-month window | `valid` / `valid_with_warning` / `unresolved` | Future supply inclusion is expected to appear as assignment rows. |
| Which health facility does the assignment target refer to? | `dims.dim_health_facilities.hf_code = public.org_unit.code` | use exact `dims` bridge when present; keep platform-code bridge as warning when missing; never use full `dims` as denominator | `valid` / `valid_with_warning` | Route 51 platform-code bridge rows through the HF bridge decision gate; do not patch automatically. |
| What observed work counts as a stocktake report? | active root event for `hf_msr` / `wh_stocktake_hf_901`, joined to active submission state | use active root event as observed reporting numerator | `valid` / `valid_with_warning` | Future/pre-2025 business dates remain observed warnings and do not silently move into denominator months. |
| How is monthly reporting completeness calculated? | assignment scope x reporting month, left joined to observed root events by assignment and reporting month | keep the current parked month candidate from the declared current monitoring start month through the current month | `valid` / `valid_with_warning` | Do not use assignment `created_date`, `start_day`, or old observed back-entry months as HF monthly reporting effectivity. |

## Minimal Relationship Shapes

### HF Reporting Target Membership

```text
relationship_type: target_list_membership
target_list_name: hf_stocktake_reporting_target
left_entity_type: platform_assignment
left_entity_key: public.assignment.uid
right_entity_type: health_facility
right_entity_key: bridged HF key
activity_uid: c1bnCUk9Ywi
template_uid: eKCIxhng48k
source_authority: public.assignment
quality_status: valid / valid_with_warning / unresolved
```

### HF Observed Reporting Participation

```text
observed_type: observed_participation
observed_entity_type: platform_assignment / health_facility through scope join
observed_event_key: public.events.event_id
activity_uid: c1bnCUk9Ywi
template_uid: eKCIxhng48k
period_key: canonical reporting month from DateOnly
source_authority: public.events/public.tall_canonical
quality_status: valid / valid_with_warning
```

## What This Slice Adds To The Generic Pattern

The first two slices tested authority joins beside observed work. This slice
tests a pure expected-reporting/coverage shape:

```text
planned target-list membership
-> identity bridge
-> month spine
-> observed participation
-> reporting completeness status
```

It confirms that missing reporting should be represented by generated
denominator rows with no observed numerator, not by absence from observed rows.

## Questions for Hamza

None for this pass.
