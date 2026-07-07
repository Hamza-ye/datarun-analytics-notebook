# Malaria BI Dashboard Implementation Brief

Date: 2026-07-05
Status: implementation handoff, not a contract.

This brief turns the accepted surveillance BI and case/population metric
contracts into Superset-ready datasets, metrics, and dashboard sections. It does
not create or change Superset assets.

2026-07-07 correction: district hard-table surfaces are now paused/demoted, and
the former single `dashboard_default_included` flag is not accepted as a global
filter. Additive burden charts must use reported time/scope/source filters
without denominator eligibility. Denominator eligibility gates only incidence,
case/population rates, and signal evaluation.

Current profile evidence from 2026-07-07: filtering current weekly rows to
denominator-qualified signal rows would exclude `91,181 / 310,622` reported
confirmed cases (`29.35%`) across the current post-2023 weekly scope, and
`345 / 1,142` reported confirmed cases (`30.21%`) in the latest imported week.
That filter is therefore not a valid default for reported burden totals.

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

Keep direct Superset virtual datasets only for active accepted surfaces. Their
names stay close to the source surface so later agents cannot mistake the
grain.

| Superset dataset name | SQL | main time column | grain | use |
| --- | --- | --- | --- | --- |
| `surveillance_malaria_hf_period_fact` | `SELECT * FROM surveillance.malaria_hf_period_fact` | `period_start_date` | `period_type + year + week + hf_code` | HF drilldown, facility QA |
| `surveillance_malaria_hf_year_fact` | `SELECT * FROM surveillance.malaria_hf_year_fact` | `first_period_start_date` | `year + hf_code` | HF annual rates and denominator QA |
| `surveillance_malaria_hf_period_alert_signal` | `SELECT * FROM surveillance.malaria_hf_period_alert_signal` | `period_start_date` | `period_type + year + period_number + hf_code` | HF alert signal, baseline context, and review queue |

Previously created Superset datasets over paused district hard tables were
removed from Superset on 2026-07-07. Do not recreate them unless district
aggregation is reaccepted.

For `Surveillance Dashboard V2`, add one Superset-only presentation virtual
dataset. It joins accepted HF-period facts to accepted HF-period alert signals
at the same grain and keeps dashboard metrics consistent across national,
governorate, district, and HF levels. This is not a new database object and does
not replace the accepted facts.

Suggested dataset name:

```text
surveillance_malaria_hf_period_dashboard_v2
```

Suggested SQL:

```sql
SELECT
  f.period_type,
  f.year,
  f.week AS period_number,
  f.period_start_date,
  f.nmcp_unit_name,
  f.gov_name AS governorate_name,
  f.district_code,
  f.district_name,
  f.hf_code,
  f.hf_name,
  f.hf_type,
  f.hf_owner,
  f.managing_program,
  f.program_scope,
  f.source_era,
  f.confirmed_cases,
  f.probable_cases,
  f.rdt_examined_total,
  f.rdt_positive_total,
  f.microscopy_examined_total,
  f.microscopy_positive_total,
  f.inpatient_admissions,
  f.inpatient_deaths,
  f.hf_population_year,
  f.fact_population_quality_flag,
  f.has_hf_population_denominator,
  f.facility_is_synthetic,
  s.case_population_metric_status,
  s.case_population_metric_reason,
  s.has_signal_denominator,
  s.period_incidence_per_1k_allocated_hf_population,
  s.baseline_n,
  s.baseline_years_used,
  s.missing_baseline_years,
  s.unusable_baseline_years,
  s.baseline_median_per_1k_allocated_hf_population,
  s.baseline_mean_per_1k_allocated_hf_population,
  s.baseline_stddev_per_1k_allocated_hf_population,
  s.alert_threshold_p75_per_1k_allocated_hf_population,
  s.action_threshold_mean_plus_2sd_per_1k_allocated_hf_population,
  s.signal_code,
  s.signal_rank,
  s.signal_method,
  CASE
    WHEN s.baseline_stddev_per_1k_allocated_hf_population > 0
      AND s.period_incidence_per_1k_allocated_hf_population IS NOT NULL
    THEN (
      s.period_incidence_per_1k_allocated_hf_population
      - s.baseline_mean_per_1k_allocated_hf_population
    ) / s.baseline_stddev_per_1k_allocated_hf_population
    ELSE NULL
  END AS period_incidence_z_score,
  f.period_type = 'W'
    AND f.program_scope = 'current_nmcp_scope'
    AND f.source_era = 'current_post_2023_weekly'
      AS dashboard_reported_burden_scope_included,
  f.period_type = 'W'
    AND f.program_scope = 'current_nmcp_scope'
    AND f.source_era = 'current_post_2023_weekly'
    AND COALESCE(s.has_signal_denominator, false)
      AS dashboard_denominator_metric_scope_included,
  f.period_start_date = max(f.period_start_date) FILTER (
    WHERE f.period_type = 'W'
      AND f.program_scope = 'current_nmcp_scope'
      AND f.source_era = 'current_post_2023_weekly'
  ) OVER () AS is_latest_current_week
FROM surveillance.malaria_hf_period_fact f
LEFT JOIN surveillance.malaria_hf_period_alert_signal s
  ON s.period_type = f.period_type
 AND s.year = f.year
 AND s.period_number = f.week
 AND s.hf_code = f.hf_code
```

