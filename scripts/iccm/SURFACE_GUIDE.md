# ICCM / CHV Analytics Surface Guide

Date: 2026-06-30

This is the current guide for Superset datasets, dashboards, and ad hoc
analytics from the ICCM/CHV surfaces.

Use the tables in:

```sql
iccm_work
```

Do not build routine dashboards directly from `public`, `pivot`, the legacy
pre-2026 `iccm` schema, or legacy Superset assets unless the task is source QA
or explicit migration.

## Short Answer

For current dashboard work:

- use `iccm_work.chv_service_volume_month_fact` for observed monthly CHV case
  and awareness service volume.
- use `iccm_work.chv_stock_pressure_month_fact` for latest known RDT/ACT stock
  position, stock pressure, and stock-versus-case risk.
- use `iccm_work.chv_submitted_work_fact` only for event/source drilldown,
  source reconciliation, and new durable surfaces.
- use `iccm_work.chv_assignment_roster` for current CHV roster and catchment
  hierarchy.
- use `iccm_work.chv_supervision_visit_fact` and
  `iccm_work.chv_monthly_tfc_support_fact` as separate support lanes.
- use `iccm_work.chv_hf_catchment_support_slice` only after CHV metrics are
  already aggregated to CHV/catchment grain.

Do not use `iccm_work.chv_period_fact` for current dashboard work. It is marked
for removal because its generic day/month period contract mixes service volume,
stock movement, and old dashboard convenience assumptions. Treat it only as a
historical design question until it is dropped or replaced.

Do not use `iccm_work.chv_completeness_fact` for current dashboard work. It is
marked for removal because its expected-reporting contract does not match the
observed CHV submission pattern.

## Surface Map

```mermaid
flowchart TB
  ROSTER[chv_assignment_roster<br/>current CHV assignment/catchment roster]
  SUBMITTED[chv_submitted_work_fact<br/>atomic CHV-submitted work]
  SERVICE[chv_service_volume_month_fact<br/>observed monthly case and awareness service volume]
  PRESSURE[chv_stock_pressure_month_fact<br/>observed monthly stock pressure]
  SUP[chv_supervision_visit_fact<br/>CHV as supervision target]
  TFC[chv_monthly_tfc_support_fact<br/>monthly district/coordinator support]
  HF[chv_hf_catchment_support_slice<br/>CHV catchment to HF support slice]
  PERIOD[chv_period_fact<br/>marked for removal]
  COMPLETE[chv_completeness_fact<br/>marked for removal]

  ROSTER --> SUBMITTED
  SUBMITTED --> SERVICE
  SUBMITTED --> PRESSURE
  ROSTER --> HF
  SERVICE -. aggregate before HF grouping .-> HF
  PRESSURE -. aggregate before HF grouping .-> HF

  SUP -. support lane only .-> SERVICE
  TFC -. reconciliation lane only .-> SERVICE
  PERIOD -. do not depend on .-> SERVICE
  COMPLETE -. do not depend on .-> SERVICE
```

The main rule is simple: atomic submitted work, monthly service volume, stock
pressure, supervision, monthly TFC support, and HF relationships have different
grains. Do not combine them into one row-level table.

## Current Build Snapshot

These counts are from the current built tables on 2026-06-30. They are useful
for orientation, not permanent expected counts.

| table | rows | entity count | catchments | min date | max date | status |
| --- | ---: | ---: | ---: | --- | --- | --- |
| `chv_assignment_roster` | 2,699 | 2,048 CHV teams | 2,406 |  |  | current |
| `chv_submitted_work_fact` | 7,281 | 237 CHV teams | 247 | 2025-02-09 | 2026-06-29 | current atomic source |
| `chv_service_volume_month_fact` | 488 | 232 CHV teams | 242 | 2025-02-01 | 2026-06-01 | current service surface |
| `chv_stock_pressure_month_fact` | 485 | 232 CHV teams | 241 | 2025-02-01 | 2026-06-01 | current stock pressure surface |
| `chv_supervision_visit_fact` | 473 | 241 target CHV codes |  | 2025-11-02 | 2025-12-30 | support lane |
| `chv_monthly_tfc_support_fact` | 1,240 | 332 target CHV codes |  | 2026-01-01 | 2026-05-01 | support lane |
| `chv_hf_catchment_support_slice` | 2,670 | 2,019 CHV teams | 2,406 |  |  | support slice |
| `chv_period_fact` | 3,121 | 237 CHV teams | 247 | 2025-02-01 | 2026-06-29 | marked for removal |
| `chv_completeness_fact` | present in DB |  |  |  |  | marked for removal |

