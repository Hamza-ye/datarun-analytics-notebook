# Stock Domain Decision Gate Register

Date started: 2026-07-12

Status: Sequence 0 non-contract register. A gate records a material unresolved
choice and its safe default. It does not authorize implementation.

## Gate Rules

- Evidence can eliminate alternatives, but technical convenience cannot choose
  business meaning.
- Keep work moving under the safe default while the triggering decision is not
  yet required.
- Close a gate only with a dated ADR, accepted contract patch, or explicit
  reviewed decision linked from this register.
- Do not use the register as a task progress log.
- Do not duplicate upstream gates. Link or carry them deliberately.

Priority meanings:

| priority | meaning |
| --- | --- |
| `P0` | Blocks the next modeling sequence or any safe interpretation of its evidence. |
| `P1` | Must close before a durable shared model or consumer contract is accepted. |
| `P2` | Can remain open until the named workflow or extension is started. |

## Control Gate

| gate | priority | status | question | safe default | trigger / close condition | owner | evidence |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `SDM-000-sequence-0-control-framework` | `P0` | `closed_2026_07_12` | Does the charter, consumer scope, baseline, assessment-independence method, vocabulary/status scheme, decision process, and agent protocol provide acceptable control for the program? | Sequence 1 read-only assessment may proceed; implementation remains gated. | **Triggered/closed:** accepted by the program owner on 2026-07-12. | Program owner | [ADR-000](ADR-000-SEQUENCE-0-CONTROL-FRAMEWORK.md) |

## Routine Reassessment Gates

These gates define Sequence 1 questions. They should be investigated in the
listed order because later consumer semantics depend on the earlier authority,
identity, grain, and time decisions.

| gate | priority | status | question | safe default | trigger / close condition | owner | evidence |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `RTN-001-activity-template-authority` | `P0` | `closed_2026_07_13` | Which activities, templates, versions, assignments, permissions, and declared roles independently define routine receipt and stocktake eligibility? | Use the accepted role map; do not implement semantic declarations without a separate build contract. | **Triggered:** independent local-mirror profile completed 2026-07-12. **Closed:** inventory-staff clarification accepted on 2026-07-13. | Routine domain + reference owner | [ADR-001](ADR-001-ROUTINE-ACTIVITY-TEMPLATE-SEMANTIC-ROLES.md), [RTN-001 assessment](../provenance/rtn001_routine_activity_template_authority_assessment_2026-07-12.md) |
| `RTN-002-holder-and-source-meaning` | `P0` | `closed_2026_07_13` | Do accepted routine receipt and stocktake rows support target HF as stock holder, and what exactly do source MU, assignment org unit, reporting team, stock org unit, and route/group represent? | Use accepted ADR-002 meanings. Preserve invoice rows under the separate parked disposition with no routine stock effect. | **Triggered:** RTN-001 closed 2026-07-13. **Closed:** program-owner operational meanings and consistent local-mirror source/reference evidence accepted 2026-07-13. Receipt is accountable MU warehouse to target HF, issuer-recorded on the HF's behalf; stocktake is target-HF selected-month closing balance. | Routine business + reference owner | [ADR-002](ADR-002-ROUTINE-HOLDER-SOURCE-AND-STOCKTAKE-PERIOD.md), [holder/source assessment](../provenance/rtn002_routine_holder_source_assessment_2026-07-13.md), [invoice assessment](../provenance/rtn002_invoice_temporal_identity_assessment_2026-07-13.md) |
| `RTN-003-product-applicability-and-uom` | `P0` | `active_unit_confirmation` | Are product identity, applicability, category context, base unit, and conversions complete and durable for the intended routine population? | Preserve all nine routine product identities and raw quantities. Retain named RDT/artesunate rules as bounded evidence; do not certify ACT/primaquine cross-context arithmetic while their physical unit is `current_convention_unit`. Do not infer product applicability. | **Triggered:** RTN-002 closed 2026-07-13. **Profiled:** fresh source maps all categories, but ACT receipt unit is unnamed and primaquine receipt strip-of-10 versus stocktake tablet may require multiplier 10. **Close:** ACT/primaquine physical units and multipliers are accepted or explicitly excluded; applicability is classified and routed. | Supply product owner | [RTN-003 assessment](../provenance/rtn003_routine_product_uom_applicability_assessment_2026-07-13.md), [product/unit bridge](../../contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md) |
| `RTN-004-monthly-snapshot-policy` | `P0` | `open_profile_evidence_from_rtn_002` | Does the current duplicate aggregation and latest-platform-state selection represent the intended monthly stock observation and correction policy? | Keep the checked selector for current outputs; retain all competing evidence and do not call selection reconciliation. Operational staff may review/correct month-selection errors, but analytics must not infer supersession until its upstream representation is accepted. | **Profile evidence:** RTN-002 found 778 competing HF/month groups. **Trigger:** Sequence 1 snapshot assessment. **Close:** grain, duplicate meaning, operational correction representation, precedence, late edit, and supersession rules are accepted. | Routine business owner | [ADR-002](ADR-002-ROUTINE-HOLDER-SOURCE-AND-STOCKTAKE-PERIOD.md), [routine handoff](../../contracts/SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md) |
| `RTN-005-time-and-period-semantics` | `P0` | `open_with_period_meaning_accepted` | What do business date/month, physical observation time, created time, modified time, closed period, and correction effective time mean? | Preserve ADR-002: selected month is the closing-balance reporting period; current first-of-month storage is a month key; physical count time is unknown. Do not claim as-of state from created/modified time. | **Partial evidence/decision:** selected-month meaning accepted in ADR-002. **Trigger:** Sequence 1 time assessment. **Close:** the full time model is accepted with late/corrected submission behavior. | Routine business owner | [ADR-002](ADR-002-ROUTINE-HOLDER-SOURCE-AND-STOCKTAKE-PERIOD.md), [routine handoff](../../contracts/SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md) |
| `RTN-006-receipt-coverage-and-allocation` | `P0` | `open_not_profiled` | Are recorded routine receipts complete enough for each intended calculation, and how should receipts be allocated across periods and multiple top-ups? | Preserve recorded receipts in the existing `(previous, current]` month window; label absence as no recorded receipt evidence. | **Trigger:** before changing apparent-consumption or multi-period position logic. **Close:** coverage/selection/allocation rules and unsupported claims are accepted. | Routine supply operations owner | [Routine consumer exploration](../../provenance/task28_routine_inventory_consumer_contract_exploration_2026-07-04.md) |
| `RTN-007-expected-population-completeness` | `P0` | `open_missing_product_applicability_authority` | What is the expected HF/product/period population, and how are not expected, missing, late, pending, inapplicable, and reported states represented? | Keep completeness outside current inventory inference; do not create zero stock/consumption for missing reports. Product absence is neither zero nor inapplicable without authority. | **Profile evidence:** RTN-003 found form-level HF scope and global option lists but no accepted HF-product applicability authority. **Trigger:** before any complete monitoring or management population view. **Close:** source authority, denominator grain, applicability, and as-of status contract are accepted. | Routine monitoring + reference owner | [RTN-003 assessment](../provenance/rtn003_routine_product_uom_applicability_assessment_2026-07-13.md), [HF completeness worksheet](../../../upstream/HF_REPORTING_COMPLETENESS_SOURCE_AUTHORITY_WORKSHEET.md) |
| `RTN-008-negative-and-gap-interpretation` | `P1` | `open_not_profiled` | How should negative inference and nonconsecutive stocktake gaps be interpreted and routed? | Retain signed negatives as investigation evidence; exclude nonconsecutive gaps from finalized inference. | **Trigger:** before consumer contract or changed inference logic. **Close:** accepted semantics preserve raw signed evidence and define any display/workflow treatment. | Routine monitoring owner | [Routine consumer exploration](../../provenance/task28_routine_inventory_consumer_contract_exploration_2026-07-04.md) |

