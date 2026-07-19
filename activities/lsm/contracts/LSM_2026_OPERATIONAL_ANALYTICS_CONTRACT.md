# LSM 2026 Operational Analytics Contract

Date: 2026-07-17

Status: accepted for build

## Purpose

This contract defines the July 2026 LSM management and M&E operational
analytics slice. It must let users see readiness, direct field progress,
supervisor reporting, larvicide movements, entomology observations, and data
quality by responsible supervisor and field team from the first production
sync.

The analytical output supports normal communication and feedback through
existing operational channels. It does not create contact enrichment, case
routing, approval queues, or threshold-based performance grades.

## Fixed Slice

```text
project_uid                    LHE9ACwYBAH
activity_uid                   GipTtuKF85W
field template                 Eelt7ZePvz0 / current version 36
supervision template           QIMwgBqVsqW / current version 3
larvicide movement template    gGyX1CVnOaw / current version 16
outdoor entomology template    Ls9TW9eSlYH / current version 10
indoor entomology template     ONIaOpzoYAe / current version 53
```

Template UIDs and current-version canonical fields are selectors. Codes and
labels are presentation attributes. Previous activities are evidence only and
must never enter this activity's facts, denominator, or totals.

## Layer Responsibilities

| layer | responsibility |
| --- | --- |
| `ref_core` | activity/template eligibility, assignment relationships, named go-live snapshot membership, named current live scope, and current relationship context |
| `lsm_work` observed | active source submissions, events, canonical values, details, recorded context, phase/classification, and lineage |
| `lsm_work` authority | explicit field/supervision/movement/entomology roles and current responsibility/geography context without changing observed grain |
| `lsm_work` metric | aggregation-safe Day-1 measures and quality issues |
| Superset | descriptions, reusable aggregations, filters, charts, layout, and drill-through; no new business rules |

Observed rows do not define planned scope. Current relationships do not rewrite
recorded submission context. Supervisor-reported progress does not replace
direct field evidence.

## Time And Production Classification

Campaign boundaries use `activity.start_date::date` and
`activity.end_date::date`. The stored time component is not operationally
meaningful and is not used to move a row between campaign days. Source database
timestamps remain unchanged lineage and receive no additional timezone
reinterpretation.

For selected campaign workdays, `workday_date` is the operational calendar
axis derived as `activity.start_date::date + (workday_sort_order - 1)`. This
derived date preserves the team-selected workday for BI charts; it is not
submission time, a technical transformation time, or a substitute for
production classification.

For field target assignments, `assignment.start_day` is the planned campaign-
day order. `planned_workday_date` is derived as
`activity.start_date::date + (planned_workday_order - 1)`. Planned Workday and
the team-selected actual Workday remain separate dimensions. The complete
target by configured-workday population is a campaign timeline, not an
expectation that every target reports on every workday. Planned-versus-actual
reporting is descriptive and does not define a behind/on-track grade.

### Field, supervision, and larvicide

Field and supervision submissions are `production` when their selected source
date, falling back to submission creation date only when the source date is
missing, is on or after `activity.start_date::date`. This preserves late
official reporting while excluding pre-start field tests.

Larvicide opening and closing rows are official warehouse balance evidence
even when recorded before the campaign start date. Other warehouse/field-team
movements are `production` only when they resolve a selected workday and their
source date, falling back to submission creation date, is on or after
`activity.start_date::date`. Movement-level classification governs larvicide
metrics so a warehouse balance is not discarded by a submission-level mixed
movement context. `last_modified_date` never changes classification.

### Entomology

The confirmed official pre-campaign baseline window is:

```text
source date >= 2026-07-12 00:00:00
source date < configured activity start_date::date
```

The baseline is a rule, not a closed submission-UID list. A late-arriving
indoor or outdoor entomology submission joins `pre_campaign` when its source
date is inside that window. Entomology before the baseline window is
`training_test`. Entomology at or after activity start is
`during_or_unclassified` until an explicit campaign-close/post boundary is
recorded. A later post rule must not retroactively infer phase merely from the
latest available row.

