# Supply Custody Source Authority Worksheet

Date: 2026-07-01
Last updated: 2026-07-02

Status: fillable worksheet under
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

This document applies the generic reference-layer mechanism to the routine
malaria-unit-to-health-facility supply situation. It records the routine
stress-test evidence that was promoted into the current target-list,
relationship, authority projection, and product-quantity pattern.

## How This Worksheet Should Be Used

This worksheet is evidence for a reusable DataRun authority/list/scope pattern,
not a supply-only role model and not a final `ref_core` design. Future agents
should use it to learn which parts generalize, then test those parts against a
second slice such as ICCM/TFC/CHV targeting or another routine reporting
activity.

Do not use this worksheet to hard-code domain roles from one side of the
evidence.
In particular:

- form scope is activity + template + platform eligibility, not activity alone.
- assignment target is operational scope, not automatically a domain facility
  until bridged.
- team is an operational persona/position, not source custody by itself.
- team-user/user-group evidence can identify MU context only when it resolves
  to one declared MU authority.
- target HF route/group evidence must not fill missing source-MU authority.
- unresolved cases, such as team `1202`, must remain visible until platform
  membership or a manual exception resolves them.

Reusable parts should be extracted gradually into the reference strategy:

- input source roles and filters.
- output grains and keys.
- identifier bridge rules.
- relationship types.
- quality states and failure policies.

## Mechanism From The Reference Contract

The reference contract gives the mechanism, not the supply decision:

```text
source_authority_registry
-> identifier_bridge
-> relationship
-> target list / profile / ledger fact joins
```

Rules for this worksheet:

- `public.team` remains a platform operational persona/position used for access,
  assignment, submission, and template scope.
- `public.assignment` remains the platform scope record: activity/team-position
  assigned to an org unit.
- Domain meaning is declared through source authority and relationship rows.
- `org_unit_group`, `team_managed_teams`, `team.properties_map`, and external
  files are evidence or authorities only when a declaration below says so.
- No source is promoted to stock custody authority just because it exists.

## Routine Slice Boundary

Focus first on routine stock work:

```text
malariaunits_hfs / hf_receipt_902: routine MU -> HF dispatch
hf_msr / wh_stocktake_hf_901: routine HF stock snapshot
```

Do not collapse campaign, temporary custody, returns, and routine work into one
authority decision. Returns are later campaign-time/custody slices: HFs can
return corrupted stock, and campaign custody teams can return stock that was not
handed over to HFs. Those slices should get their own probes and authority
declarations later.

## Current Evidence Snapshot

Read-only profile against `datarun_meta` on 2026-07-01:

| evidence | result |
| --- | ---: |
| active `malariaunits_hfs` / `hf_receipt_902` submissions | 76 |
| active `malariaunits_hfs` / `hf_receipt_902` events | 258 |
| active `malariaunits_hfs` assignments | 2,476 |
| active `malariaunits_hfs` assignments eligible for `hf_receipt_902` through `assignment.forms` and `team.form_permissions` | 2,476 |
| active `malariaunits_hfs` assignment target org units | 1,105 |
| active `hf_msr` / `wh_stocktake_hf_901` submissions | 5,870 |
| active `hf_msr` / `wh_stocktake_hf_901` events | 41,246 |
| active `hf_msr` assignments | 1,512 |

Focused probe around routine and surrounding movement activities:

| activity | project | movement templates seen | active assignments | assignment teams | target org units |
| --- | --- | --- | ---: | ---: | ---: |
| `malariaunits_hfs` | null | `hf_receipt_902`, `health_facility_supply_301`, `disbursement_invoice_903`, `hf_return_904` | 2,476 | 22 | 1,105 |
| `hf_msr` | `hfs_reports` | `wh_stocktake_hf_901`, `wh_stocktake_901` | 1,512 | 1,505 | 1,512 |
| `amdd202601` | `AMDD` | campaign receipt, stocktake, return, team receipt/return, invoice, transfer | 1,357 | 108 | 1,350 |
| `warehouse_movement` | null | warehouse stocktake, invoice, receipt, return | 204 | 25 | 66 |

