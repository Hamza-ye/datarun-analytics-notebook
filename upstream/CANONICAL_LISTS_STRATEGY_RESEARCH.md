# Canonical Lists Strategy Research

Date: 2026-07-01

Status: evidence-only research note. The model-first contract is
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

This is a strategy research note for reference lists, target lists, rosters,
profiles, and administrative rollups in the data collection platform. It is
not yet a binding contract. The goal is to choose a stable path before building
domain surfaces such as supply health-facility targets, TFC CHV targets, CHV
rosters, malaria-unit catchments, and administrative rollups.

The platform source contract remains:

```text
metadata dictionary + active tall/events projections + submission state
```

Reference-list work needs an adjacent contract because target lists and
profiles are not facts. They can exist even when no submission was made.

## External Patterns Considered

The stable pattern across mature data systems is to separate these concepts:

- entity registry: the thing that exists.
- relationship/scope registry: why the thing is in scope for a program,
  activity, role, geography, or period.
- observed participation: what actually submitted or occurred.
- classification/profile overlays: type, level, group membership, geometry,
  external identifiers, and other attributes.
- quality and provenance: which source asserted the relationship, when it was
  extracted, and whether it is clean enough for the requested use.

Useful parallels:

- HL7 FHIR separates organization-like concepts from physical/service places
  and role allocations. `Organization` is a grouping with identifiers and
  hierarchy; `Location` is a physical or jurisdictional place; `PractitionerRole`
  is a person-role-organization-location allocation with active/period fields.
  Our `team` behaves closer to an operational role/persona than to a person.
- Master-data practice separates a source of record from registry,
  consolidation, coexistence, and observed-use patterns. In this platform,
  `public` is the synced source of record, but analytics still needs stable
  registry views because downstream surfaces need consistent keys, role names,
  target-list scope, quality flags, and bridge logic.

References:

- https://hl7.org/fhir/R4/organization.html
- https://hl7.org/fhir/R4/location.html
- https://hl7.org/fhir/R4/practitionerrole.html

## Local Evidence Snapshot

Profile script:

- [02_profile_reference_list_contracts.sql](/home/hamza/datarun_analytics/upstream/02_profile_reference_list_contracts.sql)

Existing domain evidence used:

- [task0_source_profile_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_legacy_json_path/task0_source_profile_2026-06-29.md)
  shows supply routine lanes resolving through `activity`, `team`,
  `assignment`, and `org_unit`.
- [task3_regular_assignment_roster_2026-06-29.md](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_assignment_roster_retired/task3_regular_assignment_roster_2026-06-29.md)
  shows supply target context built at assignment grain.
- [CHV_CONTEXT.md](/home/hamza/datarun_analytics/activities/iccm/provenance/CHV_CONTEXT.md)
  documents that CHV teams, TFC target org units, catchments, and support lanes
  have different role semantics.
- [task3_chv_assignment_roster_2026-06-29.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task3_chv_assignment_roster_2026-06-29.md)
  shows why configured teams without submissions must be represented separately
  from submitted-work facts.

Current public table inventory:

| table | rows | distinct UID/key | notes |
| --- | ---: | ---: | --- |
| `public.project` | 15 | 15 | project/program anchor |
| `public.activity` | 61 | 61 | workflow/activity/campaign scope |
| `public.team` | 6,695 | 6,695 | operational persona/position/actor slot |
| `junction_relations.junction_team_user` | 6,859 | 6,859 team-user pairs | team occupancy/enrichment |
| `public.app_user` | 6,104 | 6,104 | person/account record |
| `public.assignment` | 209,753 | 209,753 | activity/team/org-unit scope rows |
| `public.org_unit` | 117,375 | 117,375 | geography, facilities, catchments, CHV targets, operational places |

Relationship integrity:

| check | issue count |
| --- | ---: |
| activity missing project | 0 |
| team missing activity | 0 |
| assignment missing activity | 0 |
| assignment missing team | 0 |
| assignment missing org unit | 22 |
| org unit missing parent for non-root | 0 |
| team_user missing team | 0 |
| team_user missing user | 0 |

Org-unit hierarchy profile:

| level | org units | notes |
| ---: | ---: | --- |
| 1 | 1 | root |
| 2 | 28 | governorate-like / region-like |
| 3 | 334 | district-like |
| 4 | 9,552 | facilities, CHV target org units, malaria units, campaign targets |
| 5 | 105,828 | catchments/villages/local units |
| null | 1,632 | path and parent exist, but level is missing |