## Shared Position And Policy Gates

| gate | priority | status | question | safe default | trigger / close condition | owner | evidence |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `POS-001-current-stock-meanings` | `P1` | `open` | Which separate products are required for selected-period stock, latest-reported stock, and as-of position, and what age/reporting status accompanies each? | Use the qualified term `current side of selected consecutive period`; do not aggregate months as current stock. | **Trigger:** Sequence 4 or any management current-stock request. **Close:** time/population semantics and consumer defaults are accepted. | Management + routine monitoring owner | [Dashboard contract](../../contracts/SUPPLY_AMDD_BOUNDARY_DASHBOARD_PRESENTATION_CONTRACT.md) |
| `POS-002-campaign-opening-reset-authority` | `P1` | `open` | Does an AMDD target-visit boundary establish an official routine opening/reset balance, and from what effective time? | Keep it as an analytical campaign boundary only. | **Trigger:** before a shared multi-period position or ledger-like projection. **Close:** management accepts or rejects opening/reset authority with correction and coverage rules. | Routine + AMDD management owner | [Boundary interface](../../contracts/SUPPLY_AMDD_ROUTINE_CAMPAIGN_BOUNDARY_INTERFACE_CONTRACT.md) |
| `POS-003-shared-fact-families` | `P1` | `open_after_sequences_1_2` | Which shared logical facts are justified: observation, movement, adjustment/correction, and stock decision? | Keep current routine and AMDD handoffs separate and do not create a unified physical fact. | **Trigger:** Sequence 3. **Close:** conceptual grains, identities, provenance, time, and allowed derivations are accepted. | Stock-domain owner | [Charter](../charter/STOCK_DOMAIN_MODELING_CHARTER.md) |
| `POL-001-stockout-near-stockout` | `P1` | `open` | What qualifies as stockout and near stockout for each consumer, using which position, horizon, demand basis, and policy version? | Treat Task39 classifications as investigative candidates only. | **Trigger:** before certifying routine monitoring or management risk metrics. **Close:** policy contract and test cases are accepted. | Supply policy + monitoring owner | [Dashboard contract](../../contracts/SUPPLY_AMDD_BOUNDARY_DASHBOARD_PRESENTATION_CONTRACT.md) |
| `POL-002-replenishment-need` | `P1` | `open` | Is replenishment need observed, policy-calculated, or user-decided; how are target stock, lead time, safety stock, packs, and approval represented? | Do not calculate or label a recommended delivery quantity. | **Trigger:** before replenishment planning. **Close:** policy and decision fact contracts are accepted. | Supply planning owner | [Glossary](../glossary/STOCK_DOMAIN_GLOSSARY.md) |
| `OPS-001-routine-refresh-readiness` | `P1` | `open_profiled` | What refresh SLA, dependency replay rule, as-of watermark, and readiness status must routine stock consumers receive while operational source rows grow periodically? | Treat every result as valid only at its recorded source and materialization watermarks; do not certify current/latest stock from object names alone. | **Trigger:** before a routine consumer contract, production refresh orchestration, or certified current/latest stock view. **Close:** replay dependencies, freshness SLA, visible watermarks/status, and failure behavior are accepted and checked. | Analytics operations + routine consumer owner | [RTN-001 assessment](../provenance/rtn001_routine_activity_template_authority_assessment_2026-07-12.md), [local mirror workflow](../runbooks/LOCAL_MIRROR_WORKFLOW.md) |

