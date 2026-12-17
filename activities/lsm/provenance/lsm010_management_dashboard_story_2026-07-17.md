# LSM Management Dashboard Story Checkpoint

Date: 2026-07-17

## Scope

This checkpoint records the bounded field-risk/response serving build, manual
campaign refresh, Superset chart validation, and migration of published
dashboard `194` to the accepted seven-tab management story. It does not change
the operational source, canonical/reference contracts, PostgreSQL or Superset
resources, timeout/cache/async settings, or automated refresh scheduling.

## Source And Serving Result

[`18_profile_lsm_management_story.sql`](../scripts/18_profile_lsm_management_story.sql) passed against remote `datarun_meta`:

- 2,482 production field-detail rows, all unique at detail-event grain;
- no missing workday, supervisor, field team, target, or breeding-source type;
- 11 observed breeding-source types;
- all observed intervention labels resolved uniquely through option metadata;
- 1,443 proposed field-risk rows conserving all 2,482 details;
- 427 larval-positive details and 420 positive details with a reported response;
- 14 Temphos-applied details / 127 mL; and
- 1,180 growth-regulator-applied details / 25,282 g, with no negative product
  quantity.

[`19_build_lsm_management_story.sql`](../scripts/19_build_lsm_management_story.sql) installed:

- the source and materialized field-risk/response projection at workday +
  supervisor + field team + target + geography + breeding-source type;
- its dashboard composition;
- a thin distinct-detail intervention-category companion that excludes direct
  habitat, positivity-denominator, and product-quantity measures; and
- a campaign-pulse composition that retains every field-progress denominator
  row before marking observed campaign workdays and reporting coverage.

[`20_check_lsm_management_story.sql`](../scripts/20_check_lsm_management_story.sql) passed uniqueness, source conservation,
count bounds, thin-companion conservation, unit separation, filter-label
completeness, and workday-date reconciliation. The sequential manual refresh
then completed with row counts:

```text
submission_status    642
field_progress       606
field_risk_response  1443
supervision_progress 522
larvicide_reported   531
entomology_summary   24
quality_issue        746
team_identity        6648
```

The user reported that Airbyte now syncs `data_submission`, `events`, and
`tall_canonical` in one job. This reduces the transient cross-table lag seen
when those tables advanced on separate schedules; analytical refresh remains a
manual repository operation after a completed source advance.

## Current Progress Reconciliation

The accepted campaign-pulse query and saved Big Number query contexts agree:

| workday | cumulative snapshot targets | snapshot scope | progress | field teams reporting | supervisor-covered teams |
| --- | ---: | ---: | ---: | ---: | ---: |
| 2026-07-15 | 1,328 | 8,971 | 14.80% | 82 / 87 | 73 / 87 |
| 2026-07-16 | 2,700 | 8,971 | 30.10% | 73 / 87 | 58 / 87 |

Day 2 distinct targets worked are 1,373. Field-applied quantities are 57 then
70 mL Temphos and 13,742 then 11,540 g growth regulator for Day 1 and Day 2.
Reported supply movement currently contains a 234,000 g Limitor opening
position and no quantity normalized to mL; the mL supply chart therefore has a
truthful empty state.

## Superset Result

Virtual datasets `192`, `193`, and `194` are the field-risk/response,
intervention-category, and campaign-pulse datasets. Every target dataset column
has a description and readable label, and all declared reusable metrics are
installed.

Charts `635`–`651` were created through a chart-only bounded migration. Native
Superset 6.1 query contexts were then persisted under strict identity and
empty-context preconditions. This preserved:

- `LAST_VALUE` daily semantics for six campaign headline cards;
- both axes of the daily-output/cumulative-progress mixed chart;
- native `heatmap_v2` for team/workday output and supervisor/source-type risk;
- non-stacked multi-select intervention-category counts;
- separate field-applied Temphos mL and growth-regulator g charts; and
- fixed gram versus mL supply-movement charts.

The sequential chart-data validator passed all 18 management-story charts.
The metadata validator separately confirmed the exact 21-column saved raw
query for `Data Quality Drill-Through`; MCP returned an empty transport payload
for that raw table, so its rendered data remains part of browser acceptance.
Individual queries completed in roughly 0.20–0.51 seconds; the two-query mixed
chart was about 0.51 seconds. The supervisor principal table returns separate
source-reported and direct progress plus operational report timestamps at
supervisor/workday grain. Timestamp display is formatted to second precision
only in that table; the dataset columns remain native datetimes.

Dashboard `194` is published, owned by `admin`, and contains 29 charts once
each under these deferred tabs:

1. Campaign Overview;
2. Supervisor Progress;
3. Team Progress;
4. Field Risk And Larvicide Response;
5. Entomology Signals;
6. Larvicide Supply And Movements; and
7. Data Quality And Lineage.

The principal supervisor and team tables are full-width. The filter panel has
only Governorate, District, Operational Supervisor, Team, and Workday.
District cascades from Governorate and Team from Operational Supervisor;
Supervisor is global, Team retains field-team semantics, and Entomology remains
outside the false Workday/Team axes. Cross-filter scope is global only where
the same conformed dataset dimension exists. Refresh frequency remains zero.

[`validate_lsm_superset_dashboard.py`](../dashboards/validate_lsm_superset_dashboard.py) passed the nine target dataset contracts,
29 chart identities and semantic controls, exact tab order, chart uniqueness,
full-width tables, filter targets/cascades/chart+tab scopes, ownership,
publication, cross-filter configuration, and absence of dashboard markdown.
The validator did not run its opt-in whole-dataset live-count sweep.

## Remaining Acceptance

Browser visual review should now check the first-tab `LAST_VALUE` display, one
Workday selection, Supervisor → Team cascade, one table cross-filter click, tab
deferred loading, readable widths, and any user-desired layout polish. Do not
re-run the bounded chart, query-context, timestamp-display, or layout migration
scripts after UI edits; each already refuses its original pre-migration state.
