# AMDD Campaign Source Authority Worksheet

Date: 2026-07-09

Status: problem definition and source-authority worksheet under
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

Read-only profile:
[07_profile_amdd_campaign_source_authority.sql](/home/hamza/datarun_analytics/scripts/upstream/07_profile_amdd_campaign_source_authority.sql).

Reference candidate-shape profile:
[08_profile_amdd_reference_candidate_shapes.sql](/home/hamza/datarun_analytics/scripts/upstream/08_profile_amdd_reference_candidate_shapes.sql).

This document is the AMDD reference-first handoff. It replaces the need to
infer AMDD holder/custody meaning from downstream supply projections. Existing
AMDD supply tables and provenance notes remain evidence only until a specific
AMDD source-authority question is accepted.

## Purpose

Define the AMDD campaign problem space in the same durable reference-layer
pattern used for routing, routine supply, and ICCM:

```text
source records
-> conformed platform identities
-> explicit source-authority questions
-> candidate relationships / target lists / profiles
-> observed rows that validate or consume those references
-> product, inventory, closeout, and reconciliation only after that
```

AMDD must not start from observed stock rows and then infer a reference model.
The first AMDD task is to profile and declare operational scope, target-holder
scope, store-point context, selectable-team access, and observed-work boundaries
separately.

This worksheet does not define product units, stock movement signs, inventory
balances, closeout policy, routine adjustment, BI, or generic campaign rules.

## DataRun Semantics To Preserve

DataRun is a general operational data-collection platform. It does not know the
domain meaning of AMDD, routine supply, CHV work, or store custody. It records
who can collect which form, against which assigned org unit, and which source
values were submitted.

Use these source meanings:

| source concept | platform meaning | AMDD modeling rule |
| --- | --- | --- |
| `activity` | operational workflow/campaign | source selector and activity context, not domain semantics by itself |
| `data_template` | form shape available in an activity | template-specific source lane; UID is the selector, code/name are labels |
| `assignment.forms` | templates assignable for work against an org unit | planned form scope; required before target-holder or store-point claims |
| `team.form_permissions` | templates the team can submit | access/sync eligibility; required with `assignment.forms` |
| `assignment.org_unit_id` | internal FK to the assigned/targeted platform org unit | resolve through `public.org_unit.id` to `org_unit.uid`; then classify role |
| `org_unit_group` / `org_unit_group_members` | curated platform group membership | optional classification or target-list evidence only; groups require active maintenance and may be stale unless a target-list contract declares owner/freshness/failure policy |
| `team` | operational persona/role, usually occupied by one user | not a domain role without a declared relationship |
| `team_managed_teams` | selectable/sync access from one team to other teams | in AMDD, evidence that a store-point team can select managed distribution teams in Team fields |
| `team_user` | user occupancy of operational team/persona | enrichment/responsibility evidence only; do not collapse multiple team roles into one domain role because they share a user |
| `data_submission.org_unit_uid` | observed submitted org unit | observed context; validates planned assignment target when aligned |
| `tall_canonical` Team field | selected team value in an observed form | observed selected-team/counterparty evidence; does not create planned scope |
| `assignment.properties_map.wh_org_unit_uid` / `team.properties_map.wh_org_unit_uid` | AMDD workaround to point at already-defined org units when natural platform relations were insufficient | corroborating or supplemental context only when declared for the question |

Internal DB `id` values are for referential integrity. Analytics and domain
business keys must use external platform UIDs such as `org_unit.uid`,
`team.uid`, `assignment.uid`, and `data_template.uid`.

## AMDD Domain Vocabulary

Use these words narrowly:

| term | meaning in this worksheet |
| --- | --- |
| `campaign_target_holder` | AMDD target that can receive or hold MIDS during the campaign. It may be a health facility org unit or a CHV org unit. |
| `store_point` | temporary campaign distribution/store work point represented by a platform org unit. It may look like an MU, HF, admin/location, temporary building, synthetic store point, or another platform org unit. A store point can exist as context even when no team role manages it. |
| `store_point_team` | team/persona assigned to a store-point org unit and allowed to submit store-point templates. This is optional/corroborating for store-point context, not required for every synthetic store point. |
| `distribution_team` | team/persona managed/selectable by a store-point team and assigned to campaign target-holder org units for delivery/receipt/stocktake work. |
| `selected Team` | observed Team field value. In AMDD `wh_team_*`, it is evidence of the managed team selected by the submitting store-point team. |
| `holder role` | role/status assigned by the AMDD reference pass after evaluating template, assignment target, group context, team role, and workaround evidence. It is not implied by org-unit type alone. |

AMDD CHVs can appear both as teams and as org units. The same CHV code may
bridge those two platform identities, but that bridge must be declared when a
slice needs it. In AMDD, CHV org units can be target holders receiving MIDS,
similar to targeted health-facility org units.

## Current Evidence Standing

The read-only profile ran against `datarun_meta` on 2026-07-09.

AMDD activity:

```text
project_uid: n6fHFcVEpvR
project_code: AMDD
activity_uid: JD0PHjVL1r5
activity_code: amdd202601
planned_start_date: 2026-01-09
planned_end_date: 2026-01-15
```

The planned campaign window is now an upstream convention for planned AMDD
mass-campaign activities: `activity.start_date` and `activity.end_date` must be
non-null and represent the planned AMDD activity window. They are
reference metadata for timing classification, QA, and late/exception review.
They do not exclude observed rows, select stocktake snapshots, or define stock
truth by themselves.

AMDD source `tx_date` values are day-grain. Compare planned activity windows at
date grain and treat `activity.end_date` as inclusive for planned-day status.
For example, `2026-01-15 00:00:00` includes source rows dated `2026-01-15`.

