# Surveillance Alerts Dashboard V2 Migration Assessment

Date: 2026-07-07

Scope: live Superset dashboard `186`, titled `Surveillance Alerts Dashboard V2`,
and its presentation dataset `164`,
`surveillance_malaria_hf_period_dashboard_v2`.

This pass inspected live Superset metadata and did not change live Superset
objects.

Follow-up: the live migration was applied later on 2026-07-07 and is documented
in [`surveillance_alerts_dashboard_v2_live_migration_2026-07-07.md`](surveillance_alerts_dashboard_v2_live_migration_2026-07-07.md). Treat this
file as the pre-migration assessment and decision record.

Later correction: the post-migration dashboard scope was further corrected so
`source_era = 'current_post_2023_weekly'` is not treated as the operational
current-scope rule. Current Dashboard V2 reported-burden scope is weekly current
NMCP reporting-continuity rows from 2018 onward. The SQL snippets below are kept
as historical assessment evidence, not current implementation guidance.

## Live Findings

Dashboard `186` is published and currently contains charts `496`, `497`, `498`,
`499`, `500`, `502`, `503`, `504`, `505`, and `506`. Chart `501` exists but is
not attached to dashboard `186`.

Dataset `164` is still carrying the old global dashboard filter:

```sql
f.period_type = 'W'
  AND f.program_scope = 'current_nmcp_scope'
  AND f.source_era = 'current_post_2023_weekly'
  AND s.case_population_metric_status IN ('eligible', 'valid_with_warning')
    AS dashboard_default_included
```

This is wrong for two reasons:

- `valid_with_warning` is stale vocabulary. The accepted status is
  `eligible_with_warning`.
- `dashboard_default_included` mixes source scope and denominator eligibility.
  That is acceptable for incidence/signal charts, but it silently removes
  reported cases from additive burden and testing charts.

Charts `496` through `505`, except detached chart `501`, currently filter on
`dashboard_default_included = true`. Chart `506` does not use the old flag; it
uses explicit weekly/current-scope/source-era filters and is already closer to a
QA table than a production KPI.

Chart `503`, `Malaria V2 - Governorate triage table (Latest current week)`, is
attached to both dashboards `185` and `186`. Editing it in place will also
change dashboard `185`.

## Can One Chart Work Across Levels?

Yes, but only if it stays on the row-grain presentation dataset and lets
dashboard filters reduce the selected rows before metrics are calculated.

The usable path is:

- Dataset: `surveillance_malaria_hf_period_dashboard_v2`.
- Dimensions available for cross-filtering: governorate, district, HF code, HF
  name, plus period fields.
- Metrics must be ratio-of-sums or population-weighted expressions, not sums or
  averages of row-level rates.
- Governorate, district, and HF filters should narrow the same row-grain dataset
  before Superset evaluates the metric.

The draft query that pre-aggregates only by `period_start_date` cannot support
cross-filtering by governorate, district, or HF because those dimensions are
lost before the dashboard filter can operate.

For threshold trend charts:

- A single-HF selection shows that HF's own baseline, alert, and action
  thresholds.
- A multi-HF selection shows a population-weighted summary of HF-specific
  thresholds for the selected scope.
- That aggregate line is useful for management triage, but it is not an
  official district, governorate, or national epidemic threshold.

## Required Migration

### Dataset `164`

Replace the single global flag with two separate flags:

```sql
f.period_type = 'W'
  AND f.program_scope = 'current_nmcp_scope'
  AND f.source_era = 'current_post_2023_weekly'
    AS dashboard_reported_burden_scope_included
```

```sql
f.period_type = 'W'
  AND f.program_scope = 'current_nmcp_scope'
  AND f.source_era = 'current_post_2023_weekly'
  AND s.case_population_metric_status IN ('eligible', 'eligible_with_warning')
    AS dashboard_denominator_metric_scope_included
```

Update the dataset column descriptions so `case_population_metric_status` lists
only the current accepted values: `eligible`, `eligible_with_warning`, and
`counts_only`.

Add saved Superset metrics for population-weighted threshold lines:

- weighted baseline median per 1,000 allocated HF population.
- weighted alert threshold per 1,000 allocated HF population.
- weighted action threshold per 1,000 allocated HF population.