Do not create public BI datasets from:

- `surveillance_audit.*`
- `analytics.*` malaria materialized views
- `surveillance.malaria_epi_district_year`
- `surveillance.malaria_epi_district_period`

## Shared Filters

Use these filters where the backing dataset contains the field:

| filter | datasets |
| --- | --- |
| `year` | active surveillance datasets |
| `period_type` | period datasets |
| `week` | period datasets; month number for monthly rows |
| `governorate_name` | HF-period facts and alert signal datasets |
| `district_name` / `district_code` | HF-period facts and alert signal datasets |
| `hf_name` / `hf_code` | HF facts |
| `case_population_metric_status` | year facts |
| `case_population_metric_reason` | year facts |
| `fact_population_quality_flag` | HF period fact |
| `facility_is_synthetic` | HF facts |
| `program_scope` | HF facts and HF alert signal |
| `source_era` | HF facts and HF alert signal |
| `signal_code` | HF alert signal |
| `signal_method` | HF alert signal |
| `dashboard_reported_burden_scope_included` | Dashboard V2 presentation dataset; use for additive burden/testing/death charts |
| `dashboard_denominator_metric_scope_included` | Dashboard V2 presentation dataset; use only for incidence, rate, and denominator-qualified signal charts |
| `is_latest_current_week` | Dashboard V2 presentation dataset |

Missing periods or missing imported source files must be labeled as source
availability gaps, not zero disease activity.

## Metric Expressions

Define final KPIs as ratio-of-sums from additive columns. Do not sum or average
row-level ratio columns for final KPIs.

### Period Dataset Metrics

Use these on `surveillance_malaria_hf_period_fact` and compatible V2
presentation datasets.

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
| Synthetic facility rows | `SUM(CASE WHEN facility_is_synthetic THEN 1 ELSE 0 END)` |

Do not define case/population rates on period datasets.

### HF Year Metrics

Use these on `surveillance_malaria_hf_year_fact`.

| metric label | Superset expression |
| --- | --- |
| Confirmed cases | `SUM(confirmed_cases)` |
| HF allocated population | `SUM(hf_population_year)` |
| Confirmed cases per 1,000 allocated HF population | `1000 * SUM(CASE WHEN case_population_metric_status IN ('eligible', 'eligible_with_warning') THEN confirmed_cases ELSE 0 END) / NULLIF(SUM(CASE WHEN case_population_metric_status IN ('eligible', 'eligible_with_warning') THEN hf_population_year ELSE 0 END), 0)` |
| Confirmed cases per 100,000 allocated HF population | `100000 * SUM(CASE WHEN case_population_metric_status IN ('eligible', 'eligible_with_warning') THEN confirmed_cases ELSE 0 END) / NULLIF(SUM(CASE WHEN case_population_metric_status IN ('eligible', 'eligible_with_warning') THEN hf_population_year ELSE 0 END), 0)` |
| Count-only HF-years | `SUM(CASE WHEN case_population_metric_status = 'counts_only' THEN 1 ELSE 0 END)` |
| Warning HF-years | `SUM(CASE WHEN case_population_metric_status = 'eligible_with_warning' THEN 1 ELSE 0 END)` |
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
| Warning denominator rows | `SUM(CASE WHEN case_population_metric_status = 'eligible_with_warning' THEN 1 ELSE 0 END)` |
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

### Dashboard V2 Presentation Metrics

Use these on `surveillance_malaria_hf_period_dashboard_v2`. They are the
default metric set for the production `Surveillance Dashboard V2` because they
can be grouped consistently by national, governorate, district, and HF.

