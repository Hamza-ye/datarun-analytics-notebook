# LSM 2026 Metric Selection Assessment

Date: 2026-07-15

Status: evidence and bounded selections complete

## Purpose And Boundary

This checkpoint evaluates the metric set needed for the July 2026 LSM
operational dashboard. It does not define durable metric semantics; selected
rules move to the owning LSM contracts before implementation.

The live slice is fixed to project `LHE9ACwYBAH`, activity `GipTtuKF85W`, and
the five accepted template UIDs in
`ref_core.activity_template_scope`. Current activity metadata and current
template-version fields define the live model. Previous LSM activities are used
only as structural and metric evidence and cannot enter July 2026 facts,
denominators, or totals.

The requested management behavior is ordinary operational follow-up:
management and M&E see progress by supervisor and field team, communicate with
those teams through existing channels, and give supervision/management
feedback. No contact-enrichment, case-routing, approval, or threshold workflow
is part of this analytical scope.

## Execution Evidence

The target preflight reached remote `datarun_meta` as database user `postgres`
and the tracked Step 0 topology profile completed read-only. It confirmed the
accepted source boundary and the following standing:

- five eligible current activity/template pairs;
- 9,090 assignments, of which 9,035 are active and 55 deleted;
- 8,971 active field assignments covering 8,971 distinct location targets and
  87 field teams;
- 54 indoor and 54 outdoor entomology assignment rows across 10 supervisor
  teams;
- 10 supervision and 10 movement assignment rows across the same supervisor
  teams and two governorate targets; and
- 87 current managed-team relationships, with every active field team
  reachable from one of the 10 supervisors.

The two tracked assessment scripts were then run read-only against the local
`datarun_meta_mirror_pg18` analytical mirror because it was materially faster
for repeated investigation. The mirror was not refreshed or compared for
freshness. Remote replay remains required before deployment and at the
Superset-facing checkpoint.

Scripts:

- [`activities/lsm/scripts/01_profile_lsm_2026_observed_source.sql`](../scripts/01_profile_lsm_2026_observed_source.sql)
- [`activities/lsm/scripts/02_profile_lsm_2026_metric_candidates.sql`](../scripts/02_profile_lsm_2026_metric_candidates.sql)

Both scripts completed with `ON_ERROR_STOP=1` in a read-only transaction.

## Source Findings

### Current metadata and projection integrity

All 101 current-version configured fields reconcile to canonical metadata with
zero unresolved fields and zero option-set mismatches:

| form | current version | configured fields | repeat family or families |
| --- | ---: | ---: | --- |
| field work | 36 | 19 | `breedingsources` |
| supervision | 3 | 15 | `details` |
| larvicide movement | 16 | 11 | `journal` |
| indoor entomology | 53 | 32 | `habitats`, `adultClassification` |
| outdoor entomology | 10 | 24 | `habitats` |

The current activity contains 43 active submissions, 94 active events, and 976
canonical values in the mirror evidence. The 43 root events and 51 detail
events all have values. No duplicate submission/element/instance value key was
found, and recorded assignment, team, and target context still resolves without
a current-context mismatch.

No current supervision or larvicide submission exists yet. This is a valid
Day-1 zero state, not a reason to delay either surface.

### Existing observations and phase evidence

The current observations are:

| form | version | active submissions | source/creation evidence |
| --- | ---: | ---: | --- |
| field work | 34 | 5 | March 2-3, 2026 |
| field work | 36 | 1 | March 30, 2026 |
| indoor entomology | 53 | 25 | source dates July 12-13, 2026 |
| outdoor entomology | 10 | 12 | source dates July 12-13, 2026 |
| supervision | 3 | 0 | zero state |
| larvicide movement | 16 | 0 | zero state |

All 43 were created before the configured activity start of
`2026-07-15 21:00:00`; five field submissions use older version 34. The March
field rows are strong training/test candidates. The 37 entomology rows are
different: their dates immediately precede campaign start, their assignments
and teams resolve, and the activity brief explicitly requires a pre-campaign
entomology report. Source metadata cannot prove whether these rows are the
official baseline or final testing, so their production status is a narrow
owner selection.

