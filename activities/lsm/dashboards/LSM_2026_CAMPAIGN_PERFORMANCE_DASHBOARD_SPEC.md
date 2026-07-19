# LSM July 2026 Campaign Performance Dashboard Specification

Date: 2026-07-18

Status: selected design; implementation authority for one new draft Superset
dashboard

## Asset Boundary

Create one new dashboard:

| property | value |
| --- | --- |
| title | `LSM July 2026 - Campaign Performance` |
| slug | `lsm-july-2026-campaign-performance` |
| state at handoff | draft / unpublished |
| owners | `admin` and `adel`, when both existing users are available |
| tabs | `Campaign Brief`, `Responsibility`, `Risk And Action` |

The dashboard is a new management surface. It must not update, replay, attach
to, or otherwise change `LSM July 2026 - Daily Operations` (dashboard 194) or
any chart currently attached to it.

Creation automation is one-time only. It must refuse to run if the dashboard
title, slug, or any stable chart title already exists. It has no update mode,
so later UI polishing cannot be overwritten by a repository replay.

Some clean display titles already belong to charts attached to dashboard 194.
Each new saved chart therefore uses the stable stored name
`<code> · <display title>` while its dashboard-layout title remains the clean
display title declared below. This keeps the new assets isolated without
showing implementation qualifiers in the management presentation.

## Purpose

The dashboard supports a progressive management investigation:

```text
read campaign reach and reporting
→ compare responsibility or geography
→ inspect the risk and recorded action behind the result
→ verify the exact target/workday rows
```

It is minimal by analytical question rather than by raw component count.
Headline cards are small reading aids; the body contains no repeated chart for
every possible disaggregation.

The dashboard does not contain freshness, inventory, entomology,
supervisor-form reporting, audit, lineage, data-quality, financial,
cost-effectiveness, causal-impact, large-source, or behind/on-track claims.
Operational timestamps remain available in the datasets and exports but are
not a dashboard story.

## Source And Metric Boundary

Only the three promoted virtual datasets are runtime dependencies. Each uses a
minimal `SELECT *` from its materialized database owner:

| Superset dataset | materialized source | role |
| --- | --- | --- |
| 200, `lsm_field_event_fact` | `lsm_work.lsm_field_event_fact` | exact production field submissions and breeding-source inspections |
| 201, `lsm_village_workday_status` | `lsm_work.lsm_village_workday_status` | complete campaign target/workday population, including unreported targets |
| 202, `lsm_field_intervention_selection` | `lsm_work.lsm_field_intervention_selection` | one inspection and selected intervention type |

No regular BI view, stored ratio, copied database fact, or second metric source
is introduced. Curated Superset ratio-of-sums metrics remain the calculation
authority. Field-team submissions are the source of every displayed field
result; grouping by Operational Supervisor does not make the supervisor form
the source.

## Common Filter And Interaction Contract

The native filter bar is horizontal and ordered:

```text
Workday | Operational Supervisor → Team | Governorate → District
```

All five filters target the compatible columns on datasets 200–202. Team
cascades from Operational Supervisor. District cascades from Governorate. The
responsibility and geography cascades remain independent because a team may
span districts or governorates.

Target Location is not a permanent sixth control. It is available in the
target table, dataset export, and compatible cross-filter interactions.

Charts may emit only dimensions they actually possess. A breeding-source or
intervention selection does not filter the complete target denominator.
Workday, responsibility, and geography selections may filter all three
datasets through their conformed columns.

No Workday selection means campaign-to-date for cumulative metrics and the
observed campaign timeline for daily charts. Selecting a Workday narrows
compatible charts to that team-selected operational day.

## Visualization Evidence

The implementation uses chart families confirmed against the installed
Superset 6.1.0 schemas and saved native examples before creation:

| family | accepted use and checked boundary |
| --- | --- |
| ECharts Gauge | one principal bounded ratio; installed `gauge_chart` configuration and saved native gauge inspected |
| Big Number with Trend | last observed cumulative/reached/remaining/reporting values; installed schema and accepted LSM charts 635, 636, 638, and 665 inspected |
| Mixed Time Series | discrete daily output plus cumulative ratio, and two product quantities on explicitly separate axes; installed schema and accepted LSM chart 641 inspected |
| ECharts horizontal bar | precise ordered comparisons across supervisors, teams, governorates, and districts; installed schema and saved categorical bars inspected |
| ECharts stacked bar | mutually exclusive target/workday reporting statuses; installed schema and accepted LSM chart 677 inspected |
| Native Heatmap | planned-versus-actual days, intervention selection by day, and categorical source-size pattern; accepted native charts 670 and 678 inspected; the 6.1.0 component receives filters but does not implement cell-click cross-filtering |
| Bubble | two quantitative ratios plus inspection-count size by source type; installed `bubble_v2` configuration and a saved native bubble inspected; the 6.1.0 component receives filters but does not implement bubble-click cross-filtering |
| Table | one full-width target verification/export surface; official server-pagination/search/export behavior and accepted LSM chart 679 inspected |

