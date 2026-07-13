# AMDD-003 Source Authority And Lane Map Assessment

Date: 2026-07-13

Status: independent Pass A and fresh local-mirror profile completed; all five
treatments accepted by the program owner through ADR-010 on 2026-07-13. No
implementation or persistent database change is authorized.

## Question

Which current and historical AMDD activities, templates, assignments,
permissions, and relationship fields establish the source lanes that later
AMDD holder, observation, movement, accountability, and boundary passes may
evaluate?

This pass establishes source roles only. It does not accept movement signs,
custody, product/UOM conversions, snapshot selection, complete ledger coverage,
campaign opening/reset equations, or dashboard meaning.

## Independence Method

The reconstruction order was:

1. platform source meanings;
2. AMDD project/activity metadata;
3. template shape;
4. assignment forms and team add permission;
5. assignment target org unit;
6. observed submissions and canonical Team values;
7. managed-team and workaround-property corroboration; then
8. comparison with declared `ref_core` roles and downstream contracts.

An `accepted` label in older work was not used as proof. Existing documents
supplied claims to test and dated raw-source profile results.

## Time And Sync Discipline

- `_airbyte_*` columns are excluded from every domain conclusion.
- `data_submission.created_date` and `last_modified_date` are platform
  submission times, not movement or observation effective time.
- `events` and `tall_canonical` are transformed access paths. Their
  creation/update times may be replay or backfill times and are not domain
  chronology.
- Team values in `tall_canonical` may be used as transformed observed values
  with source lineage; that use does not make transformed timestamps
  authoritative.
- The local mirror is an isolated copy of periodically growing
  `datarun_meta.public`. Every accepted count needs a recorded source
  watermark; counts are evidence, never permanent thresholds.

## Activity Scope

The fresh 2026-07-13 source profile confirms the AMDD supply project and
January 2026 campaign instance as:

```text
project_uid: n6fHFcVEpvR
activity_uid: JD0PHjVL1r5
activity_code: amdd202601
planned window: 2026-01-09 through 2026-01-15 inclusive
```

The activity is now disabled. Disabled state does not erase its historical
campaign evidence. It is a current-access/configuration state and a quality
warning, not a reason to discard January submissions.

The fresh profile found assignments but no active observed AMDD medicine
submissions for older AMDD-project activities `HFMSR`, `AMDDNov2024`, and
`amdd2024warehouse`. The safe current-slice treatment is:

- preserve those activities as historical/configuration evidence;
- do not mix them into the January 2026 campaign instance merely because they
  share the AMDD project; and
- make any future historical campaign inclusion an explicit activity-instance
  decision rather than a template-code filter.

The January activity has 1,357 active assignments, 2,892 active submissions,
and eight observed templates. The source profile found no duplicate project,
activity, assignment, or submission IDs in the scoped rows. Its latest active
submission creation and modification time is `2026-02-12 13:31:35.117932`.
Those are platform submission times, not campaign-effective dates.

## Mechanical Source Authority

Planned form eligibility requires the conjunction:

```text
activity instance
+ active assignment
+ template UID in assignment.forms
+ assigned team has ADD_SUBMISSIONS permission for the template UID
+ assignment.org_unit_id resolves to public.org_unit.uid
```

The result means that a team could submit that form against the assignment
target. It does not prove submission, holder role, custody, direction, product
applicability, or completeness.

Observed work starts from an active `data_submission` at exact
`activity_uid + template_uid`, then uses canonical values and source trace.
Observed work can validate or consume configured context; it cannot create the
planned population.

Template UID is the durable selector. Template code/name is a human-readable
label. This is especially important because `hf_receipt_902` is reused in
routine and AMDD: its AMDD meaning comes from the exact AMDD activity/template
pair, not from the code globally. Routine submissions cannot leak into this
AMDD slice when the exact activity pair is enforced.

## Candidate Lane Map

The following is the independent candidate map. `mechanical support` uses the
fresh 2026-07-13 raw-source profile; `semantic support` distinguishes source
shape from operational meaning recorded in prior work.

