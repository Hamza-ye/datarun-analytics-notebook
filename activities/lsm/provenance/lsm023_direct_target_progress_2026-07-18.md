# LSM Direct Target Progress

Date: 2026-07-18

Status: remote Step 19E passed; dashboard 194 frozen at this boundary

## Result

`lsm_work.lsm_village_workday_status` is the single target-management and
export surface. It has 53,826 rows: one row for each of 8,971 accepted target
assignments and six configured Workdays. Every accepted target has exactly one
assignment-planned Workday. Unreported target/workdays remain present with
zero observed measures; ratios remain curated Superset metrics.

One boolean column, `campaign_observed_workday_flag`, was added to this same
materialization. It lets headline cards select the latest Workday with any
accepted field report while retaining every unreported target in the
denominator. It is not another view, aggregate, or metric source.

Dataset 201 now has 73 described columns and 35 curated metrics. The exact
latest field report time remains available in the dataset even though it is
not repeated in the new target table.

## Database Acceptance

The rollback-only gate and the owning target validator passed:

- every old target-progress, daily-output, denominator, and reporting value was
  preserved;
- 49,465 target/workday rows were currently unreported and remained visible;
- planned Workday order/date and actual Workday remained distinct;
- zero-report rows contained no observed field measures;
- positivity and intervention numerator/denominator bounds passed;
- no stored ratio column or fourth composition surface was introduced; and
- representative progress, planned/actual, and target-table queries completed
  in about 49-180 ms at the database.

## Superset Result

The existing charts `635-638`, `641-642`, and `664-665` now read physical
dataset 201. Their chart types, axes, formats, latest-observed-day behavior,
titles, and positions were preserved.

Three charts were appended to the existing Team Progress tab:

| code | chart ID | presentation |
| --- | ---: | --- |
| `TP02` | 677 | stacked target reporting status by Workday |
| `TP03` | 678 | planned-versus-actual Workday native heatmap |
| `TP04` | 679 | full-width target reporting and field-results table |

Chart 679 initially exposed a Superset JSON serialization failure when a
timestamp-valued saved metric was included. The bounded repair removed that
repeated timestamp from this table only. The timestamp remains a described
dataset column and metric, and the existing exact operational-time chart
remains unchanged. No weaker visual or calculated substitute was introduced.

All 11 migrated/new saved queries passed sequentially in 209-476 ms. The final
dashboard validator passed with eight tabs, 41 active/layout charts, five
horizontal native filters, owners `adel` and `admin`, publication enabled, and
manual refresh. The existing Raw Data tab and all prior manual layout changes
remain present.

## Stop Boundary

By user decision, no further chart migration, dashboard cleanup, inventory,
quality, or supervisor expansion is applied to dashboard 194. It is preserved
as the current operational artifact. A separate later slice will design a
minimal management dashboard from only the three promoted physical datasets:

```text
lsm_field_event_fact
lsm_village_workday_status
lsm_field_intervention_selection
```

That future work begins with a visual/story design and explicit acceptance; it
does not replay or replace dashboard 194.

## Replay And Acceptance

- [target/workday build](../scripts/24_build_lsm_village_workday_status.sql);
- [target/workday acceptance](../scripts/25_check_lsm_village_workday_status.sql);
- [target chart gate](../scripts/31_check_lsm_target_chart_rebase.sql);
- [dataset installer](../dashboards/install_lsm_field_management_datasets.py);
- [read-only profiler](../dashboards/profile_lsm_target_chart_rebase.py);
- [fingerprint-guarded migration](../dashboards/migrate_lsm_target_progress_to_direct_source_once.py);
- [one-chart serialization repair](../dashboards/repair_lsm_target_results_table_once.py);
- [saved-chart query validator](../dashboards/validate_lsm_management_story_chart_data.py); and
- [full dashboard validator](../dashboards/validate_lsm_superset_dashboard.py).