The entomology evidence is structurally useful regardless of that selection:

- indoor observations contain routine, fixed-station, and entomological-study
  types; adult, larval, and combined modes; habitats explored/positive; adult
  presence; species; and collected-mosquito counts;
- outdoor observations contain surveillance type, habitat observations,
  reported habitat counts, larval presence, densities, species, sample status,
  dimensions, wetness, exposure, vegetation, and water flow; and
- no explicit `pre`/`post` field exists in either current form.

### Previous-campaign metric evidence

Previous same-project activity evidence includes 8,913 field submissions, 163
larvicide submissions, and 78 supervision submissions. Supervision and
larvicide versions match the current versions; field evidence uses version 34,
so it demonstrates value shapes and repeat behavior but does not replace the
version 36 live definition.

The six workday options are populated in previous data. The current assignment
surface provides a campaign scope, but no source field provides a per-day quota
or an approved equal allocation across the six days.

Supervisor details carry a selected Team reference and the fields
`cumulative_covered_villages`, `cumulative_remaining_villages`, and
`cumulative_performance_ratio`. All 216 historical selected-team detail values
resolve. In Hajja, the reported percentage usually matches
`covered / (covered + remaining) * 100` within rounding tolerance; Hodeidah has
material exceptions and duplicate team/workday reports. The source percentage
is therefore useful as a supervisor-reported measure, while a derived ratio and
duplicate/latest-row rules must remain explicit quality/reconciliation
behavior rather than silent correction.

Larvicide details carry movement type (`opening`, `journal`, `returned`, or
`closing`), product (`limitor` or `temphos`), unit (`kg`, `gram`, `litre`, or
`ml`), selected team, and the corresponding reported quantities. Historical
rows show that the row type controls which quantity columns are populated.
Journal rows often, but not consistently, satisfy
`remaining = delivered - consumed`; opening, returned, and closing are separate
rows. Product/unit conversion and a row-sequence inventory equation therefore
cannot be inferred safely from field names alone.

The first two current-activity movement details added on July 14-15 are
version-16 `opening` rows and omit Team while carrying valid limitor/kilogram
opening quantities. A bounded same-template profile settles applicability:
all 23 historical `opening` rows and all 8 historical `closing` rows omit Team;
all 418 historical `journal` rows and all 31 historical `returned` rows carry
Team. Opening/closing are therefore supervisor-level product snapshots with
Team not applicable. Journal/returned are team-directed flows for which Team
remains required. This evidence patches the earlier blanket selected-team
wording without changing the non-inventory conclusion.

## Recommended Day-1 Metric Set

The compact Day-1 set below is zero-row-safe and avoids invented thresholds.
“Production” remains a filterable classification; excluded/candidate rows stay
visible in quality and lineage surfaces.

1. operational data recency and latest production observation;
2. assignment/form readiness by supervisor, team, target, and form;
3. submissions and reporting teams by workday, form, supervisor, field team,
   target, and geography;
4. teams with zero observed production work for the selected workday;
5. daily and cumulative distinct planned targets worked;
6. campaign progress against a named planned-target denominator;
7. field breeding-source detail rows and reported habitat count;
8. larval-positive details, intervention-category details, and reported
   Temphos/growth-regulator quantities kept in their native units;
9. team daily pace as observed distinct targets, submissions, and field details
   without a performance label or threshold;
10. supervisor reporting coverage and latest reported cumulative progress for
    each selected team, separate from direct field observations;
11. reported larvicide movements by product, unit, movement type, supervisor,
    and selected team, plus consistency warnings; and
12. indoor/outdoor entomology observation and baseline summaries, with phase
    explicit and no causal impact claim.

The dashboard should always show counts and the responsible supervisor/team
before any rate, so management and M&E can see the operational workload behind
the measure and follow up through normal channels.

## Metric Definitions And Recommendations

