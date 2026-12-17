# Surveillance Alerts Dashboard V2 Glossary

Date: 2026-07-07
Status: user guide, not a contract.

This guide explains the epidemiological and QA terms used on
`Surveillance Alerts Dashboard V2` in Superset. The dashboard uses
weekly, current NMCP-scope health-facility reporting by default.
For a shorter management explanation, use
[`malaria_dashboard_v2_management_note_2026-07-07.md`](malaria_dashboard_v2_management_note_2026-07-07.md).

## How To Read The Dashboard

- Use the national cards and trends for the fast situation read.
- Use the governorate table first, then drill down to district and health
  facility.
- Reported burden defaults include weekly, current NMCP-scope, current-source
  rows whether or not they have denominator eligibility.
- Incidence and signal metrics use denominator-qualified rows:
  `eligible` and `eligible_with_warning`.
- Missing imported source weeks are not treated as zero cases.
- For investigation, start with action signals, then alert signals, then burden
  and data-quality context.

## Main Metrics

| dashboard name | meaning |
| --- | --- |
| Confirmed cases | Malaria cases confirmed by RDT or microscopy in the selected period and area. |
| Probable cases | Clinically suspected/probable malaria cases where available in the source. |
| RDT examined | Number of malaria rapid diagnostic tests performed. |
| RDT positive | Number of positive RDT results. |
| RDT positivity | `RDT positive / RDT examined`. High values may suggest higher transmission, testing bias, or targeted testing. |
| Microscopy positivity | `Microscopy positive / microscopy examined`. |
| Inpatient deaths | Malaria deaths among admitted inpatient cases. |
| Inpatient case fatality | `Inpatient deaths / inpatient admissions`. |
| Weekly cases per 1,000 allocated HF population | Weekly confirmed cases divided by the allocated health-facility population, multiplied by 1,000. This is an HF-scope surveillance incidence metric, not full district-population incidence. |
| Weighted baseline/alert/action thresholds | Population-weighted summaries of HF-specific baseline and threshold values for the selected dashboard scope. They help interpret selected reporting HFs, but they are not official district, governorate, or national epidemic thresholds. |
| Alert/action rows | Count of health-facility-week rows strictly above either the alert or action threshold. |
| Above alert threshold rows | Health-facility-week rows above the alert threshold but below the action threshold. |
| Above action threshold rows | Health-facility-week rows strictly above the higher action threshold. These deserve first review. |
| HFs above action threshold | Number of distinct health facilities with at least one action signal in the selected view. |
| HFs above alert/action threshold | Number of distinct health facilities with at least one alert or action signal in the selected view. |
| Confirmed cases in action rows | Confirmed cases reported by rows strictly above the action threshold. This helps prioritize action signals that also carry real case burden. |
| Confirmed cases in alert/action rows | Confirmed cases reported by rows above either the alert or action threshold. |
| Max incidence z-score | Highest standardized incidence signal in the selected group. It flags the most statistically unusual HF row, but one small HF can dominate it, so use it as a drilldown clue rather than a burden KPI. |
| Denominator-qualified rows | Rows with a usable allocated HF population denominator for incidence and signal calculations. |

## Investigation Priority

For governorate, district, and HF triage tables, a practical review order is:

1. `Above action threshold rows`
2. `HFs above action threshold`
3. `Confirmed cases in action rows`
4. `Above alert threshold rows`
5. `Confirmed cases in alert/action rows`
6. `Weekly cases per 1,000 allocated HF population`
7. `Max incidence z-score`
8. denominator and baseline status

This order keeps urgent action signals visible without hiding reported burden or
data-quality caveats.

## Alert And Baseline Terms

| dashboard name | meaning |
| --- | --- |
| Signal code | The row's signal category: within expected range, above alert threshold, above action threshold, insufficient baseline, insufficient denominator, or outside current scope. |
| Signal rank | Numeric severity order: not evaluated, within expected, alert, action. |
| Signal method | The threshold method used for the signal calculation. |
| Period cases per 1,000 allocated HF population | Row-level weekly incidence for one health facility and period. |
| Baseline years used | Historical same-period years used for the facility baseline. |
| Usable baseline observations | Number of usable historical same-period observations. The current dashboard treats 3 or more as sufficient. |
| Missing baseline years | Expected baseline years where no source row was imported. These are missing data, not zero cases. |
| Unusable baseline years | Historical rows that existed but could not be used for denominator-qualified incidence. |
| Baseline median per 1,000 | Median historical same-period incidence per 1,000 allocated HF population. |
| Baseline mean per 1,000 | Mean historical same-period incidence per 1,000 allocated HF population. |
| Baseline stddev per 1,000 | Historical standard deviation of same-period incidence. Used for z-score and action threshold context. |
| Alert threshold p75 per 1,000 | 75th percentile of the usable historical same-period incidence. |
| Action threshold mean + 2SD per 1,000 | Baseline mean plus two standard deviations. Used as the higher action threshold. A row is action only when current incidence is strictly above this value. |
| Incidence z-score | `(current incidence - baseline mean) / baseline standard deviation`, when a standard deviation is available. A value above `2` usually means the row is beyond the action line, but z-score is not a case count. |

## Status And QA Terms

