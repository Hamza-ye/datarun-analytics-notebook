# Malaria BI Dashboard Implementation Brief

Date: 2026-07-05
Status: implementation handoff, not a contract.

This brief turns the accepted surveillance BI and case/population metric
contracts into Superset-ready datasets, metrics, and dashboard sections. It does
not create or change Superset assets.

Contract authority:

- [../contracts/MALARIA_BI_PRESENTATION_CONTRACT.md](../contracts/MALARIA_BI_PRESENTATION_CONTRACT.md)
- [../contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](../contracts/MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md)
- [../contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md](../contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md)
- [../contracts/MALARIA_FACT_GRAIN_CONTRACT.md](../contracts/MALARIA_FACT_GRAIN_CONTRACT.md)
- [../contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md](../contracts/MALARIA_SYNTHETIC_FACILITY_CONTRACT.md)

## Goal

Build the first decision-facing routine malaria control dashboard from accepted
facts only. The dashboard should support burden review, trends, district maps,
HF drilldown, testing metrics, HF alert signals, and visible QA/status context.

District EPI/status tables remain candidate objects under review. Dashboard
work must not create replacement status datasets to bypass that review.

## Superset Capability Boundary

The current Superset MCP flow can be used after this brief is accepted to:

- inspect databases, datasets, charts, and dashboards.
- create virtual datasets from reviewed SQL.
- preview charts before saving them.
- save charts and dashboards after the intended asset is named and approved.

The current MCP flow should not be assumed to fully handle:

- direct editing of all dataset columns and reusable metrics.
- full dashboard-native filter and layout polishing.
- database migrations or physical table creation.
- security, role, or database connection management.

If MCP is not enough for a step, use this brief as the manual Superset UI
instruction source rather than changing the metric boundary.

## Dataset Plan

Create five Superset virtual datasets, each as a direct SELECT from an accepted
surface. Keep dataset names close to the source surface so later agents cannot
mistake the grain.

| Superset dataset name | SQL | main time column | grain | use |
| --- | --- | --- | --- | --- |
| `surveillance_malaria_district_period_fact` | `SELECT * FROM surveillance.malaria_district_period_fact` | `period_start_date` | `period_type + year + week + district_code` | default maps, period trends, district QA |
| `surveillance_malaria_hf_period_fact` | `SELECT * FROM surveillance.malaria_hf_period_fact` | `period_start_date` | `period_type + year + week + hf_code` | HF drilldown, facility QA |
| `surveillance_malaria_district_year_fact` | `SELECT * FROM surveillance.malaria_district_year_fact` | `first_period_start_date` | `year + district_code` | district annual rates, annual district summaries |
| `surveillance_malaria_hf_year_fact` | `SELECT * FROM surveillance.malaria_hf_year_fact` | `first_period_start_date` | `year + hf_code` | HF annual rates and denominator QA |
| `surveillance_malaria_hf_period_alert_signal` | `SELECT * FROM surveillance.malaria_hf_period_alert_signal` | `period_start_date` | `period_type + year + period_number + hf_code` | HF alert signal, baseline context, and review queue |

Do not create public BI datasets from:

- `surveillance_audit.*`
- `analytics.*` malaria materialized views
- `surveillance.malaria_epi_district_year`
- `surveillance.malaria_epi_district_period`

## Shared Filters

Use these filters where the backing dataset contains the field:

| filter | datasets |
| --- | --- |
| `year` | all four datasets |
| `period_type` | period datasets |
| `week` | period datasets; month number for monthly rows |
| `governorate_name` | district and HF facts |
| `district_name` / `district_code` | district and HF facts |
| `hf_name` / `hf_code` | HF facts |
| `case_population_metric_status` | year facts |
| `case_population_metric_reason` | year facts |
| `district_fact_population_quality_flag` | district period fact |
| `district_year_population_quality_flag` | district year fact |
| `fact_population_quality_flag` | HF period fact |
| `facility_is_synthetic` | HF facts |
| `program_scope` | HF facts and HF alert signal |
| `source_era` | HF facts and HF alert signal |
| `signal_code` | HF alert signal |
| `signal_method` | HF alert signal |

Missing periods or missing imported source files must be labeled as source
availability gaps, not zero disease activity.