### M01 - Operational data recency

- **Question and action:** Has source data advanced, and how recent is the last
  operational observation? This tells M&E whether a zero/low count is current
  or a sync/reporting issue.
- **Source/version:** active submission creation, form start/finish, and team-
  selected workday/source date fields on the five current form models.
- **Grain/key:** one form for the latest production submission and selected
  operational time context.
- **Calculation:** maximum production submission creation/finish and maximum
  selected source date/workday; no denominator.
- **Time/aggregation:** preserve source timestamp values and derive age only
  from operational submission fields; take `max`, never sum.
- **Zero/correction/quality:** no observation is `not_yet_observed`. Corrections
  retain the submission UID and modification context but do not create a second
  submission.
- **Lineage:** component, template UID/version, submission UID, and timestamps.
- **Day 1 / alternatives / recommendation:** safe on Day 1. Show operational
  timestamps and age, not a stale/fresh label with an invented threshold.
  Airbyte and event/tall transformation timestamps are technical sync metadata
  and must not drive this metric.

### M02 - Configuration and readiness

- **Question and action:** Which forms, teams, supervisors, and targets are
  configured to operate before data arrives?
- **Source/version:** accepted `ref_core.activity_template_scope`, active
  assignments/forms, team permissions, org-unit targets, and current managed-
  team relationships.
- **Grain/key:** eligible assignment UID + template UID.
- **Calculation:** counts of eligible assignments, teams, and targets, plus
  unresolved/permission status; no observational denominator.
- **Time/aggregation:** current configuration perspective, timestamped at
  build/query time; distinct-count only at the displayed axis.
- **Zero/correction/quality:** configured zero observations remains ready;
  deleted assignments are excluded but visible through source checks.
- **Lineage:** assignment, form/template, team, target, relationship, and
  reference build timestamp.
- **Day 1 / alternatives / recommendation:** safe and essential on Day 1. Keep
  readiness separate from observed performance.

### M03 - Submission and reporting participation

- **Question and action:** Who reported what work on each workday, and who has
  no observed report yet?
- **Source/version:** active `data_submission`, root event workday/date values,
  current template identity, recorded assignment/team/target, and current
  supervisor relationship as context.
- **Grain/key:** one active submission UID; reporting status at expected
  team/form/workday grain.
- **Calculation:** submissions, distinct reporting teams, and expected teams
  minus teams with a production submission. Denominator is configured expected
  teams for that form, not field target count.
- **Time/aggregation:** source date and workday are separate axes; use workday
  for campaign reporting and source date for calendar views.
- **Zero/correction/quality:** zero is a truthful `not_yet_reported` state.
  Missing workday/date and duplicate team/form/workday rows are visible issues.
- **Lineage:** submission UID through root event and canonical values.
- **Day 1 / alternatives / recommendation:** safe on Day 1. Do not label a team
  late until an operational cutoff is supplied; show zero/current status and
  timestamp instead.

### M04 - Distinct target progress

- **Question and action:** How much of the assigned campaign scope has direct
  field evidence, and which planned targets remain unobserved?
- **Source/version:** field assignments and targets plus production field
  submissions from current activity/version-compatible canonical paths.
- **Grain/key:** planned field assignment/target; observation keyed by recorded
  assignment and target.
- **Calculation:** daily distinct planned targets worked; cumulative distinct
  planned targets worked; cumulative progress = cumulative distinct planned
  targets worked / selected named campaign target scope.
- **Time/aggregation:** daily is grouped by workday; cumulative is set union up
  to the selected workday, not the sum of daily percentages.
- **Zero/correction/quality:** numerator zero is valid. Observations outside the
  denominator remain visible as out-of-scope quality rows and never enlarge the
  denominator silently.
- **Lineage:** target -> assignment -> field submission UID.
- **Day 1 / alternatives / recommendation:** safe once the denominator time
  perspective is selected. Use a stable go-live snapshot for the headline and
  show current live scope/change separately.

### M05 - Field workload and outputs