Current source profile shows only `amdd202601` in the AMDD supply project has
active submitted AMDD medicine data in this mirror. Older AMDD-project
activities (`HFMSR`, `AMDDNov2024`, and `amdd2024warehouse`) have assignments
but no active submissions/events in the mirror and must not be included in the
current AMDD inventory slice by accident.

Template dictionary:

| template | role candidate | Team field | repeat field | category/quantity | UOM | entry type |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `hf_receipt_902` | campaign target receipt | 0 | 1 | yes | yes | 0 |
| `hf_return_904` | damaged/expired removal | 0 | 1 | yes | yes | 0 |
| `wh_stocktake_901` | campaign stocktake snapshot | 0 | 1 | yes | yes | 1 |
| `wh_team_receipt_902` | store-team issue/receipt | 1 | 1 | yes | yes | 0 |
| `wh_team_returns_904` | store-team return | 1 | 1 | yes | no | 0 |
| `disbursement_invoice_903` | campaign invoice/issue | 0 | 1 | yes | yes | 0 |
| `inbound_receipt_902` | campaign inbound receipt | 0 | 1 | yes | no | 0 |
| `stock_transfer_905` | campaign stock transfer | 0 | 1 | yes | no | 0 |

Template role mapping is an upstream/reference concern, not an inventory
branching shortcut. Template UID is the selector; code/name are labels.

As of 2026-07-12, reusable activity/template mechanics and semantic role rows
are promoted into generic `ref_core` surfaces:

- `ref_core.activity_template_scope`
- `ref_core.activity_semantic_role`
- `ref_core.activity_template_semantic_role`

These objects do not make `campaign` the reference-layer object type. They
declare reusable DataRun activity/template scope and domain semantic-role rows.
AMDD medicine distribution is the first declared supply work family; AMDD
holder classification, stocktake selection, movement signs, product/unit
gates, accountability, closeout, and routine interface rules remain downstream
supply concerns.

They also do not replace `ref_core.target_list`. AMDD target-holder lists,
store-point lists, or CHV/HF denominator membership still need their own
target-list or relationship projection when that question is asked. The generic
activity/template surfaces only say which activity/template work is eligible
and what declared role a template plays before downstream supply modeling uses
that scope.

The activity/template semantic-role candidate carries:

```text
activity_uid
template_uid
template_semantic_role
inventory_lane_role
assignment_eligible_flag
team_add_permission_flag
template_semantic_status
```

Unknown future AMDD templates must land as visible `unmapped_template_role`
rows until classified. Downstream supply work should consume role/status from
the generic semantic-role surface instead of hardcoding template codes as
permanent business logic.

Latest `ref_core` activity/template semantic check on 2026-07-12:

| surface | accepted/current standing |
| --- | --- |
| `ref_core.activity_template_scope` | generic activity/template scope for DataRun assignment, permission, observed, and template metadata. |
| `ref_core.activity_semantic_role` | 1 accepted AMDD activity scope: `JD0PHjVL1r5` / `amdd202601`, planned window `2026-01-09..2026-01-15`; 3 older AMDD project activities are inactive/disabled with no active submissions. |
| `ref_core.activity_template_semantic_role` | 8 AMDD template roles: 5 accepted active roles and 3 parked middle-chain roles. |
| check findings | 0 errors, 0 review rows. |
| disabled activity handling | `amdd202601` is disabled in DataRun but explicitly accepted for historical inventory work; disabled state is a quality warning, not an exclusion rule. |

Planned form eligibility:

| template | eligible assignment rows | eligible teams | target org units | target levels |
| --- | ---: | ---: | ---: | --- |
| `hf_receipt_902` | 1,327 | 90 | 1,327 | 4 |
| `hf_return_904` | 1,213 | 90 | 1,213 | 4 |
| `wh_stocktake_901` | 1,356 | 108 | 1,350 | 2, 4 |
| `wh_team_receipt_902` | 30 | 29 | 29 | 2, 4 |
| `wh_team_returns_904` | 30 | 29 | 29 | 2, 4 |
| `disbursement_invoice_903` | 3 | 1 | 3 | 4 |
| `inbound_receipt_902` | 1 | 1 | 1 | 4 |
| `stock_transfer_905` | 1 | 1 | 1 | 4 |

Observed active submissions:

| template | submissions | assignments | submitting teams | observed org units | assignment target matched observed org unit |
| --- | ---: | ---: | ---: | ---: | ---: |
| `hf_receipt_902` | 1,414 | 1,308 | 86 | 1,308 | 1,414 |
| `wh_stocktake_901` | 1,217 | 1,151 | 97 | 1,148 | 1,217 |
| `hf_return_904` | 94 | 88 | 17 | 88 | 94 |
| `wh_team_receipt_902` | 84 | 21 | 21 | 21 | 84 |
| `disbursement_invoice_903` | 50 | 38 | 30 | 38 | 50 |
| `wh_team_returns_904` | 31 | 13 | 13 | 13 | 31 |
| `inbound_receipt_902` | 1 | 1 | 1 | 1 | 1 |
| `stock_transfer_905` | 1 | 1 | 1 | 1 | 1 |

Correction recorded 2026-07-13: all 50 `disbursement_invoice_903` submissions
match their current assignment target org unit. The earlier `0` conflated
target alignment with current assignment/template eligibility. None of the 38
observed assignments currently carries the invoice template, while the three
currently eligible invoice assignments are a different current configuration
population. This remains a historical-configuration/source-role signal; do not
classify it as a stock-effecting chain point until its parties and direction
are assessed.

Follow-up profile findings on 2026-07-09:

- `amd_01_jan2026_hfs_target` and `amd_01_jan2026_chvs_target` are
  `public.org_unit_group` rows, not generated assignment authority. They were
  created by `hamza` (`hfs`: 2026-01-05, 1,229 members; `chvs`:
  2026-01-07, 105 members). Per
  [REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md),
  org-unit groups are optional curated/classification overlays unless a
  target-list contract declares freshness owner, maintenance process, and
  failure policy.
