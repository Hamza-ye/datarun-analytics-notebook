# ICCM Legacy Monthly Continuity Note

Date: 2026-06-30

Purpose: preserve the integration strategy for `iccm.chv_malaria_data` without
contaminating the current CHV-submitted-work contracts.

## Short Answer

Use `iccm.chv_malaria_data` as a separate legacy monthly fact, then optionally
build a narrow continuity view above it. Do not union it directly into
`iccm_work.chv_service_volume_month_fact`.

The legacy table is valuable for time continuity, but it has a different source
contract:

- monthly aggregate rows, not event/submission rows.
- CHV code identity, not current `team_uid` or assignment identity.
- district fields from the legacy source, not current catchment/HF
  administration.
- no current catchment grain.
- stock balance fields with historical negative/correction values.

## Current Profile

Profiled on 2026-06-30.

| item | observation |
| --- | ---: |
| rows | 105,056 |
| distinct CHV codes | 2,450 |
| distinct district codes | 75 |
| date range | 2018-05-01 to 2025-10-01 |
| duplicate `(chv_code, year, month)` keys | 0 |
| duplicate `(chv_code, period_start_date)` keys | 0 |
| period/date mismatches | 0 |
| rows missing `chv_code` | 0 |
| rows missing `period_start_date` | 0 |

Overlap with current identifiers:

| item | observation |
| --- | ---: |
| legacy CHV codes matching current roster code | 1,827 of 2,450 |
| legacy rows matching current roster code | 88,248 |
| current roster codes with multiple current teams | 0 |
| legacy district codes matching current roster district code | 72 of 75 |

The CHV code overlap is strong enough to use as a high-confidence historical
identity bridge if the program accepts that CHV codes were stable. That supports
CHV-level continuity trends by code.

It still does not prove that the current catchment, current HF, or current TFC
applies historically to each legacy row. Those relationships need dated
assignment evidence before they can be presented as historical administration.

Reason for the warning:

- The legacy source states CHV/month, district, and metrics. It does not state
  dated catchment, HF, or TFC assignment.
- The current `public` roster is trusted for the running system, but it is an
  as-of-current system state. Joining it backward to 2018-2025 legacy rows
  would be a temporal inference.
- The inference may be operationally high confidence if the program confirms
  that CHVs stayed under the same district, HF, and TFC and codes did not
  collide. It should still be labeled as inferred context, not source-stated
  history.
- If a current assignment changes later, a direct join from legacy rows to the
  current roster could silently rewrite historical dashboards unless the bridge
  is snapshotted or rebuilt from dated evidence.

Safe contract wording:

```text
CHV identity: high-confidence code bridge
Legacy district: source-stated legacy field
Historical catchment/HF/TFC: inferred from current roster unless dated historical evidence is added
```

This is the same durable-layer pattern used elsewhere in this repository:
source facts stay source-faithful; repair, allocation, and inference are added
as explicit support layers with names that explain the contract.

## Legacy And Current Time Overlap

`iccm.chv_malaria_data` has records through October 2025. The current
event-derived service surface has sparse rows before 2026 and then active 2026
rows.

At exact `period_start_date + CHV code` grain, only one CHV-month key overlaps
between the legacy table and `iccm_work.chv_service_volume_month_fact`.

| overlap check | observation |
| --- | ---: |
| overlapping CHV-month keys | 1 |
| positives on the legacy side for the overlapping key | 0 |
| positives on the current side for the overlapping key | 1 |

This supports a continuity handoff, not a row-level merge.

Default continuity cutover for dashboards should be:

```text
legacy monthly source through 2025-10-01
current event-derived source from 2025-11-01 onward
```

The current operational service surface can still retain any earlier current
rows; the continuity view should expose the source and cutover rule clearly.

## Metric Mapping

Metrics that can be mapped with reasonable confidence:

| continuity metric | legacy source column/expression | current source column/expression |
| --- | --- | --- |
| `case_tested_count` | `examined` | `case_tested_count` |
| `case_positive_count` | `pf + pv + mix` | `case_positive_count` |
| `case_positive_pf_count` | `pf` | `case_positive_pf_count` |
| `case_positive_pv_count` | `pv` | `case_positive_pv_count` |
| `case_positive_mixed_count` | `mix` | `case_positive_mixed_count` |
| `case_simple_count` | `simple_malaria` | `case_simple_count` |
| `case_severe_count` | `severe_malaria` | `case_severe_count` |
| `case_managed_treatment_count` | `malaria_treatment` | `case_managed_treatment_count` |
| `case_referral_count` | `referral` | `case_referral_count` |
| `probable_cases` | `probable_cases` | no exact current service equivalent |

Do not force `probable_cases` into current positive/tested case definitions.
Keep it as a separate legacy-continuity metric unless an owner confirms the
business definition.

Awareness fields:

```text
sessions1, beneficiaries1
sessions2, beneficiaries2
sessions3, beneficiaries3
```