`production_classification` and `entomology_phase` remain separate columns so
baseline observations can be production evidence without pretending they were
created after field-work start.

## Planned Scope And Denominators

Two named target lists are required:

```text
lsm_2026_field_go_live_target
lsm_2026_field_live_target
```

The go-live list is captured once from active field-template assignment scope
and is the stable headline denominator. Its membership never changes during a
routine rebuild. The current live list is rebuilt from current active
assignments. Additions and removals are exposed as a scope-change status:

| status | meaning |
| --- | --- |
| `in_snapshot_and_live` | original target remains current |
| `snapshot_removed_from_live` | original target/assignment is no longer current |
| `live_added_after_snapshot` | current target/assignment was not in the go-live snapshot |

All current production observations remain visible, including work outside the
snapshot. Out-of-snapshot work does not silently enlarge the stable headline
denominator.

The source does not provide a daily target quota. Therefore:

- daily pace is observed output only;
- cumulative progress uses set union of distinct planned snapshot targets
  worked up to the selected workday;
- progress percentage is cumulative distinct snapshot targets worked divided
  by snapshot denominator; and
- the campaign denominator is not divided by six and no performance threshold
  is manufactured.

### Management presentation vocabulary

The technical source and serving layers retain `go_live`, `snapshot`, `detail`,
and `direct` where those names precisely express capture lifecycle, repeated-
event grain, or provenance. Management-facing metadata, charts, tables, and
guides use operational language instead:

- fixed snapshot membership is the `Campaign Start Target List`;
- current live membership is the `Current Target List`;
- cumulative snapshot targets are `Campaign Locations Reached`;
- snapshot progress is `Campaign Locations Reached (%)`;
- direct evidence is `Field Team Report` or `Field Team Progress`;
- field details are `Breeding-Source Inspections`;
- entomology details are habitat or adult-mosquito observations;
- larvicide details are movement records;
- supervision details are team report entries; and
- quality detail identifiers are affected source records.

The operational label describes the same checked technical measure; it does
not change its grain or calculation. A campaign location is reached after at
least one accepted field-work record. This does not claim complete coverage
inside the location.

## Required Axes

Metrics retain or can resolve:

- workday and source date;
- production classification and entomology phase;
- template and recorded template version;
- target governorate, district, and location;
- recorded assignment, submitting team, and target;
- current assignment/team/target context separately;
- operational supervisor and field team;
- selected team on supervision details and on team-applicable larvicide flows;
- product, submitted unit, base unit, and movement type; and
- quality status and source lineage.

Geography follows the target org-unit hierarchy. Operational responsibility
follows current managed-team relationships and is labeled current context.
Neither is inferred from names.

A field team or supervisor team may validly span multiple districts or
governorates. Field geography is therefore resolved per recorded or target-list
target, never as a single team attribute. A supervision row may retain the
submitting assignment's recorded org-unit context, but that context is not the
selected field team's complete geography. Supervisor/team facts must not be
duplicated across managed targets merely to acquire Governorate, District, or
Target filter columns.

## Pay-Once Event Facts And Target-Level Status

The current field and supervision forms have separate materialized event facts.
They are not a universal activity fact and do not mix other LSM form families.

`lsm_work.lsm_field_event_fact` has one row per active field submission UID +
active event ID. `event_role` distinguishes the submission root from one
breeding-source inspection. It retains the consumed current typed values and
source identity before management aggregation; the complete exact canonical
value set remains in `lsm_work.lsm_observed_value`. The mandatory root
source-presence answer is repeated as submission context on inspection rows,
but inspection fields remain event-local. It carries the assignment's planned
workday alongside the submitted actual Workday and stable option order for
submitted length, width, and depth categories. These dimensions do not change
its atomic grain. Root answers never count as inspections.

`lsm_work.lsm_supervision_event_fact` has one row per active supervision
submission UID + active event ID. `event_role` distinguishes the submission
root from one reported-team entry. Root Workday/date, submitting supervisor,
creator, and form-time context repeat onto reported-team entries; selected
Team and submitted management outputs remain event-local. The fact retains
official/community supporting parties from the canonical text value because
the current form field is mandatory free text, not JSON or an option set. It
keeps every detail event and does not perform the later management latest-
report selection.

