# Al Jawf Dengue July/August 2026 Activity Operational Topology Profile

Date: 2026-07-26

Status: Step 0 source/configuration standing and proposed-BI feasibility map.
This is not an observed fact model, metric contract, target denominator,
campaign result, or BI specification.

## Scope And Requested Business Purpose

This profile covers only:

```text
source_project_id = 01JYF3WWHD1SZS669QNGS16JTB
project_uid       = lOFNXGnsxzr
activity_uid      = VtTAdEjwDOb
activity_code     = dengue_outbreak_investigation_aljawf_jul_aug_2026
```

The supplied project identifier is DataRun's internal project ID. The stable
platform selector is `project_uid=lOFNXGnsxzr`; the activity selector is
`activity_uid=VtTAdEjwDOb`.

The activity owner states that emergency dengue work lasts nine calendar days.
Its operational calendar is driven by the current
`activity.start_date::date`, so a later source change to the activity start
date shifts every derived campaign date. The nine-day window is
`[start_date::date, start_date::date + 9 days)`: day 1 is the start date and
day 9 is start date plus 8 days. Fogging revisits the same target through three
iterations:

| iteration | campaign days | date derivation |
| --- | --- | --- |
| 1 | 1–3 | start date through start date + 2 days |
| 2 | 4–6 | start date + 3 days through start date + 5 days |
| 3 | 7–9 | start date + 6 days through start date + 8 days |

At the current configured start date of 2026-07-26, the inclusive campaign
dates are 2026-07-26 through 2026-08-03.

The management-provided
[`dashboard_data.html`](../activities/dengue%20campaign/suggested%20initial%20bi%20facing%20by%20managment/dashboard_data.html)
is presentation intent with synthetic values. It proposes a management story
around indoor fogging, outdoor fogging, larval-source control, entomology,
iteration progress, team/area performance, product use, and maps. Its values,
team split, target counts, thresholds, locations, and formulas are not source
evidence.

## Source Standing

The replayable profile ran read-only against the intended
`postgresql.lab / datarun_meta` analytics database at:

```text
database timestamp: 2026-07-26 01:21:59.22783+00
database timezone:  Etc/UTC
```

The current source records have this lifecycle standing:

| source class | created range | last-modified range |
| --- | --- | --- |
| activity | 2026-07-21 16:37:34 | 2026-07-23 16:08:39 |
| assignment | 2026-07-22 22:07:51 through 2026-07-24 15:24:40 | 2026-07-23 03:00:00 through 2026-07-25 03:00:01 |
| team | 2026-07-22 18:27:19 through 2026-07-22 22:00:54 | 2026-07-22 18:27:19 through 2026-07-24 16:51:00 |

Airbyte extraction timestamps are not part of this activity definition. They
are transport metadata and should be consulted only for an explicitly
requested synchronization diagnostic.

DataRun records the activity as enabled under the enabled emergency project.
Its configured `start_date` is `2026-07-26 21:00:00`; `end_date` and
`planned_duration_days` are null. The source start date supplies the calendar
anchor; neither the null end date nor null planned duration supplies the
campaign length. Analytics derives the owner-confirmed nine-day window from
the current source start date rather than persisting the currently calculated
end date as an independent rule.

## Operational Picture

```text
Emergency fever/dengue project
└── Al Jawf July/August 2026 dengue activity
    ├── 7 indoor-fog / larval-control personas (301–307)
    │   └── 39 current targets
    │       ├── indoor fogging form
    │       └── outdoor larval-source-management form
    ├── 1 outdoor-fog persona (201)
    │   └── 13 of the 39 targets
    │       └── outdoor fogging form
    └── 2 entomology personas (101–102)
        └── both currently assigned to the same 13-target subset
            ├── indoor entomology form
            └── outdoor entomology form
```

The source has 83 assignment rows: 78 active and 5 deleted. The 78 active
assignment UIDs and `(team, target, forms)` grains are unique, and all targets
resolve from `assignment.org_unit_id` through `org_unit.id` to stable org-unit
UIDs.

The five deleted assignments removed Al Ghayl targets from team 304. Each is
currently assigned to team 303. No `deleted_at` timestamp is recorded, so the
source establishes current reassignment but not the effective reassignment
timeline. Current target ownership must use active assignments; later observed
facts must retain their recorded assignment and team context.

## Activity/Template Eligibility

