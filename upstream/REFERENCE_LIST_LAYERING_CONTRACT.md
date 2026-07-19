# Reference List Layering Contract

Date: 2026-07-01

This contract defines the durable downstream strategy for master lists,
reference lists, target lists, rosters, profiles, administrative rollups, and
crosswalks.

It is intentionally model-first. Current `public`, `dims`, pivot, and work
schema tables are implementation inputs and evidence. They do not define the
architecture by accident.

## Decision

Use a conformed reference layer with explicit relationship and crosswalk
registries.

The chosen pattern is:

```text
source records
-> conformed identity registries
-> source identifier bridges
-> relationship/effectivity registries
-> domain profiles and target lists
-> observed rows and coverage
```

This is the default strategy for supply, ICCM, surveillance, and future
downstream work.

## Review Status

This contract is a durable strategy under active review. Domain stress-test
slices such as the routine supply authority slice are candidate tests used to
decide what can enter the durable path; they are not automatic `ref_core`
implementations.

There is no permanent evidence-only or superseded bucket for `supply_work`,
`iccm_work`, or similar work-schema surfaces. A work surface has only two valid
dispositions:

- `candidate`: it is a current candidate for the durable contract path.
- `removal_bound`: it is not a candidate and must not be used by new work.

Every `candidate` must also declare one surface lane:

- `reference_candidate`: identity, scope, bridge, relationship,
  source-authority, or exception input that may collapse into the
  upstream/reference layer.
- `observed_work_candidate`: observed participation or submitted-fact input
  sourced from active platform submissions/events/tall projections. It may join
  to reference candidates, but it must not define identity, planned scope,
  denominator membership, bridge, or relationship authority.
- `domain_projection_candidate`: a joined domain projection used to test a slice
  while keeping identity, planned scope, observed work, and authority columns
  separate. It is not a ledger, custody model, denominator, mart, or BI product.
- `downstream_contract_candidate`: a completeness, readiness, metric, mart, BI,
  or monitoring output candidate. It may consume accepted reference/observed
  surfaces, but it must not define upstream identity, scope, bridge, or
  relationship authority.

Completeness-related surfaces belong only in `downstream_contract_candidate`
unless they are split back into target-list membership or an
`observed_work_candidate`.

If a `removal_bound` surface is still required to build, validate, or explain a
candidate, the candidate has failed to produce a clean durable path. Stop and
fix the contract or the candidate shape before adding more surfaces.

Do not promote a stress-test work surface into the durable reference layer just
because it produced useful rows. Promote only the reusable parts that survive
review:

- the domain question being answered.
- the source authority and its grain.
- the required source filters, such as activity, template, assignment form, and
  team form permission.
- the identifier bridge rule.
- the relationship type and quality-state behavior.
- the failure policy for missing, stale, ambiguous, or conflicting evidence.

If a second domain slice, such as ICCM/TFC/CHV targeting or another routine
reporting activity, needs the same shape, extract the shared pattern. If it does
not, revise this contract instead of forcing the domain into the supply shape.

## Why This Is The Right Strategy

The platform mixes several real-world concepts into a small set of operational
tables:

- `org_unit` can mean administrative area, facility, catchment, village, CHV
  target, malaria unit, temporary campaign target, or another operational
  place.
- `team` is an operational persona or position, not necessarily a person.
- `assignment` expresses operational scope: a team/persona is assigned to an
  org unit for an activity.
- org-unit groups and group sets can be useful classification overlays, but
  they require active maintenance and are not consistently authoritative.
- observed submissions tell us who reported, not who was targeted.
- external/shared dimensions such as facility lists and district-code mappings
  can be better domain authorities than platform hierarchy for some use cases.

The stable model therefore cannot ask one source structure to answer every
question. It must separate identity, classification, relationship, target-list
membership, and observed participation.

## Agent Guardrails

Future work must not collapse operational platform roles into hard domain roles
from one-sided evidence. Before building a downstream list, profile, roster,
authority projection, or ledger-like join, state the exact question being
answered.

Candidate work must keep three questions separate even when one trial table
joins them for comparison:

- identity: what entity a source row refers to.
- planned scope: what target, responsibility, route, or eligibility was
  declared before observation.
- observed work: what was submitted or projected from submitted data.