- Group coverage is useful evidence but not enough authority by itself:
  `amd_01_jan2026_hfs_target` intersects eligible assignments for
  `hf_receipt_902` (1,221 org units), `hf_return_904` (1,211),
  `wh_stocktake_901` (1,221), and small first/middle/store templates.
  `amd_01_jan2026_chvs_target` intersects `hf_receipt_902` and
  `wh_stocktake_901` with 104 org units each.
- For target-holder templates, `wh_org_unit_uid` behaves as a candidate
  store-point UID linked to the assigned target-holder/distribution-team
  context. It must not become final custody or stock ownership by itself.
  Store UID, store assignment, managed-team link, and synthetic-store status
  are separate statuses.
- Current evidence strongly supports the property as store-point context:
  target rows with a candidate store UID also resolve to a store assignment.
  Managed-team corroboration is strong but incomplete: HFS target rows have
  1,185/1,221 links for `hf_receipt_902`, 1,175/1,211 for `hf_return_904`,
  and 1,185/1,226 for `wh_stocktake_901`; CHV target rows have 104/104 for
  receipt and stocktake. Missing rows currently have no fallback manager-team
  assignment link in `team_managed_teams`, so they must remain visible as
  uncorroborated/synthetic-or-unmanaged store context.
- `hf_return_904` is not a normal return lane. Domain meaning is confirmed as
  corrupted/expired stock removed from the targeted HF by the distribution
  team during the distribution visit. Source evidence supports the target-HF
  and distribution-team context: 94 active submissions, all AMDD HFS targets,
  all observed org units matching assignment target, 94 with candidate store
  UID, and 93 with store-team-managed-submitting-team corroboration. Observed
  detail rows populate category, expiry date, and quantity.
- Role overlap exists and must not be flattened. Among 108 eligible AMDD
  teams, 29 have store role evidence, 90 have target-holder role evidence, and
  11 same team IDs have both. Through `team_user`, 26 users have both store
  and target-holder teams. Observed `wh_team_*` Team selections never select
  the submitting team itself, but 37 rows select a different team occupied by
  the same user.

## Planned Target Context Evidence

AMDD target-holder and store-point context must start from planned eligibility:

```text
activity/template UID
+ active assignment
+ assignment.forms contains template UID
+ team.form_permissions allows ADD_SUBMISSIONS for that template
+ assignment.org_unit_id resolved through public.org_unit.id
```

Target context by eligible assignment:

| template | strongest planned context signals |
| --- | --- |
| `hf_receipt_902` | 1,214 AMDD HFS target rows; 104 AMDD CHV target rows; small unresolved/null-level or other rows |
| `hf_return_904` | 1,206 AMDD HFS target rows; small unresolved/null-level or other rows |
| `wh_stocktake_901` | 1,219 AMDD HFS target rows; 104 AMDD CHV target rows; 13 admin/high-level rows; 9 malaria-unit-group rows; small generic-HF/other rows |
| `wh_team_receipt_902` | 13 admin/high-level rows; 9 malaria-unit-group rows; 5 AMDD HFS target rows; 2 generic-HF rows; 1 other row |
| `wh_team_returns_904` | same planned target shape as `wh_team_receipt_902` |

Implications:

- `amd_01_jan2026_hfs_target` is a manually curated health-facility target
  group signal for AMDD. It is not by itself a stock-holder, reporting
  denominator, inventory truth, or durable authority unless a target-list
  contract accepts its freshness and failure policy.
- AMDD CHV target org units are real target-holder candidates for this
  campaign because CHVs were targeted by teams and given MIDS like HFs.
- `wh_stocktake_901` is mixed. It may be a stocktake for target holders,
  store points, MU-like points, or admin/synthetic contexts. It must carry
  holder-role status and cannot be treated as HF-only.
- `wh_team_*` assignment targets look like store-point contexts, not direct
  target-holder rows by default.

The team-code `<800` idea is not accepted for AMDD. Current AMDD profile shows
all eligible AMDD teams in `code_gte_800`. Treat code-band rules as profiling
hypotheses only unless a future activity-specific source authority accepts
them.

## Managed-Team Evidence

AMDD has 80 managed-team rows touching eligible teams:

```text
25 manager teams -> 80 managed teams
```

All observed `wh_team_*` Team selections resolved:

| template | Team rows | submissions | selected teams | rows with managed-team link | selected team has active AMDD assignment |
| --- | ---: | ---: | ---: | ---: | ---: |
| `wh_team_receipt_902` | 84 | 84 | 65 | 84 | 84 |
| `wh_team_returns_904` | 31 | 31 | 21 | 31 | 31 |

Interpretation:

- `team_managed_teams` is selectable/sync access evidence.
- In AMDD `wh_team_*` templates, it supports the model where a store-point team
  opens a form against its assigned store org unit and selects one of its
  managed distribution teams.
- This relationship is not final custody, stock ownership, supervision, or
  product movement sign by itself.

## Workaround Property Evidence

`assignment.properties_map.wh_org_unit_uid` and
`team.properties_map.wh_org_unit_uid` were AMDD workarounds to represent
relations that could not be modeled naturally by assignment, forms, teams, and
managed-team links alone.

Profile result:

| template | eligible rows | assignment `wh_org_unit_uid` matches assignment target | team `wh_org_unit_uid` matches assignment target |
| --- | ---: | ---: | ---: |
| `wh_team_receipt_902` | 30 | 29 | 29 |
| `wh_team_returns_904` | 30 | 29 | 29 |
| `wh_stocktake_901` | 1,356 | 34 | 34 |
| `hf_receipt_902` | 1,327 | 5 | 5 |
| `hf_return_904` | 1,213 | 5 | 5 |
| `disbursement_invoice_903` | 3 | 0 | 0 |
| `inbound_receipt_902` | 1 | 0 | 0 |
| `stock_transfer_905` | 1 | 0 | 0 |