The conformed dimensions on the supervision event fact are Workday,
Operational Supervisor, and Team. The recorded submitting-assignment
organization unit and its governorate remain separately named source context.
District and subdistrict context are not provided because they are not
attributes of a governorate-level supervision assignment. This source context
is not the selected Team's target geography, and Governorate, District, and
Target Location are not conformed supervision filters. No reported-team entry
is duplicated across target assignments to acquire those axes.

`lsm_work.lsm_village_workday_status` has one row per field assignment UID +
configured Workday UID. The assignment determines its field team and target
location; team, target, geography, supervisor, and planned day are attributes,
not additional key fields. It begins from denominator-eligible Current Target
List assignments so current unreported responsibility remains visible.
Accepted observed work from a later inactive or outside-scope assignment is
added rather than discarded. All accepted production submissions for an
assignment/Workday contribute; repeated reports are not collapsed to the
latest.

The reporting states are:

| code | operational meaning |
| --- | --- |
| `not_reported` | no accepted production field submission |
| `reported_no_breeding_sources` | reported no sources and no inspection event |
| `reported_sources_with_inspections` | reported sources and preserved at least one inspection |
| `reported_sources_without_inspection_details` | reported sources but no inspection event is available |
| `multiple_reports_mixed_source_answers` | repeated submissions conflict on the root source-presence answer |

Target membership states are
`campaign_start_and_current_target`, `removed_after_campaign_start`,
`added_after_campaign_start`, and `reported_outside_target_scope`.

Field management evidence has one canonical calculation path:

- the field event fact owns submissions, inspection outputs, reported-source
  totals, positivity inputs, intervention inputs, product quantities, and
  field times;
- the target/workday status owns target denominators, zero state, reporting
  status, target-level report context, assignment reporting flags, unique
  target cumulative reach across assignments, and the minimal additive rollup
  of field-event measures needed for one complete target management/export
  surface; and
- `lsm_work.lsm_field_intervention_selection` owns the selected-inspection
  count at inspection + intervention-option grain.

The target/workday additive measures are derived only from the atomic event
fact in the same build that adds unreported target rows. They are not a second
canonical selector or calculation path. They consist of reported-source,
larval-result, intervention, and product numerator/count/quantity inputs needed
to export one target row without another composition surface. Ratios are not
stored. Reporting no breeding sources produces zero additive measures and a
null ratio through the Superset denominator formula, not a fabricated 0%
result. Ordinary counts, sums, distinct counts, maxima, and ratio-of-sums are
curated Superset dataset metrics over the applicable direct materialization.
`assignment_daily_reported_flag` and
`assignment_cumulative_reported_flag` describe assignment responsibility and
are additive only where assignment credit is intended.
`target_cumulative_reached_flag` supports a distinct
`target_org_unit_uid` count; it is not itself summed because one target may
belong to multiple assignments.

## Day-1 Metrics

### Freshness and readiness

Expose latest production submission creation, form start/finish, selected
source date/workday, and current readiness counts by form/team/supervisor/
target. A configured form with no submissions remains visible with zero
observations.

Airbyte extraction metadata and event/tall transformation timestamps are not
operational time. They must not drive freshness, timeliness, ordering,
tie-breaking, quality, or dashboard fields.

No stale/fresh classification is created without an operational freshness
threshold. Timestamp and age are sufficient for Day 1.

### Submission status

At form/team/workday grain expose:

- configured/expected team count;
- production submissions;
- reporting teams and targets;
- no-observation status; and
- missing workday/date or duplicate team/form/workday issues.

Zero means no observed production row for the displayed scope and workday; it
does not mean the team is late unless a reporting cutoff is later contracted.

### Field progress and output

At field-team/workday grain expose:

- submissions;
- daily and cumulative distinct targets worked;
- snapshot denominator and current live target count;
- cumulative snapshot progress ratio;
- breeding-source inspection records;
- sum of reported `breeding_habitats_count`;
- inspections with a recorded larval-presence answer and larval-positive
  inspections;
