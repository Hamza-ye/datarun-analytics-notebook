# LSM July 2026 Activity Operational Topology Profile

Date: 2026-07-15

Status: Step 0 source/configuration standing. This is not a domain fact model,
target denominator, inventory contract, metric, or BI specification.

## Scope And Source Standing

This profile covers only:

```text
project_uid  = LHE9ACwYBAH
activity_uid = GipTtuKF85W
activity_code = lsm_20260124
```

It was run against the local `datarun_meta` clone at database timestamp
`2026-07-14 22:34:18 UTC`. The user identified that clone as approximately two
hours old and unchanged locally. No remote freshness comparison was performed.

The project and activity are enabled. DataRun records activity start
`2026-07-15 21:00:00`; `end_date` and `planned_duration_days` are null. The
operational owner states that work starts on July 15 and will settle between
six and nine days. Campaign-day analytics must therefore use the submitted
work-day ordinal and must not hardcode either six or nine as a permanent limit.

## Operational Picture

```text
LSM project
└── July 2026 activity
    ├── 87 field teams
    │   └── 8,971 active level-5 location assignments
    │       └── field LSM form
    └── 10 supervisor teams
        ├── manage all 87 field teams (each field team has one supervisor)
        ├── 10 level-2 governorate assignments
        │   ├── supervisor daily-summary form
        │   └── larvicide movement form
        └── 54 level-5 entomology-location assignments
            ├── outdoor entomology form
            └── indoor entomology form
```

There are 9,035 active assignments and 55 deleted assignments. Active
assignment UIDs and `(team, target, forms)` grains are unique, and every active target resolves from `assignment.org_unit_id` to `org_unit.id` and then to an org-unit UID.

An assignment deletion can remove a target org unit from one field team before it is assigned to another. The deleted rows establish that removed scope exists; they do not establish the effective reassignment timeline. Treat active assignments as current planned scope, while preserving the assignment, team, and target org-unit lineage recorded on submissions.

## Activity/Template Eligibility

| operational actor | template UID | template code | current version | active assignment-form rows | teams | targets | structural purpose |
| --- | --- | --- | ---: | ---: | ---: | ---: | --- |
| field | `Eelt7ZePvz0` | `lsm` | 36 | 8,971 | 87 | 8,971 | village/location LSM work with repeating breeding-source detail |
| supervisor | `QIMwgBqVsqW` | `lsm_supervision` | 3 | 10 | 10 | 2 governorates | repeating team-level supervision summary |
| supervisor | `gGyX1CVnOaw` | `lsm_larvicide_movement` | 16 | 10 | 10 | 2 governorates | repeating team-selected larvicide journal |
| supervisor | `Ls9TW9eSlYH` | `outdoor_ent_surveillance_102` | 10 | 54 | 10 | 54 locations | outdoor entomology observations |
| supervisor | `ONIaOpzoYAe` | `indoor_ent_surveillance_101` | 53 | 54 | 10 | 54 locations | indoor entomology observations |

Every assignment-form row has matching team `ADD_SUBMISSIONS` permission. All
five templates are enabled and appear as valid eligible rows in
`ref_core.activity_template_scope`. LSM has no declared rows in
`ref_core.activity_semantic_role` or
`ref_core.activity_template_semantic_role`; none are required for Step 0.

The shared `workdays` option set currently exposes ordinals 1 through 6. This
is current configuration, not a duration contract. If operations extends the
campaign, added options through day 9 should flow through metadata and option
UID resolution without downstream SQL changes.

## Teams, Occupancy, And Reachability

- The activity contains 97 teams: 87 field and 10 supervisor teams.
- All teams are enabled.
- There are 132 team-user occupancy rows across 110 users. Multiple occupants
  and users occupying multiple teams remain occupancy facts; teams are not
  collapsed by user.
- The 10 supervisors manage between 4 and 13 field teams each.
- There are 87 unique supervisor-to-field-team links, and every field team is
  managed by exactly one supervisor.
- Both supervisor forms containing a `Team` canonical field can therefore use
  managed-team reachability as the planned selection universe. An observed
  selected Team UID remains separate evidence.
- No activity, assignment, or team `properties_map`, allocated-resource, or
  default-party-set workaround is present.

## Target Context

Five supervisors are assigned to Hajjah and five to Al Hudaydah at level 2.
The 54 entomology locations are all also field-team targets and are all within
the field-team scope managed by the same supervisor.

Administrative geography and operational responsibility are separate. A
supervisor or field team may validly cover locations across district or
governorate boundaries, including border villages. Supervisor `1705` managing field team `170501026`, whose 136 target locations resolve under Amran, is one such operational assignment rather than an administrative error.

Preserve target governorate and district from the target org-unit hierarchy, and preserve supervisor and field team from the operational relationships.
Later management reporting may group by any of those four axes; one must not be substituted for another.

## Template Structure Relevant To Extraction

- `lsm` contains one `breedingsources` repeat with 16 repeat children. Preserve
  each breeding-source instance and its intervention/larvicide quantities.