Observed work is the fact/numerator side of the model. It means an accepted
projection of submitted platform records at event, submission, root-event,
detail-row, entity/activity/period, or similar fact grain. It can answer what
was reported, by which recorded platform actor/team, under which recorded
activity/template, and with which submitted values. It must not answer who was
expected to report, which targets belong to a denominator, which domain identity
is durable, or who owns source/custody responsibility unless a separate declared
relationship or target-list authority says so.

If a surface joins these questions, it is a convenience surface, not a new
source authority. It must name which input answers each question and preserve
enough source lineage to undo the join. Old pre-contract surfaces must be
classified as either `candidate` or `removal_bound`. They must not be kept as
standing reconciliation context for new durable work.

Common questions that must stay separate:

- what activity/template is in scope.
- which platform assignment target is eligible.
- which domain entity the target bridges to.
- which team-position/persona is responsible.
- which user currently occupies the team-position.
- which catchment, route, or target list a place belongs to.
- which source/custody/store issued stock or owns responsibility.
- which facts were observed through submissions/events.

Rules:

- Activity alone is not enough when forms are involved; include template and
  platform eligibility checks such as `assignment.forms` and
  `team.form_permissions` when they exist.
- Assignment target scope must resolve `public.assignment.org_unit_id` through
  `public.org_unit.id` before producing a platform org-unit entity key. Carry
  the raw assignment org-unit ID for lineage, but use resolved `org_unit.uid`
  for platform org-unit relationships, bridges, and target lists.
- `team` is a platform persona/position. It becomes a domain role only through
  a declared relationship or authority rule.
- `team_user` is occupancy/enrichment. It can support responsibility context,
  but it is not a global user-to-store shortcut.
- `org_unit_group` membership can be route, catchment, classification, or
  target-list evidence. It is not custody/source authority unless explicitly
  declared for that question.
- Target/catchment evidence must not fill missing source/custody authority by
  default.
- Observed submissions/events are participation/fact evidence, not denominator
  or target-list authority.
- Candidate warnings are not proof that a warning should become a durable role.
  They are prompts to declare a better source, bridge, override, or unresolved
  state.

## Battle-Tested Patterns Applied

This contract applies four common modeling patterns:

| pattern | how it applies here |
| --- | --- |
| Conformed dimensions | Shared facility, admin-area, CHV, team-position, and activity dimensions must mean the same thing across facts and domains. |
| Slowly changing dimensions | Profiles can change; facts must be able to join to the profile in effect at event time, current profile, or a named snapshot. |
| Factless fact / relationship fact tables | Target lists, eligibility, assignment scopes, CHV-to-catchment, facility-to-catchment, and TFC-to-CHV relationships are facts without measures. |
| Source bridge / crosswalk tables | Code systems and source identifiers are mapped explicitly with match method, authority, confidence, valid period, and quality status. |

External design anchors:

- Kimball conformed dimensions: define shared dimensions once with governance
  and reuse them across facts for consistent drill-across analysis.
- Kimball SCD guidance: changing dimension attributes need explicit history,
  current overlays, or overwrite policies.
- DHIS2 organisation-unit design: a single hierarchy needs careful design;
  groups/group sets can model classifications or alternative hierarchies, but
  aggregation requires complete and exclusive group membership where that
  semantics is intended.
- FHIR separation of concerns: Organization, Location, and PractitionerRole
  are distinct. Roles can be period-limited and tied to organizations and
  locations. This matches treating `team` as role/persona, `org_unit` as place
  or jurisdiction, and `assignment` as role-to-place operational scope.

## Source Layer Roles

| source class | examples | role in this contract |
| --- | --- | --- |
| Platform operational source | `public.project`, `activity`, `team`, `team_user`, `app_user`, `assignment`, `org_unit` | Source records for activity scope, operational personas, platform places, assignments, and occupancy. |
| Platform data source | `public.data_submission`, `events`, `tall_canonical` | Observed participation and submitted facts. Not target-list authority. |
| Platform classification overlays | `public.org_unit_group*`, `org_unit_geoms` | Optional classifications, curated groups, geometry evidence. Not globally authoritative unless declared for a specific list. |
| Shared/domain dimensions | `dims.dim_health_facilities`, `dims.district_codes_mapping`, `dims.hfs_catchments`, `dims.m_villages_locations`, `dims.dim_chv_list` | Conformed domain identities, geography mappings, facility/catchment/village/population context, historical continuity. |
| Domain work surfaces | `supply_work.*`, `iccm_work.*`, `analytics.*` | Candidate outputs only when explicitly declared. Otherwise removal-bound. They must not define upstream identity rules. |
| Pivots | `pivot.*` | Manual-refresh outputs. Not source authority for new durable work. Use only when explicitly declared as a current candidate input; otherwise removal-bound for the new path. |