## Metric Expressions

Define final KPIs as ratio-of-sums from additive columns. Do not sum or average
row-level ratio columns for final KPIs.

### Period Dataset Metrics

Use these on `surveillance_malaria_district_period_fact` and, where useful for
drilldown, on `surveillance_malaria_hf_period_fact`.

| metric label | Superset expression |
| --- | --- |
| Confirmed cases | `SUM(confirmed_cases)` |
| Probable cases | `SUM(probable_cases)` |
| RDT examined | `SUM(rdt_examined_total)` |
| RDT positive | `SUM(rdt_positive_total)` |
| RDT positivity | `SUM(rdt_positive_total) / NULLIF(SUM(rdt_examined_total), 0)` |
| Microscopy examined | `SUM(microscopy_examined_total)` |
| Microscopy positive | `SUM(microscopy_positive_total)` |
| Microscopy positivity | `SUM(microscopy_positive_total) / NULLIF(SUM(microscopy_examined_total), 0)` |
| Inpatient admissions | `SUM(inpatient_admissions)` |
| Inpatient deaths | `SUM(inpatient_deaths)` |
| Inpatient case fatality | `SUM(inpatient_deaths) / NULLIF(SUM(inpatient_admissions), 0)` |
| Synthetic facility rows | `SUM(synthetic_facility_rows)` on district period, or `SUM(CASE WHEN facility_is_synthetic THEN 1 ELSE 0 END)` on HF period |

Do not define case/population rates on period datasets.

### District Year Metrics

Use these on `surveillance_malaria_district_year_fact`.

| metric label | Superset expression |
| --- | --- |
| Confirmed cases | `SUM(confirmed_cases)` |
| District population | `SUM(district_population_year)` |
| Confirmed cases per 1,000 district population | `1000 * SUM(CASE WHEN case_population_metric_status IN ('eligible', 'valid_with_warning') THEN confirmed_cases ELSE 0 END) / NULLIF(SUM(CASE WHEN case_population_metric_status IN ('eligible', 'valid_with_warning') THEN district_population_year ELSE 0 END), 0)` |
| Confirmed cases per 100,000 district population | `100000 * SUM(CASE WHEN case_population_metric_status IN ('eligible', 'valid_with_warning') THEN confirmed_cases ELSE 0 END) / NULLIF(SUM(CASE WHEN case_population_metric_status IN ('eligible', 'valid_with_warning') THEN district_population_year ELSE 0 END), 0)` |
| Count-only district-years | `SUM(CASE WHEN case_population_metric_status = 'counts_only' THEN 1 ELSE 0 END)` |
| Warning district-years | `SUM(CASE WHEN case_population_metric_status = 'valid_with_warning' THEN 1 ELSE 0 END)` |
| Eligible district-years | `SUM(CASE WHEN case_population_metric_status = 'eligible' THEN 1 ELSE 0 END)` |

Rate charts must expose `case_population_metric_status` and
`case_population_metric_reason` through filters, breakdown, tooltip, subtitle,
or an adjacent QA chart.

### HF Year Metrics

Use these on `surveillance_malaria_hf_year_fact`.

| metric label | Superset expression |
| --- | --- |
| Confirmed cases | `SUM(confirmed_cases)` |
| HF allocated population | `SUM(hf_population_year)` |
| Confirmed cases per 1,000 allocated HF population | `1000 * SUM(CASE WHEN case_population_metric_status IN ('eligible', 'valid_with_warning') THEN confirmed_cases ELSE 0 END) / NULLIF(SUM(CASE WHEN case_population_metric_status IN ('eligible', 'valid_with_warning') THEN hf_population_year ELSE 0 END), 0)` |
| Confirmed cases per 100,000 allocated HF population | `100000 * SUM(CASE WHEN case_population_metric_status IN ('eligible', 'valid_with_warning') THEN confirmed_cases ELSE 0 END) / NULLIF(SUM(CASE WHEN case_population_metric_status IN ('eligible', 'valid_with_warning') THEN hf_population_year ELSE 0 END), 0)` |
| Count-only HF-years | `SUM(CASE WHEN case_population_metric_status = 'counts_only' THEN 1 ELSE 0 END)` |
| Warning HF-years | `SUM(CASE WHEN case_population_metric_status = 'valid_with_warning' THEN 1 ELSE 0 END)` |
| Eligible HF-years | `SUM(CASE WHEN case_population_metric_status = 'eligible' THEN 1 ELSE 0 END)` |

