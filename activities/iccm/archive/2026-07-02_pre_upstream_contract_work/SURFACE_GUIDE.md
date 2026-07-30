# ICCM / CHV Analytics Surface Guide

Date: 2026-07-01

This guide is for Superset datasets, dashboards, and ad hoc analytics built
from the current ICCM/CHV working surfaces.

Use `iccm_work` as the analytics source. Do not build routine dashboards
directly from `public`, `pivot`, the legacy pre-2026 `iccm` schema, or legacy
Superset assets unless the task is source QA or an explicit migration.

## Start Here

For current dashboard work:

- use `iccm_work.chv_service_volume_month_fact` for monthly CHV case and
  awareness service volume.
- use `iccm_work.chv_reporting_readiness_month_fact` for active-current CHV
  denominators, direct-submission rates, current user linkage,
  no-reporting-evidence CHVs, and TFC admin/support evidence beside direct CHV
  reporting.
- use `iccm_work.chv_stock_pressure_month_fact` for monthly stock pressure,
  latest known RDT/ACT position, and stock-versus-case risk.
- use `iccm_work.chv_admin_context` for one-row-per-active-CHV administration
  filters: inferred administering HF and inferred TFC/coordinator context.
- use `iccm_work.chv_submitted_work_fact` for source-row drilldown,
  reconciliation, and new durable surface design.
- use `iccm_work.chv_assignment_roster` for current CHV assignment, catchment,
  and organization hierarchy context.
- use `iccm_work.chv_supervision_visit_fact`,
  `iccm_work.chv_monthly_tfc_support_fact`, and
  `iccm_work.chv_hf_catchment_support_slice` as support surfaces.

The first dashboard lane should start with observed monthly service volume and
stock pressure. TFC, supervision, and HF grouping can explain operations, but
they do not redefine CHV-submitted service totals.

## Surface Map

```mermaid
flowchart TB
  ROSTER[chv_assignment_roster<br/>current CHV assignment and catchment context]
  SUBMITTED[chv_submitted_work_fact<br/>atomic CHV-submitted work]
  SERVICE[chv_service_volume_month_fact<br/>monthly case and awareness service volume]
  READY[chv_reporting_readiness_month_fact<br/>active CHV/month reporting readiness]
  PRESSURE[chv_stock_pressure_month_fact<br/>monthly stock pressure and latest stock position]
  ADMIN[chv_admin_context<br/>one-row-per-active-CHV admin context]
  SUP[chv_supervision_visit_fact<br/>CHV as supervision target]
  TFC[chv_monthly_tfc_support_fact<br/>monthly district/coordinator support]
  HF[chv_hf_catchment_support_slice<br/>CHV catchment to HF support slice]

  ROSTER --> SUBMITTED
  SUBMITTED --> SERVICE
  SUBMITTED --> PRESSURE
  ROSTER --> HF
  ROSTER --> ADMIN
  HF --> ADMIN
  ADMIN --> READY
  SUBMITTED --> READY
  TFC --> READY
  SERVICE -. aggregate before HF grouping .-> HF
  PRESSURE -. aggregate before HF grouping .-> HF
  ADMIN -. one CHV filter context .-> SERVICE
  ADMIN -. one CHV filter context .-> PRESSURE
  SUP -. support lane .-> SERVICE
  TFC -. support lane .-> SERVICE
```

The main rule is simple: atomic submissions, monthly service volume, stock
pressure, supervision, TFC support, and HF relationships have different grains.
Choose the table that already matches the question.

## Current Tables