- **Question and action:** What did each field team inspect and report, and
  where are positive sources or interventions concentrated?
- **Source/version:** field version 36 canonical paths: root
  `presence_of_breeding_sites`; `breedingsources` detail count,
  `breeding_habitats_count`, `Larval_stage_presence`, `lsm_type`,
  `larval_sample_collected`, `indoor_lsm_yesno`, `temphos_ml`, and
  `growth_regulator_grams`.
- **Grain/key:** one breeding-source detail event, rolled up by production
  submission/workday/team/target.
- **Calculation:** detail rows; sum of reported habitat count; positive,
  intervention-category, indoor, and sample-collected detail counts; native-
  unit quantity sums. Positivity denominator is details with a nonmissing
  larval-presence answer, not all submissions.
- **Time/aggregation:** workday/date from the owning root submission. Counts and
  quantities sum only from the detail grain; multiselect intervention values
  explode into a bridge before category counts.
- **Zero/correction/quality:** a root report with no breeding site and no detail
  is valid zero work output. Root/detail contradictions, negative quantities,
  and missing applicable fields are issues, not silent exclusions.
- **Lineage:** metric row -> detail event -> canonical values -> submission,
  assignment, team, and target.
- **Day 1 / alternatives / recommendation:** safe on Day 1. Keep detail-event
  count and reported habitat count as different measures because source
  evidence shows they are not interchangeable.

### M06 - Team pace and timeliness

- **Question and action:** What is each team’s observed daily throughput, and
  is its reporting reaching the system promptly enough for follow-up?
- **Source/version:** M03-M05 plus submission creation/modified timestamps and
  source date.
- **Grain/key:** field team + workday; submission UID for delay details.
- **Calculation:** distinct targets, submissions, detail rows, and reported
  habitats per team/workday; form-entry duration = finish minus start where both
  are trustworthy. Creation, selected source date, and workday remain visible
  operational context.
- **Time/aggregation:** show daily values and cumulative distinct targets.
  Delay is summarized by median/range, not summed.
- **Zero/correction/quality:** zero remains visible; missing/implausible dates
  suppress only the delay calculation and create a quality issue. Corrections
  retain the submission UID.
- **Lineage:** team/workday metric drills to submissions and targets.
- **Day 1 / alternatives / recommendation:** counts are safe on Day 1. Delay is
  safe as a diagnostic but should not become a performance label without an
  actual operational reporting cutoff.

### M07 - Supervisor reporting coverage and reported progress

- **Question and action:** Has every supervisor summarized every managed team,
  and what cumulative progress did the supervisor report?
- **Source/version:** supervision version 3 root workday/date and detail Team,
  covered, remaining, reported performance ratio, and management-output fields;
  current managed-team relationships for reachability context.
- **Grain/key:** selected team + workday; retain every detail event and identify
  the latest report deterministically when duplicates occur.
- **Calculation:** expected managed teams, selected teams reported, missing
  managed teams, latest reported covered/remaining/ratio, and derived
  `covered / (covered + remaining)` as a separate reconciliation value.
- **Time/aggregation:** never sum cumulative snapshots across workdays or
  duplicates. Across teams, sum covered and remaining first and derive a
  weighted ratio; do not average percentages.
- **Zero/correction/quality:** no supervision rows is a valid Day-1 zero state.
  unresolved/out-of-reach selected teams, duplicate snapshots, and material
  reported/derived differences are visible issues.
- **Lineage:** supervisor submission and detail event, selected team reference,
  and current managed-team relation.
- **Day 1 / alternatives / recommendation:** safe on Day 1 as
  supervisor-reported truth, kept separate from direct field truth. Do not use
  the reported ratio as an approved performance grade.

### M08 - Direct-field versus supervisor reconciliation

- **Question and action:** Where does the supervisor summary differ from direct
  field evidence so M&E can ask the team/supervisor to clarify?
- **Source/version:** M04-M05 and the latest M07 snapshot.
- **Grain/key:** selected field team + workday, with cumulative values compared
  only on matched denominator semantics.
