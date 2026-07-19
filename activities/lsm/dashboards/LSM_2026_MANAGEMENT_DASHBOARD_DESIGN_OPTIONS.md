# LSM July 2026 Management Dashboard Design Options

Date: 2026-07-18

Status: selected; the safe three-tab combination is implemented through the
[Campaign Performance Dashboard Specification](LSM_2026_CAMPAIGN_PERFORMANCE_DASHBOARD_SPEC.md)

## Decision

The new management dashboard will be a separate asset. It will not replay,
replace, or modify `LSM July 2026 - Daily Operations` (dashboard 194).

The purpose is not to compress the existing eight tabs into fewer tabs. It is
to create a clearer investigation path:

```text
understand the campaign state
→ compare one useful level
→ explain the observed difference
→ inspect or export the underlying target evidence
```

This document offered three different paths through that evidence:

1. campaign-first: `Campaign Control Room`;
2. responsibility-first: `Responsibility Explorer`; and
3. question-first: `Operational Evidence Trail`.

The accepted selection is the bounded `Campaign Brief` + `Responsibility` +
`Risk And Action` combination. This paper remains the evaluated design
evidence; the exact asset, chart, filter, layout, validation, and draft-state
authority now lives in the implementation specification linked above.

## Available Analytical Surface

The design uses only the three promoted datasets, exposed in Superset as
minimal virtual `SELECT *` wrappers over their materialized owners:

| dataset | analytical role |
| --- | --- |
| `lsm_field_event_fact` | exact field submissions and breeding-source inspections; source type and size bands; positivity inputs; intervention coverage inputs; product quantities; operational times |
| `lsm_village_workday_status` | complete target list by Workday, including targets with no report; planned and actual days; reporting status; reached and remaining locations; additive field-result inputs |
| `lsm_field_intervention_selection` | one inspection and selected intervention type; scalar intervention category with English/Arabic labels and common operational dimensions |

At design time the surface contains ten operational supervisors, 87 field
teams, 8,971 target locations, six Workdays, eleven breeding-source types,
three categorical bands on each applicable size axis, and three intervention
types. These cardinalities make a full target table useful, but make a
single-page display of every team and target unreadable.

### Questions the current data can answer

| management question | answerable evidence |
| --- | --- |
| How much of the campaign target list has been reached? | reached, remaining, and percentage of the Campaign Start Target List |
| Who has reported, and for which Workday? | configured and reporting teams and target reporting status |
| Was a target reported on its planned day? | planned Workday versus team-selected actual Workday; descriptive, not a grade |
| Where is performance different? | Workday, supervisor, team, governorate, district, subdistrict, and target dimensions |
| What did teams find? | inspections, reported source count, source type, larval-result denominator, positive inspections, and positivity |
| What did teams do? | recorded intervention, positive sources with intervention, selected intervention types, and product application |
| What kinds and sizes of sources were observed? | source type and submitted categorical length, width, and depth bands |
| Who was responsible? | operational supervisor and field-team labels containing current occupant first names and stable team codes |

### Claims the current data cannot support

- It cannot calculate cost-effectiveness, return on investment, staff-hours,
  fuel use, vehicle use, or equipment utilization because those inputs are not
  present.
- It cannot prove that one observed factor caused another. Source mix,
  reporting completeness, target load, positivity, and intervention coverage
  are explanatory context, not causal attribution.
- Reaching a target means at least one accepted field report for that target.
  It does not prove complete physical coverage inside the location.
- The size fields are submitted categories. They do not support calculated
  area, volume, or a derived `large source` classification.
- There is no approved behind/on-track trajectory. Planned-versus-actual
  reporting remains descriptive.

The dashboard can therefore show whether the campaign reached locations,
found risks, and recorded action. It must call this `operational yield` or
`campaign evidence`, not resource efficiency or epidemiological impact.

The campaign-evidence stack is:

| layer | management reading |
| --- | --- |
| Reach | target locations reached and remaining; reporting teams; planned versus actual Workday |
| Observation effort | inspection records and team-entered breeding-source counts; these are distinct measures |
| Risk yield | applicable larval results, positive inspections, and positivity with visible numerator/denominator |
| Recorded action | inspections with intervention and positive sources with intervention, each with its applicable denominator |
| Field product use | Temphos mL and growth-regulator g, kept on separate axes |

