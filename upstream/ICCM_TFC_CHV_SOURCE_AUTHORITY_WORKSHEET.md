# ICCM TFC CHV Source Authority Worksheet

Date: 2026-07-02

Status: second-slice stress-test worksheet under
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

This document applies the generic reference-layer mechanism to the ICCM
CHV/TFC/admin situation. It is evidence for the reusable DataRun
identity/scope/relationship strategy, not a final `ref_core` design.

## Slice Boundary

Focus first on the current CHV and TFC routine reporting lanes:

```text
chvsreports: CHV as actor/team-position, assigned to work-area catchments
chvs_monthly_reports_tfc: TFC/coordinator as actor/team-position, assigned to CHV targets
```

Do not collapse supervision, legacy monthly continuity, direct CHV observed
work, TFC support reports, CHV catchments, and admin districts into one
authority decision.

## Domain Semantics

- CHV identity is a domain identity represented operationally as a `public.team`
  when the CHV submits work.
- A CHV may also appear as a `public.org_unit` when it is the target or subject
  of another role's work, such as TFC support.
- TFC is a district/coordinator responsibility relationship. It is not the
  universal CHV admin identity.
- Not every CHV must have current TFC assignment evidence.
- Every CHV should have a domain district/admin context, even if a current
  work-area catchment assignment points to a boundary or neighboring district.
- CHV assignment catchments represent working/service areas where CHVs test and
  treat cases. They are not automatically the CHV's durable administrative
  home.
- Legacy `iccm.chv_malaria_data` is CHV/month historical reporting continuity
  by CHV code and district. It does not encode TFC, but it is useful identity
  and admin-continuity evidence.
- Legacy monthly district plus CHV-code district prefix is the candidate durable
  CHV admin-district authority. Current assignment district is catchment/work
  area evidence and can warn, but should not silently override the admin
  district.
- New platform-only CHVs can become durable identities later. Their unique CHV
  code prefix is candidate admin-district evidence until a curated CHV registry
  exists.
- A TFC target org unit can be target-only. Do not infer a current CHV
  actor/team-position identity from a TFC target org unit unless a bridge is
  declared.
- `public.team_managed_teams` can become an explicit responsibility authority
  if maintained, but current profiling found no relevant CHV/TFC rows.

## Current Evidence Snapshot

Profile:

- [../iccm/26_profile_iccm_tfc_chv_reference_slice.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/26_profile_iccm_tfc_chv_reference_slice.sql)
- [../iccm/provenance/task10_tfc_chv_reference_slice_profile_2026-07-02.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task10_tfc_chv_reference_slice_profile_2026-07-02.md)

Generated candidate inputs:

- [../iccm/27_build_iccm_chv_scope_input.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/27_build_iccm_chv_scope_input.sql)
- [../iccm/29_build_iccm_tfc_chv_authority_input.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/29_build_iccm_tfc_chv_authority_input.sql)
- [../iccm/33_build_iccm_chv_admin_district_input.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/33_build_iccm_chv_admin_district_input.sql)
- [../iccm/35_build_iccm_observed_work_overlay.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/35_build_iccm_observed_work_overlay.sql)

Key counts:

| evidence | result |
| --- | ---: |
| enabled CHV teams | 2,048 |
| active CHV catchment assignments | 2,666 |
| CHV teams with active assignment | 2,019 |
| CHV teams without active assignment | 29 |
| active CHV catchments | 2,403 |
| active TFC assignment targets | 1,699 |
| TFC target rows bridged to CHV teams | 1,680 |
| TFC target rows unresolved by CHV team code | 19 |
| TFC target rows with warning | 15 |
| `team_managed_teams` rows touching CHV/TFC activities | 0 |
| legacy CHV codes | 2,450 |
| legacy CHV codes overlapping current CHV teams | 1,827 |
| legacy CHV codes with multiple legacy district codes | 0 |
| legacy CHV codes where district matches code prefix | 2,450 |
| current CHV teams not in legacy | 221 |
| CHV admin-district input rows | 2,689 |
| CHV admin-district input rows valid | 2,643 |
| CHV admin-district input rows valid with warning | 46 |
| CHV admin-district input rows unresolved or ambiguous | 0 |
| observed-work overlay rows | 7,204 |
| observed direct CHV rows | 5,902 |
| observed TFC monthly support rows | 1,302 |
| active CHV submissions without active root event | 11 |

## Fillable Source-Authority Declarations

