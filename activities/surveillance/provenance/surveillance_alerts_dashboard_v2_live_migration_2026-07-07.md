# Surveillance Alerts Dashboard V2 Live Migration

Date: 2026-07-07

Scope: live Superset dataset `164`, dashboard `186`, and saved charts on
dataset `164`.

## Changes Applied

Dataset `164`, `surveillance_malaria_hf_period_dashboard_v2`:

- Removed `dashboard_default_included` from the dataset SQL and column metadata.
- Added `dashboard_reported_burden_scope_included`.
- Added `dashboard_denominator_metric_scope_included`.
- Updated `case_population_metric_status` description to the accepted values:
  `eligible`, `eligible_with_warning`, and `counts_only`.
- Added weighted threshold metrics:
  - `weighted_baseline_median_per_1k_allocated_hf_population`
  - `weighted_alert_threshold_per_1k_allocated_hf_population`
  - `weighted_action_threshold_per_1k_allocated_hf_population`

Chart filter migrations:

| Superset ID | chart | migrated filter |
| --- | --- | --- |
| `496` | `Malaria V2 - Weekly incidence per 1k` | `dashboard_denominator_metric_scope_included = true` |
| `497` | `Malaria V2 - Above action rows` | `dashboard_baseline_signal_scope_included = true` |
| `498` | `Malaria V2 - RDT positivity` | `dashboard_reported_burden_scope_included = true` |
| `499` | `Malaria V2 - HFs above action` | `dashboard_baseline_signal_scope_included = true` |
| `500` | `Malaria V2 - Weekly incidence and weighted thresholds` | `dashboard_baseline_signal_scope_included = true` |
| `501` | `Malaria V2 - RDT positivity trend` | `dashboard_reported_burden_scope_included = true`; remains detached |
| `502` | `Malaria V2 - Alert/action trend` | `dashboard_baseline_signal_scope_included = true` |
| `503` | `Malaria V2 - Governorate triage table (Latest current week)` | `dashboard_reported_burden_scope_included = true` |
| `504` | `Malaria V2 - District triage table` | `dashboard_reported_burden_scope_included = true` |
| `505` | `Malaria V2 - HF alert/action review queue` | `dashboard_baseline_signal_scope_included = true` |

Chart `506`, `Malaria V2 - Denominator and signal status QA`, now uses
`dashboard_reported_burden_scope_included = true` so QA status is profiled over
the same current NMCP weekly reporting-continuity scope as reported burden.

Chart `500` was repurposed from the old mixed incidence/cases chart into the
incidence and weighted-threshold trend:

- `weekly_cases_per_1k_allocated_hf_population`
- `weighted_baseline_median_per_1k_allocated_hf_population`
- `weighted_alert_threshold_per_1k_allocated_hf_population`
- `weighted_action_threshold_per_1k_allocated_hf_population`

New chart `525`, `Malaria V2 - Reported confirmed cases trend`, was created and
attached to dashboard `186` as the separate reported-burden trend.

Chart `503` remains shared by dashboards `185` and `186`. It was updated in
place because removing `dashboard_default_included` from dataset `164` would
otherwise leave the shared chart broken. Dashboard `185` therefore inherits the
corrected reported-burden filter for chart `503`.

## Validation

Live metadata validation after migration:

- Dataset `164` SQL no longer contains `dashboard_default_included`.
- Dataset `164` SQL contains both new scope flags.
- Dataset `164` column metadata contains:
  - `dashboard_reported_burden_scope_included`
  - `dashboard_denominator_metric_scope_included`
- Dataset `164` has all three weighted threshold metrics.
- Saved charts on dataset `164` no longer reference `dashboard_default_included`
  in `params` or `query_context`.
- Chart `501` remains detached from dashboards.
- Dashboard `186` contains charts:
  `496`, `497`, `498`, `499`, `500`, `502`, `503`, `504`, `505`, `506`, and
  `525`.
- Dashboard `186` layout includes chart `525`.

Dataset SQL compilation/count check:

| rows total | reported-scope rows | denominator-metric rows |
| --- | --- | --- |
| `589750` | `304931` | `188561` |

## Follow-Up Chart Fix

Later on 2026-07-07, the weekly incidence and weighted-threshold charts raised
a Superset DB-engine error because PostgreSQL returned unbounded `numeric`
precision from denominator divisions. The saved Superset metrics were updated
to cast rate numerators and denominators to `double precision`:

- `weekly_cases_per_1k_allocated_hf_population`
- `weighted_baseline_median_per_1k_allocated_hf_population`
- `weighted_alert_threshold_per_1k_allocated_hf_population`
- `weighted_action_threshold_per_1k_allocated_hf_population`
- `rdt_positivity`
- `inpatient_case_fatality`