## Layer Contract

### Layer 0: Source Records

Keep source rows with source keys and extraction metadata.

Rules:

- Do not hide source inconsistency at this layer.
- Preserve source identifiers exactly.
- Do not infer domain meaning from names, labels, or levels alone.
- Do not use observed submissions as target-list denominators.

### Layer 1: Conformed Identity Registries

Define stable entities independently from source table accidents.

Required registries:

| registry | entity grain | preferred business key |
| --- | --- | --- |
| activity registry | one platform activity/workflow/campaign | `public.activity.uid` |
| team-position registry | one operational persona/position/team | `public.team.uid` |
| app-user registry | one account/user | `public.app_user.uid` |
| platform org-unit registry | one platform org unit | `public.org_unit.uid` |
| admin-area registry | one administrative area/code entity | `dims.district_codes_mapping` and future curated admin sources |
| health-facility registry | one health facility | `dims.dim_health_facilities.hf_code` until a stronger national MFL key exists |
| CHV registry | one CHV identity where needed | activity-scoped `team.code` / legacy CHV code through explicit bridge |

Rules:

- Use source `uid` values as stable keys for platform entities.
- Use domain business keys from curated/shared dimensions for domain entities.
- Do not collapse two entities just because their codes match.
- Do not force every platform `org_unit` into one domain type.
- Names are labels, not keys.
- Platform codes are labels unless an explicit domain contract declares the
  code system, bridge, and versioning rule.

### Layer 2: Identifier Bridges

Map identifiers across systems explicitly.

Required bridge fields:

- `bridge_key`
- `entity_type`
- `bridged_entity_key`
- `source_system`
- `source_table`
- `source_identifier_type`
- `source_identifier_value`
- `match_method`
- `match_confidence`
- `valid_from`
- `valid_to`
- `current_flag`
- `source_authority`
- `quality_status`
- `notes`

Rules:

- Prefer platform UID matches over code matches for platform entities.
- Prefer deterministic declared-domain-code matches over name matches only when
  the code system is explicit.
- Name-only matches are never silent production matches.
- Ambiguous matches must remain unresolved or manually approved.
- A code bridge must include code system/domain, not only the code value.
- Bridges can be maintained manually, but maintenance should focus only on
  unresolved or ambiguous identifiers, not full-list recreation.

### Layer 3: Relationship And Effectivity Registries

Model planned scope, responsibility, geography, and service relationships as
first-class rows.

Required relationship fields:

- `relationship_key`
- `relationship_type`
- `left_entity_type`
- `left_entity_key`
- `right_entity_type`
- `right_entity_key`
- `activity_uid` when activity-scoped
- `source_authority`
- `source_table`
- `source_key`
- `valid_from`
- `valid_to`
- `current_flag`
- `relationship_status`
- `quality_status`
- `is_primary`
- `weight`
- `notes`

Core relationship types:

| relationship type | meaning |
| --- | --- |
| `assignment_scope` | activity/team-position assigned to platform org unit |
| `team_user_occupancy` | app user occupies or is attached to a team-position |
| `facility_platform_org_unit` | domain facility mapped to platform org unit |
| `admin_area_platform_org_unit` | domain admin area mapped to platform org unit |
| `facility_catchment` | facility serves catchment/village/settlement |
| `chv_catchment` | CHV/team-position assigned to catchment |
| `tfc_chv_target` | TFC/team-position or assignment targets CHV |
| `target_list_membership` | entity belongs to an explicit target list |
| `admin_membership` | place belongs to admin area, with primary/secondary/weight support |

Rules:

- Target lists are relationship rows, not dimension attributes.
- Many-to-many relationships are allowed and must be visible.
- Boundary cases are represented with multiple relationship rows plus
  `is_primary`, `weight`, and `quality_status` where applicable.
- Relationship source and quality are part of the contract, not debug metadata.

### Layer 4: Domain Profiles

Build profile dimensions from the registries and relationships.

Examples:

- health facility profile.
- CHV profile.
- TFC/team-position profile.
- admin-area profile.
- catchment/village profile.
- activity profile.

Rules:

- Profiles may expose current attributes, event-time attributes, and named
  snapshot attributes, but labels must make the time perspective explicit.