- **Calculation:** supervisor-reported covered targets minus direct cumulative
  distinct planned targets; reported ratio versus derived field progress.
- **Time/aggregation:** compare like workdays and stable scope; never replace
  either source with the other.
- **Zero/correction/quality:** missing either side is `not_reported_on_side`, not
  zero discrepancy. Corrections recalculate while preserving both lineages.
- **Lineage:** both the supervisor detail event and all contributing field
  submission UIDs.
- **Day 1 / alternatives / recommendation:** build the interface on Day 1, but
  label discrepancies informational until the selected scope rule is encoded
  and real production values are reviewed at the Day-1 calibration checkpoint.

### M09 - Larvicide reported movement

- **Question and action:** What quantity did each supervisor report for each
  product/team/movement, and in which unit?
- **Source/version:** movement version 16 root workday and journal Team,
  larvicide, unit, movement type, opening, delivered, consumed, remaining,
  returned, and closing fields.
- **Grain/key:** one journal detail event; rollup key includes product UID, unit
  UID, movement type, supervisor, selected team, and workday.
- **Calculation:** sum only the quantity applicable to the row’s movement type,
  always retaining product and unit. Do not sum products or dimensions.
- **Time/aggregation:** workday sequence is explicit. Opening/closing are stock
  snapshots; delivered/consumed/returned are flows and are not summed together
  as one quantity.
- **Zero/correction/quality:** no rows is valid zero state. Missing product,
  unit, movement, selected team, or applicable quantity creates a visible issue.
- **Lineage:** movement detail event and all raw typed quantities.
- **Day 1 / alternatives / recommendation:** raw native-unit reporting is safe
  on Day 1. Standard same-dimension conversions can be added per product, but a
  reconciled inventory balance is not yet source-supported.

### M10 - Larvicide consistency and future inventory

- **Question and action:** Which reported rows need clarification, and can the
  sequence eventually support an inventory balance?
- **Source/version:** M09 plus ordered rows by selected team/product/unit/workday.
- **Grain/key:** detail-row checks and team/product/unit/workday sequence checks.
- **Calculation:** applicable-field check; nonnegative quantity check; journal
  candidate `remaining - (delivered - consumed)`; opening/closing continuity
  and return handling only after an inventory rule is selected.
- **Time/aggregation:** compare ordered snapshots/flows; never aggregate a
  diagnostic delta across unrelated rows.
- **Zero/correction/quality:** inconsistent rows remain in reported totals with
  warnings. Corrections update the diagnostic at the same lineage key.
- **Lineage:** every operand links to the detail event and submission.
- **Day 1 / alternatives / recommendation:** field-level consistency is safe.
  Land mature inventory/reconciliation after the first production sequence is
  observed and management confirms whether returned stock is already included
  in reported remaining/closing. The checkpoint is the first complete
  opening-to-closing sequence, not an indefinite deferral.

### M11 - Entomology observation and baseline

- **Question and action:** What indoor/outdoor surveillance was performed, and
  what baseline indicators are available for later comparison?
- **Source/version:** indoor v53 and outdoor v10 source dates, surveillance
  types, targets, teams, detail families, habitat/positivity fields, adult
  presence/count/species, larval density/species, and sample fields.
- **Grain/key:** submission for visits/buildings; habitat or adult-classification
  detail for observations; comparisons stratified by form, surveillance type,
  method/mode, target/station, and phase.
- **Calculation:** visits, observed targets, habitat details, reported habitats,
  habitats explored/positive, positive observations, samples, adult mosquitoes
  collected, and species counts. Positivity rates use only observations with an
  applicable answer.
- **Time/aggregation:** source date owns phase placement. Sum counts at their
  detail grain and derive rates from summed numerators/denominators.
- **Zero/correction/quality:** missing optional fields do not erase a visit;
  conditional-field inconsistencies and unresolved options become issues.
- **Lineage:** phase summary drills to submission, repeat event, canonical
  values, team, assignment, and target.