| candidate lane | template UID | template code | current version | assignment-form rows | teams | targets | permission standing |
| --- | --- | --- | ---: | ---: | ---: | ---: | --- |
| indoor fogging | `kU2nFDxt3IK` | `fog_spray_10601_indoor` | 1 | 39 | 7 | 39 | all 39 rows have `ADD_SUBMISSIONS` |
| outdoor fogging | `Jz1s5O9J5CF` | `fog_spray_10602_outdoor` | 1 | 13 | 1 | 13 | all 13 rows have `ADD_SUBMISSIONS` |
| indoor entomology | `ONIaOpzoYAe` | `indoor_ent_surveillance_101` | 53 | 26 | 2 | 13 | all 26 rows have `ADD_SUBMISSIONS` |
| outdoor entomology | `Ls9TW9eSlYH` | `outdoor_ent_surveillance_102` | 10 | 26 | 2 | 13 | all 26 rows have `ADD_SUBMISSIONS` |
| larval-source control | `BoEmHvJUEpb` | `outdoor_lsm_103v2` | 8 | 39 | 7 | 39 | all 39 rows have `ADD_SUBMISSIONS` |

All five templates are enabled. Assignment forms and team permissions reconcile
without missing-permission rows.

`ref_core.activity_template_scope` was refreshed in place through the tracked
operational path at `2026-07-26 01:53:16+00`. It contains the five dengue
activity/template rows above; all have
`assignment_and_permission_eligible / valid` standing. No dengue row currently
exists in
`ref_core.activity_semantic_role`,
`ref_core.activity_template_semantic_role`, or `ref_core.target_list`.

No new generic semantic-role object is required by this topology pass. The
five lanes can be declared metadata-first in the dengue-owned analytical
contract. Missing submissions are not a reason to delay that work.

## Assignment, Team, And Target Matrix

| team codes | source-supported capability | teams | assignments | unique targets |
| --- | --- | ---: | ---: | ---: |
| 101–102 | indoor and outdoor entomology | 2 | 26 | 13 shared targets |
| 201 | outdoor fogging | 1 | 13 | 13 |
| 301–307 | indoor fogging and larval-source control | 7 | 39 | 39 |

The source supports DataRun persona and capability language. It does not prove
crew composition, vehicle count, human staffing role, or whether two
capabilities are executed simultaneously merely because one persona has both
forms.

All 39 targets roll up to Al Jawf through five level-3 districts and five
level-4 local areas:

| district | local area | all targets | indoor fog | outdoor fog | larval control | entomology |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Al Hazm | همدان | 7 | 7 | 2 | 7 | 2 |
| Al Maton | المتون | 11 | 11 | 11 | 11 | 11 |
| Al Maslub | المصلوب | 7 | 7 | 0 | 7 | 0 |
| Al Ghayl | الغيل | 5 | 5 | 0 | 5 | 0 |
| Al Khalq | الروض | 9 | 9 | 0 | 9 | 0 |

Thirteen targets record `org_unit.level=5`; 26 have a null recorded level.
All 39 still have complete parent, district, and Al Jawf hierarchy resolution.
The missing target-level classification is a visible source-quality issue, not
a blocker for UID-based target identity or district rollup.

Assignments establish target-location eligibility. They do not contain planned
house counts, planned square metres, planned larval-source counts, or an
entomology sampling quota. Those denominators are not present in the profiled
DataRun topology. The owner confirms there is currently no separate
authoritative planning source for any of those quantities or quotas. Their
absence does not block observed outputs or assignment-based reporting
coverage, but no physical-work completion percentage may be claimed from them.

## Persona Occupancy And Reachability

- All 10 activity teams are enabled and have current occupants.
- There are 24 team-user occupancy rows across 18 active users.
- One current user occupies all seven teams 301–307. This is occupancy
  evidence; it does not merge those teams.
- There are no activity-scoped managed-team relationships.
- No configured template contains a Team or OrgUnit reference field, so
  managed-team selection semantics are not applicable.
- Activity, team, and assignment `properties_map` values are empty; there is no
  activity-specific workaround relation to promote.

Team UID/code should remain the primary operational reporting identity.
Occupant names or accounts should be optional context only, not a replacement
for team identity.

## Template And Field Structure