- A profile can combine multiple sources only through declared precedence.
- Stale or unmaintained classification sources must be exposed as stale,
  unverified, or source-only attributes.
- Domain profiles should not carry target-list membership as a single boolean
  unless the list name and source authority are included.

### Layer 5: Domain Target Lists

Target lists are generated from relationship registries.

Each target list must declare:

- `target_list_name`
- `target_entity_type`
- `target_entity_key`
- `source_authority`
- `source_table`
- `source_key`
- `activity_uid` when applicable
- active filters
- valid period
- build timestamp
- quality status

When a denominator must remain stable while source relationships can change,
the reference layer may persist an insert-once named membership snapshot. The
snapshot must declare its name, effective timestamp, capture timestamp, source
authority, source relationship key, and captured membership status. Routine
rebuilds must not replace its rows. A separate current target list must expose
later additions and removals; a snapshot must not hide current operational
scope or be reconstructed from observed numerator rows.

Default authority rules:

| target-list question | default authority |
| --- | --- |
| targeted by current activity assignment | non-deleted `public.assignment` rows through `assignment_scope` |
| explicitly curated platform list | declared `org_unit_group` / group-set membership, with freshness/maintenance status |
| health-facility domain list | `dims.dim_health_facilities` or future stronger MFL, bridged to platform org units as needed |
| district/governorate rollup | curated admin mapping first, platform parent traversal as evidence/backup |
| CHV durable admin district | legacy monthly CHV district where present, otherwise CHV-code prefix resolved to district; assignment/TFC target district stays scope evidence |
| CHV operational list | activity-scoped team-position registry, bridged to CHV code where needed |
| TFC target CHVs | TFC activity assignment scope plus explicit CHV bridge; not raw code equality alone |
| observed reporters | active submissions/events participation overlay, not target authority |

### Layer 6: Observed Facts And Coverage

Facts and coverage use the platform source contract:

```text
metadata dictionary + active tall/events projections + submission state
```

Rules:

- Facts join to target lists and profiles; they do not define them.
- Coverage denominator comes from target-list membership.
- Coverage numerator comes from observed participation.
- Facts must carry source identifiers needed to rejoin the relationship layer.
- Observed-work surfaces may carry event-time platform context such as
  submission, event, assignment, team, user, target org unit, and template, but
  those columns remain observed lineage/context unless a named reference-layer
  source authority promotes them for a specific relationship or target-list
  question.
- Authority-annotated projections are allowed when they keep observed-work,
  planned-scope, identity-bridge, and relationship-authority columns separate.
  They are not denominator, custody, ledger, or master-list surfaces by default.

## Surface Naming And Activity Onboarding

Durable future work must conform by layer, not by copying the first domain that
proved the idea. A new activity, template, campaign, workflow, or domain starts
from the same questions:

1. What is the domain question?
2. Which source authority answers identity, planned scope, observed work,
   relationship, product/unit, denominator, or downstream metric?
3. Which existing layer surface can carry the grain with activity/template/source
   columns?
4. Which new surface is truly needed because the layer grain is different?

## New Activity Modeling Checklist

Use this checklist before creating or changing a work-schema surface for a new
activity, template, campaign, workflow, or domain. If a step cannot be answered
from current evidence, park the candidate or write the open question before
building the next layer.

1. State the exact domain question.
2. Declare which layer owns the answer: observed extraction, reference
   relationship or target list, authority projection, product quantity
   projection, downstream candidate, or inventory/ledger.
3. Read source values through the platform contract: metadata, active
   `data_submission`, `events`, and `tall_canonical`. Use pivots only for
   comparison unless a contract explicitly selects them.
4. Decide whether activity/template/workflow differences are columns on an
   existing layer surface. Create a new table only when the layer grain is
   genuinely different.
5. Keep identity, planned scope, observed work, relationship/context,
   product/unit, denominator, and inventory/ledger questions separate. A
   convenience projection may join them only after each input authority is
   named.
6. Choose a name whose suffix matches the layer responsibility. Do not use
   `_input`, `_observed_overlay`, `_trial`, or `_mvp` unless the surface is
   explicitly temporary or parked.
7. Assign the work-schema disposition and lane before downstream use:
   `candidate` or `removal_bound`, plus one candidate lane.
8. Write the checks that prove grain, row conservation, unresolved/warning
   visibility, and dependency isolation from removal-bound objects.