Interpretation:

- For `wh_team_*`, the workaround property strongly corroborates the assigned
  store-point org unit.
- For target-holder templates such as `hf_receipt_902`,
  `hf_return_904`, and most `wh_stocktake_901`, the property usually differs
  from the assignment target. That should not be read as a data error by
  default. Current profiling supports reading it as candidate store-point
  context for the target-holder/distribution-team assignment, with separate
  status columns for store assignment, managed-team corroboration, and
  synthetic/unmanaged store-point cases.
- The property is not a universal replacement for `assignment.org_unit_id`.
  The natural DataRun relationship path remains assignment/forms/permissions
  first. Use properties only when the natural model cannot express the needed
  AMDD relation, and keep their status visible.

## Source-Authority Questions

Use this table as the AMDD decision register. Rows are not accepted until a
profile/check proves their grain, source filters, quality statuses, and
unresolved policy.

| domain question | candidate source authority | current standing |
| --- | --- | --- |
| Which AMDD templates are in scope? | `public.activity.uid`, `public.data_template.uid`, `assignment.forms`, `team.form_permissions` | Source selectors are known; template role labels are candidates. |
| Which AMDD activity/work-family scope is in scope? | `public.project.uid -> public.activity.uid`, with non-null `activity.start_date/end_date` for planned mass work | Accepted for `project_uid=n6fHFcVEpvR`, `activity_uid=JD0PHjVL1r5`, planned window `2026-01-09..2026-01-15`. Covered by the generic `ref_core.activity_semantic_role` candidate before selected stocktake build. |
| Which template role does each AMDD activity template play? | `public.data_template.uid` under the accepted activity plus `assignment.forms`, `team.form_permissions`, and reviewed role labels | Candidate. Must be keyed by template UID and carry code/name only as labels. Observed submissions validate/consume downstream and are not reference authority. Unknown templates are `unmapped_template_role`, not silent exclusions. |
| Which org units are AMDD campaign target holders? | active eligible assignment target org units for target-holder templates, resolved via `assignment.org_unit_id -> public.org_unit.uid`; AMDD HFS/CHV groups as stale-prone/manual role evidence | Candidate. Includes HFs and CHV org units. Not a stock denominator yet. |
| Which org units are AMDD store points? | active eligible assignment target org units for store-point templates; `wh_org_unit_uid` as candidate store-point context when present; synthetic/unmanaged cases allowed | Candidate. Strongest current evidence is `wh_team_*` plus property-store assignment coverage. Managed-team link is corroboration, not a hard requirement. |
| Which store-point teams can select which distribution teams? | `public.team_managed_teams`, activity-scoped to AMDD, joined to Team-field templates and team assignments | Candidate selectable-team/access relationship, not custody by itself. |
| Which distribution teams are assigned to target holders? | active eligible assignment target org units for receipt/return/stocktake templates | Candidate. Must preserve template role and target context status. |
| Which submitted rows validate or use those references? | active `public.data_submission`, `public.events`, `public.tall_canonical` under the platform source contract | Observed work only. It must not create target lists or holder authority. |
| Which product/unit meaning applies? | supply product/unit bridge plus AMDD-specific profile for stocktake units | Downstream. Not accepted by this worksheet. |
| Which rows affect inventory, accountability, or closeout? | later AMDD inventory/closeout contract | Deferred. Requires signs, stocktake role, destruction/return policy, accepted holder grain, and a deliberate campaign inventory strategy. |

## Resolved Problem-Space Decisions

These are no longer open questions for this worksheet:

- AMDD HFS/CHV target groups are manual org-unit-group evidence. They can
  support review and classification, but they are not accepted target-list
  authority unless a later target-list contract declares owner, freshness,
  last validation, and stale/incomplete failure policy.
- For target-holder templates, `wh_org_unit_uid` answers candidate store-point
  context, not target-holder identity. A future reference build must preserve
  at least these separate statuses: `store_uid_status`,
  `store_assignment_status`, `managed_team_link_status`, and
  `store_context_status`. Rows with store UID but no manager link are allowed
  to remain as `synthetic_or_unmanaged_store_context` rather than being
  rejected.
- `hf_return_904` is the AMDD damaged/expired removal lane at the targeted HF.
  It is not a normal HF return and not the same lane as
  `wh_team_returns_904`. Its inventory sign, closeout order, and reconciliation
  effect belong to the later AMDD inventory/closeout contract.
- Store-point and distribution-team roles can overlap through the same team or
  same user. The reference model must keep team ID, user occupancy,
  assignment, template eligibility, selected Team, and holder/store role status
  separate.
- Custody, ownership, and accountability are not source-authority facts in
  this worksheet. In domain terms, they decide which holder is responsible for
  stock quantities at a point in the campaign chain and how calculations move
  or reconcile stock between holders. Those choices belong to the later
  inventory strategy/contract after reference inputs are accepted.
- `disbursement_invoice_903`, `inbound_receipt_902`, and
  `stock_transfer_905` stay parked for the first reference pass. Reopen them
  only after target-holder, store-point, and selectable-distribution-team
  relationships are accepted.
- `wh_stocktake_901` is not a single global holder type. It is classified at
  planned assignment/team/template grain:
  - `target_holder_snapshot` when the assignment target is HF/CHV
    target-holder context and the assigned team has target-holder template
    eligibility.
  - `store_point_snapshot` when the assignment target is also a store-team
    template target and the assigned team has store-team template eligibility.
  - `classification_issue` only for rows that do not fit the durable rule.
    These issue rows surface for upstream patching and do not redefine the
    algorithm or block classified rows.

Current `wh_stocktake_901` profile:

| status | eligible assignments | teams | target org units | observed submissions | meaning |
| --- | ---: | ---: | ---: | ---: | --- |
| `target_holder_snapshot` | 1,326 | 90 | 1,325 | 1,177 | HF/CHV target-holder stocktake. |
| `store_point_snapshot` | 29 | 29 | 28 | 40 | Store-point stocktake, including level-2/admin store points, malaria-unit/store points, and HFs used as store points. |
| `classification_issue` | 1 | 1 | 1 | 0 | Upstream metadata issue, not a blocking algorithm case. |

The one current `classification_issue` row is:

| assignment_uid | team_code | target_org_unit_uid | org_unit_code | org_unit_name | level | reason |
| --- | --- | --- | --- | --- | ---: | --- |
| `J6zhjFfvqFQ` | `2001051` | `gcm2mYaS43a` | `2011021` | `المركز الصحي الوعري` | null | Target context is `other_platform_org_unit`; team has target-holder template eligibility but the org unit is not classified as AMDD HFS/CHV/generic HF/CHV, store target, parked middle target, admin, or malaria-unit context. No observed `wh_stocktake_901` submissions currently depend on it. |

## Reference Candidate Shape Profile

The read-only reference candidate-shape profile ran against `datarun_meta` on
2026-07-09. It does not create persistent objects.

Candidate source shapes:

| candidate | current profile result | standing |
| --- | --- | --- |
| `campaign_target_holder` | 1,221 AMDD HFS target org units and 104 AMDD CHV target org units have accepted source rows. Accepted source rows come from `hf_receipt_902`, `hf_return_904`, and `wh_stocktake_901` rows classified as `target_holder_snapshot`. | Clean candidate for accepted rows. Issue rows are surfaced separately and must not define the algorithm. |
| `store_point` | 29 store org-unit candidates have store-template assignment evidence. Context mix: 13 admin/high-level, 8 malaria-unit-group, 5 AMDD HFS target, 2 generic HF, and 1 other platform org unit. All current property store UIDs resolve to a store-template assignment; no current row needs `synthetic_or_unmanaged_store_context`, but that status remains valid for future rows. | Clean candidate. Store points can be HFs or non-HF contexts. |
| `selectable_distribution_team` | 83 manager-store-team/store-org/managed-team rows: 25 manager store teams, 25 store org units, and 80 managed teams. All rows currently land in `selectable_target_holder_distribution_team`. | Clean selectable-access candidate, not custody or stock ownership. |
| `wh_stocktake_901` holder status | 1,326 `target_holder_snapshot` assignments, 29 `store_point_snapshot` assignments, and 1 `classification_issue` assignment. | Clean candidate for classified rows. |

Observed rows consuming the candidate statuses:

| observed lane | result |
| --- | --- |
| `hf_receipt_902` | 1,412 accepted candidate submissions, 1 `classification_issue`, and 1 `missing_reference_status`. |
| `hf_return_904` | 94 accepted candidate submissions. |
| `wh_stocktake_901` | 1,177 `target_holder_snapshot` submissions and 40 `store_point_snapshot` submissions. No observed stocktake row is on `classification_issue`. |
| `wh_team_receipt_902` / `wh_team_returns_904` | all observed submissions land on store-template assignments. Observed Team fields resolve to selectable-team candidates. |
| parked middle templates | 50 `disbursement_invoice_903`, 1 `inbound_receipt_902`, and 1 `stock_transfer_905` submissions remain parked for a later source-authority question. |

Reference checks:

| check | status |
| --- | --- |
| target-holder source duplicate assignment/template | pass |
| stocktake duplicate assignment status | pass |
| observed stocktake rows on classification issue | pass |
| observed `wh_team_*` rows without store assignment | pass |
| observed Team field rows missing selectable candidate | pass |
| observed target-holder rows on issue status | review: 1 row |

Current issue work items:

| issue | source identifiers | implication |
| --- | --- | --- |
| Unclassified target-holder/source assignment | assignment `J6zhjFfvqFQ`, team `2001051`, org unit `gcm2mYaS43a` / code `2011021`, observed receipt submission `zW3GVPE4bbE`. The same assignment also appears as issue source rows for `hf_return_904` and `wh_stocktake_901`, but no observed stocktake depends on it. | If `gcm2mYaS43a` is a real AMDD target-holder HF/CHV, patch upstream classification/group/metadata and re-run. If it is not a target holder, keep the observed receipt as an issue row in observed extraction. Do not broaden the algorithm from this row. |
| Active observed receipt on deleted assignment | submission `LLSur41Q9vc`, assignment `KhPdcd7Zs4k`, team `1103005`, CHV target org unit `Te9g2XoEmWO` / code `9110144`. The assignment has `assignment_deleted = true`; the team still has `ADD_SUBMISSIONS`. | If the assignment was valid planned scope, restore/fix the upstream assignment and re-run. If the submission is valid but the assignment should stay deleted, carry it as deleted-assignment observed issue. If the submission is invalid, remove/delete upstream. Do not let this observed row create planned target-holder scope. |
| Malaria-unit target-holder source rows without observed dependency | assignment `yMJ0t7LqUiE`, team `1705`, org unit `eeRl0TyVvXg` / code `1704021`, source rows for `hf_receipt_902` and `hf_return_904`. | Non-blocking. Patch upstream only if this org unit was intended to be an AMDD target holder. Otherwise it remains issue/source context and does not affect accepted rows. |

## Observed Consumption Profile

The read-only observed-consumption profile
[52_profile_supply_amdd_observed_reference_consumption.sql](/home/hamza/datarun_analytics/scripts/supply/52_profile_supply_amdd_observed_reference_consumption.sql)
ran against `datarun_meta` on 2026-07-09. It consumes the reference candidate
statuses above and does not create persistent objects.

Active submissions by observed status:

| lane | status | submissions |
| --- | --- | ---: |
| `hf_receipt_902` | `accepted_candidate` | 1,412 |
| `hf_receipt_902` | `classification_issue` | 1 |
| `hf_receipt_902` | `deleted_assignment_observed_issue` | 1 |
| `hf_return_904` | `accepted_candidate` | 94 |
| `wh_stocktake_901` | `target_holder_snapshot` | 1,177 |
| `wh_stocktake_901` | `store_point_snapshot` | 40 |
| `wh_team_receipt_902` | `store_point_template_assignment` | 84 |
| `wh_team_returns_904` | `store_point_template_assignment` | 31 |

Accepted/detail payload standing:

| lane/status | detail rows | submissions with detail | note |
| --- | ---: | ---: | --- |
| `hf_receipt_902` / `accepted_candidate` | 8,928 | 1,391 | category and quantity parse clean. |
| `hf_return_904` / `accepted_candidate` | 293 | 49 | damaged/expired removal detail; not normal return. |
| `wh_stocktake_901` / `target_holder_snapshot` | 7,339 | 1,155 | 7,238 rows have no observed UOM field value and 101 rows have UOM. Product/unit handling belongs to the next layer. |
| `wh_stocktake_901` / `store_point_snapshot` | 238 | 40 | store-point stocktake detail, not HF-only. |
| `wh_team_receipt_902` / `store_point_template_assignment` | 536 | 83 | store-team issue/receipt detail; selected Team values resolve to selectable-team candidates. |
| `wh_team_returns_904` / `store_point_template_assignment` | 197 | 31 | store-team return detail; selected Team values resolve to selectable-team candidates. |

Observed checks:

| check | status |
| --- | --- |
| detail duplicate event id | pass |
| accepted detail missing category | pass |
| accepted detail missing or bad quantity | pass |
| observed stocktake detail on classification issue | pass |
| store-team detail missing selectable Team | pass |
| target-holder detail on reference issue | review: 11 detail rows from the two known receipt issue submissions |

Active submissions without extracted detail rows are visible and should not be
hidden by a detail-only surface:

| lane/status | submissions without detail rows |
| --- | ---: |
| `hf_receipt_902` / `accepted_candidate` | 21 |
| `hf_return_904` / `accepted_candidate` | 45 |
| `wh_stocktake_901` / `target_holder_snapshot` | 22 |
| `wh_team_receipt_902` / `store_point_template_assignment` | 1 |

Implications:

- A future observed detail table can safely be detail-grain only if no-detail
  submissions are carried by a separate observed-participation/quality surface
  or explicitly declared out of scope for product/inventory detail.
- The two receipt issue submissions should be carried as issue statuses unless
  upstream metadata is patched first.
- Product/unit work must not assume the source UOM field is populated. Most
  accepted AMDD detail rows have category and quantity but no observed UOM
  value.

Product/unit readiness findings from the same profile:

| finding | result | implication |
| --- | --- | --- |
| accepted movement rows | Most accepted `hf_receipt_902`, `hf_return_904`, `wh_team_receipt_902`, and `wh_team_returns_904` detail rows join the current `supply_product_unit_bridge`. | Current movement bridge is usable for mapped rows. |
| accepted direct-HF movement aliases | 42 accepted `hf_receipt_902` rows still do not have accepted movement rules: `MRDT` 20 rows, `DRDT` 3 rows, and `PMQ` 19 rows. One accepted `hf_return_904` row has unmapped `DRDT25`. | Product bridge needs a lane-safe decision for direct-HF movement aliases before those rows are product-complete. |
| accepted stocktake rows | All 7,577 accepted `wh_stocktake_901` detail rows now join the bridge: 4,848 rows are `valid` and 2,729 RDT/PMQ rows are `valid_with_warning` under `amdd_stocktake_unit_confirmation`. | Stocktake can move into candidate product projections with the warning visible. Inventory/reconciliation acceptance must still close or deliberately carry the stocktake unit gate. |
| accepted quantity parsing | accepted detail has no unusable quantity rows. | Product issues are category/context rules, not quantity parsing. |

RDT/PMQ stocktake diagnostic evidence:

| holder status | category | nonzero rows | nonzero divisible by pack divisor | nonzero not divisible | max raw quantity | implication |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| `store_point_snapshot` | `MRDT25` | 31 | 1 | 30 | 2,330 | Store-point stocktake values are not mostly multiples of 25. |
| `store_point_snapshot` | `DRDT10` | 26 | 4 | 22 | 496 | Store-point stocktake values are not mostly multiples of 10. |
| `store_point_snapshot` | `PMQ15MGTape10Tablets` | 24 | 3 | 21 | 706 | PMQ store-point values are not mostly multiples of 10. |
| `target_holder_snapshot` | `MRDT25` | 426 | 11 | 415 | 1,161 | Target-holder stocktake values are mostly not multiples of 25 after excluding zero rows. |
| `target_holder_snapshot` | `DRDT10` | 54 | 18 | 36 | 60 | Target-holder stocktake values are mixed, not a clean pack-multiple signal. |
| `target_holder_snapshot` | `PMQ15MGTape10Tablets` | 200 | 19 | 181 | 410 | PMQ target-holder values are mostly not multiples of 10 after excluding zero rows. |

This does not support a blanket rule that store-point stocktake quantities are
pack/kit counts while HF/target-holder stocktake quantities are cassette/tablet
counts. The current bridge therefore treats AMDD stocktake RDT/PMQ quantities
as smallest-UOM counts with multiplier `1`, keeps those rows
`valid_with_warning`, and carries the `amdd_stocktake_unit_confirmation` gate.
If inventory later confirms store-point stocktake was counted in pack/kit/tape
units, patch only those warning-gated rows and re-run the profile.

## Pivot Compatibility Preflight

The read-only pivot-context profile
[09_profile_amdd_campaign_pivot_context.sql](/home/hamza/datarun_analytics/scripts/upstream/09_profile_amdd_campaign_pivot_context.sql)
ran against `datarun_meta` on 2026-07-09 before AMDD
inventory/accountability input profiling.