- **Day 1 / alternatives / recommendation:** safe once the July 12-13 rows are
  confirmed as baseline or testing. Show a phase label and do not call a raw
  before/after difference intervention impact.

### M12 - Data quality issue surface

- **Question and action:** Which rows could mislead an operational measure and
  who owns the source context needed to correct or explain them?
- **Source/version:** every observed/readiness surface and contract invariant.
- **Grain/key:** one issue code + affected lineage key.
- **Calculation:** issue counts by severity/status plus unresolved rows; no
  blended quality score.
- **Time/aggregation:** current issue state with first/last observed timestamps.
- **Zero/correction/quality:** zero issues is valid. Resolved corrections leave
  reproducible lineage in dated checkpoints rather than a hidden exclusion.
- **Lineage:** direct affected assignment/submission/event/value/reference IDs.
- **Day 1 / alternatives / recommendation:** safe and required on Day 1. Keep
  issues visible without blocking unaffected metrics.

## Optional Next Metrics With Owned Checkpoints

These additions are valuable but should not distort the Day-1 build:

| metric | why not a headline yet | evidence/decision checkpoint |
| --- | --- | --- |
| supervisor habitat, tire, and community-initiative totals | field names do not establish whether each value is daily output or a cumulative snapshot | inspect first production sequence and confirm semantics during end-of-Day-1 M&E review |
| normalized larvicide quantities | same-dimension conversions are standard, but actual product/unit combinations and correction behavior need production confirmation | first production journal rows, before saving the inventory chart |
| reconciled larvicide stock | previous data violates simple journal equations and uses separate movement rows | first complete opening/journal/returned/closing sequence plus management confirmation |
| entomology pre/post difference | no phase field or configured activity end exists | confirm baseline now; set a close/post boundary when campaign close is declared, then compare matched strata |
| reporting cutoff/late indicator | no operational submission deadline exists in source or brief | end-of-Day-1 M&E review supplies a useful cutoff if wanted |
| pace expectation or trajectory | source provides campaign scope and workday ordinal, not a daily quota | add only if management supplies an operational allocation/target; observed pace remains live meanwhile |

Each item has a named evidence event; none is deferred indefinitely and none
gates the Day-1 dashboard.

## Recorded Selections

The user accepted the evidence-backed recommendations on 2026-07-15:

1. **Production and entomology phase:** the July 12-13 entomology submissions
   are official pre-campaign baseline observations. The baseline is not a closed
   UID list: later-arriving official entomology records whose source date is
   before campaign start also join the baseline. March field rows are
   `training_test`; field, supervision, and movement rows created at or after
   the configured start are `production`. Later entomology remains
   `during_or_unclassified` until a declared campaign-close/post boundary
   exists.
2. **Progress denominator:** capture a named go-live snapshot of the 8,971
   planned field targets for the headline campaign progress denominator, while
   also exposing current live scope and scope additions/removals. This keeps a
   stable management measure without hiding operational changes.
3. **Daily expectation:** use observed daily pace and cumulative campaign
   progress. Do not divide the campaign target by six or create a daily
   performance threshold without a real operational allocation.
4. **Supervision:** show latest reported cumulative values and their reported
   ratio, derive a separate ratio from covered/remaining, and reconcile both
   against direct field truth without overwriting either source.
5. **Larvicide:** land raw movement totals by product/native unit plus standard
   same-dimension, product-specific normalized quantities (`limitor`: kg to
   gram; `temphos`: litre to ml) and quality diagnostics on Day 1. Do not
   publish a stock balance until a complete production sequence settles the
   return/closing rule.
6. **Entomology comparison:** use confirmed July 12-13 observations as the
   phase-explicit baseline. Compare post-campaign values only within matched
   form/surveillance-type/method/target strata after a campaign-close boundary
   is declared; describe the result as an observed difference, not causal
   impact.

The headline denominator is the stable go-live snapshot. Current live scope and
scope additions/removals remain separately visible so later assignment changes
do not rewrite historical headline progress and do not disappear from current
operations.
