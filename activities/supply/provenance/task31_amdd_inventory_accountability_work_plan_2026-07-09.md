# Task 31: AMDD Inventory Accountability Work Plan

Date: 2026-07-09

Status: active work plan. This is not a contract and does not create or accept
database objects. It defines the sequence, pause points, accepted inputs, and
handoffs for the AMDD inventory/accountability work so future sessions can
continue without reopening the same upstream investigations.

## Goals

Build the AMDD campaign inventory/accountability path from the current durable
layers, ending with cleanly checked `supply_work` candidate tables and matching
documentation.

The work must answer only the AMDD stock-accountability problem:

```text
AMDD source authority and observed/status candidates
-> AMDD inventory/accountability contract
-> profiled candidate inputs
-> inventory/accountability handoff rows
-> later AMDD reconciliation and routine interface only after acceptance
```

The work must keep these concerns separate:

- platform source extraction;
- AMDD planned holder/store/team context;
- observed submission/detail status;
- product/base-unit meaning;
- inventory/accountability signs and stock effects;
- QA/audit visibility;
- later AMDD/routine campaign-boundary interface.

## Definition Of Done

The AMDD inventory/accountability path is done for this slice only when:

1. An AMDD inventory/accountability handoff contract exists under
   `scripts/supply/contracts/` and declares accepted inputs, holder grain,
   row types, signs, stocktake policy, status policy, and exclusions.
2. A read-only profile SQL proves the candidate input shape from the accepted
   current surfaces before any persistent inventory table is built.
3. Build/check SQL creates checked AMDD inventory/accountability candidate
   table(s) in `supply_work`.
4. Checks prove grain uniqueness, row conservation from accepted inputs,
   warning/issue visibility, product-readiness behavior, and dependency
   isolation from parked/removal-bound artifacts.
5. Issue rows that can be carried forward remain visible. They are not silently
   dropped, and they do not redefine the algorithm.
6. README, work-schema disposition audit, contract references, and provenance
   notes agree about which artifacts are active inputs, candidates, parked
   evidence, backlog items, or removal-bound.
7. Any user decision or external inventory-staff answer that changes product
   units, signs, or holder meaning is applied at the narrow owning layer and
   downstream surfaces are rerun.

## Current Accepted Starting Point

Start from these documented facts. Do not re-derive them from observed stock
rows unless the source data changed and the corresponding profile/check is
being rerun.

| fact | current source |
| --- | --- |
| AMDD must be reference-first: planned DataRun context comes before observed rows. | [AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/upstream/AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md) |
| Inventory/ledger work requires a separate contract for signs, stocktake selection, windows, reconciliation, and accepted input projections. | [REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md) |
| Current AMDD observed/status path is the 53/54 pair. | [53_build_supply_amdd_campaign_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/53_build_supply_amdd_campaign_observed_detail.sql), [54_check_supply_amdd_campaign_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/54_check_supply_amdd_campaign_observed_detail.sql) |
| Product/base-unit meaning comes from the current supply product/unit bridge. | [SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md) |
| Routine inventory is accepted only for routine surfaces and must not consume AMDD/campaign projections. Its shape is precedent only. | [SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md) |
| Old AMDD source-lane and product projections are evidence until explicitly reused or superseded. | [WORK_SCHEMA_DISPOSITION_AUDIT.md](/home/hamza/datarun_analytics/upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md) |

Current 53/54 database outputs:

| table | standing |
| --- | --- |
| `supply_work.supply_amdd_campaign_observed_detail` | Current AMDD detail-grain observed/reference/product-readiness candidate. |
| `supply_work.supply_amdd_campaign_observed_submission_status` | Current AMDD submission-grain companion for no-detail and status visibility. |

Current known review classes:

| class | current count | handling |
| --- | ---: | --- |
| target-holder reference issue detail rows | 11 | Carry visibly. Do not let them define the algorithm. |
| no-detail submissions | 89 | Carry at submission grain unless a later source contract says no detail means zero. |
| direct-HF product issue detail rows | 43 | Carry visibly until a lane-safe direct-HF alias rule is accepted or deliberately carried. |
| AMDD stocktake warning-gate rows | 1,627 | Usable as `valid_with_warning` under `amdd_stocktake_unit_confirmation`. |

