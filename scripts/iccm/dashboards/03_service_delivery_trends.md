# Service Delivery Trends Dashboard

Date: 2026-06-29
Status: planning brief

## Dashboard Job

This dashboard explains what CHVs are reporting about service delivery over
time: testing, positive cases, treatment, referrals, severity, age patterns, and
awareness activity.

The dashboard is for analytical review, not only headline monitoring. It should
help users see whether changes are broad program shifts, localized district
patterns, or CHV/catchment-specific issues.

## Primary Audience

| audience | reason they open this dashboard | likely action |
| --- | --- | --- |
| ICCM program managers | Track service delivery and disease burden | Prioritize technical support or program review |
| M&E analysts | Analyze trends and geography | Prepare interpretation for reports |
| Surveillance/technical leads | Review testing and positivity patterns | Investigate unusual increases or decreases |
| District teams | Compare catchments and CHVs | Follow up with teams showing unusual patterns |

## Decision Questions

| decision | question the dashboard must answer | primary metric family |
| --- | --- | --- |
| Is burden changing? | Are tested and positive cases changing over time? | Case trend |
| Is testing coverage changing? | Are tested and not-tested case counts moving differently? | Testing status |
| Is positivity concentrated? | Which districts/catchments have high positivity? | Positivity rate |
| Are positive cases managed? | Are positives treated, referred, or given first dose where expected? | Treatment/referral |
| Are severe cases visible? | Where are severe cases or referrals concentrated? | Severity/referral |
| Are children represented differently? | Are under-5 or age-band counts changing? | Age mix |
| Is awareness activity aligned with need? | Are awareness sessions/beneficiaries visible in high-burden areas? | Awareness |

## Primary Superset Datasets

| dataset | source table | time column | dashboard use |
| --- | --- | --- | --- |
| CHV Period Metrics | `iccm_work.chv_period_fact` | `period_start_date` | Main case, awareness, and trend source |
| CHV Stock Pressure Month | `iccm_work.chv_stock_pressure_month_fact` | `period_start_date` | Planned stock pressure context beside trend interpretation |
| CHV Submitted Work Drilldown | `iccm_work.chv_submitted_work_fact` | `business_date` | Source/event detail after a user selects a CHV or outlier |

Default analytical view:

- monthly trend view uses `period_type = 'month'`
- daily activity view uses `period_type = 'day'`
- users should be able to switch period type intentionally
- case, awareness, and stock metrics come from `chv_period_fact`
- no expected-reporting surface is used; stock pressure context is added only
  through the planned stock pressure month fact
- support lanes such as TFC, supervision, and HF grouping are out of scope for
  the first service-trend build unless explicitly added as separate sections

## Metric Set

### Cases and Testing

| metric | expression |
| --- | --- |
| Tested cases | `sum(case_tested_count)` |
| Not tested cases | `sum(case_not_tested_count)` |
| Negative cases | `sum(case_test_negative_count)` |
| Positive cases | `sum(case_positive_count)` |
| Positivity rate | `sum(case_positive_count)::numeric / nullif(sum(case_tested_count), 0)` |
| PF positive | `sum(case_positive_pf_count)` |
| PV positive | `sum(case_positive_pv_count)` |
| Mixed positive | `sum(case_positive_mixed_count)` |

### Management and Referral

| metric | expression |
| --- | --- |
| Simple cases | `sum(case_simple_count)` |
| Severe cases | `sum(case_severe_count)` |
| Treated cases | `sum(case_managed_treatment_count)` |
| Referral cases | `sum(case_referral_count)` |
| Referral with first dose | `sum(case_referral_with_first_dose_count)` |
| Treatment stockout during case | `sum(case_treatment_stockout_count)` |
| Treatment rate | `sum(case_managed_treatment_count)::numeric / nullif(sum(case_positive_count), 0)` |
| Referral rate | `sum(case_referral_count)::numeric / nullif(sum(case_positive_count), 0)` |

### Age and Awareness

| metric | expression |
| --- | --- |
| Under-5 cases | `sum(case_under_5_count)` |
| Awareness sessions | `sum(awareness_session_count)` |
| Awareness beneficiaries | `sum(awareness_beneficiaries_total)` |
| LSM beneficiaries | `sum(awareness_beneficiaries_lsm)` |
| ITN usage beneficiaries | `sum(awareness_beneficiaries_itns_usage)` |
| Malaria transmission beneficiaries | `sum(awareness_beneficiaries_malaria_transmission)` |