## Shared Information-Design Contract

All three options follow these rules.

### Reading order

Every page moves through four layers:

1. **State** — the result and its denominator.
2. **Compare** — one administrative or responsibility level at a time.
3. **Explain** — reporting, source burden, positivity, source mix, size, and
   intervention context.
4. **Verify** — exact target or inspection evidence and export.

No page starts with a large table. One full-width interactive target table is
the normal maximum. Exact inspection rows remain available through
drill-to-detail or dataset export rather than a second permanent wall of rows.
No markdown guide, manual, or explanatory note is placed on the dashboard.
Meaning is carried by the chart title, metric label, tooltip, and dataset
description.

### Common horizontal filters

The common filter bar is:

```text
Workday | Operational Supervisor → Team | Governorate → District
```

- Workday is the team-selected operational Workday.
- Supervisor and Team are responsibility dimensions.
- Governorate and District are target-geography dimensions.
- The two cascades are independent. A team may validly span districts or
  governorates; geography must not be inferred from responsibility.
- Target Location is reached through a chart click, table filter, or table
  search. It is not a permanent sixth filter.
- Planned Workday is local to planned-versus-actual analysis rather than
  occupying the main filter bar.

When no Workday is selected, campaign cards show campaign-to-date progress
through the latest observed Workday and daily charts show the campaign
timeline. A selected Workday narrows compatible charts to that operational
day.

### Cross-filter and drill rules

- Clicking a supervisor, team, Workday, geography, or target may filter charts
  that carry the same stable dimension and role.
- Responsibility comparison starts at Operational Supervisor and may drill to
  Team. Administrative comparison starts at Governorate and may drill to
  District, then Target Location. A chart does not group every hierarchy level
  simultaneously.
- Clicking a breeding-source type filters inspection and intervention
  visuals, but not the complete target denominator, because target/workday
  rows do not have one source type.
- Clicking an intervention type filters the intervention-selection visuals.
  It must not multiply or silently filter unrelated positivity and product
  measures.
- Reporting Status is valid only on the complete target/workday dataset.
- Where an option specifies a hierarchy drill, the current management role and
  chosen visualization must pass a drill-by test. If they do not, the
  specified chart remains a manual handoff or the focused-tab design is
  selected; the hierarchy is not flattened into a crowded chart.
- Drill-to-detail may be enabled after the current management role is tested.
  The target table and dataset export remain the supported verification path.
- Reporting status is partitioned within each Workday. Across several
  Workdays the same target can have different statuses, so the dashboard must
  not collapse them into one campaign-wide part-to-whole total.

### Measure presentation

- Every percentage exposes its numerator and denominator in the tooltip and,
  where space permits, beside the percentage.
- Campaign progress uses the fixed Campaign Start Target List. The Current
  Target List count and any scope difference remain a secondary value and
  target-table dimension; the two scopes are not blended.
- Larval positivity is positive inspections divided by inspections with an
  applicable larval result.
- Positive-source intervention coverage is positive inspections with an
  intervention divided by positive inspections.
- Inspection intervention coverage is inspections with an intervention
  divided by all breeding-source inspections. It is not interchangeable with
  positive-source intervention coverage.
- Temphos remains millilitres and growth regulator remains grams. They never
  share one quantitative axis.
- Intervention types are multi-select. Counts by type may overlap and are not
  shares of a mutually exclusive whole.
- Operational timestamps remain available in the datasets and exports, but
  freshness is intentionally absent from this six-day management dashboard.
- Responsible-person labels show current occupant first names with the stable
  team code. Logins remain available in dataset export and are not repeated in
  management charts or the default target grid.

### Visual grammar

The dashboard deliberately mixes chart forms:

- one ECharts Gauge for the principal campaign ratio;
- Big Number with Trend only for facts that need immediate reading;
- mixed time series for daily output and cumulative progress;
- scatter/bubble plots for comparison and explanatory context;
- heatmaps for day-by-responsibility, planned-versus-actual, intervention, and
  categorical size patterns;