## Active Inputs For The Next Contract

The AMDD inventory/accountability contract may consume only:

- `supply_work.supply_amdd_campaign_observed_detail`;
- `supply_work.supply_amdd_campaign_observed_submission_status`;
- `supply_work.supply_product_unit_bridge`;
- source docs and checks listed in this plan as evidence.

The contract may use the routine inventory contract only as a pattern for
layer discipline, warning visibility, QA separation, and check requirements.
It must not copy routine signs, monthly stocktake selection, receipt windows,
or inferred-consumption rules into AMDD without declaring them for AMDD.

## Parked Or Evidence-Only Artifacts

These must not become active inventory inputs by accident:

| artifact | current handling |
| --- | --- |
| `49_profile_supply_amdd_hf_holder_source_lanes.sql` | Evidence/profile only. |
| `50_build_supply_amdd_hf_holder_observed_detail.sql` and `51_check_supply_amdd_hf_holder_observed_detail.sql` | Parked HF-holder-only build/check pair; predates mixed stocktake holder classification. Do not execute for new inventory work. |
| `52_profile_supply_amdd_observed_reference_consumption.sql` | Evidence/profile for the current 53/54 path. |
| `supply_work.supply_campaign_team_movement_authority_projection` | Checked domain candidate and evidence. Not a ledger, stock balance, closeout, or final custody policy. |
| `supply_work.supply_campaign_team_movement_product_quantity_projection` | Checked product-aware campaign movement candidate. Do not use as the primary AMDD inventory input unless the new contract explicitly reconciles it with 53/54. |
| `disbursement_invoice_903`, `inbound_receipt_902`, `stock_transfer_905` | Parked middle/first chain templates until target-holder, store-point, and selectable-team relationships are accepted for that slice. |
| Old removal-bound supply objects | Must remain absent and unused. |

Non-AMDD campaign comparison/profiling is not a prerequisite for this AMDD-only
inventory/accountability path.

## Safe Product Assumptions

Proceed with the current product bridge rule:

```text
AMDD wh_stocktake_901 remaining warning-gated stocktake values
(`MRDT25`, `DRDT10`, generic `PMQ`)
-> multiplier 1
-> valid_with_warning
-> decision gate amdd_stocktake_unit_confirmation
```

This is safe enough to build candidate AMDD inventory surfaces because the gate
stays visible. If inventory staff later confirms a different convention for
store-point stocktake packs/kits/tapes, patch the product bridge or consuming
product projection at that narrow gate and rerun downstream surfaces.

Direct-HF movement aliases remain product issue rows for now:

```text
MRDT, DRDT, PMQ, DRDT25 under movement_quantity
```

They must be carried visibly. They are not clean product-complete rows until a
lane-safe direct-HF alias/unit decision is accepted.

## Current Standing Before Reconciliation

As of 2026-07-12, the upstream/reference pause is closed, the AMDD stocktake
snapshot selection contract is accepted, and selected AMDD stocktake build/check
has passed. The next pause is before reconciliation/accountability context.

The current sequence is:

```text
accepted generic activity/template semantic reference
-> ref-aware AMDD observed/handoff surfaces
-> accepted stocktake selection policy
-> selected stocktake build/check
-> pause before reconciliation
```

Reason: selected stocktake and reconciliation/accountability context must not
depend on hardcoded activity/template code branches. The accepted reference
strategy says activity/template scope and source authority belong upstream.
Codes and names are labels; UIDs and accepted role/status rows are selectors.

The current AMDD activity window is fixed and accepted upstream:

```text
project_uid: n6fHFcVEpvR
activity_uid: JD0PHjVL1r5
planned_start_date: 2026-01-09
planned_end_date: 2026-01-15
```

Activity dates are planned-window metadata for timing/status and review. They
do not exclude rows, select stocktake snapshots, or define stock truth.
Compare them to AMDD source `tx_date` at date grain and treat the end date as
inclusive for planned-day status.