Candidate mapping inputs:

| source | observed evidence | initial reading |
| --- | --- | --- |
| `dims.dim_malaria_unit_assigned_ous` | materialized view; 29,474 unique org units, 11 malaria-unit groups, covers 1,098 of 1,105 routine receipt target org units | Strong destination route/group evidence. Not automatically source-store identity. Freshness must be validated before authority. |
| `dims.dim_malaria_unit_user_group` | table; 33 users, latest source modification `2025-10-31`, Airbyte extraction `2025-12-06`; routine receipt teams have 22 team-user rows, 21 match a malaria-unit user group across 11 groups | Strong team-user-to-MU evidence. Candidate source for routine submitting persona's MU context if approved or merged into a validated authority surface. |
| `public.assignment.forms` + `public.team.form_permissions` | all 2,476 current `malariaunits_hfs` assignments are eligible for `hf_receipt_902`; team `1202` also has `ADD_SUBMISSIONS` for `hf_receipt_902` | Required form-scope guard. Activity alone is not enough to define a receipt slice. |
| `junction_relations.junction_team_user` | MU user-group rows join to 288 `team_user` rows across 280 teams and 22 activities; routine receipt has 22 team-user rows, 21 matched to MU groups | Required bridge from platform team-position to MU user-group evidence. Must be activity-scoped. |
| `public.team.properties_map` | 0 of 22 routine receipt teams currently populated | Not usable for routine receipt now; can remain a future authority type. |
| `public.team_managed_teams` | 0 rows touching the 22 routine receipt teams | Not usable for routine receipt now; can remain a future custody/supervision authority type. |

Candidate source behavior by movement activity:

| activity | teams with MU user-group evidence | target OUs covered by `dim_malaria_unit_assigned_ous` | initial interpretation |
| --- | ---: | ---: | --- |
| `malariaunits_hfs` | 21 of 22 teams | 1,098 of 1,105 target OUs | Best routine stress-test slice for trying MU context + route validation. |
| `hf_msr` | 2 of 1,506 teams | 1,033 of 1,512 target OUs | HF stocktake should not use MU team-user evidence as routine authority. |
| `amdd202601` | 32 of 108 teams | 792 of 1,350 target OUs | Campaign slice; do not inherit routine rules blindly. |
| `warehouse_movement` | 10 of 25 teams | 2 of 66 target OUs | Separate warehouse/custody slice. |

Additional source probe:

| source check | result |
| --- | --- |
| MU `public.org_unit_group` rows with `properties_map` | 11 |
| MU org-unit groups resolving to `public.org_unit` | 11 of 11, all level 4 |
| `public.org_unit_group_members` vs `dims.dim_malaria_unit_assigned_ous` | 29,474 matched rows, 0 public-only, 0 dim-only |
| `public.user_group_users` vs `dims.dim_malaria_unit_user_group` | 33 matched rows, 0 public-only, 0 dim-only |
| MU user groups matched to MU org-unit groups | 11 of 11 |

Therefore, the current routine path uses the fresher public source path for
`ref_core.relationship` source-MU context:

```text
public.team
-> public.team.form_permissions allows hf_receipt_902 ADD_SUBMISSIONS
-> public.assignment.forms includes hf_receipt_902
-> junction_relations.junction_team_user
-> public.app_user
-> public.user_group_users
-> public.user_group
-> matched public.org_unit_group
-> public.org_unit_group.properties_map.ou_uid
-> public.org_unit as the MU org-unit key
```

The `dims` tables remain useful comparison/evidence tables. They are not the
primary generation source for the current routine authority path.

Sample routine receipt team-user matches:

| team code | user group code | user group name |
| --- | --- | --- |
| `1102`, `1103` | `ug_mu_alqafr_staff` | Al-Qafr Malaria Unit staff |
| `1302`, `1303` | `ug_mu_bani_qais_staff` | Tur Bani Qais Malaria Unit staff |
| `1702`, `1703` | `ug_mu_bajil_staff` | Bajil Malaria unit staff |
| `1802`, `1803` | `ug_mu_hodiedah_staff` | Al-Hodeidah City Malaria Unit staff |
| `1902`, `1903` | `ug_mu_zabid_staff` | Zabid Malaria Unit staff |