HF rate labels must say allocated HF population. Do not label them as proof of
case-to-catchment assignment.

### HF Alert Signal Metrics

Use these on `surveillance_malaria_hf_period_alert_signal`.

| metric label | Superset expression |
| --- | --- |
| HF signal rows | `COUNT(*)` |
| Confirmed cases in signal rows | `SUM(period_confirmed_cases)` |
| Above action threshold rows | `SUM(CASE WHEN signal_code = 'above_action_threshold' THEN 1 ELSE 0 END)` |
| Above alert threshold rows | `SUM(CASE WHEN signal_code = 'above_alert_threshold' THEN 1 ELSE 0 END)` |
| Above alert or action threshold rows | `SUM(CASE WHEN signal_code IN ('above_alert_threshold', 'above_action_threshold') THEN 1 ELSE 0 END)` |
| Within expected range rows | `SUM(CASE WHEN signal_code = 'within_expected_range' THEN 1 ELSE 0 END)` |
| Insufficient baseline rows | `SUM(CASE WHEN signal_code = 'insufficient_baseline' THEN 1 ELSE 0 END)` |
| Insufficient denominator rows | `SUM(CASE WHEN signal_code = 'insufficient_denominator' THEN 1 ELSE 0 END)` |
| Outside current scope rows | `SUM(CASE WHEN signal_code = 'not_evaluated_outside_scope' THEN 1 ELSE 0 END)` |
| Eligible denominator rows | `SUM(CASE WHEN case_population_metric_status = 'eligible' THEN 1 ELSE 0 END)` |
| Warning denominator rows | `SUM(CASE WHEN case_population_metric_status = 'valid_with_warning' THEN 1 ELSE 0 END)` |
| Counts-only denominator rows | `SUM(CASE WHEN case_population_metric_status = 'counts_only' THEN 1 ELSE 0 END)` |
| Rows with signal denominator | `SUM(CASE WHEN has_signal_denominator THEN 1 ELSE 0 END)` |
| Current NMCP-scope rows | `SUM(CASE WHEN program_scope = 'current_nmcp_scope' THEN 1 ELSE 0 END)` |
| Current post-2023 source rows | `SUM(CASE WHEN source_era = 'current_post_2023_weekly' THEN 1 ELSE 0 END)` |
| HFs above action threshold | `COUNT(DISTINCT CASE WHEN signal_code = 'above_action_threshold' THEN hf_code END)` |
| HFs above alert or action threshold | `COUNT(DISTINCT CASE WHEN signal_code IN ('above_alert_threshold', 'above_action_threshold') THEN hf_code END)` |
| Districts with alert/action rows | `COUNT(DISTINCT CASE WHEN signal_code IN ('above_alert_threshold', 'above_action_threshold') THEN district_code END)` |
| Period cases per 1,000 allocated HF population | `1000 * SUM(CASE WHEN has_signal_denominator THEN period_confirmed_cases ELSE 0 END) / NULLIF(SUM(CASE WHEN has_signal_denominator THEN hf_population_year ELSE 0 END), 0)` |
| Row period incidence per 1,000 allocated HF population | `MAX(period_incidence_per_1k_allocated_hf_population)` |
| Row alert threshold p75 per 1,000 | `MAX(alert_threshold_p75_per_1k_allocated_hf_population)` |
| Row action threshold mean + 2SD per 1,000 | `MAX(action_threshold_mean_plus_2sd_per_1k_allocated_hf_population)` |
| Row baseline median per 1,000 | `MAX(baseline_median_per_1k_allocated_hf_population)` |
| Row baseline mean per 1,000 | `MAX(baseline_mean_per_1k_allocated_hf_population)` |
| Row baseline stddev per 1,000 | `MAX(baseline_stddev_per_1k_allocated_hf_population)` |
| Row usable baseline observations | `MAX(baseline_n)` |
| Rows with sufficient baseline | `SUM(CASE WHEN baseline_n >= 3 THEN 1 ELSE 0 END)` |
| Rows with insufficient baseline count | `SUM(CASE WHEN baseline_n < 3 THEN 1 ELSE 0 END)` |