### Wave Plan Back To Downstream

Wave 1: Upstream AMDD activity semantic reference candidate.

- Define one campaign instance from `public.project -> public.activity`.
- Carry project/activity UIDs, code/name labels, disabled state, planned start
  and end dates, assignment counts, and date/window status.
- Fail or flag planned AMDD mass-campaign activities with null start/end dates.
- Do not include older AMDD-project activities in the current inventory slice
  unless they have accepted activity semantic status.

Status as of 2026-07-12: corrected to generic activity semantic rows in
`ref_core.activity_semantic_role`. AMDD medicine distribution is the first
declared supply work family using that generic surface. The current inventory
slice has exactly one accepted activity scope: `activity_uid=JD0PHjVL1r5`,
planned window `2026-01-09..2026-01-15`.

Wave 2: Upstream AMDD template-role reference candidate.

- Key by `activity_uid + template_uid`; carry template code/name only as labels.
- Declare `template_role`, `inventory_lane_role`, assignment eligibility,
  team add-permission status, and role status.
- Unknown future templates become visible `unmapped_template_role` rows.
- `wh_stocktake_hf_901` remains routine HF monthly stocktake unless an AMDD
  campaign activity explicitly makes it eligible later.

Status as of 2026-07-12: corrected to generic template semantic rows in
`ref_core.activity_template_semantic_role`, over generic
`ref_core.activity_template_scope`. The accepted AMDD activity scope has 5
accepted active template roles (`hf_receipt_902`, `hf_return_904`,
`wh_stocktake_901`, `wh_team_receipt_902`, `wh_team_returns_904`) and 3 parked
middle-chain roles (`disbursement_invoice_903`, `inbound_receipt_902`,
`stock_transfer_905`).

Wave 3: Downstream AMDD observed/handoff cleanup.

- Patch AMDD observed/detail and inventory handoff scripts to consume the
  accepted activity/template semantic-role candidate where practical.
- Keep the current checked Task33 handoff as the candidate input until this
  ref-aware cleanup is accepted.
- Preserve reference issue, product issue, warning, no-detail, and
  out-of-window rows visibly.

Status as of 2026-07-12: complete for the current downstream input surface.
`53/54`, `56/57`, and `58` now consume
`ref_core.activity_semantic_role` and
`ref_core.activity_template_semantic_role` where practical. Reruns preserved
current row counts and review classes: 17,542 observed detail rows, 2,840
submission-status rows, 17,631 inventory handoff rows, 43 product issue rows,
89 no-detail submissions, 1,627 stocktake unit-warning rows, and 11
target-holder reference issue detail rows.

Wave 4: Stocktake policy acceptance.

Status as of 2026-07-12: accepted. Task34 profile was rerun against the
ref-aware surface and the current product bridge. The accepted contract is
[SUPPLY_AMDD_STOCKTAKE_SNAPSHOT_SELECTION_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_STOCKTAKE_SNAPSHOT_SELECTION_CONTRACT.md).

Wave 5: Selected stocktake build and checks.

Status as of 2026-07-12: complete. The build/check pair is
[59_build_supply_amdd_stocktake_snapshot_selection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/59_build_supply_amdd_stocktake_snapshot_selection.sql)
and
[60_check_supply_amdd_stocktake_snapshot_selection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/60_check_supply_amdd_stocktake_snapshot_selection.sql).
The persistent outputs are:

```text
supply_work.supply_amdd_stocktake_snapshot_selection
supply_work.supply_amdd_stocktake_snapshot_selection_source
```

The build selected `7,242` holder-role/holder/product/base-unit snapshots from
`7,519` eligible submission-level source snapshots and retained `277`
non-selected source evidence rows. The check passed with no error findings.
Review-only findings remain visible: `1,848` selected snapshots with warnings,
`277` non-selected source evidence rows, and `22` no-detail stocktake
status-only submissions. No new unmapped template, holder role, or product/unit
gate appeared.

Wave 6: AMDD reconciliation/interface.

- Start only after selected stocktake and movement/accountability semantics are
  accepted.