Chart `500` was also converted from `mixed_timeseries` to
`echarts_timeseries_line`. The earlier split migration removed its secondary
series, so keeping a mixed-timeseries chart left Explore with missing required
settings.

Charts `496`-`499` were given an explicit `No filter` temporal range in their
saved chart metadata. They still use `is_latest_current_week = true`; the added
time-range metadata is only to keep Superset Explore from treating the saved
KPI card configuration as incomplete.

Validation after this fix:

- latest-week incidence metric type: `double precision`.
- latest-week weighted action-threshold metric type: `double precision`.
- chart `500` viz type: `echarts_timeseries_line`.
- chart `500` `query_context` cleared for regeneration by Superset.
- charts `496`-`499` have explicit `period_start_date` temporal filters with
  `No filter` plus their existing latest-week filters.

## Follow-Up Performance Cache

Later on 2026-07-07, dataset `164` was switched from the heavy Superset virtual
join to the physical presentation cache:

```sql
SELECT * FROM surveillance.malaria_hf_period_dashboard_v2_cache
```

The cache preserves the same grain and Dashboard V2 fields, but materializes the
fact/signal join, split scope flags, latest-week flag, and double-precision
rate/threshold columns. It is rebuilt by the normal surveillance refresh after
the accepted HF-period fact and HF-period alert signal.

Dataset `164` metadata was refreshed and saved chart `query_context` values were
cleared for charts `496`, `497`, `498`, `499`, `500`, `502`, `503`, `504`,
`505`, `506`, and `525`.

See
[`surveillance_alerts_dashboard_v2_cache_performance_2026-07-07.md`](surveillance_alerts_dashboard_v2_cache_performance_2026-07-07.md) for the
validation counts and timing profile.

## Follow-Up Action Triage Refinement

Later on 2026-07-07, the action-signal comparison was corrected from
`current incidence >= threshold` to `current incidence > threshold`. This avoids
classifying zero-case rows as action when the historical action threshold is
zero.

## Follow-Up Weekly Scope Correction

Later on 2026-07-07, the Dashboard V2 presentation cache scope flags were
corrected so operational dashboard eligibility no longer depends on
`source_era = 'current_post_2023_weekly'`.

The corrected meanings are:

- `dashboard_reported_burden_scope_included`: weekly current NMCP
  reporting-continuity rows from 2018 onward.
- `dashboard_denominator_metric_scope_included`: reported-burden scope plus
  denominator eligibility for incidence/rate metrics.
- `dashboard_baseline_signal_scope_included`: denominator-metric scope plus at
  least 3 usable baseline observations for alert/action threshold
  interpretation.

`source_era` remains useful as import/source-table provenance, but it is not an
operational scope rule. Alert/action baseline readiness depends on same-HF,
same-period denominator-qualified history, not a different source system
beginning in 2023. Later on 2026-07-07, the accepted denominator range was
expanded to `2018-2026`, so some 2021-2022 rows may also become baseline-ready
where the same HF/week has enough prior denominator-qualified observations.

Live Superset dataset `164` metadata was refreshed after this cache change. The
new `dashboard_baseline_signal_scope_included` column is visible in Explore, and
`dashboard_default_included` remains absent.

The `is_latest_current_week` flag was also tightened to apply only to rows that
are inside `dashboard_reported_burden_scope_included` and match the latest
current weekly period date.

Saved chart filters were updated as follows:

| Superset ID | chart | corrected filter |
| --- | --- | --- |
| `497` | `Malaria V2 - Above action rows` | `dashboard_baseline_signal_scope_included = true` |
| `499` | `Malaria V2 - HFs above action` | `dashboard_baseline_signal_scope_included = true` |
| `500` | `Malaria V2 - Weekly incidence and weighted thresholds` | `dashboard_baseline_signal_scope_included = true` |
| `502` | `Malaria V2 - Alert/action trend` | `dashboard_baseline_signal_scope_included = true` |
| `505` | `Malaria V2 - HF alert/action review queue` | `dashboard_baseline_signal_scope_included = true`; retains `signal_code in ('above_alert_threshold', 'above_action_threshold')` |
| `506` | `Malaria V2 - Denominator and signal status QA` | `dashboard_reported_burden_scope_included = true`; removed the old explicit `source_era = 'current_post_2023_weekly'` filter |

Dataset `164` received action-focused metrics:

- `hfs_above_action_threshold`
- `confirmed_cases_in_action_rows`
- `confirmed_cases_in_alert_action_rows`

Chart `497` now highlights above-action rows, and chart `499` highlights HFs
above action. Governorate, district, and HF triage tables expose action rows,
HFs above action, and confirmed cases in action rows as first-review fields.
