# Dengue Campaign Management Dashboard Specification

Date: 2026-07-27

Status: first version as built on this date, with the asset IDs in
[the registry](MCP_WORK_REGISTRY.md); not a description of today's dashboard

## Purpose

Deliver one Arabic-first, zero-row-safe management dashboard close to the
supplied HTML while using only measures supported by the live five-template
source. The dashboard aggregates at query time from the atomic event fact and
the separate indoor target plan.

## Dataset Boundary

Three analytical Superset datasets and one filter-domain dataset are used:

1. `dengue_campaign_event`: one-row-per-event access to
   `dengue_work.dengue_event_fact`, enriched at query time with the current
   delimiter-joined `app_user.first_name` values attached through
   `ref_core.team_user_occupancy`.
2. `dengue_indoor_target_cycle`: a query-time target × cycle projection over
   the 57-row plan, current indoor assignment context, and observed indoor
   worker rows, with the same joined team-user label.
3. `dengue_campaign_target`: one row per current campaign-assigned org-unit
   target. It carries the source-supplied population protection target once
   per org unit plus reusable reference coordinates. It contains no planned
   house field.
4. `dengue_campaign_filter_scope`: a filter-only virtual dataset over current
   active assignments, active form permissions, the nine-day activity
   calendar, event-role vocabulary, team-user occupancy, and geography.

The second dataset is not a database table. It preserves zero-observation plan
targets and gives each of the three cycles its independent 7,421-house
denominator. It is the only planned-versus-observed join.

The fourth dataset is also not a database table and is never used for measures.
Its current 68-target, 10-team assignment scope populates management filters
before the first production submission. The target assignment is the scope of
the whole campaign, not only indoor fogging. Selected values propagate to
compatible chart datasets through consistently named common-dimension
columns.

The separate 57-row workbook remains the indoor house-plan denominator only.
It does not remove targets from another campaign lane and does not manufacture
a plan denominator for outdoor fogging, larval control, or entomology.

The workbook population value has a different scope from its house value: it
is the population protection target shared by every campaign lane. Current
coverage is 57 of 68 campaign targets, totaling 45,922. The 11 `معميره`
targets have no supplied population value. Population is never summed from
event rows or repeated by lane/cycle.

## Shared Filters

- operation date;
- fogging cycle, where applicable;
- source-derived Arabic / English template name for operation lane;
- delimiter-joined team-user first names;
- governorate;
- district;
- local area;
- target; and
- event role for drill-through.

Larval control and entomology do not receive a manufactured fogging cycle.

## Initial Dashboard Story

### Campaign summary

| display | source-exact calculation |
| --- | --- |
| current campaign day | current date minus current activity start date, limited to days 1–9 |
| active campaign teams | distinct current activity teams |
| campaign targets | distinct assignment-backed target org units |
| known population protection target | sum once per target where a supplied value exists |
| indoor houses sprayed | sum on `event_role = 'spray_worker'` |
| indoor planned visits | sum of target-cycle planned houses in the selected cycles |
| indoor coverage | sprayed houses / planned house visits |
| outdoor reported area | sum of row-level length × width on `event_role = 'fogged_area'` |
| larval sources reported | sum of submitted habitat count on `event_role = 'larval_habitat'` |
| indoor buildings inspected | distinct indoor-entomology root submissions |

### Indoor fogging

- target/team table: target, team, district, planned houses, sprayed houses,
  and coverage for the selected cycle;
- cycle bar: planned versus sprayed houses for cycles 1–3;
- daily line: sprayed houses by operation date and cycle;
- source-use detail: pumps, diesel litres, and petrol litres;
- target map using available plan-target coordinates; and
- event drill table at worker-detail grain.

The active indoor form has no cold/hot pesticide quantity, so the HTML indoor
pesticide chart is not built.

### Outdoor fogging

- reported area by date, cycle, district, target, and open-area type;
- sprayed length and width in the drill table;
- workers and sprayers;
- EW cold pesticide quantity in ml;
- thermal EC source quantity, displayed separately until its missing unit is
  confirmed; and
- observed-location map where target coordinates exist.

No completion percentage or traffic light is shown because no planned outdoor
area exists.

### Larval control

- submitted habitat count by habitat type;
- larval-stage-present rows;
- intervention type;
- temephos ml and limitor grams;
- community participants; and
- observed-location drill/map where coordinates exist.

The HTML's three-cycle badge and completion pie are omitted. The template has
no cycle and there is no planned larval-source denominator.

### Entomology

- indoor buildings inspected, rooms, and people slept;
- indoor explored and positive habitat counts, explicitly labelled positive
  for any mosquito larvae;
- adult mosquitoes collected, fed, and gravid by submitted species;
- outdoor habitat count, larval presence, L4 density per dip, pupa density per
  dip, and sample-to-lab status; and
- species display after the thin multiselect expansion is selected for build.

The HTML House Index is not built. WHO defines House Index using houses
infested with larvae or pupae divided by houses inspected; the active form has
no house-level larval-positive field. The submitted explored/positive counts
also include any mosquito larvae, so they are displayed source-exactly and are
not relabelled as an Aedes Container Index.

The HTML female-mosquito density is replaced by source counts because the form
does not record mosquito sex.

WHO reference:
<https://www.who.int/teams/control-of-neglected-tropical-diseases/dengue-and-severe-dengue/monitoring-and-evaluation-of-programmes>

## Zero-Row Behavior

- plan/cycle charts show all 57 targets and three cycles with observed values
  equal to zero;
- event KPIs display zero rather than fabricated observations;
- drill tables remain empty until production submissions arrive; and
- declared test submissions never enter either dataset's observed totals.

## Open, Non-Blocking Displays

- thermal EC unit;
- planned outdoor area;
- planned larval-source count;
- entomology sampling quota/cadence;
- complete target coordinates; and
- optional species-expansion chart.

These may be added at their query/view boundary without changing the event fact
or target-plan table.

## Campaign-Wide Target Displays

Saved unattached charts provide:

- the known population protection target;
- an all-target table with population, hierarchy, and coordinate columns; and
- a map limited to targets with available reference coordinates.

They are not inserted into dashboard `202`; layout and filter-scope choices
remain user-managed. The map currently represents 20 of 68 targets. The 48
missing-coordinate targets remain campaign targets and are listed in the
dated topology profile. Keep the 57-row house plan limited to indoor planned
house metrics, and do not add completion ratios to lanes that lack a source
plan.