| metric label | Superset expression | format |
| --- | --- | --- |
| Confirmed cases | `SUM(confirmed_cases)` | integer |
| Probable cases | `SUM(probable_cases)` | integer |
| RDT examined | `SUM(rdt_examined_total)` | integer |
| RDT positive | `SUM(rdt_positive_total)` | integer |
| RDT positivity | `SUM(rdt_positive_total) / NULLIF(SUM(rdt_examined_total), 0)` | percent |
| Microscopy positivity | `SUM(microscopy_positive_total) / NULLIF(SUM(microscopy_examined_total), 0)` | percent |
| Inpatient deaths | `SUM(inpatient_deaths)` | integer |
| Inpatient case fatality | `SUM(inpatient_deaths) / NULLIF(SUM(inpatient_admissions), 0)` | percent |
| Weekly cases per 1,000 allocated HF population | `1000 * SUM(CASE WHEN has_signal_denominator THEN confirmed_cases ELSE 0 END) / NULLIF(SUM(CASE WHEN has_signal_denominator THEN hf_population_year ELSE 0 END), 0)` | numeric |
| Weighted baseline median per 1,000 allocated HF population | `SUM(CASE WHEN has_signal_denominator AND baseline_median_per_1k_allocated_hf_population IS NOT NULL THEN baseline_median_per_1k_allocated_hf_population * hf_population_year ELSE 0 END) / NULLIF(SUM(CASE WHEN has_signal_denominator AND baseline_median_per_1k_allocated_hf_population IS NOT NULL THEN hf_population_year ELSE 0 END), 0)` | numeric |
| Weighted alert threshold per 1,000 allocated HF population | `SUM(CASE WHEN has_signal_denominator AND alert_threshold_p75_per_1k_allocated_hf_population IS NOT NULL THEN alert_threshold_p75_per_1k_allocated_hf_population * hf_population_year ELSE 0 END) / NULLIF(SUM(CASE WHEN has_signal_denominator AND alert_threshold_p75_per_1k_allocated_hf_population IS NOT NULL THEN hf_population_year ELSE 0 END), 0)` | numeric |
| Weighted action threshold per 1,000 allocated HF population | `SUM(CASE WHEN has_signal_denominator AND action_threshold_mean_plus_2sd_per_1k_allocated_hf_population IS NOT NULL THEN action_threshold_mean_plus_2sd_per_1k_allocated_hf_population * hf_population_year ELSE 0 END) / NULLIF(SUM(CASE WHEN has_signal_denominator AND action_threshold_mean_plus_2sd_per_1k_allocated_hf_population IS NOT NULL THEN hf_population_year ELSE 0 END), 0)` | numeric |
| Above alert threshold rows | `SUM(CASE WHEN signal_code = 'above_alert_threshold' THEN 1 ELSE 0 END)` | integer |
| Above action threshold rows | `SUM(CASE WHEN signal_code = 'above_action_threshold' THEN 1 ELSE 0 END)` | integer |
| Alert/action rows | `SUM(CASE WHEN signal_code IN ('above_alert_threshold', 'above_action_threshold') THEN 1 ELSE 0 END)` | integer |
| HFs above alert/action threshold | `COUNT(DISTINCT CASE WHEN signal_code IN ('above_alert_threshold', 'above_action_threshold') THEN hf_code END)` | integer |
| Max incidence z-score | `MAX(period_incidence_z_score)` | numeric |
| Rows with sufficient baseline | `SUM(CASE WHEN baseline_n >= 3 THEN 1 ELSE 0 END)` | integer |
| Rows with insufficient baseline | `SUM(CASE WHEN baseline_n < 3 THEN 1 ELSE 0 END)` | integer |
| Denominator-qualified rows | `SUM(CASE WHEN has_signal_denominator THEN 1 ELSE 0 END)` | integer |

Superset implementation note: saved ratio/rate metrics on dataset `164` should
cast numerators and denominators to `double precision`. PostgreSQL can otherwise
return unbounded `numeric` precision from denominator divisions, which Superset
may fail to convert when rendering charts.

The weekly incidence metric is intended for weekly time grain or latest-week
tables. Do not use it as an annual or arbitrary multi-period cumulative
incidence metric.

For cross-filterable national, governorate, district, and HF threshold trend
charts, use the row-grain V2 presentation dataset with the weighted threshold
metrics above. Do not create a virtual dataset that pre-aggregates only
`period_start_date` and threshold values; it will not cross-filter by
governorate, district, or HF. Do not use `SUM()` or plain `AVG()` on threshold
rate columns as final metrics. Threshold columns are per-HF rates; summing them
turns the chart into a row-count artifact.