- a treemap only for mutually exclusive breeding-source types;
- one 100% stacked reporting-status chart by Workday, where each Workday's
  statuses are mutually exclusive at target/workday grain; and
- one full-width interactive target grid for verification and export.

Bars remain appropriate for a precise ranked comparison, but are not the
default answer to every question.

## Option 1 — Campaign Control Room

### Design intent

This is the strongest general management landing. It answers the campaign
state first, then offers one investigation page for explaining the selected
scope. It uses two tabs and keeps responsibility and risk context close to the
headline result.

### Paper prototype

```text
┌──────────────────────────────────────────────────────────────────────────┐
│ Workday | Supervisor → Team | Governorate → District                     │
├────────────────────────────── Campaign Brief ────────────────────────────┤
│  Campaign progress       Reporting teams       Latest Workday reach      │
│  gauge: reached/total    value + denominator   reached locations         │
├──────────────────────────────────────────────┬───────────────────────────┤
│ Daily locations reached + cumulative         │ Reporting status          │
│ campaign progress (mixed time series)        │ 100% by Workday           │
├──────────────────────────────────────────────┴───────────────────────────┤
│ Supervisor performance map                │ Geographic progress          │
│ progress × reporting; size = target load  │ Governorate → District drill │
└──────────────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────────────┐
│ Workday | Supervisor → Team | Governorate → District                     │
├────────────────────────────── Investigation ─────────────────────────────┤
│ Source risk/response map                 │ Intervention type × Workday    │
│ count × positivity; intervention color  │ heatmap                        │
├──────────────────────────────────────────┼───────────────────────────────┤
│ Length × width size heatmap              │ Planned × actual Workday      │
│ depth and source type in tooltip/filter  │ heatmap                       │
├──────────────────────────────────────────┴───────────────────────────────┤
│ Full-width target status, results, responsible people, and export grid   │
└──────────────────────────────────────────────────────────────────────────┘
```

### Components

| component | presentation | what it communicates | owner and interaction |
| --- | --- | --- | --- |
| Campaign Progress | ECharts Gauge with `reached / Campaign Start Target List` in its center, remaining below, and Current Target List as secondary context | campaign-to-date reach without making the user mentally divide counts or blending fixed/current scopes | target/workday; responds to common scope |
| Reporting Teams | Big Number with Trend showing reporting/configured teams | whether the result is supported by broad team reporting | target/workday; tooltip shows numerator and denominator |
| Latest Workday Reach | Big Number with Trend showing locations reached on the latest observed or selected Workday | the most recent daily contribution without confusing it with cumulative progress | target/workday |
| Daily Reach And Progress | bars for daily reached locations plus cumulative progress line on a second axis | whether output is advancing and how daily work contributes to campaign reach | target/workday; Workday click narrows the page |
| Reporting Status | 100% stacked bar by Workday | daily mix of not reported, no sources, sources with inspections, missing inspection details, and mixed repeated reports | target/workday; Workday/status click filters the target grid |
| Supervisor Performance Map | x = campaign locations reached percentage; y = team reporting coverage; bubble size = target-list locations | supervisors with comparable progress but different reporting support, or comparable reporting but different reach | target/workday; click selects one supervisor |
| Geographic Progress | ranked horizontal bar of campaign locations reached percentage, labelled `reached / target list` | administrative areas with different reach while keeping denominator size visible | target/workday; starts at Governorate and drills to District, then target |
| Source Risk/Response Map | x = inspected sources; y = larval positivity; bubble size = positive inspections; color = positive-source intervention coverage | which source types are common, positive, and acted upon | field event; click source type filters inspection visuals |
| Intervention By Day | heatmap of Workday × intervention type, cell = selected inspections | when temporary management, permanent management, and larvicide application were recorded | intervention selection; types are explicitly non-exclusive |
| Source Size Pattern | length × width heatmap, cell = applicable inspections; depth in tooltip or local selector | submitted size-band pattern without inventing area or volume | field event; tires and household containers remain non-applicable |
| Planned Versus Actual | planned Workday × actual Workday heatmap, cell = reported locations | whether locations were visited on their planned day and where work shifted | target/workday; descriptive only |
| Target Evidence | full-width interactive grid | target, responsible supervisor/team, planned and actual day, reporting status, inspections, positive results, intervention inputs, product quantities | target/workday; filter/search/export and target cross-filter |