- `lsm_supervision` contains one `details` repeat with a Team reference and 12
  other detail fields. Preserve selected team UID separately from the
  submitting supervisor team.
- `lsm_larvicide_movement` contains one `journal` repeat with a Team reference,
  larvicide and unit options, movement type, opening, delivered, consumed,
  remaining, returned, and closing values. These are raw submitted measures;
  movement signs, balance equations, and inventory authority are not Step 0
  semantics.
- `outdoor_ent_surveillance_102` contains one habitat repeat.
- `indoor_ent_surveillance_101` contains habitat and adult-classification
  repeats.
- Canonical metadata exposes `visitdate` or `ExecutionDate` on four templates
  and the work-day ordinal on the field, supervision, and movement templates.
  The owner-stated work-day ordinal should drive campaign-day grouping; source
  date fields remain preserved until their exact operational use is settled.

The two entomology templates are structurally indoor and outdoor forms. Their
shared surveillance-type options are `Routine`, `FixedStations`, `Emergency`,
and `EntomologicalStudy`; metadata does not directly encode `pre_campaign` or
`post_campaign`. Pre/post interpretation must remain unresolved until the owner
identifies its source rule.

## Observed Participation Overlay

The current activity contains 43 active, non-deleted submissions, all created
before the recorded activity start:

| template | active submissions | observed version standing | created range |
| --- | ---: | --- | --- |
| `lsm` | 6 | five on version 34, one on current version 36 | 2026-03-02 to 2026-03-30 |
| `indoor_ent_surveillance_101` | 25 | current version 53 | 2026-07-12 to 2026-07-14 |
| `outdoor_ent_surveillance_102` | 12 | current version 10 | 2026-07-12 to 2026-07-13 |
| `lsm_supervision` | 0 | no observation yet | — |
| `lsm_larvicide_movement` | 0 | no observation yet | — |

The owner identifies these rows as training/test data rather than current
campaign production. They are active source rows and have no distinguishing
submission status, so production analytics needs an explicit owner-approved
exclusion rule; it must not guess from transformation timestamps.

All 43 observations currently match an active assignment, assignment team,
target org unit, assigned form, and `ADD_SUBMISSIONS` permission. Canonical
projection integrity is clean: 94 events (43 roots and 51 detail events), 976
tall values, 94 tall instances, no events without tall values, and no duplicate
`submission + canonical element + instance` value keys.

Historical project data remains isolated by activity UID: the disabled 2025
Al Hudaydah and Hajjah activities contain 6,241 and 2,913 active submissions
respectively. They must not enter the July 2026 extraction through project,
template code, or name selection.

## Candidate Semantic Evidence

| meaning | evidence/status | next-layer treatment |
| --- | --- | --- |
| 87 field personas perform location work | `platform_fact` from teams, assignments, and form eligibility | preserve team and assignment lineage |
| 10 supervisor personas manage all field teams | `platform_fact` from managed-team relations | preserve manager and managed-team UIDs separately |
| field form records breeding-source work | owner-stated purpose plus repeat metadata; `candidate_domain_interpretation` | source-faithful habitat-detail extraction |
| supervisor form records team-day summaries | owner-stated purpose plus Team/repeat metadata; `candidate_domain_interpretation` | do not infer facts from field reports |
| movement form records larvicide journal values | owner-stated purpose plus Team/product/unit/movement metadata; `candidate_domain_interpretation` | extract raw measures before inventory semantics |
| indoor/outdoor forms cover pre/post entomology | `requires_owner_confirmation` because pre/post is not encoded in current metadata | preserve form, date, type, and detail; defer pre/post classification |
| target administrative geography and operational supervisor/team responsibility may differ | `owner_confirmed`; cross-district and cross-governorate coverage is valid | preserve target governorate/district separately from supervisor/team |
| current 43 rows are training/test | owner-confirmed, but `unresolved_source_gap` for a durable machine rule | require explicit production exclusion/cutover rule |

## Step 0 Outcome And Next Boundary

The activity is mechanically ready for a clean observed extraction. Planned
scope, permissions, managed-team reachability, template structure, and
canonical projections are sufficient; no generic semantic-role framework or
new `ref_core` object is needed before starting.

The next bounded task should build a thin LSM observed layer that:

1. selects the activity by UID and templates by UID;
2. reads values from metadata + active submissions/events/tall canonical;
3. preserves submission, root/detail event, template version, canonical field,
   assignment, submitting team, target org unit, and selected-reference UIDs;
4. expands each repeat at its source instance grain;
5. resolves work-day and other options by option UID without hardcoding the
   current 1–6 list;
6. keeps field work, supervisor summaries, larvicide journal rows, and
   entomology details as clear interfaces rather than one mixed wide table; and
7. excludes training/test data only through an explicit approved rule.

Inventory equations, progress metrics, denominators, pre/post comparisons, and
BI remain later domain work.

## Verification Artifact

The replayable profile queries are in
[`activities/lsm/scripts/00_profile_lsm_2026_operational_topology.sql`](../activities/lsm/scripts/00_profile_lsm_2026_operational_topology.sql).