2026-07-07 query assessment: the draft query that summed
`action_threshold_mean_plus_2sd_per_1k_allocated_hf_population`,
`alert_threshold_p75_per_1k_allocated_hf_population`, and
`baseline_median_per_1k_allocated_hf_population` grouped by week is not
correct for an aggregate trend. In current post-2023 weekly NMCP scope, the
median summed action threshold was `600.84`, while the median
population-weighted action threshold was `0.7274` per 1,000. The median
sum-to-weighted ratio was `825.2x`. Plain averages were also materially
different from weighted thresholds: median relative differences were `49.96%`
for action, `46.67%` for alert, and `46.99%` for baseline. This is not a
negligible correction.

Recommended dashboard chart for this family:

- Use a time-series chart over the row-grain V2 presentation dataset, not a
  pre-aggregated SQL dataset.
- Plot `Weekly cases per 1,000 allocated HF population` with the weighted
  baseline, alert, and action threshold metrics.
- Keep alert/action row counts and affected HF counts nearby; those are the
  more directly actionable management measures.
- Let dashboard filters for governorate, district, and HF narrow the row-grain
  dataset before the weighted metrics are calculated.
- For a single HF filter, the threshold line is the HF's own baseline/threshold
  signal. For multi-HF selections, the line is a population-weighted summary of
  HF-specific signals.

Suggested chart subtitle or description:

```text
Incidence and thresholds use denominator-qualified reporting HFs with allocated
HF catchment population. Aggregate threshold lines are population-weighted
summaries of HF-specific baselines for the selected scope; they are not official
district, governorate, or national epidemic thresholds.
```

## Dashboard Sections

Use this order for `Surveillance Dashboard V2`.

1. National monitoring
   - Dataset: `surveillance_malaria_hf_period_dashboard_v2`.
   - Default scope for additive charts:
     `dashboard_reported_burden_scope_included = true`; weekly time grain.
   - Denominator-qualified charts additionally use
     `dashboard_denominator_metric_scope_included = true` or an internal
     denominator-qualified metric expression.
   - Charts: weekly cases per 1,000 allocated HF population, reported
     confirmed-case trend, RDT positivity trend, and alert/action signal
     burden.
   - Keep this section small; it should draw attention to signals, not totals
     inventory.

2. Governorate triage table
   - Dataset: `surveillance_malaria_hf_period_dashboard_v2`.
   - Default filters: `dashboard_reported_burden_scope_included = true` and
     `is_latest_current_week = true`.
   - Dimensions: `governorate_name`.
   - Metrics: reported confirmed cases, weekly cases per 1,000 allocated HF
     population, RDT positivity, alert/action rows, HFs above alert/action
     threshold, max incidence z-score, denominator-qualified rows.
   - Do not filter the whole table to denominator-qualified rows unless the
     confirmed-case column is explicitly labeled denominator-qualified burden.
   - Sort primarily by alert/action burden or max incidence z-score. Enable
     cross-filtering from this table to the lower sections.

3. District investigation
   - Dataset: `surveillance_malaria_hf_period_dashboard_v2`.
   - Charts: district table, confirmed-case trend by district, RDT positivity
     trend by district, alert/action rows by district.
   - Use the same metrics as the governorate section. District cross-filters
     should narrow HF charts and tables.

4. HF investigation
   - Dataset: `surveillance_malaria_hf_period_dashboard_v2`.
   - Charts: HF ranked table, HF confirmed-case trend, HF incidence versus
     alert/action thresholds, and HF baseline/status detail.
   - Preserve `hf_code`, `hf_name`, `case_population_metric_status`,
     `case_population_metric_reason`, `signal_code`, `baseline_n`,
     `missing_baseline_years`, and `unusable_baseline_years` in the inspection
     table.

5. QA and source context
   - Dataset: `surveillance_malaria_hf_period_fact`.
   - Charts: denominator quality counts, synthetic facility rows, rows outside
     current scope, and source-era/period coverage context.
   - QA should be visible but not dominate the national monitoring section.

6. Annual case/population metrics
   - Dataset: `surveillance_malaria_hf_year_fact`.
   - Charts: annual HF allocated-population rates and status/reason tables.
   - Keep annual metrics separate from weekly alert/incidence monitoring.

## Missing Or Not Yet Accepted For V2

These are explicit gaps, not reasons to create parallel surfaces:

- A production map requires an accepted geography dataset or manual Superset map
  setup from the `gis` schema. The current accepted BI datasets do not carry
  geometry.
- True week-over-week deltas require confidence that the compared weeks are
  consecutive source weeks. Until missing full-week imports are closed or
  source-period completeness is accepted, use threshold/z-score signals and
  clearly labeled previous-observed-period comparisons only.
- Reporting completeness, late reporting, and duplicate reporting need an
  accepted readiness/completeness boundary before they become production QA
  KPIs.