Identifier behavior:

| key | duplicate groups | rows in duplicate groups | contract implication |
| --- | ---: | ---: | --- |
| `org_unit.code` | 0 | 0 | usable as a bridge/display key, but UID remains primary |
| `org_unit.name` | 3,661 | 11,626 | never use name as identity |
| `team.code` globally | 280 | 1,084 | not globally unique |
| `team.code` per activity | 0 | 0 | usable only with activity scope |
| `assignment.code` globally | 1 | 208,249 | not an identity key |
| `assignment.code` per activity | 37 | 208,248 | not an identity key |

Lifecycle/state behavior:

- `activity.disabled`: 47 disabled, 14 not disabled.
- `team.disabled`: 1 disabled, 6,694 not disabled.
- `assignment.deleted`: 30 deleted, 209,703 not deleted.
- `assignment.status = 'IN_PROGRESS'`: 20 rows.
- `assignment.deleted_at`: currently not populated on deleted assignment rows.
- `app_user.activated`: 6,101 activated, 3 not activated.

Org-unit group evidence:

| group or group set | members / role |
| --- | --- |
| `health_facilities` group | 1,256 level-4 org units |
| `districts` group | 313 level-3 org units |
| `governorates` group | 23 level-2 org units |
| `chvs` group | 105 level-4 org units |
| `malaria_units` group | 9 level-4 org units |
| `malaria_units` / `malaria_units_catchment` group sets | 29,474 memberships each |
| `ou_types_hierarchy` group set | 1,706 org units classified across 7 groups |
| `malaria_supply_hierarchy_gs` group set | 33 memberships |

Geometries:

- `public.org_unit_geoms` currently has 52,882 point geometries for 52,882
  org units.

## Critical Findings

### Targeted Is Not Observed

For target lists, active assignment scope is more complete than observed
submissions.

| activity | active assignments | active assignment org units | observed active-submission org units |
| --- | ---: | ---: | ---: |
| `hf_msr` | 1,512 | 1,512 | 1,274 |
| `malariaunits_hfs` | 2,476 | 1,105 | 365 |
| `chvsreports` | 2,666 | 2,403 | 247 |
| `chvs_monthly_reports_tfc` | 1,699 | 1,699 | 334 |
| `amdd202601` | 1,357 | 1,350 | 1,331 |

Therefore:

- Use assignments for planned/targeted lists.
- Use submissions/events for observed participation and reporting coverage.
- Do not infer target lists from `events`, `tall_canonical`, pivots, or
  submission presence.

### Groups Are Classifications, Not The Universal Target Source

Org-unit groups are important but not sufficient as the generic target-list
source:

- `health_facilities` gives a useful facility classification.
- `districts` and `governorates` give useful admin classifications.
- campaign groups can represent specific target lists.
- supply and CHV operational target lists are mostly represented by
  assignments, not by one universal group.

The strategy should allow a domain target list to be sourced from either:

- assignment scope, when the list is operational/planned by activity.
- org-unit group membership, when the list is explicitly curated as a group.
- a bridge to an external registry, when an authoritative external master list
  exists.

The source must be declared per list.

### Team Is An Operational Persona

`team` should not be treated as a person.

Contract semantics:

- `team.uid` is the stable actor/persona/position identifier.
- `team.activity_id` scopes the team to an activity.
- `team.code` is only unique within activity in this profile.
- `team_user` and `app_user` describe current or synced occupancy/enrichment.
- Multiple users per team and teams without users are valid source conditions
  that downstream surfaces must flag, not collapse.

This matches current domain evidence:

- `chvsreports`: 2,048 teams; 31 teams with multiple users; 1 team without a
  user.
- `hf_msr`: 1,506 teams; 22 teams with multiple users.
- `chvs_monthly_reports_tfc`: 71 teams; 4 teams with multiple users.

### Assignment Is The Operational Scope Link

`assignment` is the generic relationship table that binds:

```text
activity -> team/persona -> org_unit target/scope
```

It should be treated as a relationship/scope registry, not as a fact table and
not as a pure org-unit list.

Recommended assignment keys:

- row identity: `assignment.uid`
- scope key: `activity.uid || ':' || assignment.uid`
- actor: `team.uid`
- target/scope: `org_unit.uid`
- active flag: `COALESCE(assignment.deleted, false) = false`

Carry these state fields:

- `assignment.deleted`
- `assignment.deleted_at`
- `assignment.status`
- `assignment.start_day`
- `assignment.created_date`
- `assignment.last_modified_date`
- `activity.disabled`
- `team.disabled`

Do not use `assignment.code` as a key.

### Admin Level Is A Derived Contract, Not Just A Column

`org_unit.level` is useful, but not sufficient:

- levels 2 and 3 support governorate/district rollups.
- level 4 can mean facility, CHV target, malaria unit, campaign target, or
  another operational place.
- level 5 can mean catchment/village/local unit.
- 1,632 org units have null `level`.

Platform org-unit rollup surfaces should use parent/path traversal first, then
apply classification overlays from `org_unit_group` / `org_unit_groupset`, then
carry quality flags where level/type is missing or ambiguous.

Domain admin identity is a separate question. A domain contract may choose a
more durable admin authority than the current platform hierarchy. The ICCM
CHV/TFC slice, for example, validated legacy monthly CHV district plus CHV-code
prefix as the candidate CHV admin-district authority, while keeping assignment
district and TFC target district as scope/responsibility evidence only.

## Strategy Choices

### Choice A: Use Public Reference Tables Directly

Path:

```text
public.project/activity/team/assignment/org_unit -> domain surfaces
```

Good:

- closest to upstream source of record.
- simple to reason about.
- preserves current freshness from Airbyte.

Bad:

- every downstream agent must rediscover the same semantics.
- teams, org units, and assignments have overloaded meanings.
- target lists, profiles, admin rollups, and observed participation get mixed.
- quality flags and bridge logic become inconsistent across domains.

Use this as the source, not as the downstream interface.

### Choice B: Build A Generic Reference Layer Over Public Tables

Path:

```text
public reference tables -> platform_ref registry views -> domain surfaces
```

Good:

- gives agents one stable interface.
- separates entity registry, assignment scope, group classification, and
  observed participation.
- carries quality flags once.
- supports target lists that include non-reporting entities.
- keeps lineage back to public source rows.

Bad:

- requires one more maintained layer.
- still depends on domain contracts to decide which activity/group represents
  a target list.

Recommended as the main strategy.

### Choice C: Derive Lists From Submissions/Events

Path:

```text
data_submission/events/tall_canonical -> observed entity lists
```

Good:

- useful for participation, coverage, and evidence of actual reporting.
- aligns with fact extraction.

Bad:

- misses targets with no submissions.
- cannot distinguish "not targeted" from "targeted but silent."
- wrong source for completeness denominators.

Use only for observed participation overlays, not for master or target lists.

### Choice D: Use Org-Unit Groups As Master Lists

Path:

```text
org_unit_group/groupset memberships -> target/classification lists
```

Good:

- good for explicit curated classifications such as health facilities,
  districts, governorates, CHVs, malaria units, and campaign groups.
- supports multiple classifications over the same org unit.

Bad:

- not complete for all operational target lists.
- groups can mean class, geography, campaign target, or program grouping.
- needs source-specific semantics per group set.

Use as classification and curated-list overlays. Promote a group to target-list
authority only when the domain contract names it explicitly.

### Choice E: Build External Registry Bridges

Path:

```text
external registry/list -> bridge -> platform org_unit/team/assignment
```

Good:

- necessary for national health facility master lists, legacy CHV lists,
  geospatial catchment lists, or historical program lists.
- preserves multiple valid identities without forcing premature collapse.

Bad:

- requires matching rules, stewardship, and quality states.
- must avoid turning fuzzy matches into silent facts.

Use when the authoritative source is outside the platform or when historical
continuity requires crosswalks.

## Recommended Stable Layer

Create a generic upstream reference layer before the next domain-specific
contract. Suggested schema name:

```text
platform_ref
```

Suggested surfaces:

| surface | grain | source | purpose |
| --- | --- | --- | --- |
| `platform_ref.activity_registry` | one row per activity | `public.activity` + `public.project` | activity/workflow/program/campaign scope |
| `platform_ref.team_position_registry` | one row per team | `public.team` + activity | operational persona/position/actor slot |
| `platform_ref.team_user_occupancy` | one row per team-user | `junction_relations.junction_team_user` + `public.app_user` | current user/account occupancy and flags |
| `platform_ref.org_unit_registry` | one row per org unit | `public.org_unit` | place/jurisdiction/facility/catchment/target registry |
| `platform_ref.org_unit_hierarchy` | one row per org unit plus ancestors | `public.org_unit` parent/path | admin and geography rollups |
| `platform_ref.org_unit_classification` | one row per org-unit group membership | `org_unit_group*` | type, group, curated list, program/campaign list overlays |
| `platform_ref.org_unit_geometry` | one row per org-unit geometry | `public.org_unit_geoms` | geospatial profile |
| `platform_ref.assignment_scope_registry` | one row per assignment | `public.assignment` + activity/team/org_unit | planned/targeted operational scope |
| `platform_ref.observed_participation` | one row per observed activity/team/org-unit/assignment period or event grain | `data_submission` / `events` | who actually submitted or appeared |
| `platform_ref.entity_resolution_bridge` | one row per source identifier mapping | platform + external/legacy sources | explicit crosswalks and confidence |

This layer should be mostly views first. Materialize only when performance or
snapshot repeatability requires it.

## Default Contract Rules To Promote Later

1. Use `uid` as primary identity for `project`, `activity`, `team`,
   `assignment`, `org_unit`, and `app_user`.
2. Use `org_unit.code` as a bridge/display key, not as the primary key.
3. Use `team.code` only with `activity_uid` scope.
4. Do not use `assignment.code` as identity.
5. Treat `team` as an operational persona/position/actor slot.
6. Treat `app_user` as account/person occupancy or enrichment, not as the
   generic actor grain.
7. Treat `assignment` as activity/team/org-unit operational scope.
8. For current target lists, use non-deleted assignment rows unless a domain
   contract names an org-unit group or external bridge as the authority.
9. For historical target lists, carry disabled/deleted/status fields and let the
   domain contract decide the time window.
10. Treat org-unit groups and group sets as classification/curated-list
    overlays.
11. Treat submissions/events/tall rows as observed participation, not as the
    source of target lists.
12. Derive platform org-unit admin rollups through hierarchy traversal and
    carry quality flags for missing level/type/classification. Do not use that
    as a universal domain-admin rule when a domain contract declares a stronger
    admin authority, such as legacy CHV district/code-prefix evidence.
13. Every profile/target list must declare `source_authority`, `source_table`,
    `source_key`, active filters, and extraction timestamp.

## Example Source Decisions

| question | recommended source | reason |
| --- | --- | --- |
| health facilities available in platform | `org_unit_registry` + `org_unit_classification` group `health_facilities` | classification list exists and is curated |
| health facilities targeted by routine supply stocktake | active `assignment_scope_registry` for `hf_msr` | target list includes non-reporting HFs |
| health facilities targeted by routine supply receipt | active `assignment_scope_registry` for `malariaunits_hfs` | assignment binds malaria-unit teams to HF org units |
| CHVs configured for CHV-submitted work | `team_position_registry` for `chvsreports`, enriched by assignment scope | CHV is modeled as team/persona |
| CHV catchments for CHV-submitted work | active `assignment_scope_registry` for `chvsreports` | assignments bind CHV teams to level-5 catchments |
| CHVs targeted by TFC monthly support | active `assignment_scope_registry` for `chvs_monthly_reports_tfc` | target CHVs are modeled as org units in that lane |
| TFC target CHV to CHV team bridge | explicit `entity_resolution_bridge` by normalized code, with confidence/status | target org_unit and CHV team are different platform entities |
| platform governorate/district rollups | `org_unit_hierarchy` plus `org_unit_classification` | level alone is incomplete |
| CHV durable admin district | legacy monthly CHV district where present, otherwise CHV-code prefix resolved to district | assignment/TFC target district is scope evidence, not admin truth |
| reporting coverage | `observed_participation` from active submissions/events | observed reporting is not the denominator source |

## Proposed Build Order

1. Formalize this strategy into a reference-list contract.
2. Build read-only validation checks for the contract.
3. Build `platform_ref` views for registries and relationships.
4. Validate supply and ICCM target-list examples against the generic layer.
5. Move existing domain-specific roster logic to consume `platform_ref`.
6. Only then build supply-specific canonical lists and facts.

## Questions for Hamza

1. For current target lists, should `activity.disabled = true` always exclude an
   activity, or should disabled activities remain valid when a domain contract
   explicitly asks for historical/campaign scope?
2. Should `assignment.status = 'IN_PROGRESS'` be considered active when
   `assignment.deleted = false`, or should those rows be excluded from current
   target lists by default?
