# Durable Malaria Analytics Canonical Fact Plan

Purpose: define the durable canonical fact shapes for malaria Superset dashboards, beyond the customer Excel prototype.

The customer Excel is a useful requirement signal, not the target model. It describes district-year incidence and EPI status, but the analytics platform should provide that same district answer plus explainable drilldown through health facilities, catchments, population denominators, and data-quality confidence.

## 1) Current State To Preserve

Existing useful surfaces:

- `analytics.mv_malaria_post_pre_2023_wide`
  - merged pre/post malaria case surface.
  - pre-2023 uses monthly rows for 2011-2016 and weekly rows for 2017-2022.
  - post-2023 is weekly and currently extends beyond 2023.
  - synthetic facility keys preserve unmatched post rows.
- `analytics.mv_hf_catchments_surface`
  - one row per catchment.
  - canonical catchment facility resolution currently uses `hf_code_link`.
  - keeps unresolved catchments as explicit synthetic/unmatched rows.
- `analytics.mv_hf_facility_surface`
  - one row per resolved facility with catchment and population aggregates.
- `analytics.mv_malaria_case_facts_enriched`
  - current facility-period fact with quality flags and first-pass population rates.
- `analytics.vw_malaria_case_facts_bi`
  - lightweight BI view for Superset.

Key current join rules:

- Pre malaria rows:
  - `external.malaria_data_pre_2023.district_id_nmcp -> dims.district_codes_mapping.district_code_nmcp`
  - `external.malaria_data_pre_2023.hf_code_link -> dims.dim_health_facilities.hf_code`
  - class mapping through `external.m_data_classes`
- Post malaria rows:
  - `external.malaria_data_post_2023.dis_code -> dims.district_codes_mapping.district_code_heram_who_`
  - `external.malaria_data_post_2023.hf_code -> dims.dim_health_facilities.hf_code_eidews`
- Catchment rows:
  - `dims.hfs_catchments.hf_code_link -> dims.dim_health_facilities.hf_code`
  - `dims.hfs_catchments.ppc_code -> dims.m_villages_locations.location_ppc_code`

## 2) Problem With The Excel-Only Approach

The Excel calculates district-year EPI status approximately as:

```text
incidence_per_1k = total_cases / population * 1000
baseline_median = median(incidence_per_1k) by district
alert_threshold = percentile_inc(incidence_per_1k, 0.75) by district
action_threshold = average(incidence_per_1k) + 2 * stdev(incidence_per_1k) by district
epi_status = epidemic if incidence >= action_threshold,
             alert if incidence >= alert_threshold,
             otherwise normal
```

This is useful for customer continuity, but it is not sufficient for durable BI because:

- it is district-year only and hides facility/catchment drivers.
- it can accidentally compare partial current-year data with full-year thresholds.
- it depends on changing population denominators.
- spreadsheet formulas can drift or break.
- it does not expose data-quality confidence.

## 3) Population Modeling Requirement

The durable model must not be a 2022-only dashboard.

The current SQL computes `facility_pop_year` from 2004 and 2022 population anchors using an inferred CAGR, then clamps post-2022 years to 2022. This is acceptable as an interim fallback but not as the canonical denominator for weekly post-2023 dashboards.

Required canonical population spine:

- `analytics.mv_catchment_population_year`
- `analytics.mv_hf_population_year`
- `analytics.mv_district_population_year`
- optional: `analytics.mv_governorate_population_year`

Recommended grain and columns:

```text
catchment_population_year:
  catchment_id
  ppc_code
  district_code_nmcp
  facility_code_resolved
  year
  population_year
  population_source_year
  growth_ratio
  population_method
  population_quality_flag

hf_population_year:
  hf_code
  district_code_nmcp
  year
  population_year
  catchment_count
  catchments_with_population
  catchments_missing_population
  population_method
  population_quality_flag

district_population_year:
  district_code_nmcp
  year
  population_year
  hf_count
  catchment_count
  catchments_with_population
  catchments_missing_population
  population_method
  population_quality_flag
```

The first build step must inspect and validate the source fields that contain yearly catchment growth ratios. If annual catchment ratios exist in source tables, use them instead of inferred CAGR. If they do not exist or are incomplete, keep inferred CAGR only as an explicit fallback method.

Population method values should be controlled, for example:

```text
source_annual_growth_ratio
source_annual_population
interpolated_2004_2022_cagr
anchor_2022
anchor_2004
missing
```

## 4) Canonical Fact Shapes

Build facts at additive grains first. Persist denominators and quality fields. Let Superset handle display scaling and filtering.

### 4.1 Health Facility Period Fact

Object:

```text
analytics.mv_malaria_hf_period_facts
```

Grain:

```text
period_type, year, week_or_month, period_start_date, hf_code
```

Core fields:

```text
district_code_nmcp
gov_name
district_name
hf_code
facility_name
facility_type
facility_owner
period_type
year
week
period_start_date

pos_rdt
pos_mic
total_confirmed_cases
probable_cases
total_addmision
total_death_of_addmision
rdt_examined_total
mic_examined_total
rdt_positive_total
mic_positive_total

hf_population_year
population_method
population_quality_flag
facility_has_catchment_surface
facility_is_synthetic
district_code_mismatch
district_source_is_single
catchment_count
catchments_with_population
catchments_missing_population
```

Do not persist many display-scaled rates here. Persist numerator and denominator. Add a small number of certified rates only if needed for performance.

### 4.2 District Period Fact

Object:

```text
analytics.mv_malaria_district_period_facts
```

Grain:

```text
period_type, year, week_or_month, period_start_date, district_code_nmcp
```

Purpose:

- default dashboard maps and trend lines.
- ratio-of-sums rates using district population denominator.
- quality-aware district comparison.

Core fields:

```text
district_code_nmcp
gov_name
district_name
period_type
year
week
period_start_date

pos_rdt
pos_mic
total_confirmed_cases
probable_cases
total_addmision
total_death_of_addmision
rdt_examined_total
mic_examined_total
rdt_positive_total
mic_positive_total

district_population_year
population_method
population_quality_flag
hf_rows
hf_count
matched_hf_count
synthetic_hf_count
rows_with_catchment_surface
rows_missing_catchment_surface
rows_with_population
rows_missing_population
district_code_mismatch_rows
```

### 4.3 District Year Fact

Object:

```text
analytics.mv_malaria_district_year_facts
```

Grain:

```text
year, district_code_nmcp
```

Purpose:

- customer-compatible annual district status.
- annual incidence and annual burden summaries.
- yearly maps and executive KPI tiles.

Core fields:

```text
district_code_nmcp
gov_name
district_name
year
total_confirmed_cases
probable_cases
admissions
deaths
district_population_year
incidence_per_1k
incidence_per_10k
incidence_per_100k
population_method
population_quality_flag
data_completeness_flag
```

Annual rates should be computed from aggregated numerator and denominator:

```text
SUM(total_confirmed_cases) / NULLIF(district_population_year, 0)
```

Never sum facility-level rates to produce district rates.

## 5) EPI Status Layers

Keep annual and weekly status separate.

### 5.1 Annual District EPI Status

Object:

```text
analytics.mv_malaria_district_year_epi_status
```

Purpose:

- reproduce the customer's district-year concept with cleaner keys and governed denominators.

Recommended fields:

```text
district_code_nmcp
gov_name
district_name
year
total_confirmed_cases
district_population_year
incidence_per_1k
baseline_year_start
baseline_year_end
baseline_n
baseline_median_per_1k
alert_threshold_p75_per_1k
action_threshold_mean_plus_2sd_per_1k
epi_status_code
epi_status_rank
threshold_method
population_method
population_quality_flag
data_completeness_flag
```

Status code values:

```text
NORMAL
ALERT
EPIDEMIC
INSUFFICIENT_BASELINE
INSUFFICIENT_DENOMINATOR
```

Default initial baseline policy:

- Use a configurable baseline window.
- If the customer requires Excel continuity, start with 2018-2022.
- For production surveillance, prefer a rolling prior 5-year baseline excluding the current year when enough history exists.

### 5.2 Weekly District EPI Status

Object:

```text
analytics.mv_malaria_district_week_epi_status
```

Purpose:

- operational surveillance for post-2023 weekly data.
- avoid comparing partial current-year data against full annual thresholds.

Recommended fields:

```text
district_code_nmcp
gov_name
district_name
year
week
period_start_date
weekly_confirmed_cases
district_population_year
weekly_incidence_per_1k
baseline_week
baseline_year_start
baseline_year_end
baseline_n
weekly_baseline_median_per_1k
weekly_alert_threshold_p75_per_1k
weekly_action_threshold_mean_plus_2sd_per_1k
weekly_epi_status_code
weekly_epi_status_rank
threshold_method
population_method
data_completeness_flag
```

Weekly baseline rule:

- compare week N to historical week N for the same district.
- optionally support a small week window, such as week N plus/minus 1, if program epidemiology approves it.

### 5.3 Year-To-Date District Status

Object, optional:

```text
analytics.mv_malaria_district_ytd_epi_status
```

Purpose:

- current-year dashboards.
- compare YTD current year through current week to historical YTD through the same week.

This avoids presenting 2026 partial-year totals as if they were full-year annual totals.

## 6) Superset Dataset Strategy

Recommended datasets:

- `analytics.vw_malaria_hf_period_bi`
- `analytics.vw_malaria_district_period_bi`
- `analytics.vw_malaria_district_year_bi`
- `analytics.vw_malaria_district_year_epi_bi`
- `analytics.vw_malaria_district_week_epi_bi`
- `analytics.vw_malaria_quality_bi`

Superset should compute display metrics using certified numerator and denominator columns:

```sql
SUM(total_confirmed_cases) / NULLIF(SUM(population_denominator), 0) * 1000
SUM(total_confirmed_cases) / NULLIF(SUM(population_denominator), 0) * 10000
SUM(total_confirmed_cases) / NULLIF(SUM(population_denominator), 0) * 100000
SUM(total_death_of_addmision) / NULLIF(SUM(total_addmision), 0)
SUM(rdt_positive_total) / NULLIF(SUM(rdt_examined_total), 0)
SUM(mic_positive_total) / NULLIF(SUM(mic_examined_total), 0)
```

Avoid Superset metrics that sum precomputed row-level rates.

## 7) Quality And Governance

Every canonical fact should carry quality fields so dashboards can show trust state without dropping rows silently.

Required quality dimensions:

```text
facility_is_synthetic
facility_has_catchment_surface
district_code_mismatch
district_source_is_single
population_quality_flag
population_method
data_completeness_flag
rows_missing_population
rows_missing_catchment_surface
synthetic_hf_count
unmatched_post_rows
```

Recommended dashboard quality banners:

- percent of rows without catchment surface.
- percent of rows without population denominator.
- percent synthetic facility rows.
- district mismatch count.
- number of districts with insufficient baseline.

## 8) Refresh And Durability

Target refresh chain:

1. Rebuild merge surface:
   - `analytics.mv_malaria_post_pre_2023_wide`
2. Rebuild catchment surface:
   - `analytics.mv_hf_catchments_surface`
3. Rebuild population spine:
   - `analytics.mv_catchment_population_year`
   - `analytics.mv_hf_population_year`
   - `analytics.mv_district_population_year`
4. Rebuild canonical facts:
   - `analytics.mv_malaria_hf_period_facts`
   - `analytics.mv_malaria_district_period_facts`
   - `analytics.mv_malaria_district_year_facts`
5. Rebuild EPI status layers:
   - `analytics.mv_malaria_district_year_epi_status`
   - `analytics.mv_malaria_district_week_epi_status`
   - optional `analytics.mv_malaria_district_ytd_epi_status`
6. Recreate BI-safe views.
7. Run validation checks and write a run snapshot.

Longer-term production improvement:

- use `REFRESH MATERIALIZED VIEW CONCURRENTLY` where unique indexes support it.
- keep stable view names for Superset.
- keep raw additive fact columns available even when derived status layers change.

## 9) Validation Checklist

Population validation:

- one row per catchment-year in `mv_catchment_population_year`.
- no duplicate `hf_code + year` in `mv_hf_population_year`.
- no duplicate `district_code_nmcp + year` in `mv_district_population_year`.
- source growth ratios are interpreted correctly as annual or cumulative.
- district population equals sum of included HF/catchment populations, with missing denominator counts surfaced.

Malaria fact validation:

- row counts match source merge where expected.
- pre/post metric sums reconcile with source.
- district-period fact sums reconcile to HF-period fact.
- district-year fact sums reconcile to district-period fact.
- synthetic/unmatched rows are preserved and flagged.

EPI validation:

- annual incidence matches the Excel formula after correcting Excel formula drift.
- baseline window and threshold method are explicit.
- current partial-year data is not compared to full annual thresholds unless marked as YTD.
- status code and rank are deterministic.

## 10) Decisions Still Needed

Required from the program/data owner:

1. Confirm the table and columns that contain catchment yearly growth ratios.
2. Confirm whether growth ratios are:
   - annual year-over-year multipliers,
   - cumulative ratios from a base year,
   - or already materialized annual population values.
3. Confirm baseline policy:
   - Excel-compatible 2018-2022 baseline,
   - rolling prior 5 years,
   - or a program-defined fixed window.
4. Confirm weekly EPI policy:
   - same-week historical baseline,
   - same-week plus/minus 1 week,
   - or a program-defined seasonal baseline.
5. Confirm whether the dashboard should show:
   - weekly status,
   - YTD status,
   - annual status,
   - or all three.
6. Confirm default display scale:
   - per 1k,
   - per 10k,
   - or per 100k.

If these are not available immediately, implementation can still start by discovering candidate population fields, building the population spine with explicit fallback methods, and producing a validation report before promoting BI views.

## 11) Suggested Implementation Order

Phase 1: Discovery and validation

- inspect population/growth-ratio columns.
- validate grain and coverage.
- write a population-source snapshot markdown artifact.

Phase 2: Population spine

- create `build_malaria_population_spine.sql`.
- create yearly catchment, HF, and district population MVs.
- add integrity checks for duplicate keys and denominator coverage.

Phase 3: Canonical facts

- create `build_malaria_canonical_facts.sql`.
- build HF-period, district-period, and district-year facts.
- keep old MVs until parity checks pass.

Phase 4: EPI status

- create `build_malaria_epi_status.sql`.
- build annual and weekly EPI status MVs.
- optionally build YTD status.

Phase 5: Superset delivery

- update/create BI-safe views.
- document certified metrics.
- add refresh orchestration and validation snapshots.

Phase 6: Customer review

- show Excel-compatible district-year view first.
- then show district-to-HF/catchment drilldown and quality/confidence panels.