Pivot tables remain compatibility/provenance evidence only. They do not change
the source-authority boundary: durable AMDD work still starts from public
metadata, active `data_submission`, `events`, and `tall_canonical`.

The profile answered the `wh_stocktake_hf_901` question:

| template | AMDD assignment rows | AMDD active submissions | AMDD active events | conclusion |
| --- | ---: | ---: | ---: | --- |
| `wh_stocktake_hf_901` | 0 | 0 | 0 | Not part of the current AMDD surface. It is the routine HF stocktake/reporting template, not the AMDD campaign stocktake template. |

Current routine/HF reporting footprint for `wh_stocktake_hf_901`:

| activity | public active submissions | public active events | pivot submissions | pivot rows |
| --- | ---: | ---: | ---: | ---: |
| `hf_msr` / `c1bnCUk9Ywi` | 6,407 | 45,134 | 6,101 | 43,002 |

This also confirms the standing pivot rule: even useful pivots may lag public
source rows. `wh_stocktake_hf_901` should not be imported into AMDD inventory
to fill a perceived stocktake gap.

For the five current AMDD active supply lanes, pivot detail event IDs reconcile
exactly to the current 53/54 observed detail surface:

| template | pivot detail events | 53/54 observed detail rows | pivot missing from 53/54 | 53/54 missing from pivot |
| --- | ---: | ---: | ---: | ---: |
| `hf_receipt_902` | 8,939 | 8,939 | 0 | 0 |
| `hf_return_904` | 293 | 293 | 0 | 0 |
| `wh_stocktake_901` | 7,577 | 7,577 | 0 | 0 |
| `wh_team_receipt_902` | 536 | 536 | 0 | 0 |
| `wh_team_returns_904` | 197 | 197 | 0 | 0 |

The pivot profile strengthened, but did not change, current assumptions:

- AMDD `wh_stocktake_901` is the campaign stocktake input. It uses
  movement-style category labels in stocktake balance rows and remains mixed
  target-holder/store-point context.
- Routine `wh_stocktake_hf_901` has `wh_category_hf` and
  `consumed_quantity` shape, but zero AMDD activity footprint.
- AMDD `wh_team_*` pivots carry `team` / `team_uid`, assigned team, and
  assigned org-unit context, matching the store-point team selecting a managed
  distribution team model.
- `fact_disbursement_invoice_903` exists but currently has zero rows while
  public source has AMDD submissions/events; `fact_stock_transfer_905` is
  absent. Parked middle-chain work must start from public source tables, not
  from pivots.
- No pivot evidence contradicts using the current 53/54 pair as the AMDD
  observed/status input for inventory/accountability profiling.

Persistent observed/status candidate:

[53_build_supply_amdd_campaign_observed_detail.sql](/home/hamza/datarun_analytics/scripts/supply/53_build_supply_amdd_campaign_observed_detail.sql)
and
[54_check_supply_amdd_campaign_observed_detail.sql](/home/hamza/datarun_analytics/scripts/supply/54_check_supply_amdd_campaign_observed_detail.sql)
now persist the accepted observed/status shape:

| surface | grain | rows | role |
| --- | --- | ---: | --- |
| `supply_work.supply_amdd_campaign_observed_detail` | one active detail event row with AMDD reference and product-readiness statuses | 17,542 | Detail-grain source/status candidate for the five active AMDD supply lanes. |
| `supply_work.supply_amdd_campaign_observed_submission_status` | one active submission | 2,840 | Submission-grain companion for active submissions, including no-detail visibility. |

The check has no structural errors. It carries current issues as review rows:

| review class | count | meaning |
| --- | ---: | --- |
| `target_holder_detail_on_reference_issue` | 11 detail rows | The two known receipt issue submissions are carried as issue statuses. |
| `active_submissions_without_detail_rows` | 89 submissions | No-detail submissions stay at submission grain, not faked into detail rows. |
| `accepted_product_issue_detail_rows` | 43 detail rows | Direct-HF product aliases remain visible until the lane-safe alias rule is accepted. |
| `stocktake_warning_gate_rows` | 2,729 detail rows | RDT/PMQ stocktake rows carry `amdd_stocktake_unit_confirmation`. |

Routing precedent from the routine supply path applies here: issue and warning
states are data products, not debug leftovers. If a row can be carried forward
with source identifiers and a compact status, carry it. Do not silently drop it
from the next surface. Keep the core handoff lean; detailed row-review workflow
belongs in checks or a separate QA/audit surface if it grows beyond minimal
status and lineage.

## Layer Sequence

Use this order to keep the work from drifting:

1. Reference/source-authority layer: accept the durable inputs and statuses for
   `campaign_target_holder`, `store_point`, and
   `selectable_distribution_team`.
2. Observed extraction layer: project submissions/events/tall rows onto the
   accepted reference keys and statuses. Observed AMDD stock rows should
   consume the reference layer, not define it.
3. Product/unit layer: bridge raw product/category/UOM values after holder and
   source rows are stable.
4. Inventory/accountability layer: choose movement signs, custody,
   accountability, closeout order, and reconciliation behavior.
5. Reporting/consumer layer: add user-facing reporting classes such as CHV
   presentation needs after the core reference/inventory surfaces exist.

Many intermediate objects should remain projections/checks until their layer's
contract is accepted.

## Work Progress Loop

Every AMDD pass must be small enough to stage and commit as a coherent unit.
Use this loop:

1. State the domain question and the owning layer.
2. Declare source filters, source keys, grain, and status columns before
   looking at downstream quantities.
3. Profile from platform/source rows first. Build a persistent object only
   after the source question and checks are stable.
4. Prove row conservation, declared grain uniqueness, and unresolved/issue-row
   visibility.
5. Update this worksheet or the owning contract with the accepted answer.
6. Stage and commit the coherent pass before starting the next one.

Observed submissions can validate or consume reference context, but they must
not create planned scope, target-list membership, holder classification, or
store-point relationships.