### Investigation path

1. Management reads cumulative progress, reporting support, and latest-day
   achievement.
2. The daily mixed chart shows when progress changed.
3. The responsibility and geography charts offer two independent comparison
   paths without displaying their lower levels at once.
4. Selecting a supervisor, governorate, or drill level updates the reporting
   and investigation views.
5. The Investigation tab explains the selected scope through source type,
   size, intervention, and planned/actual timing.
6. The target grid verifies the actual locations behind the pattern.

### Strength and limitation

This option is the best balanced daily briefing. It is less efficient than
Option 2 for repeated supervisor-to-team follow-up and less explicit than
Option 3 about the campaign evidence chain.

## Option 2 — Responsibility Explorer

### Design intent

This option is designed for daily operational follow-up. It places one
responsibility level on each tab so management never sees supervisors, all 87
teams, and all 8,971 targets at the same time.

### Paper prototype

```text
┌────────────────────────────── Supervisors ───────────────────────────────┐
│ Campaign progress | reporting coverage | latest Workday reach           │
├──────────────────────────────────────────┬───────────────────────────────┤
│ Supervisor comparison bubble plot        │ Supervisor × Workday heatmap  │
│ progress × reporting; size = target load │ daily reached locations       │
├──────────────────────────────────────────┴───────────────────────────────┤
│ Selected supervisor: reporting-status composition and risk/action strip  │
└──────────────────────────────────────────────────────────────────────────┘

┌──────────────────────────────── Teams ──────────────────────────────────┐
│ Selected supervisor context: name, teams, targets, reached locations     │
├──────────────────────────────────────────┬───────────────────────────────┤
│ Team × Workday heatmap                   │ Team performance/risk map      │
│ reached target locations                 │ reach × positivity/source load │
├──────────────────────────────────────────┼───────────────────────────────┤
│ Breeding-source mix treemap              │ Intervention type × Workday    │
└──────────────────────────────────────────┴───────────────────────────────┘

┌──────────────────────────────── Targets ────────────────────────────────┐
│ Planned × actual Workday heatmap       │ status by Workday (100%)        │
├────────────────────────────────────────┴─────────────────────────────────┤
│ Full-width target status, field results, responsible people, export      │
└──────────────────────────────────────────────────────────────────────────┘
```

### Components

| component | presentation | what it communicates | owner and interaction |
| --- | --- | --- | --- |
| Campaign Context Strip | compact progress, reporting, and latest-Workday reach values repeated at the top | keeps every responsibility comparison anchored to the campaign state | target/workday |
| Supervisor Comparison | bubble scatter: progress × reporting coverage, target load as size | which supervisor scopes differ and whether target load or reporting completeness helps explain the difference | target/workday; supervisor click drives the next views |
| Supervisor By Day | heatmap of supervisor × Workday, reached locations in each cell | timing and consistency of progress without ten separate charts | target/workday; cell click sets supervisor and Workday |
| Selected Supervisor Status | 100% stacked bar by Workday | daily target reporting composition inside one supervisor scope | target/workday |
| Team By Day | heatmap of Team × Workday | which teams contributed on which days | target/workday; used after supervisor selection |
| Team Performance/Risk | bubble scatter: x = reach percentage; y = inspections per reached location; size = positive inspections; color = positive-source intervention coverage | teams with similar reach but different source burden, positivity evidence, or response | target/workday; click selects Team |
| Source Mix | treemap of mutually exclusive breeding-source types | dominant observed source types for the selected team/supervisor scope | field event; area is inspection count, not habitat quantity |
| Intervention Pattern | Workday × intervention-type heatmap | how selected intervention categories vary across teams and days | intervention selection |
| Planned Versus Actual | planned × actual Workday heatmap | operational shifts from the assignment plan | target/workday |
| Target Evidence | full-width interactive grid | the exact target rows behind a selected supervisor or team | target/workday |

### Investigation path

1. Management compares the ten supervisor scopes, not all teams.
2. Clicking one supervisor establishes the responsibility context.
3. The Teams tab then shows only the relevant team investigation through the
   active filter.
4. A selected team updates source mix, intervention pattern, and target
   evidence.