| lane | source shape relevant to later extraction |
| --- | --- |
| indoor fogging | Root date, emergency/routine control option, explicit fogging-cycle option, workers, sprayers, EW/EC quantities, fuel, location label; one `foggingDetails` repeat with building number/owner/type, rooms, population, pesticide type, and comment. |
| outdoor fogging | Root date, emergency/routine control option, explicit fogging-cycle option and location label; one `fogged_area` repeat with open-area type, length, width, sprayer type/count, workers, EW/EC quantities, fuel, and comment. |
| larval-source control | Root date/time, emergency/routine control option and location label; one `larvalHabitats` repeat with habitat type/count, larval presence/species, size, source-reduction/larviciding choices, product quantities, community participation, owner, and description. |
| indoor entomology | Root execution date, surveillance type, building identity/type, rooms, people, conditions, collection method, and adult-presence option; `habitats` repeat with explored/positive counts and larval species; `adultClassification` repeat with adult species and collected/fed/gravid counts. |
| outdoor entomology | Root execution date and surveillance type; one `habitats` repeat with habitat type/count/size, wetness, larval presence/species, L4 and pupa density, environmental context, and sample-to-lab flag. |

The metadata-first extraction keys are template UID, template-version UID,
canonical-element ID, and canonical path. Root and repeat values must be read
from active `data_submission` + `events` + `tall_canonical`; form JSON and
pivots are not the durable source path.

The fogging cycle option set `MUmQQD7Ne5c` currently exposes exactly three
active values:

| cycle | option UID |
| --- | --- |
| 1 | `CXfy4cYIMZc` |
| 2 | `LcQd9MkPzEH` |
| 3 | `NCUbNgmH0Wd` |

Only the two fogging templates contain this cycle field. The larval and
entomology templates contain dates but no iteration field. Fogging cycle
metrics should therefore use the submitted cycle option as their source
dimension. Campaign day and the date-expected fogging cycle can be derived from
the owner-confirmed calendar as QA context.

The two fogging forms are new version-1 templates and have no active historical
submissions in any activity at the profile standing. Their canonical element
names, data types, paths, repeat parentage, option sets, and current-version
membership are sufficient to build the observed interfaces, checks, metrics,
datasets, and zero states now. Deterministic metadata-shaped fixtures may be
used to exercise non-empty behavior without writing fake rows into DataRun or
the production analytical surfaces. The larval and entomology forms have
historical observations in other activities that may inform fixture parity,
but those observations do not enter this activity's facts.

## Observed Participation Overlay

At the profile timestamp the activity had:

```text
active submissions: 0
active events:       0
active tall values:  0
```

This is the expected build state. All database and BI assets should be
implemented and accepted for truthful zero-row behavior before submissions
arrive. Metadata-shaped fixtures should separately exercise representative
root, repeat, option, null, correction, and out-of-scope cases.

The first production data is an acceptance and drift check, not a design gate.
It should confirm:

- submission-to-assignment/team/target/template alignment;
- root and repeat event conservation;
- canonical value-key uniqueness;
- date and fogging-cycle values;
- option/reference resolution;
- the new fogging forms' actual repeat cardinality and null behavior; and
- corrections/deletions without inferring history from current assignments.

## Proposed BI Intent To Source Map

| presentation intent | current source support | next-layer status |
| --- | --- | --- |
| campaign day and three fogging iterations | owner-stated nine-day window plus explicit cycle options on both fogging forms | supported; submitted cycle drives fogging metrics and date-derived cycle is QA context |
| assigned target coverage by team/district | current assignment/form/permission graph | supported; needs go-live membership snapshot if the denominator must remain fixed |
| indoor recorded fogging buildings, rooms, and people | one indoor `foggingDetails` repeat with building, rooms, and population | source-supported; one repeat is one recorded building-detail row, while unrecorded refusals/closed buildings cannot be inferred |
| indoor pesticide/fuel use | root EW/EC, diesel, petrol, workers, and sprayer measures plus repeat pesticide type | source-supported raw quantities; aggregation and labels need a metric contract |
| outdoor reported area fogged | repeat fields explicitly labelled sprayed-area length and width | source-supported rectangular estimate `length × width`; retain both submitted components and do not claim overlap-deduplicated physical coverage |
| outdoor pesticide/fuel use | repeat EW/EC, diesel, petrol, workers, and sprayer measures | source-supported raw quantities |
| larval sources recorded, positive, and treated | repeat habitat count, larval presence, intervention type, and product quantities | source-supported as separate measures: recorded count, larval-positive count, and count with a selected control intervention; report by submitted date and recorded dimensions, not fogging cycle |
| HI, CI, and BI | indoor house roots plus explored/positive habitat counts | metadata-supported definitions: positive houses / inspected houses, positive habitats / explored habitats, and positive habitats / inspected houses |
| mosquito species distribution | indoor adult/larval options and outdoor multiselect species values | source-supported with separate adult, indoor-larval, and outdoor-larval grains |
| female mosquitoes per room | no explicit female-total field; collected, fed, and gravid counts are present | unsupported as currently labelled; use source-faithful adult counts or approve a narrower derived label |
| target maps | only 9 of 39 targets have a reusable or raw point; the other 30 have no source point | ship mapped targets with visible `9/39` coverage and retain complete non-map tables; do not invent coordinates |
| planned houses, planned outdoor area, planned larval-source totals, or entomology quotas | not present in assignments or the five templates, and the owner confirms no separate planning source | unavailable by owner decision; omit dependent targets, remaining quantities, and completion percentages while retaining observed outputs |