Keep these as legacy awareness channel 1/2/3 until a source dictionary confirms
the exact topic mapping. Do not rename them to LSM, ITN usage, or malaria
transmission in the BI layer without confirmation.

Stock fields:

```text
rdt_month_start_balance, rdt_received, rdt_consumed, rdt_corrupted, rdt_balance
al_month_start_balance, al_received, al_consumed, al_corrupted, al_balance
s_month_start_balance, s_received, s_consumed, s_corrupted, s_balance
```

Keep these in the legacy fact if needed, but do not mix them into
`chv_stock_pressure_month_fact`. The current stock-pressure surface uses
event-derived latest known stock position and case context; the legacy table is
monthly aggregate stock reporting.

Observed legacy negative stock values:

| field group | observation |
| --- | --- |
| RDT balance/received/opening | negative values exist |
| AL balance/received/opening | negative values exist |
| consumed/corrupted case metrics | nonnegative in current profile |

Negative stock values should be retained as source values and handled by a
legacy quality field, not silently corrected in the continuity surface.

## Common Ground Strategy

The clean common ground is not the full current-system contract. The common
ground is the smallest analytical contract that both sources can honestly
support.

Minimum common contract:

```text
period_start_date + CHV code + source contract + comparable monthly metrics
```

Supported by both legacy and current sources:

| contract area | common field | legacy source | current source |
| --- | --- | --- | --- |
| time | `period_start_date` | monthly row date | monthly rollup date |
| CHV identity | `chv_code` | `chv_malaria_data.chv_code` | normalized current CHV/team code |
| district context | `district_code`, `district_name` | source-stated legacy district | current roster/event district |
| tested | `case_tested_count` | `examined` | `case_tested_count` |
| positives | `case_positive_count` | `pf + pv + mix` | `case_positive_count` |
| species/type positives | PF/PV/mixed columns | `pf`, `pv`, `mix` | current positive subtype counts |
| management | treated/referred/severe/simple | legacy monthly columns | current service monthly columns |
| source | `source_contract` | `legacy_monthly` | `current_event_rollup` |

Not in the minimum common contract:

- event/submission identity.
- current assignment UID.
- current catchment UID/code.
- current inferred HF/TFC.
- current stock-pressure carry-forward fields.
- source-row drilldown for legacy monthly metrics.

Those fields can still exist in source-specific marts or enrichment layers, but
they should not be required for the continuity contract.

## Standard Integration Options

### Option A: Separate Facts + Common Aggregate Mart

This is the recommended path.

Pattern:

```text
legacy monthly fact
current event-derived fact
        ↓
common CHV-month continuity mart
```

How it works:

- Keep each source in its own fact table with its own contract.
- Roll both to the shared CHV/month metric contract.
- Union the rolled rows into one continuity mart with `source_contract`.
- Use a documented cutover rule to avoid double counting overlap months.

Why it is clean:

- source-specific facts stay auditable.
- dashboard users get one long-run trend dataset.
- the common mart contains only metrics both sources can support.
- future source fixes can rebuild one side without rewriting the other side's
  contract.

### Option B: Conformed CHV Code Dimension + Separate Facts

Pattern:

```text
conformed CHV code dimension
        ↙                 ↘
legacy monthly fact     current service fact
```

How it works:

- Create a small CHV code identity dimension or lookup.
- Use it to align CHV code labels, names, and current code match confidence.
- Keep facts separate and let BI query either source or a controlled mart.

Why it is clean:

- useful when identity continuity is the main need.
- avoids forcing current operational fields onto legacy rows.
- supports source-specific dashboards and shared filters by CHV code.

Limit:

- it does not by itself solve metric continuity. A mart is still needed for
  easy long-run trend charts.

### Option C: Bridge/Enrichment Layer For Inferred Administration

Pattern:

```text
legacy CHV code
    → current-code bridge
    → current-inferred admin context
```

How it works:

- Keep legacy rows source-faithful.
- Add a separate bridge that maps legacy CHV code to current CHV code.
- Add current inferred HF/TFC/catchment only as clearly named enrichment.

Use when:

- users need filters like current HF or TFC on long-run CHV trends.
- the program accepts the stable-administration assumption.

Required column naming:

```text
current_inferred_hf_code
current_inferred_tfc_code
admin_inference_basis
admin_inference_confidence
```

Why it is clean:

- it gives useful filters without claiming the legacy source contained those
  relationships.
- the enrichment can be changed or replaced when dated historical assignments
  are available.

### Option D: Full Historical Assignment Snapshot

Pattern:

```text
legacy monthly fact
    → historical CHV assignment snapshot
    → historical catchment/HF/TFC context
```

How it works:

- Build or import a dated historical assignment table.
- Join each legacy month to the assignment valid for that month.
- Expose historical admin context as source-backed, not inferred.

