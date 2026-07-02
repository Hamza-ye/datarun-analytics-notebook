# HF Reporting Readiness Source Authority Worksheet

Date: 2026-07-02

Status: third-slice MVP worksheet under
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

This document applies the generic reference-layer mechanism to an HF
reporting/readiness denominator. It is evidence for the reusable
identity/scope/observed-participation strategy, not a final `ref_core` design.

## Slice Boundary

Focus on routine HF stocktake reporting:

```text
hf_msr / wh_stocktake_hf_901
```

The slice answers whether a health facility was expected to submit a monthly
stocktake report and whether an active root stocktake report was observed.

It does not answer:

- stock balance correctness;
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
- Assignment target org units missing from `dims.dim_health_facilities` can
  stay as `platform_org_unit_code_mvp_bridge` warnings until the HF bridge gate
  decides whether to patch `dims` or approve an explicit bridge.
- Observed stocktake submissions/events are numerator evidence only. They do
  not create the denominator.
- A deleted or inactive assignment can still have observed historical work, but
  it is outside the current denominator.
- For this reporting-readiness question, "business date far from created date"
  is not a readiness warning. Late/back-entry can still be valid coverage
  evidence if the business date is parseable and in range.

## Generated MVP Inputs

- [../supply/27_profile_supply_hf_reporting_readiness_slice.sql](/home/hamza/datarun_analytics/scripts/supply/27_profile_supply_hf_reporting_readiness_slice.sql)
- [../supply/28_build_supply_hf_reporting_readiness_mvp.sql](/home/hamza/datarun_analytics/scripts/supply/28_build_supply_hf_reporting_readiness_mvp.sql)
- [../supply/29_check_supply_hf_reporting_readiness_mvp.sql](/home/hamza/datarun_analytics/scripts/supply/29_check_supply_hf_reporting_readiness_mvp.sql)

Generated objects:

- `supply_work.supply_hf_reporting_scope_input`
- `supply_work.supply_hf_reporting_observed_overlay`
- `supply_work.supply_hf_reporting_readiness_month_mvp`

## Evidence Snapshot

| evidence | result |
| --- | ---: |
| active `hf_msr` assignments | 1,512 |
| form-eligible `hf_msr` assignments | 1,512 |
| eligible teams | 1,505 |
| eligible target org units | 1,512 |
| assignments bridged through `dims.dim_health_facilities` | 1,461 |
| assignments using platform org-unit-code MVP bridge | 51 |
| unresolved scope rows | 0 |
| active stocktake root events / submissions | 5,929 |
| active stocktake detail events | 35,771 |
| active stocktake tall rows | 124,506 |
| complete-month denominator rows, January-June 2026 | 9,072 |
| complete-month reported rows | 4,496 |
| complete-month missing rows | 4,576 |
| observed January-July 2026 roots outside current scope | 1 |

## Fillable Source-Authority Declarations

| domain question | candidate authority | current MVP decision | quality state | next fill |
| --- | --- | --- | --- | --- |
| Which HFs are expected to submit routine stocktake reports? | active `public.assignment` rows for `hf_msr`, after assignment form and team permission eligibility | use as current target-list/denominator authority | `valid` / `valid_with_warning` / `unresolved` | Later replace current-active-only window with explicit effectivity/reporting calendar if needed. |
| Which health facility does the assignment target refer to? | `dims.dim_health_facilities.hf_code = public.org_unit.code` | use exact `dims` bridge when present; keep platform-code bridge as warning when missing | `valid` / `valid_with_warning` | Route 51 platform-code bridge rows through the HF bridge decision gate; do not patch automatically. |
| What observed work counts as a stocktake report? | active root event for `hf_msr` / `wh_stocktake_hf_901`, joined to active submission state | use active root event as observed reporting numerator | `valid` / `valid_with_warning` | Future/pre-2025 business dates remain observed warnings and do not silently move into denominator months. |
| How is monthly readiness calculated? | assignment scope x month, left joined to observed root events by assignment and business month | use current MVP month surface for January-July 2026 | `valid` / `valid_with_warning` | Confirm durable reporting calendar and current/historical assignment effectivity policy. |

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
period_key: canonical business month
source_authority: public.events/public.tall_canonical
quality_status: valid / valid_with_warning
```

## What This Slice Adds To The Generic Pattern

The first two slices tested authority joins beside observed work. This slice
tests a pure denominator/coverage shape:

```text
planned target-list membership
-> identity bridge
-> month spine
-> observed participation
-> readiness status
```

It confirms that missing reporting should be represented by generated
denominator rows with no observed numerator, not by absence from an observed
fact table.

## Questions for Hamza

- Should the MVP reporting window start remain `2026-01-01`, or should the
  durable surface use an explicit reporting-calendar/source-authority table?