| table | analytics role | primary date |
| --- | --- | --- |
| `chv_assignment_roster` | current CHV assignment, catchment, organization, and user-linkage context | none |
| `chv_admin_context` | one-row-per-active-CHV inferred administration context for HF/TFC filtering | none |
| `chv_submitted_work_fact` | atomic CHV-submitted awareness, case-register, and stock source rows | `business_date` |
| `chv_service_volume_month_fact` | monthly case and awareness service metrics | `period_start_date` |
| `chv_reporting_readiness_month_fact` | active-current CHV/month reporting denominator, current user linkage, direct CHV evidence, and TFC support evidence | `period_start_date` |
| `chv_stock_pressure_month_fact` | monthly stock activity, latest stock position, and stock pressure flags | `period_start_date` |
| `chv_supervision_visit_fact` | supervision/support visits where CHV is the target | `business_date` |
| `chv_monthly_tfc_support_fact` | monthly TFC support and reconciliation lane | `business_month` |
| `chv_hf_catchment_support_slice` | HF-facing grouping after CHV metrics are already aggregated | none |

Current orientation counts from the 2026-07-01 build:

| table | rows | min date | max date |
| --- | ---: | --- | --- |
| `chv_assignment_roster` | 2,699 |  |  |
| `chv_submitted_work_fact` | 7,407 | 2025-02-09 | 2026-06-30 |
| `chv_service_volume_month_fact` | 493 | 2025-02-01 | 2026-06-01 |
| `chv_stock_pressure_month_fact` | 490 | 2025-02-01 | 2026-06-01 |
| `chv_reporting_readiness_month_fact` | 34,323 | 2025-02-01 | 2026-06-01 |
| `chv_admin_context` | 2,019 |  |  |
| `chv_supervision_visit_fact` | 473 | 2025-11-02 | 2025-12-30 |
| `chv_monthly_tfc_support_fact` | 1,240 | 2026-01-01 | 2026-05-01 |
| `chv_hf_catchment_support_slice` | 2,670 |  |  |

Treat these counts as orientation only. Rebuild and recheck after upstream
source refreshes when current values matter.

CHV display names come from `public.app_user.first_name` through
`junction_relations.junction_team_user`. The service and stock surfaces expose
`chv_app_user_first_names` as text; the admin context also exposes
`tfc_app_user_first_names`. A normal one-user team shows one name. If a team has
multiple linked app users, the names are preserved in the same text field with
` | ` as the delimiter.

## Table Choice

| question | start from | reason |
| --- | --- | --- |
| How many cases were tested, positive, treated, or referred by month? | `chv_service_volume_month_fact` | It is already monthly and additive at CHV/catchment grain. |
| How many awareness sessions or beneficiaries were reported by month? | `chv_service_volume_month_fact` | Awareness service volume uses the same monthly grain. |
| What percent of active-current CHVs submitted directly this month? | `chv_reporting_readiness_month_fact` | It has one active CHV per month, so no-reporting-evidence CHVs are visible. |
| Which CHVs have an activated user, no reporting evidence, TFC evidence without direct submission, or both direct and TFC evidence? | `chv_reporting_readiness_month_fact` | It keeps current user linkage and reporting evidence statuses at CHV/month grain. |
| Which CHVs had cases with weak RDT or ACT stock signals? | `chv_stock_pressure_month_fact` | It compares cases to latest known stock position as of month end. |
| How can monthly CHV metrics be filtered by administering HF or TFC/coordinator? | `chv_admin_context` | It is one row per active CHV and avoids duplicating CHV/month facts. |
| Where did a case form directly record treatment stockout? | `chv_service_volume_month_fact` or `chv_stock_pressure_month_fact` | Both carry the direct case-register stockout count. |
| What happened in a specific submitted form? | `chv_submitted_work_fact` | It preserves source row identity and form lineage. |
| Which CHVs were supervised? | `chv_supervision_visit_fact` | CHV is the target, supervisor team is the actor. |
| What did district/coordinator TFC reports say for a CHV/month? | `chv_monthly_tfc_support_fact` | TFC is a support/reconciliation lane, not the CHV source of truth. |
| How can CHV catchments be viewed by HF relationship? | `chv_hf_catchment_support_slice` | Join only after aggregating CHV metrics to CHV/catchment grain; multiple-HF catchments are relationship expansion. |
| What is the current CHV roster and catchment hierarchy? | `chv_assignment_roster` | It is the current-system roster and hierarchy surface. |