| dashboard name | meaning |
| --- | --- |
| Denominator status | Eligibility of the row for population-based metrics. Current values are `eligible`, `eligible_with_warning`, and `counts_only`. |
| eligible | Row has a usable denominator and no blocking warning for incidence/signal use. |
| eligible_with_warning | Row can be used for incidence/signal metrics, but should remain visible for QA review. |
| counts_only | Row is usable for case counts, but not for incidence or population-denominator metrics. |
| Denominator status reason | Short reason explaining the denominator status. |
| Has signal denominator | True when the row has denominator-qualified allocated HF population for signal evaluation. |
| Has HF denominator | True when the period fact carries an HF population denominator. |
| Population quality flag | Population-denominator quality label carried from the accepted fact. |
| Synthetic facility | True when the source row uses an unresolved/synthetic facility key. These rows remain visible so staff can resolve them. |
| Rows with sufficient baseline | Rows with at least 3 usable baseline observations. |
| Rows with insufficient baseline | Rows with fewer than 3 usable baseline observations. |
| V2 reported burden scope | True when a row matches the reported-burden dashboard scope: weekly current NMCP reporting-continuity rows from 2018 onward. |
| V2 denominator metric scope | True when a row matches the reported-burden scope and has denominator-qualified status for incidence/signal metrics. |
| V2 baseline signal scope | True when a row matches the denominator metric scope and has at least 3 usable baseline observations for alert/action interpretation. |
| Latest current week | True when the row belongs to the latest imported current weekly period. |

## DB Labels Shown In QA Tables

These labels are shown as English database values in the dashboard. Users can
read this table for their meaning.

### Denominator Status Values

| label shown | meaning |
| --- | --- |
| eligible | Row can be used for incidence, rates, and alert/signal metrics. |
| eligible_with_warning | Row can be used for incidence, rates, and alert/signal metrics, but has a visible data-quality warning. |
| counts_only | Row is valid for reported case/testing totals, but not for denominator-based metrics or alert/signal evaluation. |

### Denominator Status Reasons

| label shown | meaning |
| --- | --- |
| OK | Usable denominator context is present and no blocking denominator warning was found. |
| HF_DENOMINATOR_PARTIAL_GE_95PCT | Some PPC population is missing, but accepted population coverage is at least 95%; use with warning. |
| HF_HAS_SHARED_PPC_ALLOCATION | One or more PPC catchment allocations are shared or non-unique; use with allocation warning. |
| HF_DENOMINATOR_COVERAGE_BELOW_THRESHOLD | Missing PPC population is above the accepted tolerance; keep counts but do not use for rates/signals. |
| NO_HF_POPULATION_DENOMINATOR | No usable HF population denominator is available for this row. |
| NO_HF_POPULATION_SURFACE | The facility/year does not have an accepted HF population surface. |
| OUTSIDE_DENOMINATOR_RANGE | The period is outside the current accepted denominator years. Missing denominator years are not disease zeroes. |
| SYNTHETIC_FACILITY | The source row is attached to an unresolved/synthetic facility key; staff should resolve the source code or mapping. |

### Signal Codes

| label shown | meaning |
| --- | --- |
| within_expected_range | Current incidence is below the alert/action thresholds for that HF-period. |
| above_alert_threshold | Current incidence is above the alert threshold and not above the action threshold. |
| above_action_threshold | Current incidence is above the action threshold and should be reviewed first. |
| insufficient_baseline | The row has a usable denominator, but fewer than 3 usable historical same-period observations. |
| insufficient_denominator | The row lacks eligible denominator context, so no incidence signal is calculated. |
| not_evaluated_outside_scope | The row is outside the dashboard's current signal-evaluation scope. |

### Population Quality Flags

| label shown | meaning |
| --- | --- |
| OK | Accepted HF population denominator is present without blocking warnings. |
| HF_HAS_MINOR_MISSING_PPC_POPULATION | Some PPC population is missing, but coverage meets the accepted threshold for warning-level use. |
| HF_HAS_MISSING_PPC_POPULATION | PPC population coverage is below the accepted threshold. |
| HF_HAS_SHARED_PPC_ALLOCATION | PPC allocation is shared or non-unique. |
| NO_HF_POPULATION_DENOMINATOR | No usable HF population denominator is available. |
| NO_HF_POPULATION_SURFACE | No accepted HF population surface exists for the row's facility/year. |
| SYNTHETIC_FACILITY | The facility key is unresolved or synthetic. |

### Scope And Source Labels

| label shown | meaning |
| --- | --- |
| current_nmcp_scope | Current NMCP operational reporting scope used by dashboard defaults. |
| outside_current_scope | Reporting row is outside the current NMCP operational scope. |
| unresolved_scope | Scope cannot yet be resolved, usually because the source facility mapping is unresolved. |
| current_post_2023_weekly | Weekly rows loaded through the post-2023 import/source-table path. This is provenance, not proof of a different current source system. |
| legacy_weekly_2018_2022 | Weekly rows loaded through the pre-2023 import/source-table path for 2018-2022. This is provenance, not a reason to exclude the rows from current weekly reporting continuity. |
| legacy_monthly_2011_2016 | Historical monthly rows loaded through the pre-2023 import path. |
| transition_total_only_2017 | Transition year with total-only/limited metric structure. |

## Geography, Facility, And Scope

| dashboard name | meaning |
| --- | --- |
| Governorate | Governorate of the reporting health facility. |
| District | District of the reporting health facility. |
| HF code | Health-facility code. |
| Health facility | Health-facility name. |
| HF type | Facility type from the facility dimension/source mapping. |
| HF owner | Facility ownership from the facility dimension/source mapping. |
| Managing program | Program ownership value from the health-facility dimension. |
| NMCP unit | NMCP unit name carried from the accepted HF-period fact. |
| Program scope | Operational scope label. V2 defaults to `current_nmcp_scope`. |
| Source era | Import/source-table provenance label. V2 operational scope should use the dashboard scope flags, not `source_era` alone. |
| Period type | Source period grain. V2 defaults to weekly rows. |
| Period number | Week number for weekly rows, or month number for monthly rows. |
| Period start date | Start date of the reporting period and the dashboard time column. |
| Year | Calendar year of the reporting period. |