5. The Targets tab separates planning alignment and reporting status from the
   exact exportable rows.

Team-level charts are activated by a Supervisor selection or an accepted
supervisor-to-team drill. Implementation must prove that an unselected Team
tab does not render an arbitrary Top N or an unreadable all-team comparison.
If the installed filter/drill behavior cannot enforce that cleanly, this
option is not accepted as designed.

### Strength and limitation

This is the best option for management feedback to supervisors and teams and
for explaining differences in operational performance. It is a weaker first
screen for campaign evaluation and requires users to understand the
supervisor-first workflow.

## Option 3 — Operational Evidence Trail

### Design intent

This option is organized around the questions management asks when deciding
whether the campaign produced useful operational evidence:

1. Did teams reach and report?
2. What risk did they find?
3. What action did they record?

It is the strongest option for campaign review and M&E. It does not create a
single composite score.

### Paper prototype

```text
┌──────────────────────────────── Reach ───────────────────────────────────┐
│ Campaign progress | reporting teams | remaining | latest Workday reach  │
├──────────────────────────────────────────────┬───────────────────────────┤
│ Daily reached + cumulative progress          │ status by Workday (100%)  │
├──────────────────────────────────────────────┼───────────────────────────┤
│ Geographic progress: Governorate → District  │ planned × actual heatmap  │
└──────────────────────────────────────────────┴───────────────────────────┘

┌──────────────────────────────── Find ────────────────────────────────────┐
│ Evidence strip: reached locations | inspections | results | positives    │
├──────────────────────────────────────────────┬───────────────────────────┤
│ Source risk map                              │ source-type treemap        │
│ inspections × positivity × positive count   │ inspection mix             │
├──────────────────────────────────────────────┼───────────────────────────┤
│ Length × width size heatmap                  │ responsibility burden map │
└──────────────────────────────────────────────┴───────────────────────────┘

┌──────────────────────────────── Act ─────────────────────────────────────┐
│ Evidence strip: positive | with intervention | coverage | participation │
├──────────────────────────────────────────────┬───────────────────────────┤
│ Source type × intervention coverage map      │ intervention × day heatmap│
├──────────────────────────────────────────────┼───────────────────────────┤
│ Temphos trend (mL)                           │ growth-regulator trend (g) │
├──────────────────────────────────────────────┴───────────────────────────┤
│ Full-width target evidence and export grid                               │
└──────────────────────────────────────────────────────────────────────────┘
```

### Components

| component | presentation | what it communicates | owner and interaction |
| --- | --- | --- | --- |
| Reach Strip | progress, reporting, remaining locations, and latest-Workday reach | cumulative coverage and the latest daily contribution | target/workday |
| Daily Reach And Progress | mixed time series | how daily work accumulates into campaign reach | target/workday |
| Reporting Status By Workday | 100% stacked bar | whether each day consists of reports, no-source reports, inspected-source reports, or unresolved details | target/workday |
| Geographic Reach | ranked horizontal bar of reach percentage, labelled `reached / target list` | administrative scopes with different progress and different denominator sizes | target/workday; Governorate → District → Target drill |
| Planned Versus Actual | heatmap | how actual workday selection aligns with assignment planning | target/workday |
| Finding Evidence Strip | reached locations, inspections, applicable larval results, and positive inspections | the scale of observation and detected risk | target/workday and event metrics, visibly labelled by grain |
| Source Risk Map | x = inspections; y = positivity; bubble = positive inspections; color = intervention coverage | source types that are numerous, positive, or insufficiently accompanied by recorded action | field event |
| Source Mix | treemap | relative inspection volume across mutually exclusive source types | field event |
| Source Size | length × width heatmap with depth context | categorical physical pattern of applicable sources | field event |
| Responsibility Source Burden | scatter: reached locations × inspections per reached location, bubble = positive inspections | supervisor scopes encountering different operational workloads and risk yield; Team filter provides focused team evidence | target/workday |
| Action Evidence Strip | positive inspections, positive with intervention, coverage, and other-party participation | whether detected risk is accompanied by recorded field action | field event |
| Source Response Map | source type × positive-source intervention coverage, with positive numerator visible | where positive-source action differs by source context | field event |
| Intervention Pattern | intervention type × Workday heatmap | selected temporary, permanent, and larvicide actions over time | intervention selection |
| Product Application | two separate compact time series: Temphos mL and growth-regulator g | field-applied product quantities without combining incompatible units | field event |
| Target Evidence | full-width interactive grid | the responsible targets and results behind the selected evidence | target/workday |