9. Update SQL comments, DB comments, README/docs, and check scripts in the same
   pass. A surface is not closed if those artifacts tell different layer
   stories.

## Definition Of Done By Layer

| layer | done when | not done if |
| --- | --- | --- |
| observed extraction | Grain is source-faithful; active submission/event/tall lineage is preserved; activity/template/source-value context is carried as columns; duplicate and source-event/value coverage checks pass. | It owns planned scope, target-list membership, reference identity, product/base-unit meaning, ledger signs, completeness, or BI semantics. |
| reference relationship or target list | Source-authority declaration, source filters, bridge or relationship type, quality statuses, unresolved policy, and target-list grain are declared and checked. | It is derived from observed numerator rows, hides unresolved rows, or encodes one activity as a permanent table family when columns would carry the difference. |
| authority projection | It consumes observed rows and reviewed reference/context inputs, preserves both source row keys and authority keys/status, and proves row conservation. | It creates product/base-unit quantities, ledger balances, denominator rows, or new source identity rules. |
| product quantity projection | It consumes observed/projection rows plus a product/unit bridge, preserves raw source quantity beside base-unit quantity, and checks conversion coverage. | It extracts source rows itself as the durable pattern, promotes product identity into reference scope, or decides consumption/ledger semantics. |
| downstream candidate | It declares numerator, denominator, time/window policy, accepted input surfaces, and candidate/parked status; it cannot define upstream identity or reference authority. | It becomes an input to product, inventory, or reference work before a downstream contract accepts it. |
| inventory/ledger | A separate contract declares movement signs, stocktake selection, windows, reconciliation rules, and accepted input projections. | It defines source extraction, source identity, target lists, product bridges, or completeness semantics. |

Names are part of the contract. A name that hides the owning layer, overstates
semantic authority, or encodes one activity as though each future activity needs
its own table family is a modeling risk. Names must identify the layer
responsibility first and carry activity/template/workflow differences as columns
unless the business concept itself is activity-specific.

Preferred working schemas:

| schema | use |
| --- | --- |
| `ref_core` | shared source-authority declarations, registries, identifier bridges, relationships, and target lists |
| `<domain>_work` | current domain candidate observed/projection/downstream surfaces |

Product/category/unit bridges stay in the owning domain schema and folder until
a second, non-supply product/unit bridge proves a shared product surface is
justified.

Preferred durable suffixes:

| suffix | durable use | risk if misused |
| --- | --- | --- |
| `_observed_event` or `_observed_detail` | preferred future names for source-faithful observed event/detail rows from metadata, active submissions, `events`, and `tall_canonical` | if they join reference/product/ledger meaning, observed extraction becomes hidden authority |
| `_event_fact_canonical` | legacy or current exception only when `canonical` means platform canonical-projection lineage, not domain truth; future observed work should prefer `_observed_event` or `_observed_detail` | if copied broadly, future work may mistake source-faithful extraction for canonical business authority |
| `_observed_participation` | root-event, submission, or entity/period observed numerator rows that do not define target membership | if it carries denominator/scope authority, coverage becomes circular |
| `_authority_projection` | observed rows joined to declared reference/context authority while preserving both sides | if it carries product/base-unit or ledger math, authority and quantity collapse |
| `_product_quantity_projection` | observed quantity rows joined to the product bridge and base-unit calculation | if it extracts source rows itself as the durable pattern, product work owns observed extraction |
| `_bridge` | reviewed mapping between source values/identifiers and canonical product or reference identities | if it becomes a full generated list, manual maintenance expands beyond exceptions |
| `_target_list` or `target_list` | named denominator/planned membership from declared source authority | if built from observed reports, missing reports disappear |

Temporary or candidate suffixes:

| suffix | allowed use | required closure |
| --- | --- | --- |
| `_input` | generated reference candidate before promotion into reviewed relationships or bridges | collapse into `ref_core`/reference patterns or keep explicitly parked; do not treat as final fact |
| `_observed_overlay` | transitional observed layer that may include reference/context joins for proving a slice | split into observed-only participation/fact plus projection, or mark parked |
| `_mvp` | temporary downstream candidate only | rename/promote when accepted, or park/retire before the next layer consumes it |
| `_trial` | short-lived experiment | remove, archive, or mark removal-bound once the test is over |

Conformance is not cosmetic. A surface conforms only when these agree:

- table or view name.
- build SQL comments and column names.
- DB object comments.
- disposition lane.
- docs and README entry points.
- check scripts and downstream references.