- Keep routine interface future-only until AMDD stock effects are accepted.

## Work Sequence

### Task 31A: AMDD Inventory/Accountability Handoff Contract

Create:

```text
activities/supply/contracts/SUPPLY_AMDD_INVENTORY_ACCOUNTABILITY_HANDOFF_CONTRACT.md
```

The contract must be durable. It should not narrate progress. It should define:

- purpose and non-goals;
- accepted inputs;
- holder grain and holder role/status;
- row types: movement, snapshot, status-only;
- movement signs and stock-effect semantics;
- stocktake policy;
- no-detail submission policy;
- product readiness and warning/issue carry-forward policy;
- minimal required output columns;
- required checks;
- exclusions and future interfaces.

Pause for Hamza review before any build SQL.

Questions to resolve or explicitly carry in the contract:

| question | default if not answered yet | impact |
| --- | --- | --- |
| Is `hf_return_904` accepted as damaged/expired removal from the target holder? | Yes, model as negative/removal from target holder. | Defines target-holder stock effect. |
| Is `wh_team_receipt_902` store-point/team issue to selected distribution team? | Carry as store/team movement candidate until accepted. | Defines store and distribution-team accountability. |
| Is `wh_team_returns_904` selected distribution-team return to store point? | Carry as store/team movement candidate until accepted. | Defines closeout/accountability direction. |
| Are no-detail submissions status-only? | Yes, unless a source contract later says no detail means zero. | Prevents fake zero detail rows. |
| Should direct-HF aliases enter core calculations? | No, carry visibly as product issue rows until accepted. | Prevents silent unit mistakes. |

Stop if the contract starts defining source extraction, target-list authority,
product bridge rows, BI metrics, or routine adjustments. Those belong to other
layers.

### Task 32: AMDD Inventory Input Profile

Status: complete. See
[task32_amdd_inventory_accountability_input_profile_2026-07-09.md](/home/hamza/datarun_analytics/activities/supply/provenance/task32_amdd_inventory_accountability_input_profile_2026-07-09.md).

Create:

```text
activities/supply/scripts/55_profile_supply_amdd_inventory_accountability_inputs.sql
```

This must be read-only. It profiles only the accepted current inputs and should
show:

- rows by template/lane/reference status/product readiness;
- candidate movement rows;
- candidate snapshot rows;
- no-detail submissions;
- direct-HF product issue rows;
- stocktake warning-gate rows;
- reference issue rows;
- parked or unmodeled lane counts that could affect later reconciliation.

Pause after the profile. Do not modify the algorithm from edge cases. Edge
cases surface as issue/status rows or upstream patch work.

### Task 33: AMDD Inventory/Accountability Candidate Build

Status: complete. See
[task33_amdd_inventory_accountability_handoff_2026-07-10.md](/home/hamza/datarun_analytics/activities/supply/provenance/task33_amdd_inventory_accountability_handoff_2026-07-10.md).

Create:

```text
activities/supply/scripts/56_build_supply_amdd_inventory_accountability_handoff.sql
activities/supply/scripts/57_check_supply_amdd_inventory_accountability_handoff.sql
```

Expected database output name:

```text
supply_work.supply_amdd_inventory_accountability_handoff
```

No no-detail companion table was created. No-detail submissions are carried in
`supply_work.supply_amdd_inventory_accountability_handoff` at
`source_row_grain = 'submission_status_only'`.

The core handoff should stay lean and carry only minimal routing/status
columns. Heavy row review belongs in a later QA/audit surface.

Required candidate behavior:

- carry usable and issue-visible rows;
- calculate stock effects only for rows that are ready under the contract;
- keep warning gates and product/reference issue statuses visible;
- do not drop no-detail submissions silently;
- do not infer missing chain movement as zero;
- do not consume parked/removal-bound artifacts.

Pause after the check passes and commit the coherent pass before starting
reconciliation or stocktake-selection work.

### Task 34: AMDD Stocktake Snapshot Selection