## Core Analytics Rules

Absence of a submitted source row is not zero service activity in the observed
service table. Use `chv_reporting_readiness_month_fact` when the question needs
the active-current-CHV denominator, no-reporting-evidence CHVs,
direct-submission rate, or TFC support evidence.

Current calendar-month views are observed month-to-date. Do not compare a
current partial month to prior complete months without labeling it as
month-to-date.

Use ratios from summed numerators and denominators:

```sql
sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)
```

Population-based incidence is not part of the current approved dashboard
contract. The CHV/catchment denominator context is preserved in
[INCIDENCE_CONTEXT_NOTE.md](./provenance/INCIDENCE_CONTEXT_NOTE.md) for a later
dedicated build.

Legacy monthly continuity from `iccm.chv_malaria_data` should be brought through
a separate continuity surface, not appended to current event-derived service
facts. The deferred contract is captured in
[LEGACY_MONTHLY_CONTINUITY_NOTE.md](./provenance/LEGACY_MONTHLY_CONTINUITY_NOTE.md).

Direct stockout means the case-register treatment stockout field. Stocktake
indicators are stock pressure or stock-position context; they are not confirmed
stockout by themselves.

Do not join different source topics at source-row grain:

- do not join individual case rows to stock rows.
- do not join awareness rows to case rows.
- do not union supervision or TFC support rows into CHV-submitted work.
- do not attach HF directly to atomic submitted-work rows.

For cross-topic analysis, use the monthly CHV/catchment grain first, then
compare service, stock pressure, and support context.

## Reporting Readiness Surface

Use `iccm_work.chv_reporting_readiness_month_fact` for rollout,
direct-submission-rate, and no-reporting-evidence analytics.

Grain:

- one active current CHV team/month.
- month is Gregorian month.
- no catchment or assignment dimensions, because a CHV can have many
  catchments/assignments.
- direct CHV metrics keep the same names as service volume when they mean the
  same thing.
- TFC support values use `tfc_*` names and are not merged into direct CHV
  service truth.
- CHV identity, current user linkage, HF, TFC, district, and governorate
  columns are current admin/roster context repeated across the month spine.
  They are not a dated history of app onboarding or assignment changes.

Core dimensions:

- `period_start_date`, `period_end_date`
- `chv_team_uid`, `chv_team_code`, `chv_code_current`, `chv_team_name`
- `chv_app_user_first_names`, `tfc_app_user_first_names`
- `district_org_unit_uid`, `district_org_unit_code`,
  `district_org_unit_name`
- `governorate_org_unit_uid`, `governorate_org_unit_code`,
  `governorate_org_unit_name`
- `admin_hf_code`, `admin_hf_name`, `tfc_team_uid`, `tfc_team_code`,
  `tfc_team_name`
- `current_user_linkage_status`, `reporting_evidence_status`

Core direct CHV metrics:

- `submitted_event_count`
- `submission_count`
- `case_row_count`
- `case_tested_count`
- `case_positive_count`
- `case_managed_treatment_count`
- `case_referral_count`
- `awareness_session_count`
- `awareness_beneficiaries_total`
- `stock_report_count`

Core TFC support metrics:

- `tfc_support_report_count`
- `tfc_confirmed_positive_count`
- `tfc_mrdt_tested_count`
- `tfc_treated_case_count`
- `tfc_referred_case_count`
- `tfc_mrdt_stockout_report_count`
- `tfc_act_stockout_report_count`
- `tfc_education_session_count`
- `tfc_education_beneficiary_count`

Recommended Superset metrics:

```sql
count(DISTINCT chv_team_uid)
```

```sql
count(DISTINCT chv_team_uid) FILTER (
  WHERE current_user_linkage_status = 'has_activated_user'
)
```

```sql
count(DISTINCT chv_team_uid) FILTER (WHERE direct_submission_flag)
```

```sql
count(DISTINCT chv_team_uid) FILTER (WHERE direct_service_activity_flag)
```