- intervention category counts from exploded `lsm_type` values;
- indoor, sample-collected, and other-participation inspection counts; and
- reported `temphos_ml` and `growth_regulator_grams`.

Breeding-source inspection records and the habitat total entered by the team
are different measures. Positivity uses inspections with a nonmissing
applicable answer as denominator. Multiselect intervention values are exploded
before counting a type and never multiply unrelated inspection quantities.

The management field-risk slice materializes one observed row per selected
workday + operational supervisor + field team + target + geography +
breeding-source type. It conserves inspected breeding-source records, reported
habitat count, larval-answer and larval-positive counts, intervention counts,
and separate Temphos millilitres and growth-regulator grams. `intervention
recorded` means the inspection has at least one selected intervention type, a
positive Temphos quantity, or a positive growth-regulator quantity. `positive
with intervention` additionally requires recorded larval presence. These are
operational intervention-coverage inputs, not epidemiological impact measures.

`Intervention Type` is reserved for the selected `breedingsources.lsm_type`
option. Current presentation labels are:

| source option | management label |
| --- | --- |
| `temporary` | Temporary Source Management (Drainage) |
| `permanent` | Permanent Source Management (Filling/Removal) |
| `larviciding` | Larvicide Application |

Observed intervention labels resolve through the current option set's UID,
code, name, or translations to a stable option code. An unresolved label stays
visible as its own category. The category companion contains distinct-
inspection type counts only and must not expose habitat, positivity-
denominator, or product-quantity measures that type expansion could multiply.

`lsm_work.lsm_field_intervention_selection` is the field-fact companion for
multi-select analysis. Its grain is one production breeding-source inspection
event + distinct selected intervention choice. It retains the field event key,
stable option UID/code/order and current English/Arabic names when metadata is
available. If field observations advance before separately scheduled option
metadata, the raw selected value remains visible under a deterministic code
and resolves on a later refresh; the field refresh is not blocked. The
companion carries the same Workday, target-derived geography, Operational
Supervisor, Field Team, Target Location, and breeding-source-type dimensions
as the owning inspection. Its only additive measure is
`selected_inspection_count = 1`.

The selection companion contains no unselected option rows and no copied
submission, habitat, larval-result, positivity, Temphos, or growth-regulator
measures. Counts by intervention type sum its selected-inspection count; other
field measures remain on the one-row-per-event fact so one inspection selecting
multiple interventions cannot multiply them. A new option may add rows without
adding a fact column.

### Target-location geospatial presentation

LSM maps locate the recorded or planned target organization unit. The current
accepted coordinates are target village/location coordinates; they are not the
GPS position of an individual breeding source or intervention. Titles,
tooltips, and descriptions must say that observations were reported at or for
the target location and must not imply source-level GPS precision.

Organization-unit coordinates and administrative boundaries are shared
reference attributes keyed by `ref_core.platform_org_unit`. LSM consumes the
shared geospatial companions and does not copy `dims.m_villages_locations` or
Yemen boundary selectors into the field event, intervention-selection, or
target/workday materializations.

The initial management map set is:

1. intervention-type distribution by target location, sourced only from
   `lsm_field_intervention_selection`;
2. potential large-source review by target location, sourced only from
   size-applicable inspection rows in `lsm_field_event_fact`; and
3. breeding-source-type concentration by target location, sourced only from
   inspection rows in `lsm_field_event_fact`.

Length, width, and depth remain the submitted categorical bands. No area,
volume, or continuous size is inferred. The potential-large-source map may
derive one mutually exclusive presentation category from the highest submitted
bands:

```text
Multiple large dimensions = at least two of length >10 m, width >10 m,
                            and depth >2 m
Large footprint           = length >10 m or width >10 m, after the first class
Deep source               = depth >2 m, after the first two classes
No large dimension        = none of those highest bands
```