| exact AMDD template | candidate source role | mechanical support | semantic status for AMDD-003 |
| --- | --- | --- | --- |
| `z0xxGWenaov` / `hf_receipt_902` | receipt recorded for an assigned campaign target holder | Repeat product/quantity/UOM shape; 1,327 eligible assignment rows; 1,414 active submissions; every observed assignment target matched the submitted org unit. HFS and CHV target contexts were present. | Strong candidate campaign-target receipt lane. Upstream source party and stock effect are not established here. |
| `m47cGQCkrKC` / `hf_return_904` | damaged/expired stock removal recorded at an assigned target | Repeat product/quantity/UOM shape; 1,213 eligible rows; 94 active submissions; every submitted org unit matched its assignment target. | Strong candidate damaged/expired-removal lane based on source shape plus documented operational meaning; not a normal warehouse return. Sign/sink remain for the movement pass. |
| `QBVcGxiko2q` / `wh_stocktake_901` | stock-on-hand observation at a context-classified holder | Repeat product/quantity/UOM/entry-type shape; 1,356 eligible rows; 1,217 active submissions; source assignment contexts include targets and store points. | Strong snapshot lane. It is not globally an HF stocktake; holder classification belongs to the identity pass and it carries no movement sign. |
| `KyX2QVNHAy5` / `wh_team_receipt_902` | store/team movement candidate with an observed selected Team counterparty | 30 eligible rows; 84 active submissions; Team values resolved and all 84 had managed-team corroboration in the dated profile. Assignment targets behave as store-point contexts. | Strong store/team counterparty lane. Store-to-team direction is a later movement meaning, not a consequence of managed-team access. |
| `PBPpagrcHRm` / `wh_team_returns_904` | store/team return candidate with an observed selected Team counterparty | 30 eligible rows; 31 active submissions; Team values resolved and all 31 had managed-team corroboration. | Strong store/team counterparty lane. Team-to-store direction remains for the movement pass. |
| `TL8aYAW2SkP` / `disbursement_invoice_903` | observed main-warehouse or middle-chain disbursement candidate | 3 currently eligible assignments but 50 active submissions across 38 historical assignments. Every current assignment target matches its submitted org unit, but none of those 38 assignments currently carries the invoice template. Inventory staff described it as quantity disbursed for main warehouses. | Preserve as a source-visible upstream/middle-chain candidate. Historical configuration drift and unresolved party direction prevent stock effect. It is scheduled for the movement/accountability pass, not postponed forever. |
| `c8cIacTgINs` / `inbound_receipt_902` | observed upstream receipt candidate | 1 eligible row and 1 active matching submission. | Preserve observation and trace; parties, unit readiness, and accountable effect unresolved. Scheduled for movement/accountability coverage. |
| `liQui5RJ2Lh` / `stock_transfer_905` | observed transfer candidate | 1 eligible row and 1 active matching submission. | Preserve observation and trace; source/destination identities and effect unresolved. Scheduled for movement/accountability coverage. |

The three middle-chain templates are not excluded facts. Their old `parked`
status is a safe calculation treatment while their observed rows remain
available for the later pass that is specifically responsible for parties,
directions, and chain coverage.

## Current Configuration Versus Historical Observation

Current assignment/form permission is planned-current configuration. It cannot
retroactively invalidate an active historical submission.

The fresh profile found two configuration-drift patterns:

- One active `hf_receipt_902` submission (`LLSur41Q9vc`) belongs to assignment
  `KhPdcd7Zs4k`, which is now marked deleted. The assignment still carries the
  form and its team still has add permission. Preserve the submission with a
  configuration-drift status; do not treat the deleted current assignment as
  deletion or invalidation of the source observation.
- All 50 `disbursement_invoice_903` submissions still resolve to assignments
  whose target matches the submitted org unit. None of the 38 observed
  assignments currently carries the invoice template: 47 submissions across
  35 assignments retain team add permission, while 3 submissions across 3
  assignments do not. The three currently eligible invoice assignments are a
  different current configuration population.

The older worksheet's `0` assignment-target-match value for invoice conflated
current template eligibility with target alignment. The target alignment is
`50`; the currently template-eligible historical submission count is `0`.
That factual documentation error is corrected alongside this assessment.

## Relationship Evidence

Keep these relationships separate:

| source | supported statement | unsupported shortcut |
| --- | --- | --- |
| `assignment.org_unit_id -> org_unit.uid` | configured org unit against which the form may be submitted | final holder/custody role without template and activity context |
| `data_submission.org_unit_uid` | observed submission org-unit context | planned scope or denominator |
| Team value in `wh_team_*` | observed selected Team/counterparty value | ownership or movement direction by itself |
| `team_managed_teams` | submitting team could select/sync the managed team in this workflow | custody, ownership, supervision, or stock sign |
| assignment/team `properties_map.wh_org_unit_uid` | candidate AMDD store-point context when the natural model cannot express it | universal replacement for assignment target or holder truth |
| AMDD HFS/CHV org-unit groups | curated classification/target evidence | durable target-list authority without owner, freshness, and failure policy |
| `team_user` | occupancy/responsibility enrichment | permission to collapse different team roles held by the same user |