Useful current breakdowns:

| section | label | rows | secondary count |
| --- | --- | ---: | ---: |
| submitted work | `awareness` | 1,227 | 1,227 submissions |
| submitted work | `case_register` | 4,125 | 4,125 submissions |
| submitted work | `stock_consumption` | 1,929 | 439 submissions |
| service volume month | all service | 488 | 5,352 submitted events |
| stock pressure month | all pressure | 485 | 4,125 case rows / 439 stock reports |
| supervision | `supervision_502` | 228 | 228 visits |
| supervision | `supporting_supervision_501` | 245 | 245 visits |
| HF support | `MATCHED_RESOLVED_HF` | 2,669 | 2,405 catchments |
| HF support | `UNMATCHED_CHV_CATCHMENT` | 1 | 1 catchment |

## Table Choice

| question | start from | why |
| --- | --- | --- |
| How many cases were tested, positive, treated, or referred? | `chv_service_volume_month_fact` | Monthly observed service aggregate at CHV/catchment grain. |
| How many awareness sessions or beneficiaries were reported? | `chv_service_volume_month_fact` | Awareness service volume is additive at the same monthly service grain. |
| Which CHVs had cases with weak stock signals? | `chv_stock_pressure_month_fact` | Stock pressure uses latest known stock position as of month end. |
| What happened in a specific submitted form? | `chv_submitted_work_fact` | Atomic source-row/event grain with lineage. |
| Which CHVs were supervised? | `chv_supervision_visit_fact` | CHV is the target, supervisor team is the actor. |
| What did district/coordinator TFC reports say for a CHV/month? | `chv_monthly_tfc_support_fact` | Monthly support/reconciliation lane. |
| How can CHV catchments be viewed by administering HF? | `chv_hf_catchment_support_slice` | Use only after aggregation to CHV/catchment month. |
| What is the current CHV roster and catchment hierarchy? | `chv_assignment_roster` | Current system assignment/catchment surface. |
| Should we use the old period table? | no | `chv_period_fact` is marked for removal and should not determine current design. |

## Core Rules

Absence of a submitted row is not zero work and is not a reporting failure by
default. Do not manufacture expected rows for case, awareness, or stock metrics
unless a separate approved expected-reporting contract exists.

Use ratios from sums, not averages of row-level rates.

```sql
sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)
```

Stockout is confirmed only when it comes from the case-register treatment
stockout field. Stocktake-derived indicators are stock pressure/risk context,
not confirmed stockout.

Do not make row-level cross-topic joins.

- Do not join individual case rows to stock rows.
- Do not join awareness rows to case rows.
- Do not union supervision or TFC support rows into CHV-submitted work.
- Do not attach HF directly to atomic submitted-work rows.

For cross-topic analytics, aggregate to CHV/catchment/month first, then compare
metrics at that common grain.

## Table Reference

### `chv_submitted_work_fact`

Use for atomic CHV-submitted work, source drilldown, and building new durable
surfaces.

Grain:

- one source row/event from CHV-submitted work.
- unique source identity: `event_id` and `source_row_id`.

Work types:

- `awareness`
- `case_register`
- `stock_consumption`

Time fields:

- primary analytical date: `business_date`
- month: `business_month`
- operational timestamps: `start_time`, `created_at`,
  `submission_creation_time`

Most dashboards should use `chv_service_volume_month_fact` or
`chv_stock_pressure_month_fact` instead of this atomic table. Use this table
when users need source-level drilldown, detailed QA, or form-level lineage.

### `chv_service_volume_month_fact`

Use as the main current service-volume table for case and awareness dashboards.

Grain:

- one CHV assignment/catchment/month with observed case or awareness activity.
- no roster-month rows are generated for CHVs with no observed service work.

Time fields:

- primary Superset time column: `period_start_date`
- period end: `period_end_date`
- calendar fields: `greg_year`, `greg_month`, `iso_year`, `iso_week_no`,
  `iso_week_start_date`, `iso_week_end_date`

Core metrics:

- reporting volume: `submitted_event_count`, `submission_count`,
  `active_service_day_count`
- cases: `case_row_count`, `case_tested_count`, `case_not_tested_count`,
  `case_test_negative_count`, `case_positive_count`, `case_positive_pf_count`,
  `case_positive_pv_count`, `case_positive_mixed_count`, `case_simple_count`,
  `case_severe_count`
- management: `case_managed_treatment_count`, `case_referral_count`,
  `case_referral_with_first_dose_count`, `case_medicine_given_count`,
  `case_treatment_stockout_count`
- age: `case_under_5_count`, age-band counts, `case_age_quality_issue_count`
- awareness: `awareness_session_count`, topic session counts,
  `awareness_beneficiaries_total`, topic beneficiary counts
- quality: `business_date_quality_issue_count`,
  `case_age_quality_issue_count`, `roster_unmatched_count`

Non-goals:

- no stock movement or stock pressure columns.
- no `expected_*`, `missing_*`, or `complete_*` columns.
- no daily period rows.

### `chv_stock_pressure_month_fact`

Use for stock pressure and latest known stock position.

Grain:

- one CHV assignment/catchment/month with observed case or stock activity.

Use:

- compare monthly case volume to latest known RDT/ACT stock position as of
  month end.
- flag cases with no prior, stale, zero, or weak stock position.
- expose direct treatment stockout cases from the case register.

Non-goals:

- no expected denominator.
- no `complete_*`, `missing_*`, or `expected_*` columns.
- no stockout inferred as confirmed from stocktake alone.

### Marked For Removal

`chv_period_fact` is mechanically observed but should not be used as a current
dashboard contract. It mixes day/month period semantics, service volume, and
stock movement in one generic convenience table. Treat it as marked for removal.

`chv_completeness_fact` should not be used. Its expected-reporting contract does
not match the observed submission pattern. Treat it as marked for removal.

### Support Tables

Use `chv_assignment_roster` for current CHV roster and catchment assignments.
Use `chv_supervision_visit_fact` for supervision visits. Use
`chv_monthly_tfc_support_fact` for district/coordinator monthly support and
reconciliation. Use `chv_hf_catchment_support_slice` only after CHV metrics are
already aggregated to CHV/catchment/month.

## Superset Dataset Suggestions

Create these datasets first:

| Superset dataset | source table | time column | default filters |
| --- | --- | --- | --- |
| CHV Service Volume Month | `iccm_work.chv_service_volume_month_fact` | `period_start_date` | none |
| CHV Stock Pressure Month | `iccm_work.chv_stock_pressure_month_fact` | `period_start_date` | none |
| CHV Submitted Work Drilldown | `iccm_work.chv_submitted_work_fact` | `business_date` | one `work_type` at a time |
| CHV Roster | `iccm_work.chv_assignment_roster` | none | `roster_active_flag = true` when viewing active roster |
| CHV Supervision Visits | `iccm_work.chv_supervision_visit_fact` | `business_date` | optional `visit_type` |
| CHV Monthly TFC Support | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` | none |
| CHV HF Catchment Support | `iccm_work.chv_hf_catchment_support_slice` | none | `hf_match_status = 'MATCHED_RESOLVED_HF'` for normal HF grouping |

Do not create or reuse a current Superset dataset on `chv_period_fact` or
`chv_completeness_fact`.

Recommended metrics for `CHV Service Volume Month`:

```sql
sum(submission_count)
```

```sql
sum(case_tested_count)
```

```sql
sum(case_positive_count)
```

```sql
sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)
```

```sql
sum(case_managed_treatment_count)
```

```sql
sum(case_referral_count)
```

```sql
sum(awareness_session_count)
```

```sql
sum(awareness_beneficiaries_total)
```

Recommended metrics for `CHV Stock Pressure Month`:

- tested cases
- positive cases
- treated cases
- direct treatment stockout cases
- latest RDT stocktake quantity
- latest ACT stocktake quantity without extreme
- stock observation age days
- no-prior-stock flags
- stale-stock flags
- zero-latest-stock flags

## Safe Join Patterns

Most dashboards should not need physical joins because
`chv_service_volume_month_fact` and `chv_stock_pressure_month_fact` already
include CHV, catchment, district, and governorate fields.

When HF grouping is needed, aggregate first, then join to
`chv_hf_catchment_support_slice`.

Example monthly cases by HF:

```sql
WITH service_metrics AS (
    SELECT
        period_start_date,
        assignment_scope_key,
        catchment_org_unit_code,
        sum(case_tested_count) AS case_tested_count,
        sum(case_positive_count) AS case_positive_count,
        sum(case_managed_treatment_count) AS case_managed_treatment_count
    FROM iccm_work.chv_service_volume_month_fact
    GROUP BY
        period_start_date,
        assignment_scope_key,
        catchment_org_unit_code
)
SELECT
    s.period_start_date,
    h.hf_code,
    h.hf_name,
    h.district_org_unit_code,
    h.district_org_unit_name,
    sum(s.case_tested_count) AS case_tested_count,
    sum(s.case_positive_count) AS case_positive_count,
    sum(s.case_managed_treatment_count) AS case_managed_treatment_count