Overall `team_user` overlap:

| overlap check | result |
| --- | ---: |
| `dim_malaria_unit_user_group` rows | 289 |
| distinct MU users | 33 |
| MU users matching `public.app_user.uid` | 33 |
| MU users linked through `junction_relations.junction_team_user` | 32 |
| matched platform teams | 280 |
| matched activities | 22 |
| routine receipt teams with one team-user row | 22 |
| routine receipt teams whose user matches an MU group | 21 |
| routine receipt teams with user but no MU group match | 1 |

Because the same MU users appear in many teams and activities, `team_user`
evidence must always be scoped to the relevant `activity_uid` and team-position.
It should not be used as a global user-to-store shortcut.

Sample assigned-target OU evidence:

| routine receipt team code | target assignments | mapped MU route groups |
| --- | ---: | ---: |
| `1102`, `1103` | 139 each | 1 each |
| `1402`, `1403` | 157 each | 4 each |
| `1802`, `1803` | 153 each | 4 each |
| `2102`, `2103` | 89 each | 1 each |

The assigned-target OU evidence can span multiple malaria-unit groups for one
submitting team-position. Therefore it should begin as target-HF to MU
route/group evidence, not as source-store authority, unless a later declaration
explicitly approves that interpretation. In active supply docs, do not call this
a catchment relation; catchment is reserved for village/population work unless
a source explicitly uses the term.

For this routine work, the better target is a validated authority surface that can merge
candidate evidence with manual decisions. The first pass can preserve raw
public-source evidence, comparison evidence from `dims`, platform
assignment/team-user links, and exception rows without pretending that any one
candidate source is already the final authority.

## Fillable Source-Authority Declarations

Use this table as the iterative decision register. Each row should eventually
become one or more `source_authority_registry`, `identifier_bridge`, and
`relationship` rules.

| domain question | candidate authority | current decision | quality state | next fill |
| --- | --- | --- | --- | --- |
| Which HF/store is the destination of routine MU dispatch? | `ref_core.target_list` from `public.assignment.org_unit_id` for `malariaunits_hfs`, after `assignment.forms` and `team.form_permissions` allow `hf_receipt_902`, bridged to health facility | Use as current destination target-list authority | `valid` / `valid_with_warning` / `unresolved` | Route missing dim HFs through the generated HF bridge gate; patch dims or approve `target_hf_bridge` only after review. |
| Which MU context does the routine submitting team-position represent? | `ref_core.relationship` with `relationship_type = 'team_position_source_mu_context'`, built from `team_user -> app_user -> user_group_users -> user_group` and bridged to MU org unit through `org_unit_group.properties_map` | Use as current source-MU context authority only when the team-position resolves to one MU group | `valid` / `ambiguous` / `unresolved` | Keep missing or ambiguous team-position context visible; only a reviewed exception may supply source MU. |
| Which MU route/group is a target HF in? | `ref_core.relationship` with `relationship_type = 'target_org_unit_mu_route_group_context'`, built from `public.org_unit_group_members` through MU `org_unit_group.properties_map` | Use as route/group evidence; cross-MU rows stay `valid_with_warning` | `valid` / `valid_with_warning` / `unresolved` | Keep route warnings visible and add manual exceptions only when needed. |
| Which source stock location/store issued routine `hf_receipt_902` stock? | current routine source-MU context from `ref_core.relationship`, with manual exceptions only after review | Current source-location candidate is the team-position MU context; route/group remains separate warning evidence | `valid` / `valid_with_warning` / `unresolved` | Do not infer source MU from target route/group alone. |
| Which HF stock location reports `hf_msr` stocktake? | `public.assignment.org_unit_id` for `hf_msr`, bridged to health facility | Use as initial snapshot-location authority | `valid_with_warning` until HF bridge is checked | Fill HF bridge rule and assignment lifecycle policy. |
| Is stocktake `consumed_quantity` trusted as consumption? | `wh_stocktake_hf_901` detail field | Provenance only for now | `valid_with_warning` | Later consumption surface should use cases/treatments as authority. |