Use `period_incidence_per_1k_allocated_hf_population` as a plotted value only
at the row grain or after grouping by fields that preserve the intended signal
grain. Do not average it as a final KPI.

## Dashboard Sections

Use this order for the first management-facing dashboard.

1. Burden overview
   - Dataset: `surveillance_malaria_district_period_fact`.
   - Charts: confirmed cases, probable cases, inpatient deaths, RDT positivity,
     microscopy positivity.
   - Default filters: recent year or latest imported period, governorate,
     district.

2. Time trend
   - Dataset: `surveillance_malaria_district_period_fact`.
   - Charts: confirmed cases over `period_start_date`; optional split by
     governorate or district.
   - Do not impute missing source periods as zero.

3. District map and district table
   - Dataset: `surveillance_malaria_district_period_fact`.
   - Charts: confirmed cases, testing positivity, synthetic facility rows,
     denominator quality fields.
   - Use counts and QA fields, not annual rate columns.

4. Annual district case/population metrics
   - Dataset: `surveillance_malaria_district_year_fact`.
   - Charts: confirmed cases per 1,000 or 100,000 district population, plus
     status/reason breakdown.
   - The rate chart must make visible whether it includes `valid_with_warning`
     rows.

5. HF drilldown
   - Dataset: `surveillance_malaria_hf_period_fact`.
   - Charts: HF table filtered by governorate, district, year, period, synthetic
     flag, and population quality.
   - Use this to surface unresolved/synthetic facility records for staff action.

6. HF annual case/population metrics
   - Dataset: `surveillance_malaria_hf_year_fact`.
   - Charts: HF annual cases, allocated-population rate, and
     `case_population_metric_status`.
   - Keep status visible because many HF-years are not rate-eligible.

7. HF alert signals
   - Dataset: `surveillance_malaria_hf_period_alert_signal`.
   - Default filters: `program_scope = current_nmcp_scope` and
     `source_era = current_post_2023_weekly`.
   - Charts: rows above action threshold, rows above alert threshold, top HFs by
     recent signal rank and confirmed cases, and a review table with baseline
     years used, missing baseline years, and denominator status.
   - Use "alert signal" and "action threshold" wording. If public outbreak or
     epidemic classifications are needed, route that through the EPI/status
     acceptance contract instead of creating another threshold surface.

8. QA and source context
   - Datasets: period and year facts.
   - Charts: status/reason counts, synthetic facility counts, denominator
     warning counts, period counts by year.
   - This section explains why a row is counts-only or warning-qualified; it
     does not redefine metric formulas.

## Preview And Save Sequence

When Superset work starts, use this sequence:

1. Verify MCP health and list existing malaria datasets/dashboards.
2. Create or identify the five virtual datasets above.
3. Add or verify dataset descriptions, time columns, column descriptions, and
   reusable metrics. If MCP cannot do this directly, use the Superset UI or the
   scoped app-context script pattern documented in
   `superset-lab/DATASET_METADATA_WORKFLOW.md`.
4. Preview charts section by section. Do not save charts until the chart title,
   dataset, metric, filters, and warning/status behavior match this brief.
5. Save approved charts.
6. Create or update the dashboard from approved chart IDs.
7. Record saved Superset assets in a surveillance work registry before ending
   the implementation turn. Current registry:
   [SUPERSET_ASSET_REGISTRY.md](SUPERSET_ASSET_REGISTRY.md).

Preview-only charts do not need registry entries.

## Manual Build Fallback

If MCP is unavailable or insufficient, a human can still build the dashboard in
Superset using the dataset SQL and metric expressions in this brief. Do not use
manual work as a reason to switch to audit tables, legacy analytics views,
period-grain rates, or candidate EPI/status tables before they are accepted.

## Pause Conditions

Pause before saving Superset assets if any of these happen:

- required accepted fact is missing from the database.
- existing Superset dataset with the same name points to a different SQL shape.
- a chart requires district EPI/status classification, public outbreak or
  epidemic classification, or elimination workflow semantics.
- a requested rate chart cannot expose metric status/reason.
- dashboard users require native filter behavior that MCP cannot configure and
  the manual UI path has not been accepted.