## Accountability, Correction, And Extension Gates

| gate | priority | status | question | safe default | trigger / close condition | owner | evidence |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `AMDD-001-store-point-closeout` | `P1` | `open_missing_components` | Which opening, inbound, invoice, transfer, issue, return, stocktake, and adjustment components are required for complete store-point closeout? | Report Task35 component status only; do not claim final closeout. | **Trigger:** before campaign accountability-room certification. **Close:** each component is accepted, explicitly unnecessary, or classified as a missing source fact. | AMDD operations owner | [AMDD work plan](../../provenance/task31_amdd_inventory_accountability_work_plan_2026-07-09.md) |
| `AMDD-002-direct-hf-movement-alias-uom` | `P1` | `carried_from_upstream` | What are the lane-safe product/UOM meanings for direct-HF `MRDT`, `DRDT`, `PMQ`, and `DRDT25` movement aliases? | Keep the 43 affected rows visible and non-stock-effect-ready. | **Trigger:** before consuming those rows in accepted calculations. **Close:** close upstream `amdd_hf_movement_alias_unit_confirmation` and patch the product bridge deliberately. | Supply product + AMDD owner | [Upstream gate register](../../../upstream/DECISION_GATE_REGISTER.md) |
| `COR-001-issue-case-lifecycle` | `P1` | `open` | What is the operational case grain and lifecycle, and how do analytical issues relate to cases, contacts, explanations, corrections, reconciliation, and closure? | Keep Task37 issue classes immutable analytics rows; do not call them cases. | **Trigger:** before a correction/reconciliation work queue. **Close:** lifecycle, ownership, history, and linkage contracts are accepted. | Reconciliation operations owner | [Reporting projection contract](../../contracts/SUPPLY_AMDD_ROUTINE_BOUNDARY_REPORTING_PROJECTION_CONTRACT.md) |
| `COR-002-corrective-action-facts` | `P1` | `open` | How does a future DataRun corrective-action submission link to an issue/position and affect current interpretation without rewriting source facts? | Add no overlay and mutate no historical facts. | **Trigger:** before ingesting a corrective-action template. **Close:** source, identity, linkage, effective-time, precedence, and audit contracts are accepted. | Reconciliation + source contract owner | [Charter](../charter/STOCK_DOMAIN_MODELING_CHARTER.md) |
| `EXT-001-case-stock-correlation` | `P2` | `carried_from_upstream` | What reference identity and scope are required before supply/surveillance correlation? | Keep correlation out of the stock-domain program's active path. | **Trigger/close:** as defined by upstream `case_stock_overlap_reference_slice_boundary`. | National management + reference owner | [Upstream gate register](../../../upstream/DECISION_GATE_REGISTER.md) |

## Closed Or Stale External Gate Note

The upstream `amdd_stocktake_unit_confirmation` row is documented as open, but
[Task40](../../provenance/task40_amdd_stocktake_uom_gate_closure_2026-07-12.md)
and the current product bridge record closure for the active AMDD HF-boundary
path. This is a documentation reconciliation finding, not a newly opened stock
domain gate. It must not be confused with the still-open direct-HF movement
alias/UOM gate.

## Next Gate

`SDM-000-sequence-0-control-framework`,
`RTN-001-activity-template-authority`, and
`RTN-002-holder-and-source-meaning` are closed. The active gate is
`RTN-003-product-applicability-and-uom`.