Dashboard completion colours and percentages cannot be copied from the
synthetic HTML. Their numerator, denominator, threshold, and zero-state rules
belong in the dengue operational analytics contract.

## Candidate Semantic Evidence

| candidate meaning | grain | evidence | missing or contradicting evidence | status |
| --- | --- | --- | --- | --- |
| activity is the July/August Al Jawf dengue emergency campaign | activity | owner-confirmed purpose plus project/activity identity | platform end/duration are null | `candidate_domain_interpretation` |
| fogging uses three iterations over nine days | campaign | owner-confirmed schedule plus fog cycle options 1–3 | none for fogging | `candidate_domain_interpretation` |
| teams 301–307 are indoor-fog and larval-control personas | team | both eligible forms and permissions | capability does not define crew composition or scheduling | `candidate_domain_interpretation` |
| team 201 is the outdoor-fog persona | team | exclusive outdoor-fog eligibility | capability does not define physical crew count | `candidate_domain_interpretation` |
| teams 101–102 are entomology personas | team | both entomology forms and permissions | sampling responsibility between the two teams is not encoded | `candidate_domain_interpretation` |
| 39 current locations are planned indoor-fog/larval target scope | assignment/target | active assignment-form eligibility | no fixed go-live snapshot yet | `platform_fact` for current scope |
| 13 locations are planned outdoor-fog target scope | assignment/target | active assignment-form eligibility | no fixed go-live snapshot yet | `platform_fact` for current scope |
| both entomology teams are eligible at all 13 entomology targets | team/target/template | 26 eligible rows per entomology form | does not prove both teams must report every target or the sampling cadence | `platform_fact` for eligibility |
| each indoor repeat is one recorded fogging building detail | repeat instance | fogging-form identity, repeat label, and building fields | no attempted/refused/closed status exists | `candidate_domain_interpretation` |
| reported outdoor area is length multiplied by width | repeat instance | fields are explicitly labelled sprayed-area length and width | no overlap identity exists, so the measure is reported rectangular area rather than unique physical coverage | `candidate_domain_interpretation` |
| a larval habitat count with a selected control intervention is treated-source output | repeat instance | habitat count plus source-reduction/larviciding selection | partial treatment is not separately represented | `candidate_domain_interpretation` |
| HI/CI/BI use house roots and positive/explored habitat counts | activity/date/area | the required building type and explored/positive counts are structurally present | source nulls and invalid denominators remain visible quality states | `candidate_domain_interpretation` |
| complete target maps can be built now | target | 9 accepted/current points | 30 targets lack coordinates | `unresolved_source_gap` |

## Owner Decisions Recorded

1. **Campaign calendar:** derive the complete nine-day window from the current
   `activity.start_date::date`. If the source start changes, all derived day,
   iteration, and closing-boundary dates change with it. The end boundary is
   start date plus 9 days, exclusive.
2. **Fogging iterations:** the same eligible fogging target is expected in
   three iterations of three days each. The submitted fogging-cycle option
   remains the fact dimension; the date-derived iteration is QA context.
3. **Unavailable physical plans:** there is no current authoritative source
   for planned indoor houses/buildings, planned outdoor square metres, planned
   larval-source counts, or entomology sampling quotas/cadence. Metrics that
   require those values are deferred, not estimated.
4. **Available coverage:** assignment-based target/iteration reporting
   coverage may be shown for the two fogging lanes. It must be labelled
   reporting coverage rather than physical-work completion. Larval control and
   entomology remain observed daily output without invented iterations or
   completeness percentages.