If any of those still carry `_mvp`, trial, input, or overlay wording while the
surface is meant to be durable, the closure is incomplete. If a surface is
intentionally unfinished, the docs must say it is parked and what it must prove
before re-entry.

Reserved words must be used narrowly:

| word | allowed meaning | avoid when |
| --- | --- | --- |
| `canonical` | platform canonical-projection lineage or a source-faithful normalized row shape | the surface is only a domain candidate, projection, convenience join, or preferred interpretation |
| `authority` | a declared source-authority question or a projection that exposes which declared authority was joined | the surface is only evidence, a warning, or an unresolved candidate |
| `fact` | observed source-grain rows, not final business truth | the surface mixes source rows with target lists, product rules, or downstream calculations |
| `registry` | conformed identity/reference layer with stable keys and declared source authority | the object is a generated candidate input or profiling table |
| `master` | avoid unless a maintained master-data process exists | the source is a bridge, target list, candidate profile, or projection |

When a legacy or current accepted name contains one of these words, conformance
requires the SQL comments, DB comments, checks, and docs to state the limited
meaning. If the limited meaning cannot be made clear, rename the surface during
the conformance pass instead of carrying a misleading name forward.

## Authority Precedence

### Operational Scope

For "who was supposed to do/report/serve what for this activity", use
`assignment_scope` sourced from `public.assignment`.

Do not use org-unit groups, events, pivots, or submissions as the default
operational target-list authority.

### Facilities

For health-facility identity and facility attributes, use the conformed facility
registry from `dims.dim_health_facilities` until replaced by a stronger master
facility list.

Platform `org_unit` rows can represent facility-like targets, but they are not
the facility master by default. Bridge them to the facility registry.

### Administrative Areas

For domain district/governorate codes and cross-code-system mappings, use the
curated admin-area mapping layer, currently represented by
`dims.district_codes_mapping`.

Platform `org_unit.parent_id` traversal is operational hierarchy evidence. It
can validate, enrich, or fill gaps, but it should not silently override the
curated domain mapping.

Domain admin identity can have a more specific authority than platform
hierarchy. In the ICCM/CHV slice, legacy monthly CHV district and CHV-code
prefix validated as the candidate durable CHV admin-district authority, while
CHV assignment district and TFC target district remain scope/responsibility
evidence and warning context.

### Villages, Catchments, And Boundary Cases

Do not force every village or catchment into exactly one downstream district
when the real world is many-to-many or disputed.

Represent boundary cases as relationship rows:

- one primary relationship if an authoritative primary exists.
- optional secondary relationships.
- optional weights when proportional allocation is approved.
- unresolved status when no approved assignment exists.

### Teams, TFCs, CHVs, And Users

`team` is an operational position/persona. `app_user` is account occupancy.

TFC/CHV relationships must be modeled as role-to-target relationships. If the
current source encodes the relationship through assignment + codes + org units,
build an explicit bridge and expose the match method.

### Org-Unit Groups And Group Sets

Org-unit groups and group sets are optional maintained overlays.

They may be used as authority only when the target-list contract explicitly
declares:

- the group or group set name/code.
- expected exclusivity or non-exclusivity.
- freshness owner/process.
- last validated timestamp.
- failure policy when membership is stale or incomplete.

Without that declaration, groups are evidence and classification hints only.

## Minimal Maintenance Strategy

Minimal maintenance means maintaining only the rows that cannot be safely
derived, not trusting stale structures.

Maintain these small controlled artifacts:

- identifier bridges for unresolved or ambiguous facility/admin/CHV codes.
- relationship overrides for boundary villages, many-to-many catchments, or
  known assignment exceptions.
- freshness/validation metadata for curated target lists.
- source authority registry documenting which source answers which question.

Do not maintain these manually by default:

- full generated activity assignment lists.
- full generated observed participation lists.
- full copies of platform org units.
- full copies of public team/assignment tables.

This keeps quality high because every unresolved or ambiguous case is visible
and governed, while routine rows flow automatically from source authorities.

## Required Quality States

Every bridge and relationship surface must use explicit quality states:

| status | meaning |
| --- | --- |
| `valid` | deterministic or approved mapping, safe for downstream use |
| `valid_with_warning` | usable but carries a known caveat |
| `ambiguous` | multiple plausible mappings; not safe without rule or approval |
| `unresolved` | no mapping found |
| `stale_source` | source is known or suspected stale |
| `excluded` | intentionally excluded by contract |
| `manual_override` | curated exception; requires provenance |