## Layout Plan

### Section 1: Service Delivery KPI Band

Purpose: anchor the selected period and geography.

Charts:

1. Tested cases
2. Positive cases
3. Positivity rate
4. Treated cases
5. Referral cases
6. Severe cases
7. Awareness sessions
8. Awareness beneficiaries

Include a small stock pressure/data-quality card beside the KPI band so users
interpret trends with operational context in mind. It should use observed stock
signals and, once available, latest known stock position from
`chv_stock_pressure_month_fact`. It should not fill missing service periods with
zero cases, zero awareness, or zero stock movement.

### Section 2: Case Burden and Testing Trends

Purpose: show trend movement and whether testing volume explains changes.

Charts:

1. Tested versus positive cases by month
2. Positivity rate by month
3. Tested versus not-tested cases by month
4. Positive species/type stacked chart where data supports it

Useful split controls:

- governorate
- district
- catchment
- CHV team

### Section 3: Case Management and Referral

Purpose: show whether positive and severe cases are being managed correctly.

Charts:

1. Treated cases and positive cases over time
2. Referral cases over time
3. Severe cases and referral cases by district
4. Treatment/referral funnel:
   - positive cases
   - treated cases
   - referred cases
   - referral with first dose

The funnel is a program interpretation view; it should be validated with the
field team before being used as a formal performance score.

### Section 4: Geographic Concentration

Purpose: identify where burden and performance signals concentrate.

Charts:

1. District ranking table
2. Catchment ranking table
3. District bar chart for positive cases
4. District bar chart for positivity rate
5. CHV/catchment outlier table

Suggested ranking table columns:

- governorate
- district
- catchment
- CHV code
- tested cases
- positive cases
- positivity rate
- treated cases
- referral cases
- severe cases
- awareness beneficiaries
- business date quality issue count

### Section 5: Awareness Activity

Purpose: connect community activity with reported case burden.

Charts:

1. Awareness sessions by month
2. Awareness beneficiaries by month
3. Beneficiary topic breakdown where useful
4. District table comparing positives and awareness beneficiaries

This section helps users ask whether high-burden districts are also receiving
visible community activity.

### Section 6: Drilldown

Purpose: let analysts inspect a selected CHV/catchment without leaving the
dashboard flow.

Charts:

1. CHV monthly detail table from `chv_period_fact`
2. Source/event table from `chv_submitted_work_fact`, filtered by selected CHV,
   date range, and work type

The source/event table should be placed after summary charts because most users
will not need it for routine trend review.

Do not join source case rows to awareness or stock rows for this dashboard.
Cross-topic comparisons should happen only at the period fact grain already
provided by `chv_period_fact`.

## Filters

| filter | default | applies to |
| --- | --- | --- |
| Period date range | latest 6 or 12 months | trend and ranking charts |
| Period type | month | main trend charts |
| Governorate | all | all geography-aware charts |
| District | all | all geography-aware charts |
| Catchment | all | catchment and CHV charts |
| CHV team/code | all | drilldown and outlier charts |
| Quality issue flags | all | ranking and drilldown |

## Interaction Flow

1. User checks KPI band and stock pressure/data-quality context.
2. User reviews case burden and positivity trend.
3. User checks treatment/referral section if positives or severe cases rise.
4. User uses geographic concentration tables to find districts or catchments.
5. User reviews awareness activity for the same geography.
6. User drills into CHV/catchment detail only when investigating outliers.

## Superset Build Order

1. Build case and awareness metrics on `CHV Period Metrics`.
2. Build KPI band and trend lines.
3. Build district/catchment ranking tables.
4. Add treatment/referral funnel.
5. Add awareness activity section.
6. Add stock pressure/data-quality context card or compact trend.
7. Add submitted-work drilldown table.

## Acceptance Criteria

- A user can explain whether positive-case changes are driven by testing volume,
  positivity, observed reporting volume, or stock pressure.
- Treatment and referral patterns are visible by time and district.
- Awareness activity can be compared with case burden.
- CHV/catchment outliers can be identified without using source-row data first.
- Missing period rows are never interpreted as zero service activity.
- Every service metric is filtered by an explicit `period_type`.