Status: complete. Profile complete, policy contract accepted, build/check
passed. See
[task34_amdd_stocktake_snapshot_policy_profile_2026-07-10.md](/home/hamza/datarun_analytics/activities/supply/provenance/task34_amdd_stocktake_snapshot_policy_profile_2026-07-10.md).
The build note is
[task34_amdd_stocktake_snapshot_selection_build_2026-07-12.md](/home/hamza/datarun_analytics/activities/supply/provenance/task34_amdd_stocktake_snapshot_selection_build_2026-07-12.md).

Accepted decision: AMDD stocktake selection chooses one submission-level
snapshot per `stocktake_holder_role + stocktake_holder_uid + product_key +
base_unit_key`, ordered by source business date first, then platform modified
time, event time, and submission UID. Target-holder and store-point snapshots
stay separate. No-detail submissions remain status-only. Warning and competing
rows remain eligible and visible.

Do not copy routine monthly selection by default. AMDD stocktake belongs to
campaign/accountability evidence unless a later contract declares a monthly
interface.

Created:

```text
activities/supply/scripts/59_build_supply_amdd_stocktake_snapshot_selection.sql
activities/supply/scripts/60_check_supply_amdd_stocktake_snapshot_selection.sql
```

Expected database outputs:

```text
supply_work.supply_amdd_stocktake_snapshot_selection
supply_work.supply_amdd_stocktake_snapshot_selection_source
```

### Task 35: AMDD Accountability/Reconciliation Candidate

Status: complete. Contract accepted and build/check passed. See
[SUPPLY_AMDD_RECONCILIATION_ACCOUNTABILITY_CANDIDATE_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_RECONCILIATION_ACCOUNTABILITY_CANDIDATE_CONTRACT.md).
Build note:
[task35_amdd_reconciliation_accountability_candidate_2026-07-12.md](/home/hamza/datarun_analytics/activities/supply/provenance/task35_amdd_reconciliation_accountability_candidate_2026-07-12.md).

Created:

```text
activities/supply/scripts/61_build_supply_amdd_reconciliation_accountability_candidate.sql
activities/supply/scripts/62_check_supply_amdd_reconciliation_accountability_candidate.sql
```

Persistent output:

```text
supply_work.supply_amdd_reconciliation_accountability_candidate
```

The candidate reconciliation surface carries accepted AMDD stock effects,
visit-context quantities, and snapshots without turning warnings, missing chain
lanes, or routine inventory context into hidden assumptions. It aggregates to
lane/holder/product grain and does not persist another detail-grain copy of
`supply_amdd_inventory_accountability_handoff`.

Candidate inputs are the accepted Task35 contract components:

- target-holder receipts;
- target-holder stocktake as on-arrival/current consumable visit context;
- damaged/expired removals as visible side evidence, excluded from current
  consumable visit-stock arithmetic;
- accepted store/team issue/return effects;
- accepted stocktake snapshots;
- product/readiness/status context.

The candidate must not treat parked invoice/inbound/transfer templates as zero
or resolved. They remain visible as not-yet-modeled chain context until their
source-authority question is opened.

Accepted lanes:

- `target_holder_visit_stock_context`;
- `distribution_team_accountability_comparison`;
- `store_point_component_status`.

Competing stocktake submissions are competing only for the selected snapshot
at `stocktake_holder_role + stocktake_holder_uid + product_key +
base_unit_key`. Task35 should calculate with the selected snapshot and retain
the non-selected submissions as visible source evidence.

Task35 produced `9,927` aggregate rows and passed with no error
findings. Review-only classes remain visible: `4,366` warning-bearing
candidate rows, `43` product issue rows outside calculation, `11` reference
issue rows outside calculation, and `89` no-detail status-only rows outside
calculation.

### Task 36: AMDD/Routine Campaign-Boundary Interface

Future only. Start this after AMDD inventory/accountability is accepted.

Purpose:

```text
Compare accepted AMDD campaign target-holder boundary evidence with routine
holder/product/month inference windows.
```

Rules:

- do not mutate routine inference silently;
- do not hide routine negative QA evidence;
- do not use AMDD rows to patch routine unless the shared holder/product/period
  grain and status policy are accepted.