- District EPI/status labels remain candidate work. The V2 dashboard may show
  accepted HF alert/action signals without accepting district EPI labels.
- The current accepted case/population status values are `eligible`,
  `eligible_with_warning`, and `counts_only`; there is no separate `valid` or
  `valid_with_warning` value in the current surface.

## Production Draft Created

On 2026-07-06, a separate production-draft dashboard was created instead of
mutating the earlier urgent dashboard.

Dashboard:

| Superset ID | title | status |
| --- | --- | --- |
| `186` | `Surveillance Alerts Dashboard V2` | published, migrated away from `dashboard_default_included` |

The earlier urgent dashboard remains unchanged:

| Superset ID | title | status |
| --- | --- | --- |
| `185` | `Surveillance Dashboard (V2)` | existing urgent dashboard, not modified by this pass |

Presentation dataset:

| Superset ID | dataset | status |
| --- | --- | --- |
| `164` | `surveillance_malaria_hf_period_dashboard_v2` | active Superset-only presentation dataset; migrated on 2026-07-07 |

Saved production-draft charts:

| Superset ID | chart | role |
| --- | --- | --- |
| `496` | `Malaria V2 - Weekly incidence per 1k` | national KPI |
| `497` | `Malaria V2 - Alert/action rows` | national KPI |
| `498` | `Malaria V2 - RDT positivity` | national KPI |
| `499` | `Malaria V2 - HFs above alert/action` | national KPI |
| `500` | `Malaria V2 - Weekly incidence and weighted thresholds` | incidence and weighted-threshold trend |
| `501` | `Malaria V2 - RDT positivity trend` | detached; do not reattach |
| `502` | `Malaria V2 - Alert/action trend` | national trend |
| `503` | `Malaria V2 - Governorate triage table` | governorate cross-filter surface; shared by dashboards `185` and `186` |
| `504` | `Malaria V2 - District triage table` | district investigation |
| `505` | `Malaria V2 - HF alert/action review queue` | HF investigation |
| `506` | `Malaria V2 - Denominator and signal status QA` | QA/status inspection |
| `525` | `Malaria V2 - Reported confirmed cases trend` | reported-burden trend created during chart `500` split |

Browser-load repair:

On 2026-07-06, charts `503`-`506` had invalid MCP-generated
`order_by_cols` metadata removed after dashboard `186` raised
`Found invalid orderby options` in the browser. This was a saved-chart metadata
problem only. It did not change dataset `164`, the accepted source facts, or
the metric definitions. Reapply table sorting manually in Superset during UI
polish instead of restoring those generated order fields.

Dashboard `186` has:

- structured row layout: KPI cards, national trends, governorate table,
  district table, HF queue, QA/status.
- native filters on NMCP unit, governorate, district, HF, HF owner, signal
  code, and denominator status.
- dashboard cross-filtering enabled.
- default chart-level filters for weekly, current NMCP scope, and post-2023
  source era. Denominator-qualified row filters are appropriate only for
  incidence, rate, and signal-denominator charts, not additive reported burden.

Direct SQL profile for the corrected V2 scope on 2026-07-07:

| slice | HF-period rows | reported confirmed cases | denominator-qualified confirmed cases | confirmed cases excluded by denominator filter |
| --- | ---: | ---: | ---: | ---: |
| all current post-2023 weekly scope | `304,931` | `310,622` | `219,441` | `91,181` (`29.35%`) |
| latest imported week | `2,144` | `1,142` | `797` | `345` (`30.21%`) |

Use the reported scope for additive burden charts. Use the
denominator-qualified scope only for incidence, rate, and signal-denominator
metrics.

MCP `get_chart_data` may warn that generated charts have no saved
`query_context` and may not replay chart filters exactly. Validate chart
semantics from saved chart `form_data` or by direct SQL against dataset `164`.

## Manual UI Finish

Finish these in the Superset UI before publishing dashboard `186`:

- Confirm native filters render correctly and cascade as intended.
- Confirm cross-filtering from the governorate table to district/HF charts.
- Add visual section headers or tabs if preferred by the final audience.
- Apply conditional formatting to tables:
  - `above_action_threshold` should stand out strongest.
  - `above_alert_threshold` should be visible but lower severity than action.
  - high `max_incidence_z_score` should be easy to scan.
- Review chart axis formats and table column widths.
- Confirm descending sort on governorate, district, and HF triage tables.
- Open and save charts in Explore after UI review if Superset should populate
  saved `query_context` for MCP `get_chart_data` diagnostics.
- Publish or certify only after visual review.

Do not use the manual UI pass to switch the dashboard to audit tables, old
`analytics` views, or candidate EPI/status tables.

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