| domain question | candidate authority | current candidate decision | quality state | next fill |
| --- | --- | --- | --- | --- |
| What is the current CHV team-position identity? | enabled `public.team` rows for `chvsreports` | use as current platform CHV actor identity | `valid` unless disabled/duplicate/missing code appears | Later bridge to durable CHV registry if needed. |
| What is the CHV work-area/catchment scope? | non-deleted `public.assignment` rows for `chvsreports` | use as current work-area scope | `valid` / `valid_with_warning` / `unresolved_no_active_assignment` | Keep boundary/multi-district rows visible; do not force into one admin district. |
| What is the CHV durable admin district? | legacy monthly district for legacy-overlap CHVs; CHV code prefix for platform-only CHVs; curated list later if needed | generated admin input built | `valid` / `valid_with_warning` | Keep assignment and TFC target district as scope/responsibility evidence and mismatch warnings. |
| Which CHV does a TFC target org unit refer to? | normalized TFC target `org_unit.code` to CHV `team.code`; target-only rows stay unbridged | use as explicit candidate bridge | `valid`, `valid_with_warning`, `unresolved` | Keep 19 unresolved target-only for now; 18 are planned/new durable identities later, and `171927` remains target-only. |
| Which TFC/coordinator is responsible for a CHV now? | non-deleted `public.assignment` rows for `chvs_monthly_reports_tfc`, after form/team eligibility | use as current TFC responsibility evidence only | `valid`, `valid_with_warning`, `unresolved` | Do not infer TFC responsibility for CHVs missing current TFC assignment evidence. |
| Is `team_managed_teams` an authority for TFC responsibility? | `public.team_managed_teams` | not usable now; no relevant rows | no evidence | Can become authority only if maintained and declared. |
| What was reported historically before per-patient CHV submissions? | `iccm.chv_malaria_data` | historical continuity evidence by CHV/month/code/district | evidence only | Later continuity surface; not a TFC relationship authority. |
| What was observed in current submissions? | active `public.events` / `public.tall_canonical` with `data_submission` state | generated observed overlay built | `valid` / `valid_with_warning`; projection gaps visible | Direct CHV work joins only through current CHV actor identity; TFC target context stays separate. |

## Minimal Relationship Shapes

### CHV Work-Area Catchment

```text
relationship_type: chv_catchment
left_entity_type: chv_team_position
left_entity_key: public.team.uid
right_entity_type: platform_org_unit
right_entity_key: public.org_unit.uid
activity_uid: ukOZze4TzAU
source_authority: public.assignment
quality_status: valid / valid_with_warning / unresolved
```

### TFC Target CHV

```text
relationship_type: tfc_chv_target
left_entity_type: tfc_team_position
left_entity_key: public.team.uid
right_entity_type: chv_team_position
right_entity_key: bridged public.team.uid
activity_uid: XOfojOXGhhn
source_authority: public.assignment
bridge_method: strip one leading 9 from target org_unit.code and match chv team.code
quality_status: valid / valid_with_warning / unresolved
```

### CHV Admin District

```text
relationship_type: chv_admin_district
left_entity_type: chv_code_identity_candidate
left_entity_key: CHV code from legacy/current team/TFC target evidence
right_entity_type: admin_area
right_entity_key: candidate district code / level-3 platform district org unit
source_authority: legacy monthly district if present, otherwise CHV-code prefix
quality_status: valid / valid_with_warning
```

Candidate authorities for `chv_admin_district`:

- legacy `iccm.chv_malaria_data.district_code` where the CHV code exists in
  legacy.
- CHV code prefix for current platform-only CHVs and planned/new CHV target
  identities.
- curated external CHV admin list only if the legacy/code-prefix rule proves
  insufficient.
- platform assignment district as scope evidence and warning context, not silent
  override.

## Working Pass Order

1. Keep CHV identity, CHV catchment/work-area scope, TFC responsibility, admin
   district, and observed work separate.
2. Build generated CHV scope input from `public.team` and active
   `public.assignment`.
3. Build generated TFC target input from active TFC assignments and explicit
   normalized-code bridge.
4. Built the candidate CHV admin-district input from legacy/code-prefix evidence
   and kept assignment/TFC target mismatches as warnings.
5. Add the smallest manual exception layer only for unresolved or approved
   overrides.
6. Built observed overlay from active `events` / `tall_canonical`, not pivots;
   direct CHV observed work joins only through current CHV actor identity.
7. Compare this second slice to the supply stress test and update
   `REFERENCE_LIST_LAYERING_CONTRACT.md` only where both slices prove reusable
   patterns.

## Current Reconciliation Note

The checked `iccm_observed_work_overlay` joins CHV scope, TFC authority, and
CHV admin-district candidates into the observed overlay. That is useful
stress-test evidence, but it is not the durable observed-extraction contract.

Before downstream ICCM analytics or stock/product work, reconcile observed
extraction, reference candidates, and projection boundaries under
[LAYER_SURFACE_RECONCILIATION_2026-07-03.md](/home/hamza/datarun_analytics/upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md).

## Questions for Hamza

None for this pass.