The evidence strips are a reading sequence, not a funnel. Target locations,
inspection records, larval results, and selected interventions have different
grains and must not be presented as one conversion population.

### Investigation path

1. Reach establishes cumulative progress, daily contribution, and reporting
   coverage.
2. A supervisor or day selection carries into Find.
3. Find shows whether the selected scope encountered many sources, a different
   source mix, a higher positivity ratio, or different categorical sizes.
4. Act shows whether positive inspections have recorded interventions, which
   intervention types were selected, and what product quantities were applied.
5. The target grid identifies the actual responsible targets and people.

### Strength and limitation

This gives the clearest answer to “what did the campaign reach, find, and do?”
and uses the widest visual vocabulary. It does not replace a financial or
resource-use evaluation, and responsibility follow-up is less direct than in
Option 2.

## Comparison

| criterion | Option 1: Control Room | Option 2: Responsibility | Option 3: Evidence Trail |
| --- | --- | --- | --- |
| best primary use | daily management briefing | supervisor/team follow-up | campaign review and M&E |
| tab count | 2 | 3 | 3 |
| first question answered | What is the campaign state? | Who needs examination? | What did the campaign reach, find, and do? |
| progressive level handling | summary then investigation | supervisor then team then target | question then scoped responsibility |
| strongest comparison | campaign, supervisor, and geography | supervisor and team | geography, source, intervention, and day |
| strongest explanation | balanced | responsibility and target load | source risk, size, and action |
| table dependence | one target grid | one target grid | one target grid |
| main tradeoff | less specialized | less evaluative | less follow-up oriented |

## Safe Combination

The cleanest combined design is not all three dashboards stacked together. It
is a three-tab dashboard that takes one page from each:

1. `Campaign Brief` from Option 1;
2. `Responsibility` from Option 2, with supervisor selection followed by Team;
3. `Risk And Action` from Option 3, ending with the one target grid.

That composition should target approximately twelve purposeful charts plus one
full-width grid. Cross-filtering replaces repeated versions of the same chart
by supervisor, team, geography, and Workday.

This is the recommended starting combination if management wants one shared
dashboard. Option 1 alone is the smaller daily-briefing choice; Option 2 alone
is the strongest follow-up tool; Option 3 alone is the strongest operational
evaluation tool.

## Later Supervisor-Only Sidekick

Grouping field evidence by Operational Supervisor is already supported and
does not make the supervisor form the metric source.

A later supervisor-form sidekick should add only information genuinely absent
from field evidence, such as:

- supervisor reporting coverage and the comparison between supervisor-reported
  summaries and direct field evidence;
- community-team and participant counts;
- initiative-led or local-authority source-management outputs;
- tires-collected totals;
- heavy-equipment needs or named executing/supporting parties where those
  values are actually submitted.

It must not replace field-team target progress, risk, intervention, or product
application with supervisor-reported totals. It is outside the present design
selection.

## Implementation Acceptance After Selection

Selection of an option or combination will be converted into a bounded tracked
work sequence before any live change. That sequence must:

1. inventory the exact selected charts and required saved metrics;
2. add only simple curated Superset metrics over datasets 200–202;
3. create a new dashboard without changing dashboard 194;
4. preserve the horizontal filters and the two independent cascades;
5. validate numerator/denominator, role, Workday, size, and unit semantics;
6. test every chart sequentially and test cross-filter scope explicitly;
7. verify filtered target export and exact inspection drill access;
8. retain any unsupported specified chart as a named manual handoff rather
   than substituting a weaker presentation; and
9. publish only after management-facing acceptance.

Superset supports the proposed native-filter, tab, semantic-metric, mixed
chart, scatter, heatmap, table, filtered-export, and drill workflows. Exact
drill-by/detail permissions and any advanced ECharts customization remain
implementation acceptance checks, not assumptions.