## Minimal Relationship Shapes

These are target shapes, not final SQL.

### Routine Dispatch Destination

```text
relationship_type: supply_dispatch_destination
left_entity_type: platform_assignment
left_entity_key: public.assignment.uid
right_entity_type: health_facility
right_entity_key: bridged HF key
activity_uid: OKP7MWeEEZe
source_authority: public.assignment
quality_status: valid_with_warning
```

### Regular Submitting Persona To MU Context

```text
relationship_type: team_position_source_mu_context
left_entity_type: team_position
left_entity_key: public.team.uid
right_entity_type: platform_org_unit
right_entity_key: MU org_unit.uid from approved user-group/org-unit-group bridge
activity_uid: OKP7MWeEEZe
template_uid: z0xxGWenaov
source_authority: supply_routine_receipt_source_mu_context
quality_status: valid / ambiguous / unresolved
```

Candidate authorities for `right_entity_key`:

- `junction_relations.junction_team_user` -> `public.app_user.uid` ->
  `public.user_group_users` -> `public.user_group`, scoped to the
  activity/team.
- `public.user_group` -> matched `public.org_unit_group` ->
  `org_unit_group.properties_map.ou_uid` as the MU org-unit key.
- external curated team/store map.
- `team.properties_map` if later populated and declared.
- `public.team_managed_teams` if later validated for custody/supervision in a
  specific activity.

Current implementation note:

```text
Do not output this as final authority directly from one source.
Current implementation:
- `ref_core.relationship`: `team_position_source_mu_context`.
- `ref_core.relationship`: `target_org_unit_mu_route_group_context`.
- manual exceptions only for reviewed overrides.
Do not reintroduce a combined generated authority input.
```

### Regular MU To HF Route

```text
relationship_type: target_org_unit_mu_route_group_context
left_entity_type: platform_org_unit
left_entity_key: receipt target org_unit.uid
right_entity_type: platform_org_unit
right_entity_key: MU org_unit.uid from MU org-unit group properties_map
activity_uid: OKP7MWeEEZe
template_uid: z0xxGWenaov
source_authority: supply_routine_receipt_target_mu_route_group
quality_status: valid per membership row; consumer derives same_mu,
  cross_mu_route, no_target_mu_route_group, or ambiguous_target_mu_route_group
```

### HF Stocktake Snapshot Location

```text
relationship_type: stock_snapshot_location
left_entity_type: platform_assignment
left_entity_key: public.assignment.uid
right_entity_type: health_facility
right_entity_key: bridged HF key
activity_uid: c1bnCUk9Ywi
source_authority: public.assignment
quality_status: valid_with_warning
```

## Working Pass Order

1. Keep the routine slice separate from campaign, returns, warehouse, and other
   custody/activity slices.
2. Build evidence rows for routine `malariaunits_hfs` from team-user MU group
   evidence and target-HF MU route/group evidence.
3. Prepare a small manual exception/merge layer for stale, missing, or
   conflicting evidence.
4. Bridge routine receipt assignment target org units to canonical HFs.
5. Compare the team-user MU context against assigned-target OU route groups
   as route validation, not as silent source-store identity.
6. Promote only reviewed rows to the validated routine authority surface; keep
   ambiguous rows visible.

## Original Ordered Routine Tasks

These tasks are kept as provenance for the promoted routine path. Each task
kept only fields needed for identity, review, joining, and the next decision.

### Task 1: Routine Scope Spine

Purpose:

- Lock the routine slice to `malariaunits_hfs` / `hf_receipt_902` and `hf_msr`
  / `wh_stocktake_hf_901`.
- Keep campaign, warehouse, returns, temporary custody, and older forms out of
  the first authority pass.

Minimal output:

```text
activity_uid
activity_code
template_uid
template_code
routine_slice_role
active_assignment_count
form_eligible_assignment_count
active_submission_count
```

Done when:

- Routine source scope is reproducible from `public.activity`,
  `public.data_template`, `public.assignment.forms`,
  `public.team.form_permissions`, and active submissions.
- Surrounding movement activities are listed as excluded/later slices, not
  silently ignored.