Current planning note: Task36 is now profiled as a campaign-boundary interface,
not a negative-only repair. Routine negatives remain an important review class,
but the interface must also carry zero and positive routine windows where AMDD
supplies the trusted campaign boundary context. The likely meeting grain is
routine `target_hf_code` / `stock_org_unit_uid`, `product_key + base_unit_key`,
and routine `previous_business_month -> business_month`, joined to accepted
AMDD target-holder visit evidence. AMDD target visit available may become a
candidate campaign-boundary quantity only after a Task36 contract accepts that
name and status. Task35 must not use AMDD stocktakes as routine beginning
balances or overwrite routine inferred values.

### Task 37: Supply Artifact Disposition Cleanup

After the AMDD inventory/accountability candidate lands, update:

- `activities/supply/README.md`;
- `upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md`;
- relevant provenance notes, especially the task29 handoff list status;
- contract references;
- comments on any old SQL that remains parked/evidence-only.

Every supply artifact should be classified as one of:

- active input;
- checked candidate;
- contract;
- read-only profile/evidence;
- parked backlog item;
- removal-bound.

## Planned Pause And Commit Points

Pause and commit after each coherent pass:

| pause | commit content | ask Hamza |
| --- | --- | --- |
| After Task 31A contract draft | Contract doc only, plus README link if useful. | Review signs, holder grain, no-detail policy, direct-HF alias carry, and exclusions. |
| After Task 32 profile | Read-only profile SQL and profile note/README update. | Confirm whether profile findings change contract decisions or only create issue rows. |
| After Task 33 build/check | Build/check SQL, README, disposition audit, DB comments if added. | Confirm whether inventory handoff is accepted for reconciliation. |
| After Task 34 selected stocktake | Stocktake policy/profile/build docs and disposition audit. | Accept selected snapshots as Task35 input before balance/reconciliation work. |
| After Task 35 contract acceptance | Contract doc and README/work-plan links. | Build Task35 SQL only at lane/holder/product grain; do not create another detail-row copy. |
| After Task 35 reconciliation candidate | Reconciliation SQL/check/docs. | Decide whether to open AMDD/routine interface. |
| After Task 37 cleanup | Disposition and provenance cleanup. | Confirm no active supply surface remains ambiguous. |

Open questions must be surfaced in chat at each pause with concrete choices and
impact. Answered questions should be folded back into the owning contract or
work-plan section rather than left only as chat history.

## Backlog Items That Must Not Be Lost

| backlog item | when to reopen |
| --- | --- |
| Direct-HF alias/unit rule for `MRDT`, `DRDT`, `PMQ`, `DRDT25` movement rows. | When accepting those rows into product-complete inventory effects. |
| Inventory staff answer on remaining stocktake `MRDT25`/`DRDT10`/generic `PMQ` unit conventions. | Patch product bridge gate if it contradicts the current multiplier-`1` assumption. |
| `disbursement_invoice_903`, `inbound_receipt_902`, `stock_transfer_905`. | After accepted target-holder/store-point/selectable-team relationships are sufficient for first/middle chain modeling. |
| Synthetic or unmanaged store-point cases. | When profile shows rows needing that status or when store-point accountability needs final acceptance. |
| Heavy row-level audit workflow. | After core handoff exists and issue review exceeds lean status columns. |
| AMDD/routine campaign-boundary interface. | After AMDD inventory/accountability handoff and reconciliation are accepted. |

## Do Not Reopen Without New Evidence

- Do not derive planned AMDD scope from observed submissions.
- Do not use org-unit groups alone as final target-list authority.
- Do not collapse team, user, assignment, selected Team, store point, holder,
  custody, and accountability into one role.
- Do not treat `team_managed_teams` as stock ownership or custody by itself.
- Do not treat `hf_return_904` as a normal warehouse return.
- Do not treat `wh_stocktake_901` as HF-only.
- Do not use the parked HF-holder-only 50/51 build pair as an input.
- Do not borrow routine monthly inference or stocktake selection rules for AMDD
  unless an AMDD contract accepts them.