Superset documents native filters, tabs, semantic datasets, cross-filters,
drill workflows, draft publication, table behavior, and filtered export in its
[dashboard guide](https://superset.apache.org/user-docs/using-superset/creating-your-first-dashboard/)
and [feature overview](https://superset.apache.org/). Apache ECharts documents
the two-continuous-axis scatter model and third-measure symbol sizing in its
[scatter guide](https://echarts.apache.org/handbook/en/how-to/chart-types/scatter/basic-scatter/)
and [dataset mapping guide](https://echarts.apache.org/handbook/en/concepts/dataset/).
The Superset 6.1.0
[Table controls](https://github.com/apache/superset/blob/6.1.0/superset-frontend/plugins/plugin-chart-table/src/controlPanel.tsx)
and
[query builder](https://github.com/apache/superset/blob/6.1.0/superset-frontend/plugins/plugin-chart-table/src/buildQuery.ts)
confirm page-size/offset queries, server-side prefix search, row-count
queries, and full row-limit use for downloads.

Advanced ECharts overrides are not required. If an installed Superset chart
cannot preserve the specified meaning or interaction, its stable code and
title remain a named manual handoff; automation must not substitute a weaker
chart.

## Tab 1 - Campaign Brief

The first tab answers how much of the campaign target has been reached, how
much remains, whether field teams are reporting, how output accumulated, and
what operational reporting outcomes were recorded by Workday.

| code | title | type | dataset | measure and configuration | interaction |
| --- | --- | --- | --- | --- | --- |
| CP01 | Campaign Locations Reached (%) | `gauge_chart` | 201 | `campaign_locations_reached_ratio`; fixed 0–100% semantic range; percentage format | receives common filters |
| CP02 | Campaign Locations Reached | `big_number` | 201 | `campaign_locations_reached`; last observed Workday; trend is secondary | receives common filters |
| CP03 | Campaign Locations Remaining | `big_number` | 201 | `campaign_locations_remaining`; last observed Workday; no pace grade | receives common filters |
| CP04 | Field Team Reporting Coverage | `big_number` | 201 | `field_reporting_coverage_ratio`; reporting/configured denominator in tooltip | receives common filters |
| CP05 | Daily Locations Reached And Campaign Progress | `mixed_timeseries` | 201 | daily reached bars on the primary axis; cumulative reach ratio line on the percentage secondary axis; observed Workdays only | Workday selection and cross-filter |
| CP06 | Target Reporting Status By Workday | stacked `echarts_timeseries_bar` | 201 | absolute target counts by mutually exclusive `reporting_status_label`; observed Workdays only | Workday/status cross-filter to target rows |

The status chart uses absolute counts rather than a 100% normalization because
the denominator is available and management needs the size of the unreported
and exception populations, not only their share.

## Tab 2 - Responsibility

The second tab compares one useful level at a time. The top row starts with
supervisors and governorates. The next row exposes teams and districts within
the selected scope. The final visual verifies target/workday evidence.

| code | title | type | dataset | measure and configuration | interaction |
| --- | --- | --- | --- | --- | --- |
| RS01 | Supervisor Progress And Team Reporting | grouped horizontal `echarts_timeseries_bar` | 201 | campaign reach percentage and field-team reporting coverage; grouped by Operational Supervisor; exact values in tooltip | supervisor cross-filter |
| RS02 | Team Progress In Selected Scope | ranked horizontal `echarts_timeseries_bar` | 201 | campaign reach percentage by Team; lowest 15 shown before a supervisor selection, all teams in a selected supervisor scope | team cross-filter |
| RS03 | Governorate Campaign Progress | horizontal `echarts_timeseries_bar` | 201 | campaign reach percentage by Governorate; reached and campaign-start counts in tooltip | governorate cross-filter |
| RS04 | District Campaign Progress | ranked horizontal `echarts_timeseries_bar` | 201 | campaign reach percentage by District; lowest 25 shown before a governorate selection, all districts in selected scope | district cross-filter |
| RS05 | Planned And Actual Workdays | `heatmap_v2` | 201 | planned Workday × team-selected actual Workday; cell is daily reached locations; descriptive only | receives common filters; no unsupported cell-click claim |
| RS06 | Target Reporting And Field Results | full-width server-paginated `table` | 201 | target, responsibility, geography, planned/actual day, status, reach, reports, inspection, positivity, intervention, and separately unit-labelled product inputs; 100-row pages and a download row limit covering the 53,826-row population | server-side search, filtered export, and compatible row cross-filter |

Ranked team and district charts prevent all lower-level categories from
appearing at once. Selecting their parent scope exposes the complete smaller
child set. No chart infers geography from a team or responsibility from a
target name.

## Tab 3 - Risk And Action

The third tab explains what teams found and what they recorded doing, without
claiming causality or epidemiological impact.

| code | title | type | dataset | measure and configuration | interaction |
| --- | --- | --- | --- | --- | --- |
| RA01 | Breeding Source Risk And Intervention | `bubble_v2` | 200 | entity = breeding-source type; x = larval positivity; y = positive-source intervention coverage; bubble size = inspections; production inspection rows only | receives common filters; source type remains in tooltip/detail, with no unsupported bubble-click claim |
| RA02 | Breeding Sources By Length And Width | `heatmap_v2` | 200 | categorical length × width; cell = size-applicable inspections; tires and household storage containers excluded as non-applicable; no calculated area/volume | receives common filters; source detail/export remains available |
| RA03 | Intervention Types By Workday | `heatmap_v2` | 202 | Workday × readable intervention type; cell = selected inspections; types are non-exclusive | receives common filters; no unsupported cell-click claim |
| RA04 | Field-Applied Larvicide By Workday | `mixed_timeseries` | 200 | Temphos mL bars on the primary axis; growth-regulator g line on the secondary axis; legends and axes retain explicit units; never stacked, added, or divided | Workday cross-filter and common filters |

The installed Bubble tooltip accepts only x, y, and size. RA01 therefore shows
the two ratios and inspection count directly; their additive numerator and
denominator fields remain visible in RS06 and dataset drill/export. No
unsupported ECharts override or weaker replacement chart is introduced.

## Layout Contract

- Tabs are deferred so only the active tab loads.
- CP01–CP04 occupy one compact headline row; CP05 and CP06 each receive enough
  width to keep axes and status labels readable.
- RS01 and RS03 are the top-level comparison row; RS02 and RS04 are the
  selected-scope child row; RS05 and RS06 are separate full-width rows.
- RA01 and RA02 are the risk-pattern row; RA03 is full width; RA04 is full
  width so both units and axes remain legible.
- The target table is the only permanent table and is never placed beside a
  chart.
- Colors are restrained: one sequential heatmap palette, one neutral
  responsibility palette, one status palette with emphasis reserved for
  unreported/exception states, and two fixed product colors. No traffic-light
  grade or decorative KPI color is introduced.
- The dashboard contains no Markdown components, manuals, instructions, or
  placeholder notes.

## Creation And Validation Acceptance

Creation is accepted only when:

1. the dashboard exists once, remains unpublished, and has the selected title,
   slug, owners, three tabs, and horizontal filter bar;
2. dashboard 194 and all its charts have unchanged metadata fingerprints;
3. all sixteen charts use only datasets 200–202 and have persisted native
   query contexts;
4. every saved chart query executes sequentially, without a whole-dashboard
   concurrent load test;
5. CP01–CP05 reconcile to the dataset 201 campaign and selected-Workday
   measures;
6. RS01–RS04 conserve target denominators and do not average stored
   percentages;
7. RA01 ratios use the documented denominators, RA03 does not treat
   multi-select types as exclusive, and RA04 keeps mL and g on separate axes;
8. zero-report targets remain in RS06, filtered CSV export is available to the
   review role, and row search does not redefine the metric population;
9. common filters target only compatible fields, both cascades work
   independently, and cross-filter scope does not fabricate source type or
   intervention type on the target population; and
10. any unsupported exact presentation is reported as a named manual handoff
    with its dataset, metrics, and exact Superset UI action instead of being
    replaced by a weaker visual.

Publication is a user action after review and polishing. The implementation
must not publish the dashboard.