FROM service_metrics s
JOIN iccm_work.chv_hf_catchment_support_slice h
    ON h.assignment_scope_key = s.assignment_scope_key
WHERE h.hf_match_status = 'MATCHED_RESOLVED_HF'
  AND NOT h.ppc_has_multiple_facilities_flag
GROUP BY
    s.period_start_date,
    h.hf_code,
    h.hf_name,
    h.district_org_unit_code,
    h.district_org_unit_name;
```

## Date Rules

Use the form-entered business date whenever the table provides it.

| table | primary date for BI |
| --- | --- |
| `chv_submitted_work_fact` | `business_date` |
| `chv_service_volume_month_fact` | `period_start_date` |
| `chv_stock_pressure_month_fact` | `period_start_date` |
| `chv_supervision_visit_fact` | `business_date` |
| `chv_monthly_tfc_support_fact` | `business_month` |
| `chv_assignment_roster` | no analytical date |
| `chv_hf_catchment_support_slice` | no analytical date |

Monthly reporting uses Gregorian months. Weekly fields use ISO weeks from
`dims.dim_calendar`; weeks start on Monday.

## Refresh And Validation Order

After upstream `public` and `pivot` refreshes, rebuild current surfaces in this
order:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/03_build_chv_assignment_roster.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/04_check_chv_assignment_roster.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/05_build_chv_submitted_work_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/06_check_chv_submitted_work_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/20_build_chv_service_volume_month_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/21_check_chv_service_volume_month_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/18_build_chv_stock_pressure_month_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/19_check_chv_stock_pressure_month_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/11_build_chv_supervision_visit_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/12_check_chv_supervision_visit_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/13_build_chv_monthly_tfc_support_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/14_check_chv_monthly_tfc_support_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/16_build_chv_hf_catchment_support_slice.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/17_check_chv_hf_catchment_support_slice.sql
```

Do not run `07_build_chv_period_fact.sql`, `08_check_chv_period_fact.sql`,
`09_build_chv_completeness_fact.sql`, or `10_check_chv_completeness_fact.sql`
for current dashboard work.

Before rebuilds that depend on pivots, run the source-readiness profile if
freshness is uncertain:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/01_profile_iccm_context.sql
```

## Known Caveats

- The `public` schema is the current system sync and can be fresher than pivot
  facts. Rebuild surfaces after upstream refreshes when current numbers matter.
- The legacy `iccm` schema is pre-2026 historical context, not the current CHV
  identity source.
- CHV codes are operational labels and can be reused. Use `chv_team_uid` and
  `assignment_scope_key` where stable current-system identity matters.
- CHVs without submissions should not be converted into zero facts. Use observed
  activity and, where needed, explicitly approved roster/adoption QA queries.
- Stock pressure is operational risk/context unless it comes from direct
  case-register stockout.
- Some columns can expose user labels, phone numbers, or target names. Hide
  those columns in general Superset datasets unless a dashboard explicitly needs
  them and access is appropriate.
- HF relationships are support/intersection analytics. They should not redefine
  CHV work grain or CHV catchment assignment.