The source evidence shows role overlap: some teams and users occupied both
store-point and target-holder operational roles. Therefore team, assignment,
selected counterparty, org unit, and holder classification must remain
separate keys/statuses.

## Comparison With Current Work

The current `ref_core.activity_semantic_role` and
`ref_core.activity_template_semantic_role` structure survives as a useful
candidate separation of activity instance, exact template UID, planned window,
and declared role. It is not accepted as the Sequence 2 answer yet because its
role rows are declared in build SQL and some roles deliberately park source
facts.

The five current active role rows align with the independent candidate source
map at the coarse lane level. The current inventory handoff goes further by
assigning holder sides and movement signs; those are outside AMDD-003 and will
be re-evaluated instead of inherited.

The current contract requirement to carry `event_created_at` must be reviewed
in the later AMDD time pass. It may survive as transformation provenance, but
it cannot be labeled or consumed as business-effective or submission time.

## Current Classification

| finding | classification | disposition |
| --- | --- | --- |
| Activity-instance and exact template-UID scoping | `F0` surviving principle | Fresh source agrees; retain. |
| Assignment forms plus team permission as planned eligibility | `F0` surviving principle candidate | Retain as platform mechanics, not domain custody. |
| Five coarse active AMDD source lanes | `F0` at source-role level only | Fresh source agrees; defer signs/holders to their owning passes. |
| Three middle-chain observations given no current stock effect | `F0` safe calculation boundary, with missing domain facts | Preserve rows and schedule party/direction/coverage assessment. |
| Declared roles embedded in physical `ref_core` build SQL | `F2` contract/model placement candidate | Do not patch now; compare with the eventual technology-neutral handoff and contract stage. |
| `event_created_at` listed among AMDD timing columns without transformation-time qualification | `F1` documentation/naming risk candidate | Audit actual dependency and clarify in the AMDD time pass. |
| Invoice target-alignment value in the older worksheet | `F1` factual documentation correction | Correct `0` target matches to `50` and document the separate `0` current-template-eligible submissions. |
| Current assignment deletion/form changes affecting historical submissions | `F3` missing companion status candidate | Preserve historical observations; design explicit current-configuration alignment status in the later logical contract. |

## Reproducibility And Database Effect

[15_profile_amdd_003_source_authority_lane_map.sql](../discovery/sql/15_profile_amdd_003_source_authority_lane_map.sql)
ran successfully against local mirror `datarun_meta` at
`2026-07-13 04:57:28+00`.

The script used a repeatable-read transaction, session-local temporary tables,
and a terminal `ROLLBACK`. It created, changed, or dropped no persistent
database object. `_airbyte_*` fields and transformed event/tall timestamps were
not consumed as evidence.

## Accepted Decision

The program owner accepted these five bounded AMDD-003 treatments on
2026-07-13:

1. Use exact AMDD project/activity/template UIDs as source scope. Treat
   `amdd202601` as the January campaign instance; preserve older activities as
   historical configuration outside this current slice. Disabled state never
   erases historical evidence.
2. Accept the five core coarse source roles: target receipt, damaged/expired
   removal, mixed-holder stocktake, store/team receipt candidate, and
   store/team return candidate. This accepts no movement sign or final holder
   classification.
3. Preserve invoice, inbound-receipt, and transfer submissions as observed
   middle-chain candidates with no current stock effect. Resolve their parties,
   directions, and chain coverage in the scheduled movement/accountability
   pass.
4. Keep assignment target, submitted org unit, selected Team, managed-team
   link, `wh_org_unit_uid`, org-unit groups, and team-user occupancy as separate
   evidence roles exactly as documented above.
5. Preserve active historical submissions across later assignment/form/team
   configuration changes, carrying explicit alignment status rather than
   inferring invalidity, deletion, planned-current scope, or correction.

AMDD-003 is closed and the next pass is holder/counterparty identity
and role classification. Product/UOM, stocktake selection, movement direction,
time, accountability completeness, and campaign-boundary meaning remain in
their named later Sequence 2 passes rather than becoming blockers here.

See [ADR-010](../decisions/ADR-010-AMDD-SOURCE-AUTHORITY-AND-LANE-MAP.md).