```sql
count(DISTINCT chv_team_uid) FILTER (WHERE tfc_support_evidence_flag)
```

```sql
count(DISTINCT chv_team_uid) FILTER (
  WHERE direct_or_tfc_reporting_evidence_flag
)
```

```sql
count(DISTINCT chv_team_uid) FILTER (
  WHERE tfc_evidence_without_direct_submission_flag
)
```

```sql
count(DISTINCT chv_team_uid) FILTER (
  WHERE reporting_evidence_status = 'no_reporting_evidence'
)
```

```sql
count(DISTINCT chv_team_uid) FILTER (WHERE direct_submission_flag)::numeric
/ nullif(count(DISTINCT chv_team_uid), 0)
```

```sql
count(DISTINCT chv_team_uid) FILTER (
  WHERE direct_or_tfc_reporting_evidence_flag
)::numeric
/ nullif(count(DISTINCT chv_team_uid), 0)
```

The denominator for reporting rates is active-current CHVs in this table, not
observed service rows. For service-volume trends, still use
`chv_service_volume_month_fact`.

## Main Service Surface

Use `iccm_work.chv_service_volume_month_fact` for the service-delivery and
executive dashboards.

Grain:

- one CHV assignment/catchment/month with observed case or awareness activity.
- month is Gregorian month.
- no stock-pressure columns.
- no roster-only CHV/month rows.
  Use `chv_reporting_readiness_month_fact` when CHV/month rows with no
  reporting evidence are part of the question.

Time fields:

- primary Superset time column: `period_start_date`
- period end: `period_end_date`
- calendar support: `greg_year`, `greg_month`, `iso_year`, `iso_week_no`,
  `iso_week_start_date`, `iso_week_end_date`

Core metrics:

- `submitted_event_count`
- `submission_count`
- `active_service_day_count`
- `case_row_count`
- `case_tested_count`
- `case_not_tested_count`
- `case_test_negative_count`
- `case_positive_count`
- `case_positive_pf_count`
- `case_positive_pv_count`
- `case_positive_mixed_count`
- `case_simple_count`
- `case_severe_count`
- `case_managed_treatment_count`
- `case_referral_count`
- `case_referral_with_first_dose_count`
- `case_medicine_given_count`
- `case_treatment_stockout_count`
- `case_under_5_count`
- `awareness_session_count`
- `awareness_beneficiaries_total`
- `business_date_quality_issue_count`
- `case_age_quality_issue_count`
- `roster_unmatched_count`

Recommended Superset metrics:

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

## Stock Pressure Surface

Use `iccm_work.chv_stock_pressure_month_fact` for stock-risk follow-up and
service interpretation.

Grain:

- one CHV assignment/catchment/month with observed case or stock activity.
- latest RDT/ACT stock position is carried forward as of month end.
- stock pressure flags compare service volume to latest known stock position.

Use this surface to answer:

- cases in the selected month, or current month-to-date, versus latest known
  RDT position.
- positive or treated cases in the selected month, or current month-to-date,
  versus latest known ACT position.
- cases with no prior stock position.
- cases with stale stock position.
- cases with zero latest stock position.
- direct treatment stockout from the case register.
- stock reports, commodity rows, repeated reports, and quantity exceptions.

Recommended Superset metrics:

- `sum(case_tested_count)`
- `sum(case_positive_count)`
- `sum(case_managed_treatment_count)`
- `sum(case_treatment_stockout_count)`
- `sum(stock_report_count)`
- `sum(stock_commodity_row_count)`
- `sum(stock_rdt_stocktake_quantity)`
- `sum(stock_act_stocktake_quantity_without_extreme)`
- stock-position age and pressure-flag counts using chart filters or boolean
  expressions.

## Drilldown Surface

Use `iccm_work.chv_submitted_work_fact` when the dashboard needs source-level
detail.

Work types:

- `awareness`
- `case_register`
- `stock_consumption`

Time fields:

- analytical date: `business_date`
- analytical month: `business_month`
- operational timestamps: `start_time`, `created_at`,
  `submission_creation_time`

Most dashboard KPIs should not be built directly from this table. Use it for
detail tables, reconciliation checks, and new durable table design.

## Support Surfaces

Use `chv_supervision_visit_fact` for supervision visits and support activity.
Use `chv_monthly_tfc_support_fact` for district/coordinator monthly support and
reconciliation. Keep both as support lanes.

Use `chv_hf_catchment_support_slice` only after CHV metrics have been
aggregated to CHV/catchment/month.

Use `chv_admin_context` for one-row-per-CHV administering-HF filters. Use the
HF slice only when the analysis intentionally needs catchment-HF relationship
attribution; if a catchment maps to multiple HFs, the same CHV/catchment metric
can appear once per HF unless the dashboard applies an attribution rule.

Use TFC/coordinator filters as district-boundary responsibility context. TFC is
not the same relationship as administering HF: TFC is encoded by the
district/coordinator assignment to CHV codes, while HF context is inferred from
CHV catchments through the HF catchment bridge.

Example HF grouping pattern:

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

## Superset Datasets

Current saved Superset datasets for ICCM/CHV dashboard work:

| Superset dataset | ID | source table | time column | default filters |
| --- | ---: | --- | --- | --- |
| `iccm_chv_service_volume_month` | 154 | `iccm_work.chv_service_volume_month_fact` | `period_start_date` | none |
| `iccm_chv_reporting_readiness_month` | 155 | `iccm_work.chv_reporting_readiness_month_fact` | `period_start_date` | none |
| `iccm_chv_stock_pressure_month` | 152 | `iccm_work.chv_stock_pressure_month_fact` | `period_start_date` | none |
| `iccm_chv_submitted_work_drilldown` | 150 | `iccm_work.chv_submitted_work_fact` | `business_date` | one `work_type` at a time |
| `iccm_chv_assignment_roster` | 151 | `iccm_work.chv_assignment_roster` | none | `roster_active_flag = true` for active-roster views |
| `iccm_chv_monthly_tfc_support` | 153 | `iccm_work.chv_monthly_tfc_support_fact` | `business_month` | none |

Create additional datasets only when a dashboard section needs them. Register
saved datasets, charts, and dashboards in
`activities/iccm/dashboards/MCP_WORK_REGISTRY.md`.

Name new ICCM Superset datasets with the `iccm_...` prefix.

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
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/22_build_chv_admin_context.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/23_check_chv_admin_context.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/24_build_chv_reporting_readiness_month_fact.sql
psql -d datarun_meta -v ON_ERROR_STOP=1 -f scripts/iccm/25_check_chv_reporting_readiness_month_fact.sql
```

Before rebuilds that depend on pivots, run the source-readiness profile if
freshness is uncertain:

```bash
psql -d datarun_meta -v ON_ERROR_STOP=1 -f activities/iccm/scripts/01_profile_iccm_context.sql
```

SSH from within the same network:

```bash
ssh -o BatchMode=yes nmcp@postgresql.lab "sudo -u postgres psql -d datarun_meta -v ON_ERROR_STOP=1" < scripts/iccm/25_check_chv_reporting_readiness_month_fact.sql
```

## Caveats

- The `public` schema is the current system sync and can be fresher than pivot
  facts.
- The legacy `iccm` schema is pre-2026 historical context, not the current CHV
  identity source.
- CHV codes are operational labels and can be reused. Use `chv_team_uid` and
  `assignment_scope_key` where stable current-system identity matters.
- Stock pressure is operational risk/context unless it comes from direct
  case-register stockout.
- `chv_admin_context` only assigns an administering HF when the inferred
  CHV-catchment-HF evidence resolves to one HF. Ambiguous CHVs are left
  unresolved for review.
- Some columns can expose user labels, phone numbers, or target names. Hide
  those columns in general Superset datasets unless a dashboard explicitly needs
  them and access is appropriate.