Facts should not drop unresolved or ambiguous relationships silently. They
should carry them into QA/coverage outputs or route them to exception tables.

## Canonical Surfaces To Build

Recommended schema:

```text
ref_core
```

Use a separate schema instead of extending `dims`. The `dims` schema contains
source/shared dimension inputs; `ref_core` is the governed contract layer built
from those inputs plus platform sources and curated bridge/relationship
exceptions.

Use views first. Materialize only when performance or reproducibility requires
it.

Current candidate implementation checkpoint:

- [REF_CORE_MINIMAL_SPINE.md](/home/hamza/datarun_analytics/upstream/REF_CORE_MINIMAL_SPINE.md)

| surface | grain | purpose |
| --- | --- | --- |
| `ref_core.source_authority_registry` | one row per domain question/source authority | Documents which source can answer which list/profile question. |
| `ref_core.activity` | one activity | Conformed activity/workflow/campaign dimension. |
| `ref_core.team_position` | one platform team | Operational persona/position registry. |
| `ref_core.team_user_occupancy` | one team-user row | Current account occupancy/enrichment. |
| `ref_core.platform_org_unit` | one platform org unit | Raw platform place/jurisdiction/target registry without over-typing. |
| `ref_core.platform_org_unit_point` | one platform org unit with an accepted point location | Reusable WGS84 point companion for organization units; domain activities join it by platform org-unit identity instead of copying coordinate sources. |
| `ref_core.platform_org_unit_boundary_part` | one platform org unit and polygon component | Reusable WGS84 administrative-boundary components; multipart boundaries remain complete and display geometry is kept separate from activity metrics. |
| `ref_core.admin_area` | one admin area/code entity | Conformed district/governorate/code-system mapping. |
| `ref_core.health_facility` | one health facility | Conformed facility profile. |
| `ref_core.identifier_bridge` | one source identifier mapping | Facility/admin/CHV/platform crosswalks. |
| `ref_core.relationship` | one relationship row | Assignment scope, facility/catchment, CHV/catchment, TFC/CHV, admin membership, target membership. |
| `ref_core.target_list` | one target membership row | Named denominator lists for domains. |
| `ref_core.observed_participation` | one observed entity/activity/period or event relationship | Reporting/participation numerator layer. |

## Domain Examples

### Supply Health Facilities

Question:

```text
Which health facilities are targeted by routine supply?
```

Model:

```text
public.assignment for supply activities
-> assignment_scope relationship
-> platform org-unit target
-> identifier_bridge to health_facility
-> target_list membership
```

Do not answer this from:

- submitted stocktake/receipt rows.
- stale pivot rows.
- `health_facilities` group alone.
- `org_unit.level = 4` alone.

### CHVs Targeted By TFCs

Question:

```text
Which CHVs are targeted by TFC support?
```

Model:

```text
TFC activity assignments
-> assignment_scope relationship
-> target platform org-unit
-> CHV identifier bridge
-> tfc_chv_target relationship
```

The bridge must state whether it used exact UID, activity-scoped team code,
normalized CHV code, manual mapping, or another method.

### District Rollups

Question:

```text
Which district should this facility, CHV, village, catchment, or event roll up to?
```

Model:

```text
curated admin_area mapping
plus platform parent traversal as validation/evidence
plus relationship exceptions for boundary cases
```

If a village spans two districts, represent that explicitly instead of forcing a
single parent-derived district into every analytical use.

For CHV admin identity specifically, do not silently use catchment assignment
district or TFC target district as the CHV's durable admin district when the
CHV domain contract declares legacy/code-prefix admin authority.

## Implementation Order

1. Create `source_authority_registry`.
2. Create core registry views: activity, team_position, platform_org_unit,
   admin_area, health_facility.
3. Build optional geospatial companions from accepted shared coordinate and
   boundary sources when a reviewed consumer requires them. Keep their refresh
   separate from activity observation refreshes.
4. Create identifier bridges for facility, admin-area, CHV, and platform
   org-unit mappings.
5. Create relationship registry views for assignment scope and team occupancy.
6. Add curated relationship override tables for only the unresolved or
   ambiguous cases.
7. Create target-list views for supply and ICCM from the relationship registry.
8. Rebuild existing domain rosters/facts to consume target lists and profiles.

## Questions for Hamza

None for this pass.