### Task 2: Routine Assignment Target Evidence

Purpose:

- Build the HF destination evidence from routine assignment targets.
- Check how far assignment target org units bridge to malaria-unit assigned OUs
  and to canonical health facilities.

Minimal output grain:

```text
one active routine assignment target
```

Minimal fields:

```text
activity_uid
assignment_uid
team_uid
target_org_unit_uid
target_org_unit_code
target_org_unit_name
target_hf_key
target_hf_match_status
assigned_ou_mu_group_code
assigned_ou_mu_match_status
```

Done when:

- The 1,105 active `malariaunits_hfs` target org units are classified as HF
  matched, unresolved, or not-HF.
- `dim_malaria_unit_assigned_ous` coverage is visible without treating it as
  source-store authority.

### Task 3: Routine Team MU Evidence

Purpose:

- Build evidence for which MU context each routine submitting team-position
  appears to represent.
- Use `junction_relations.junction_team_user` explicitly as the bridge from platform team-position
  to `public.user_group_users`, `public.user_group`, and MU
  `public.org_unit_group` metadata.

Minimal output grain:

```text
one routine team-position
```

Minimal fields:

```text
activity_uid
team_uid
team_code
app_user_uid
app_user_login
mu_user_group_code
mu_user_group_name
mu_user_group_match_status
```

Done when:

- The 22 routine receipt team-positions are classified as MU matched,
  unmatched, or ambiguous.
- Team `1202` is isolated as receipt-eligible but missing MU user-group
  evidence.
- No non-routine activity team-user matches are promoted into routine authority.

### Task 4: Manual Exception And Merge Layer

Purpose:

- Provide the smallest place for Hamza-reviewed corrections and source
  decisions.
- Avoid editing generated evidence rows.

Minimal output grain:

```text
one manual decision about a routine team, target, or route
```

Minimal fields:

```text
decision_scope
source_entity_type
source_entity_key
approved_entity_type
approved_entity_key
decision_status
review_note
```

Allowed `decision_scope` values for the manual exception layer:

```text
team_mu_context
target_hf_bridge
route_mu_hf
exclude_from_routine
```

Done when:

- Missing or conflicting routine rows can be resolved without changing source
  evidence.
- Manual rows are few and reviewable.

### Task 5: Validated Routine Authority Surface

Purpose:

- Merge generated evidence and manual exceptions into the routine authority
  projection used by later inventory/ledger work.

Minimal output grain:

```text
one routine assignment target route
```

Minimal fields:

```text
activity_uid
assignment_uid
team_uid
mu_context_key
target_hf_key
authority_status
authority_source
```

Allowed `authority_status` values:

```text
valid
valid_with_warning
unresolved
excluded
```

Done when:

- Routine MU context and HF target are present or explicitly unresolved for
  every active `malariaunits_hfs` assignment.
- The surface is narrow enough for authority projection joins and manual
  review.

### Task 6: Routine Stock Movement Authority Projection

Purpose:

- Project routine dispatch and stocktake detail rows with validated authority
  context to learn whether the authority shape works without claiming a final
  inventory ledger.

Minimal output:

```text
movement_type
event_id
assignment_uid
team_uid
mu_context_key
target_hf_key
business_date
business_month
authority_status
```

Product/category identity and base-unit quantity are added by the product
bridge/projection path, not by this authority projection.

Done when:

- Regular receipt rows can show source MU context and destination HF where
  resolved.
- HF stocktake rows can show target HF where resolved.
- Missing authority remains visible but does not create wide audit columns.

## Column Discipline

Main routine surfaces should not carry full source payloads, every platform label,
or every QA flag. Keep only fields needed to:

- identify the source row.
- join to the next layer.
- show the human-readable value needed for review.
- explain whether the row is usable, unresolved, warning, or excluded.

Heavy audit belongs in separate profiling notes or later audit tables. If a
field is only useful for one debugging question, keep it in a probe result or
exception note instead of the main routine surface.

## Questions for Hamza

None for the current routine pass. Team `1202` remains unresolved until the platform
user-group membership is corrected or a manual source-MU exception is approved.
