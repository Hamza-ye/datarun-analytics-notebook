# LSM Direct Field-Chart Rebase

Date: 2026-07-18

Status: remote Step 19D passed

## Result

The existing field charts now read the promoted materialized owners directly:

| charts | Superset dataset |
| --- | --- |
| `F04`, `FR01-FR04`, `FR06-FR11` | `lsm_field_event_fact` / ID 200 |
| `FR05` | `lsm_field_intervention_selection` / ID 202 |

No chart was recreated. Titles, chart types, axes, series roles, labels,
formats, units, non-stacked intervention presentation, and both native
heatmaps were retained. Dataset 200 now has 133 physical columns plus two
Superset calculated size-axis labels and 25 curated metrics. Dataset 202 keeps
56 columns and two curated metrics.

## Equivalence

The rollback-only database gate checked the old and promoted calculations at
their most detailed comparable dimensions.

| check | mismatches |
| --- | ---: |
| old nonzero field-output groups missing or changed in the direct fact | 0 |
| old field-risk groups changed in the direct fact | 0 |
| old intervention-type groups changed in the selection bridge | 0 |
| old categorical size cells missing or changed in the direct fact | 0 |

The first comparison found one direct-only team/workday group containing ten
newer inspections. The size comparison found the same ten inspections as
direct-only size cells. This was materialization freshness, not a semantic
difference: the old field-progress and size materializations had not reached
that newly synced group, while the direct event fact and the independently
refreshed field-risk materialization had. Migration therefore requires every
old nonzero value to be preserved and permits accepted direct-fact evidence to
be newer than a replaced materialization.

Representative direct event and intervention queries completed in about
3-11 ms at the database. All 12 migrated saved charts then executed
sequentially through Superset in 154-366 ms. The categorical size heatmap
returned its eight populated cells. Temphos remained millilitres and growth
regulator remained grams.

## Filters and presentation preservation

The five visible native filters remain, in order:

1. Governorate;
2. District;
3. Operational Supervisor;
4. Team; and
5. Workday.

The migration replaced only obsolete field dataset targets with the direct
event and intervention-selection targets. Existing chart scopes, tab scopes,
District and Team cascades, horizontal orientation, cross-filter configuration,
publication state, owners, and defaults were not changed.

The dashboard `position_json` fingerprint remained identical. This preserved
all manual layout and height changes, the existing `Raw Data` tab, and its
Arabic `مصادر التوالد الكبيرة` table on dataset 196. No markdown, note,
placeholder, alternative chart, resource setting, or dashboard-creation replay
was introduced.

The complete dashboard metadata validator also passed with eight tabs, 38
active/layout charts, five filters, the existing `adel` and `admin` dashboard
owners, and no live-count query.

## Replay and acceptance

- [database gate](../scripts/30_check_lsm_field_chart_rebase.sql);
- [dataset installer](../dashboards/install_lsm_field_management_datasets.py);
- [fingerprint-guarded one-time migration](../dashboards/migrate_lsm_field_charts_to_direct_sources_once.py);
- [post-migration metadata check](../dashboards/validate_lsm_field_chart_rebase.py);
- [direct dataset metadata check](../dashboards/validate_lsm_field_management_metadata.py);
- [complete dashboard metadata check](../dashboards/validate_lsm_superset_dashboard.py); and
- [sequential saved-chart data check](../dashboards/validate_lsm_management_story_chart_data.py).

The next bounded slice is
[Step 19E](../LSM_2026_OPERATIONAL_ANALYTICS_WORK_SEQUENCE.md#19e---rebase-target-and-team-progress).