This is an operational review screen, not a confirmation that a wheel loader
or other heavy equipment is required. The separate supervisor-reported
heavy-equipment count remains at supervisor/team/Workday grain and must not be
attributed to target coordinates. Map counts use the owning event or selection
key. Point color, density, or marker size is presentation metadata; it does not
create another SQL metric owner. Temphos and growth-regulator quantities are
not copied through the intervention-selection grain.

The map dataset may expose the four screening labels and their concise rules
as scalar Superset calculated columns in English and Arabic. JSON is not used
for presentation labels because scalar columns remain directly groupable,
filterable where applicable, and exportable.

A compact bilingual glossary table may group by the category and rule and show
distinct inspection and target-location counts. It must not show a summed
location total because one target location can contain inspections in more
than one category. A companion donut may show inspection share only because
the inspection categories are mutually exclusive. Both use the same
size-applicable inspection population as the map and remain subject to the
same compatible native filters.

Common Workday, target-derived Governorate/District, Operational Supervisor,
and Field Team filters may target the map datasets. Map-originated cross
filtering is disabled while the installed Superset map plugins emit coordinate
or geometry filters rather than organization-unit identity. Native filters and
tooltips remain available.

### Pace and timeliness

Team pace is the observed daily set of distinct targets, submissions,
breeding-source inspections, and reported habitats. It is not a grade.
Operational time context uses submission creation, form start/finish, and the
selected workday/source date. Form-entry duration may use finish minus start
when both are present. Missing or invalid operational times suppress only the
affected diagnostic.

### Supervision

Supervision remains source-reported truth at selected-team/workday grain.
Expose:

- expected managed teams and selected teams reported;
- latest deterministic detail row when duplicates exist;
- reported cumulative covered and remaining villages;
- source-reported cumulative performance ratio;
- separately derived `covered / (covered + remaining)` ratio; and
- discrepancy/status against direct cumulative field evidence.

Also retain these source-reported per-workday management outputs at selected-
team/workday grain:

- breeding sources managed temporarily, permanently, through community
  initiatives, or through local authorities;
- breeding sources requiring heavy equipment;
- tires collected;
- supporting community teams and their participants; and
- named official/community supporting parties when submitted.

The exact event fact exposes these values before latest-report selection.
Submitted-entry sums over temporary, permanent, initiative, local-authority,
heavy-equipment, tires, community-team, and community-participant values must
state that grain. Cumulative covered, remaining, and performance snapshots
receive no default additive metric on the event-fact dataset.

The form labels omit a cumulative qualifier, and observed values can decrease
between consecutive team workdays while explicitly cumulative covered/remaining
fields remain separately named. Treat these management outputs as per-workday
reported values. They are supervisor-reported aggregates and must not be merged
with inspection-level intervention-type counts or presented as a reconciliation
between the two sources.

Never sum cumulative snapshots across workdays or duplicate reports. For a
multi-team summary, sum covered and remaining first and derive the ratio; do not
average team percentages. Missing either direct or supervisor side is
`not_reported_on_side`, not a zero discrepancy.

### Larvicide movement and normalization

Every movement detail retains raw opening, delivered, consumed, remaining,
returned, and closing values. Reported rollups always include product, native
unit, movement type, supervisor, workday, and selected team when applicable.

Current-version and historical version-16 evidence establishes Team
applicability by movement: opening and closing are supervisor-level product
snapshots and legitimately omit Team; journal and returned are team-directed
flows and require the selected Team reference. Opening/closing rows carry
`selected_team_not_applicable_for_movement`, not a missing-team issue.

Accepted normalization rules are:

| product code | submitted unit | base unit | multiplier |
| --- | --- | --- | ---: |
| `limitor` | `gram` | `gram` | 1 |
| `limitor` | `kg` | `gram` | 1000 |
| `temphos` | `ml` | `ml` | 1 |
| `temphos` | `litre` | `ml` | 1000 |

The normalized quantity equals raw quantity times multiplier. Product families
and mass/volume dimensions never mix. An unexpected product/unit combination
remains visible with `unmapped_product_unit` and no normalized value.

Movement type controls applicable fields:

| movement | applicable team | applicable reported quantity |
| --- | --- | --- |
| `opening` | none; supervisor-level snapshot | opening |
| `journal` | required selected field team | delivered, consumed, and remaining |
| `returned` | required selected field team | returned |
| `closing` | none; supervisor-level snapshot | closing |

Day 1 may show field applicability, nonnegative-value, and candidate journal
`remaining - (delivered - consumed)` diagnostics. It must not publish an
inventory balance, infer return handling, or force opening/closing continuity.
The first complete production sequence is the required evidence checkpoint for
that later contract.

### Entomology

At phase/form/surveillance-type/method/target grains expose visits, observed
targets, habitat/adult-classification details, reported habitats,
explored/positive habitats, larval-positive observations, samples, collected
adult mosquitoes, densities, and species observations.

Rates use summed numerators and applicable denominators, not averages of row
percentages. Later pre/post comparison must match form, surveillance type,
method/mode, and target/station. It is described as an observed difference, not
causal intervention impact.

### Data quality

`lsm_work.lsm_data_quality_issue` has one row per issue code and affected
lineage key. Required issue families include:

- missing workday or applicable source date;
- noncurrent template version;
- missing/unresolved recorded assignment/team/target;
- recorded/current context difference;
- duplicate target/team/form/workday observations;
- root/detail contradiction or missing applicable detail value;
- applicable selected team missing/unresolved or outside current supervisor
  reachability;
- supervisor duplicate/latest-row and ratio discrepancy;
- larvicide product/unit/movement/applicable-field problem;
- negative or inconsistent reported larvicide quantity; and
- entomology conditional-field inconsistency.

Issues do not remove otherwise valid observed rows. No blended quality score is
defined.

Each declared public dashboard surface is an exact materialized serving
projection of an internal calculation view with the same name plus `_source`:

```text
lsm_submission_status_workday
lsm_field_progress_workday
lsm_field_risk_response_workday
lsm_breeding_source_size_detail
lsm_supervision_progress_workday
lsm_larvicide_reported_workday
lsm_entomology_observation_summary
lsm_data_quality_issue
```

The promoted field-management datasets read these materialized owners
directly:

```text
lsm_field_event_fact
lsm_village_workday_status
lsm_field_intervention_selection
```

Do not add a BI-facing regular view above them, a view-over-view composition,
or a fourth aggregate that repeats their measures. The target/workday owner may
carry its contracted additive field-event rollup so the complete target export
does not require a separate composition. After the accepted field-chart
rebase, field output, risk, intervention-type, product-application, and
categorical-size charts read the promoted field event or intervention
selection datasets directly. Target progress, field-team reporting coverage,
planned-versus-actual workdays, target reporting status, and target
drill/export read the promoted target/workday dataset directly. The old
field-risk, intervention-category, size, field-progress, and campaign paths
remain only where an existing non-field or mixed field/supervision claim still
consumes them; no further migration is made on dashboard 194 under this slice.

The public names retain their contracted columns, grains, stable keys, metric
semantics, and Superset mappings. Refresh them sequentially after each
completed canonical source advance with
`11_refresh_lsm_serving_projections.sql`; the repository-owned operational
controller may invoke that script only after the relevant source signature has
changed and settled. Concurrent refresh keeps the last successful result for
each projection readable until its replacement is complete; a failed refresh
must not expose partial rows. Airbyte extraction metadata is private controller
state only and does not become operational dashboard time, ordering, or a
tie-breaker.

Management-facing dashboard compositions may add current team-occupant identity
to these checked projections through a one-row-per-team rollup. The underlying
team UID, code, and name remain available. Current occupant first names are
ordered and delimiter-joined without choosing a primary person; logins and app
user UIDs remain dataset fields. A readable filter label places the occupant
first names first and includes the stable team code as a disambiguator. These
joins must preserve every serving row and do not turn current occupancy into
historical submitter identity.

The campaign overview may compose the checked field-progress and supervision
projections at the unchanged field-progress row grain. It must retain every
zero-state denominator row, mark campaign workdays that have any observed
field production, and carry field-reporting and supervisor-reporting flags for
distinct-team coverage. A KPI must not exclude non-reporting rows merely to
remove configured future dates; doing so would shrink the denominator and
overstate progress.