5. **Serving shape:** the primary analytical materialization must remain at
   the lowest shared operational grain—one active submission event—not at a
   dashboard aggregation. Dashboard groupings and cross-filtered summaries are
   derived from that atomic surface.
6. **Minimal active surface:** do not create a family of materialized
   dashboard aggregates. Keep source identity, operational dimensions, and
   event-local submitted measures in one atomic materialized fact. Add a
   derived regular view only when a BI shape cannot be expressed safely from
   the fact, such as selected-option expansion.
7. **Quality isolation:** audit metadata, contradictions, conformance flags,
   and quality findings do not belong as convenience columns on the primary
   fact. They use a separate quality surface and owning checks. A primary-fact
   column must have an accepted operational or analytical consumer.

The synthetic HTML's team split, totals, example villages, thresholds, and
female-density label require no separate confirmation because they are not
being adopted as source semantics. Its larval section contains an isolated
`one team · three cycles` badge, but no larval chart or metric is grouped by
cycle. That badge is presentation copy, not an analytical requirement, and is
not adopted because the larval template has no cycle element. Entomology will
default to observed daily sample reporting with no invented completeness
denominator. Both entomology teams remain eligible at 13 targets, but
eligibility will not be converted into a requirement for two reports per
target. Maps will default to the 9 source-backed points with explicit coverage,
while non-map tables retain all 39 targets.

## Recommended Next Owning Layers

Zero submissions do not block this sequence. The accepted implementation path
minimizes materialized serving state:

1. Land one dengue atomic-fact contract that fixes selectors, the dynamic
   nine-day calendar, event roles, event-local measures, allowed propagated
   dimensions, null behavior, and source identity. Every proposed column must
   name an accepted BI, metric, join, or drill-through consumer.
2. Keep the generic `ref_core.activity_template_scope` current through its
   tracked concurrent refresh, and capture named go-live membership in the
   shared reference layer. The reference layer, rather than another dengue
   aggregate MV, owns fixed/current target eligibility.
3. Build one zero-row-safe materialized `dengue_event_fact` at active
   `(submission_uid, event_id)` grain. Root, indoor-building, outdoor-area,
   larval-habitat, indoor-habitat, indoor-adult-classification, and
   outdoor-habitat rows coexist through explicit event roles. Root measures
   remain on root rows; repeat measures remain on their own event rows so
   joins and dashboard grouping cannot multiply them.
4. Keep audit and conformance findings in a separate
   `dengue_quality_issue` surface and owning checks. Start it as a regular view
   unless measured query cost proves materialization is necessary.
5. Add only thin regular views needed for safe BI operations, such as
   multi-select option expansion or a target/iteration zero-state query.
   These views derive from the atomic fact plus shared reference membership;
   they do not persist dashboard aggregates.
6. Add deterministic metadata-shaped fixtures that exercise empty, root,
   repeat, multi-select, correction, null, and out-of-scope behavior without
   entering production source or serving totals.
7. Implement the management dashboard using query-time aggregation from the
   atomic fact and thin views. Omit plan-dependent percentages, invented
   thresholds, and unsupported labels; retain complete non-map tables beside
   the source-backed 9/39 map coverage.
8. Refresh the one atomic materialization in place, run its conservation
   checks and the isolated quality check, then validate dashboard queries.
   The first real submissions are source-conformance and drift evidence, not a
   reason to redesign already metadata-defined assets.

No new generic reference object, dashboard, metric, denominator, map, or
database mutation belongs in Step 0.

## Explicit Non-Goals

- treating the HTML's fake data or labels as a metric contract;
- using codes, names, pivots, raw form JSON, or sync timestamps as durable
  selectors or business time;
- deriving house/area/source denominators from observed numerator rows;
- persisting dashboard-level aggregate materialized views;
- copying audit timestamps or convenience quality flags onto the primary fact
  without an accepted analytical consumer;
- treating current occupancy as historical staffing;
- retroactively applying current reassignment to earlier submissions;
- inventing target coordinates;
- combining all repeats into one mixed-grain wide fact; or
- delaying metadata-defined database, fixture, and BI preparation merely
  because production submissions have not arrived.

## Verification Artifact

The replayable read-only queries are in
[`activities/dengue campaign/scripts/00_profile_dengue_campaign_operational_topology.sql`](../activities/dengue%20campaign/scripts/00_profile_dengue_campaign_operational_topology.sql).

The script completed successfully against `postgresql.lab / datarun_meta` on
2026-07-26 and creates no objects.