This is the strongest contract, but it needs a real dated historical source or
an approved reconstruction process. It is not required for basic continuity
trends.

## Recommended Path

Use Options A + B first:

1. Create a source-faithful legacy monthly fact.
2. Create a conformed CHV code lookup with identity confidence.
3. Create a narrow continuity mart at `source_contract + period_start_date +
   chv_code`.
4. Apply a cutover rule so legacy and current data do not double count.

Add Option C only when dashboard users need current HF/TFC filters for legacy
periods. Keep those fields explicitly labeled as inferred current
administration.

Do not jump directly to Option D unless a dated historical assignment source is
available or the program formally approves a reconstruction.

## Recommended Objects For Later Build

### 1. Legacy monthly fact

Suggested object:

```text
iccm_work.chv_legacy_malaria_month_fact
```

Suggested grain:

```text
chv_code + period_start_date
```

Suggested key:

```text
md5('legacy_month|' || chv_code || '|' || period_start_date)
```

Suggested columns:

| column | purpose |
| --- | --- |
| `source_table` | constant `iccm.chv_malaria_data` |
| `source_system` | constant `legacy_iccm_monthly` |
| `period_start_date`, `year`, `month` | monthly time grain |
| `legacy_chv_code` | source CHV code |
| `legacy_chv_full_name` | source CHV name |
| `legacy_chv_no` | source CHV number |
| `legacy_district_code`, `legacy_district_name`, `legacy_district_name_ar` | source geography |
| mapped case metrics | continuity-compatible service metrics |
| legacy awareness channel metrics | channel 1/2/3 until topic names are verified |
| legacy stock metrics | source monthly stock metrics |
| `legacy_quality_flag` | row-level quality class for null/negative/unusual source values |

Do not include current assignment, catchment, HF, TFC, or app-user columns in
this base legacy fact.

### 2. High-confidence current-code identity bridge

If useful, create a separate lookup:

```text
iccm_work.chv_legacy_code_current_lookup
```

This lookup can bridge `legacy_chv_code` to the current roster CHV code for
CHV-level continuity. It should carry an identity confidence label, for example
`HIGH_CONFIDENCE_CODE_MATCH`.

The lookup should not backfill current catchment, HF, or TFC fields into legacy
rows unless those relationships are later rebuilt from a dated historical
assignment source.

If the program approves the stable-administration assumption, a separate
enrichment can expose current-inferred administration for legacy CHV codes, but
its columns should be named accordingly, for example:

```text
current_inferred_hf_code
current_inferred_tfc_code
admin_inference_basis = 'current_roster_code_match'
admin_inference_confidence = 'PROGRAM_CONFIRMED_STABLE_ADMIN'
```

These fields can support filtering and continuity analysis, while preserving
the distinction between source-stated history and inferred administration.

### 3. Continuity BI view

Suggested object:

```text
iccm_work.chv_service_continuity_month_fact
```

Suggested grain:

```text
source_contract + period_start_date + chv_code
```

Suggested `source_contract` values:

| value | meaning |
| --- | --- |
| `legacy_monthly` | `iccm.chv_malaria_data`, monthly source rows |
| `current_event_rollup` | `chv_service_volume_month_fact`, event-derived monthly CHV/catchment rows rolled to CHV/month |

This view should include only comparable service metrics and should carry a
source/cutover column. It should not expose current catchment/HF filters for
legacy rows.

## Superset Use

Use the continuity view for long-run trend charts only:

- tested cases by month.
- positive cases by month.
- positivity rate by month using ratio of sums.
- treated cases by month.
- referrals by month.
- optional legacy awareness channel trends if topic names are confirmed.

Keep operational drilldown dashboards on the current `iccm_work` surfaces:

- `chv_service_volume_month_fact`
- `chv_stock_pressure_month_fact`
- `chv_admin_context`
- `chv_hf_catchment_support_slice`

Dashboard labels should make the source handoff visible. A chart covering
2018-2026 should not imply that every point came from the same collection
workflow.

## What Not To Do

- Do not append legacy monthly rows into `chv_service_volume_month_fact`.
- Do not join legacy rows to current catchment/HF/TFC context by CHV code and
  present that as historical administration.
- Do not compare legacy stock balance fields to current stock-pressure fields
  as if they have the same contract.
- Do not use legacy `probable_cases` as a replacement for current
  `case_positive_count`.
- Do not average row-level positivity rates; use ratio of summed positives to
  summed tested cases.

## Later Validation Checklist

Before building Superset assets from the continuity view:

- row parity from `iccm.chv_malaria_data` to the legacy fact.
- no duplicate `legacy_chv_code + period_start_date` keys.
- yearly/monthly totals reconcile for tested, positives, treated, referral,
  and retained stock fields.
- continuity view excludes legacy rows after the approved cutover.
- continuity view excludes current rows before the approved cutover unless an
  explicit exception is documented.
- dashboard metrics are source-filterable by `source_contract`.