The old `dashboard_default_included` flag should not remain as a long-lived
public filter. If a zero-break migration is needed, it can be kept briefly as a
deprecated compatibility alias while charts are moved, then removed.

### Charts On Dashboard `186`

Use `dashboard_denominator_metric_scope_included = true` for:

- `496` Weekly incidence per 1k.
- `497` Alert/action rows.
- `499` HFs above alert/action.
- `502` Alert/action trend.
- `505` HF alert/action review queue.

Use `dashboard_reported_burden_scope_included = true` for:

- `498` RDT positivity.
- `503` Governorate triage table.
- `504` District triage table.

For charts `503` and `504`, denominator-dependent metrics such as incidence and
signals should remain internally denominator-qualified through their metric
expressions. The chart-level filter should not remove reported confirmed cases,
testing totals, or positivity observations from the table.

Chart `500` should either be split into two charts or rebuilt as a mixed chart
with separate metric logic:

- reported confirmed-case trend, using reported burden scope.
- incidence plus weighted baseline/alert/action thresholds, using internal
  denominator-qualified and population-weighted metric expressions.

The accepted decision is to split chart `500`. The alternative was to keep one
mixed chart and make each metric protect its own eligibility logic internally.
That works technically, but it places reported counts, denominator-qualified
incidence, and weighted thresholds into one chart with different units and
different row-eligibility rules. Splitting is easier to explain and harder to
misread.

Chart `501` is not on dashboard `186`. Accepted decision: do not reattach it.

Chart `506` should remain a QA/status table, but its vocabulary and descriptions
should be checked after dataset `164` is migrated.

### Dashboard Text

Add or update a dashboard note for threshold charts:

```text
Incidence and thresholds use denominator-qualified reporting HFs with allocated
HF catchment population. Aggregate threshold lines are population-weighted
summaries of HF-specific baselines for the selected scope; they are not official
district, governorate, or national epidemic thresholds.
```

Add a short note near burden/testing charts when needed:

```text
Reported burden and testing totals use the current weekly NMCP reporting scope;
incidence and alert signals use only rows with eligible denominator context.
```

Concise management-facing wording is documented in:

- [`malaria_dashboard_v2_management_note_2026-07-07.md`](malaria_dashboard_v2_management_note_2026-07-07.md)
- [`malaria_dashboard_v2_management_note_ar_2026-07-07.md`](malaria_dashboard_v2_management_note_ar_2026-07-07.md)

## User Clicks Or Small Manual Actions

These do not need source or metric redesign:

- Adjust chart sizing and placement after migration.
- Reapply table sort order in the Superset UI.
- Choose final axis formatting and colors.
- Review the wording of dashboard markdown notes.

## Decisions Before Live Migration

1. Chart `503` is shared by dashboards `185` and `186`. Recommended action:
   duplicate it for dashboard `186` before changing filters, unless dashboard
   `185` should intentionally inherit the same migration.

2. Chart `500` will be split into a reported case trend and an
   incidence/threshold trend. The two measures have different eligibility rules
   and different units.

3. Chart `501` stays detached and should not be reattached during this
   migration.

4. The old `dashboard_default_included` field should be removed after chart
   migration. It may exist only during the migration transaction if needed to
   avoid a short live break; the accepted final state removes it.

## Caveats And How To Remove Them

The dashboard can be useful before all caveats are removed, but the caveats
must be visible.

Current caveats:

- Incidence and signal metrics apply only to denominator-qualified rows.
- Reported burden and testing totals apply to the current weekly NMCP reporting
  scope, not to a full national denominator.
- Weighted threshold lines summarize HF-specific thresholds for the selected
  rows. They are not official administrative-unit thresholds.
- Missing weeks or incomplete imported source years are source coverage gaps,
  not zero disease.

Source-data work that would reduce or remove caveats:

- Complete effective program-scope review for reporting HFs after 2021.
- Resolve unmapped post-source HF and district codes through QA surfaces rather
  than raw-name filters.
- Keep `dims.hfs_catchments` as the focused staff-maintained HF catchment
  mapping source.
- Complete missing PPC/catchment population mappings and document accepted 2004
  population plus growth assumptions.
- Define and accept a real district/governorate/national threshold methodology
  if official aggregate thresholds are required. Population-weighted HF
  threshold summaries are not that methodology.