The breeding-source size surface has one row per size-applicable production
breeding-source inspection. It carries stable option identity and ordered
readable labels for the submitted categorical length, width, and depth bands,
plus the conformed workday, geography, supervisor, and field-team dimensions.
Its only management measure is an additive inspection count. It does not
derive exact measurements, area, volume, estimated size, or a large-source
classification, and it does not copy submission, positivity, intervention, or
product measures. Form branches that do not ask the size questions are
non-applicable rather than missing size data.

## Corrections, Missing Values, And Aggregation

- Active source state is rebuilt; a correction to the same submission UID does
  not create a second fact.
- Deleted submissions/events are excluded from active metrics and caught by
  conservation checks.
- Missing is not converted to zero except on an outer-joined readiness/expected
  row where the meaning is explicitly no observations.
- Counts use declared keys; quantities sum only at their owning detail grain.
- Distinct progress uses assignment/target membership sets, not summed daily
  distinct counts.
- Older-version production rows remain visible with compatibility/quality
  status; only canonical paths present in the current version feed live metrics.

## Dashboard Composition

The dashboard title is `LSM July 2026 - Daily Operations`. Its default landing
state is campaign-to-date; selecting Workday narrows every compatible
operational visual without redefining cumulative campaign progress. The
management story is:

1. `Campaign Overview`: campaign-start location total, locations reached,
   locations remaining, percentage reached, daily output, reporting coverage,
   supervision coverage, and latest operational reporting time;
2. `Supervisor Progress`: supervisor-level reporting and managed-team coverage,
   supervisor-report-versus-field-team evidence, per-workday source-management
   and community-participation outputs, and one full-width supervisor drill
   table;
3. `Team Progress`: campaign-start locations, locations reached, remaining and
   percentage reached, daily output, reporting freshness, field outputs, and
   one full-width team drill table;
4. `Breeding Sources And Field Interventions`: breeding-source mix,
   positivity with numerator and denominator, intervention coverage with
   numerator and denominator, intervention types, and field-applied Temphos and
   growth-regulator counts and quantities at their separate units, plus the
   applicable inspection distribution by submitted categorical length and
   width bands;
5. `Entomology Signals`: baseline/current surveillance activity, compatible
   positivity measures, and collection context;
6. `Larvicide Supply And Movements`: reported opening/closing positions and
   delivered, consumed, remaining, and returned flows without claiming a
   reconciled inventory balance; and
7. `Data Quality And Lineage`: issue summaries and source drill-through.

Tables are exceptional drill surfaces, not the primary visual story. The
Supervisor Progress and Team Progress tabs each contain at most one principal
table. A principal table occupies a full dashboard row, carries the same
conformed supervisor/team selector used by surrounding charts, and may emit a
role-safe cross-filter selection. A small table may share a row only when its
limited width does not truncate the operational evidence. Other repetitive
freshness, readiness, progress, duration, reconciliation, movement, and
entomology tables are merged into the two principal progress tables, reduced
to a compact owning-tab drill, or removed from the management-facing layout.

The management dashboard exposes only five prominent native controls: workday,
governorate, district, operational supervisor, and team. Compatible datasets
share the same readable dimensional value, not only a visually adjacent
filter. The geography and responsibility cascades remain distinct. Other
dimensions remain available in their owning charts and datasets without
expanding the native filter panel.

## Non-Goals

This contract does not define:

- contacts, notifications, escalation routing, or approval workflow;
- performance grades or approved thresholds;
- an equal daily target allocation;
- supervisor reports as replacement for direct field truth;
- a reconciled larvicide inventory ledger;
- entomology causal impact; or
- previous-campaign facts in the current activity dashboard.

## Verification

Build checks must prove source conservation, declared-key uniqueness,
zero-state preservation, stable snapshot membership, live/snapshot scope-change
classification, aggregation safety, selected-team resolution, product/unit
normalization, metric reconciliation, quality visibility, and drill-through to
source IDs.