Stop and ask the user before moving forward when any of these appear:

- accepted planned rows would be dropped instead of surfaced with a status.
- observed rows land on an unresolved reference status that affects the
  current layer's accepted output.
- declared grain checks find duplicates that would change row counts or
  quantities downstream.
- a source conflict requires a domain policy choice, such as stock custody,
  accountability, movement sign, closeout order, destruction handling, or
  reconciliation ownership.
- product/unit evidence affects MIDS calculations, especially RDT/PMQ
  pack/cassette behavior.
- a persistent database object would be created, replaced, dropped, or promoted
  from candidate evidence to an active input.

Do not stop for issue rows that are fully surfaced with source identifiers and
do not affect accepted rows. Those rows should become patch/work items for
upstream metadata. Do not stop because a store context lacks a
`team_managed_teams` link when the candidate store UID and store assignment
status support a synthetic or unmanaged store-point context.

## Non-Blocking Backlog

- CHV team-to-org-unit bridge/reporting class: user-facing reporting will
  likely need a CHV picture as a class, and CHVs can appear as both teams and
  org units. This should be a named follow-up slice, but it must not block the
  first AMDD reference pass because org-unit target-holder scope is enough for
  the minimal target-holder/store-point model.
- AMDD legacy surface disposition: after the reference candidate and observed
  extraction boundaries are accepted, review existing `supply_work` AMDD
  projections and prepared MVP scripts. Each leftover must either remain a
  candidate with a declared lane and active consumer, be refactored to consume
  the accepted reference/observed surfaces, or become `removal_bound`. New work
  must not depend on parked evidence or old MVP tables.

## Working Picture

Current AMDD picture:

```text
DataRun operational layer
  activity amdd202601
  -> templates in assignment.forms
  -> team.form_permissions
  -> assignment target org unit
  -> optional Team field selected from managed teams
  -> observed submissions/events/tall values

AMDD reference questions
  target-holder scope:
    hf_receipt_902 / hf_return_904 / relevant wh_stocktake_901 assignment targets
    -> HFS or CHV target-holder context

  store-point scope:
    wh_team_receipt_902 / wh_team_returns_904 assignment targets
    -> store-point org-unit context
    -> selected managed distribution team

  mixed stocktake scope:
    wh_stocktake_901 assignment targets
    -> planned holder status:
       target_holder_snapshot, store_point_snapshot, classification_issue
    -> issue rows surface for upstream patching without blocking classified rows

Observed supply/product/inventory
  observed rows validate or consume reference context
  product bridge comes later
  inventory/closeout comes after holder role, signs, and stocktake semantics
```

Future AMDD/routine meeting, if needed:

```text
accepted AMDD campaign_target_holder/product/period evidence
+ accepted routine holder/product/period evidence
-> comparison or reconciliation surface
```

That future interface must preserve both sides. It must not import AMDD
campaign management into routine requirements, and it must not overwrite
routine negative inference evidence.

## Failure Modes To Avoid

- Do not derive planned scope from observed submissions.
- Do not call every AMDD HFS target a stock holder without template/status.
- Do not call every `wh_stocktake_901` row an HF stocktake.
- Do not use generic `health_facilities` alone for AMDD target-holder scope;
  AMDD has CHV target-holder rows and other context.
- Do not use AMDD target org-unit groups as authority without freshness owner,
  maintenance process, and stale/incomplete failure policy.
- Do not treat `team` as domain role without assignment/template context.
- Do not collapse store-point role and distribution-team role because they
  share one user or even one team. Keep assignment/template role status.
- Do not treat `team_managed_teams` as stock custody, stock ownership, or
  quantity accountability. It is selectable access unless a later AMDD
  inventory/accountability contract says more.
- Do not treat `wh_org_unit_uid` as a universal override for assignment target
  or as final custody/stock ownership. It is candidate store-point context
  until accepted with quality statuses.
- Do not let issue rows define the algorithm or block the algorithm. Surface
  them with identifiers and expected patch path; keep classified rows moving.
- Do not use pivots as authority for durable work. They may be diagnostics only
  when reconciled to public source rows.
- Do not promote generic campaign rules from AMDD. AMDD can be modeled as its
  own source-authority slice.
- Do not start product quantity, inventory, closeout, or BI until the AMDD
  reference context is accepted.

## Next Work

The next clean AMDD work can move toward product/inventory design from the
checked observed/status candidate, while still carrying reference and product
readiness statuses explicitly:

1. Decide the direct-HF movement alias rule for `MRDT`, `DRDT`, `PMQ`, and
   `DRDT25` in `hf_receipt_902` / `hf_return_904`. Based on field convention,
   these are likely smallest-UOM rows, but the decision must be lane-safe
   because `movement_quantity` also covers store/team movement rows.
2. Decide whether the two receipt reference issue submissions should be patched
   upstream or remain carried as issue statuses for the first inventory slice.
   They no longer block the observed/status candidate.
3. Close or deliberately carry `amdd_stocktake_unit_confirmation` before
   accepting AMDD inventory/reconciliation outputs.
4. Define the AMDD inventory/accountability contract: holder grain, movement
   signs, stocktake role, damaged/expired removal behavior, closeout order, and
   reconciliation status vocabulary.
5. Keep BI, generic campaign promotion, and CHV
   reporting-class work in their proper later layers.

## Open Questions

No blocking source-authority or observed-extraction questions remain for the
clean minimal AMDD reference/status candidate. Before accepting AMDD
product/inventory outputs:

- close or carry the `amdd_stocktake_unit_confirmation` gate before accepting
  AMDD inventory/reconciliation outputs.
- decide the lane-safe direct-HF movement alias rule for `MRDT`, `DRDT`,
  `PMQ`, and `DRDT25`.
- decide whether the two carried target-holder reference issue submissions are
  patched upstream before inventory, or remain carried as issue/status rows in
  the inventory handoff.
