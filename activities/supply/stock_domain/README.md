# Stock Domain Modeling Program

Date started: 2026-07-12

Status: Sequences 0 through 7 and the bounded Sequence 9 HF consumer layer are
complete on the isolated local mirror and `postgresql.lab`; Sequence 10 has a
technically validated unpublished management dashboard awaiting user review.
The separately contracted downstream HF malaria service/stock alignment is
also built and validated through scripts 74–75 and unpublished dashboard 192.
Routine and AMDD
technology-neutral handoffs are complete through ADR-009 and ADR-017, the
shared conceptual model is accepted through `POS-003`, and the bounded HF time
model closes `POS-001`. The lower layers and three consumer semantic products
pass all checks and reproduce identical business outputs across both
environments at their explicit retained-adapter watermarks. Optional Sequence
8 correction/case workflow remains deferred and nonblocking.

## Purpose

This directory controls the requirements and modeling program for a durable
BI-facing supply/stock operations layer. The program must preserve routine and
campaign source provenance, make stock-domain meaning explicit, and prevent a
dashboard requirement from silently becoming lower-layer business truth.

The governing sequence is:

```text
source evidence
-> reference and identity
-> domain facts
-> derived stock state
-> operational semantics
-> consumer views
-> BI presentation
```

The work is stage-gated. A technically successful build is not, by itself,
acceptance of a business interpretation.

## Active Delivery Boundary

The active objective through Sequences 4–10 is a small, analysable HF inventory
model. It must deliver:

- HF/product stock observations;
- recorded HF receipt/top-up movements;
- campaign-derived official routine opening stock with AMDD context;
- selected-month and latest-reported HF stock projections;
- bounded monthly stock-change/apparent-consumption projections;
- evidence/quality status; and
- complete source trace.

The model retains stocktake, receipt, and damage as separate facts. The
campaign opening and monthly values are derived projections over those facts;
they are not a complete ledger or newly observed combined facts.

Only a concrete missing fact or unresolved meaning required to produce one of
these outputs may stop the active work. Historical campaign topology,
store-point closeout, operational correction workflow, replenishment,
near-stockout policy, reporting due/finality, immutable historical as-of
reconstruction, campaign-room certification, and HF/product applicability
denominators are explicitly nonblocking for this delivery. They remain in the
decision register for their named later triggers.

No additional routine or AMDD assessment gate may be inserted before the HF
thin slice unless implementation exposes a specific unsupported assumption in
the active outputs.

## Active Delivery Invariants

The Sequence 5 contract and Sequences 6–7 checks must prove that:

1. accepted observations and movements conserve their contributing source
   rows and quantities;
2. routine and AMDD provenance never collapse;
3. unit-dependent arithmetic consumes only unit-ready evidence;
4. official routine opening stock equals its traceable, visit-aligned AMDD
   stocktake and receipt components;
5. damage remains a separate fact and is not subtracted twice;
6. missing, competing, excluded, or review-required evidence never becomes
   zero or hidden accepted truth;
7. selection and projection are deterministic under named rule versions;
8. every published quantity drills to its contributing source records; and
9. rebuilds are idempotent and expose source/reference/build watermarks.

## Authority And Relationship To Existing Work

These documents govern the new stock-domain review. They do not replace or
silently amend existing source, reference, supply, or dashboard contracts.

Use existing authority in this order:

1. [Platform canonical source contract](../../../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
2. [Reference list layering contract](../../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md)
3. Accepted domain contracts under [../contracts/](../contracts/)
4. Dated provenance and profile evidence under [../provenance/](../provenance/)
5. This program's accepted decisions and models
6. Consumer-specific semantic and presentation contracts

If this program discovers a conflict with an accepted contract, record the
conflict and decide it explicitly before patching that contract.

## Sequence 0 Documents

- [Modeling charter](charter/STOCK_DOMAIN_MODELING_CHARTER.md)
- [Scope and consumers](charter/STOCK_DOMAIN_SCOPE_AND_CONSUMERS.md)
- [Current-state baseline](discovery/STOCK_DOMAIN_BASELINE_2026_07.md)
- [Routine assessment brief](discovery/ROUTINE_DOMAIN_ASSESSMENT_BRIEF.md)
- [Domain glossary](glossary/STOCK_DOMAIN_GLOSSARY.md)
- [Assertion register](glossary/STOCK_ASSERTION_REGISTER.md)
- [Decision-gate register](decisions/STOCK_DOMAIN_DECISION_GATE_REGISTER.md)
- [Sequence 0 acceptance decision](decisions/ADR-000-SEQUENCE-0-CONTROL-FRAMEWORK.md)
- [Routine semantic-role decision](decisions/ADR-001-ROUTINE-ACTIVITY-TEMPLATE-SEMANTIC-ROLES.md)
- [Routine holder/source decision](decisions/ADR-002-ROUTINE-HOLDER-SOURCE-AND-STOCKTAKE-PERIOD.md)
- [Routine product/unit decision](decisions/ADR-003-ROUTINE-PRODUCT-UNITS-AND-APPLICABILITY-BOUNDARY.md)
- [Routine stocktake selection/correction decision](decisions/ADR-004-ROUTINE-STOCKTAKE-SELECTION-AND-CORRECTION-POLICY.md)
- [Routine time/period decision](decisions/ADR-005-ROUTINE-TIME-PERIOD-AND-ELIGIBILITY-SEMANTICS.md)
- [Routine receipt decision](decisions/ADR-006-ROUTINE-RECEIPT-COVERAGE-ALLOCATION-AND-STATUS.md)
- [Routine HF/month population decision](decisions/ADR-007-ROUTINE-HF-MONTH-POPULATION-AND-REPORTING-STATES.md)
- [Routine negative/gap decision](decisions/ADR-008-ROUTINE-NEGATIVE-RESIDUAL-AND-GAP-TREATMENT.md)
- [Routine handoff and Sequence 1 exit decision](decisions/ADR-009-ROUTINE-DOMAIN-HANDOFF-AND-SEQUENCE-1-EXIT.md)
- [AMDD source-authority/lane-map decision](decisions/ADR-010-AMDD-SOURCE-AUTHORITY-AND-LANE-MAP.md)
- [AMDD holder/counterparty identity decision](decisions/ADR-011-AMDD-HOLDER-COUNTERPARTY-IDENTITY-AND-ROLE.md)
- [AMDD product/quantity/UOM decision](decisions/ADR-012-AMDD-PRODUCT-QUANTITY-AND-UOM-READINESS.md)
- [AMDD stock-observation/selection/correction decision](decisions/ADR-013-AMDD-STOCK-OBSERVATION-SELECTION-AND-CORRECTION.md)
- [AMDD movement-side/effective-time/coverage decision](decisions/ADR-014-AMDD-MOVEMENT-SIDES-EFFECTIVE-TIME-AND-COVERAGE.md)
- [AMDD accountability-component/comparability decision](decisions/ADR-015-AMDD-ACCOUNTABILITY-COMPONENTS-AND-COMPARABILITY.md)
- [AMDD campaign-visit boundary/middle-chain decision](decisions/ADR-016-AMDD-CAMPAIGN-VISIT-BOUNDARY-AND-MIDDLE-CHAIN.md)
- [AMDD handoff and Sequence 2 exit decision](decisions/ADR-017-AMDD-DOMAIN-HANDOFF-AND-SEQUENCE-2-EXIT.md)
- [Accepted shared conceptual model](models/CONCEPTUAL_MODEL.md)
- [Accepted HF inventory time model](models/TIME_AND_POPULATION_MODEL.md)
- [Accepted HF inventory logical contract](contracts/HF_INVENTORY_LOGICAL_CONTRACT.md)
- [Accepted HF inventory semantic contract](contracts/HF_INVENTORY_SEMANTIC_CONTRACT.md)
- [Accepted HF inventory thin slice](provenance/sequence6_hf_inventory_thin_slice_2026-07-14.md)
- [Deployed and validated HF inventory lower layers](provenance/sequence7_hf_inventory_lower_layers_2026-07-14.md)
- [Deployed and validated HF inventory semantic products](provenance/sequence9_hf_inventory_semantic_products_2026-07-14.md)
- [HF stock management dashboard contract](contracts/HF_INVENTORY_DASHBOARD_PRESENTATION_CONTRACT.md)
- [Validated unpublished HF stock management dashboard](provenance/sequence10_hf_stock_management_dashboard_2026-07-14.md)
- [HF stock dashboard guide](../dashboards/HF_INVENTORY_DASHBOARD_GUIDE.md)
- [Arabic HF stock dashboard glossary and user guide](../dashboards/HF_STOCK_DASHBOARD_GLOSSARY_AR.md)
- [HF stock management review brief](../dashboards/HF_STOCK_MANAGEMENT_REVIEW_BRIEF.md)
- [HF malaria service/stock alignment contract](contracts/HF_MALARIA_SERVICE_ALIGNMENT_CONTRACT.md)
- [HF malaria service/stock alignment implementation](provenance/sequence10_hf_malaria_service_alignment_2026-07-14.md)
- [Arabic HF malaria service/stock guide](../dashboards/HF_MALARIA_SERVICE_ALIGNMENT_GUIDE_AR.md)
- [Durable HF inventory build](../scripts/70_build_supply_hf_inventory_lower_layers.sql)
- [Durable HF inventory checks](../scripts/71_check_supply_hf_inventory_lower_layers.sql)
- [HF inventory semantic build](../scripts/72_build_supply_hf_inventory_semantic_products.sql)
- [HF inventory semantic checks](../scripts/73_check_supply_hf_inventory_semantic_products.sql)
- [HF malaria service/stock alignment build](../scripts/74_build_supply_hf_malaria_service_alignment.sql)
- [HF malaria service/stock alignment checks](../scripts/75_check_supply_hf_malaria_service_alignment.sql)
- [Agent working protocol](runbooks/AGENT_WORKING_PROTOCOL.md)
- [Local mirror workflow](runbooks/LOCAL_MIRROR_WORKFLOW.md)
- [Sequence 0 provenance](provenance/sequence0_stock_domain_control_framework_2026-07-12.md)

Sequence 0 was accepted as a usable control framework on 2026-07-12. This does
not accept the unresolved business definitions inside it.

## Program Sequence

| sequence | purpose | entry condition | exit gate | current status |
| ---: | --- | --- | --- | --- |
| 0 | Establish scope, vocabulary, evidence baseline, decisions, and working controls. | Handoff and repository evidence available. | Control framework reviewed; unresolved meanings remain visibly gated. | `accepted_2026_07_12` |
| 1 | Reassess routine supply authority, holder meaning, snapshot policy, time, population, and consumer semantics. | Sequence 0 reviewed. | Routine is accepted as a bounded fact handoff, or its gaps are explicitly classified. | `accepted_2026_07_13` |
| 2 | Reassess AMDD observations, movements, accountability lanes, boundaries, and missing middle-chain facts. | Sequence 1 findings recorded; independent AMDD evidence remains available. | AMDD observed facts, current-configuration topology, historical-topology limitations, and analytical interpretations are explicitly separated. | `accepted_2026_07_14` |
| 3 | Specify the shared stock-domain conceptual model. | Routine and AMDD assessments available. | Every value is classified as observed, referenced, derived, policy-calculated, or user-decided. | `accepted_2026_07_14` |
| 4 | Specify population and time semantics. | Conceptual fact families identified. | For the active HF slice, campaign opening, routine period, selected-month, latest-reported, and evidence-watermark meanings are accepted. | `accepted_2026_07_14` |
| 5 | Specify logical facts and data contracts. | Conceptual and bounded HF time decisions accepted. | For the active HF slice, a reviewer can challenge grain, lineage, time, units, selection, derivation, status, and trace without reading SQL. | `accepted_2026_07_14` |
| 6 | Prove a representative thin vertical slice. | Required contracts accepted for a bounded slice. | Source-to-output trace and representative normal, missing, competing, excluded-unit, campaign-opening, and negative-residual HF cases pass review. | `accepted_2026_07_14` |
| 7 | Implement and validate durable lower layers. | Thin slice accepted. | Active-delivery invariants and deterministic fact/projection replay checks pass. | `implemented_validated_remote_2026_07_14` |
| 8 | Add issue, correction, and reconciliation semantics. | Stable stock-position/issue keys exist. | Lifecycle and non-destructive corrective overlays are accepted. | `deferred_nonblocking_hf_inventory_v1` |
| 9 | Build consumer-specific semantic products. | Shared facts and required status semantics accepted. | Each consumer surface has an accepted purpose, grain, and aggregation contract. | `implemented_validated_remote_2026_07_14` |
| 10 | Build or revise BI surfaces. | Semantic inputs accepted and aggregation-safe. | User review, traceability, defaults, and reconciliations pass. | `unpublished_draft_validated_review_required_2026_07_14` |
| 11 | Operationalize ownership and maintenance. | Production surfaces accepted. | Refresh, monitoring, versioning, deprecation, and runbooks are owned. | `not_started` |

## Current Stop Point

Sequence 1 is closed through ADR-009. Its technology-neutral routine handoff
is accepted as bounded later modeling input, while current physical objects
remain investigative. AMDD-003 is accepted through ADR-010. AMDD-004
identity/context treatments are accepted through ADR-011, covering
configuration-first topology, evidence-qualified store/team cardinality,
selectability, shared stocktake context, campaign-plan/native topology
comparison, routine compatibility, and topology-time limitations. AMDD-005 has
closed through ADR-012 with a version-aware source-labelled unit rule, explicit
stale-shape and incompatible-pair statuses, and a bounded later bridge defect.
AMDD-006 is closed through ADR-013. It accepts the campaign-scoped effective
stock-count date, observation/candidate grains, repeated-row and competition
treatments, a bounded latest-reported projection, and exclusion of transformed
event time from selection semantics. AMDD-007 is closed through ADR-014: four
normal party-context movement lanes are accepted, `DateOnly` is movement-
effective time, invoice voucher date has no accepted business role, and the
middle chain is preserved without stock effect or double counting. AMDD-008
is accepted through ADR-015 with conditional Team/store calculations and
explicit nonnumeric subset/review states. ADR-016 retains Task35's remaining-
consumable stocktake plus campaign-receipt visit boundary, keeps damage
separate, and closes middle-chain treatment without a replacement model.
ADR-017 accepts the AMDD handoff and current-work disposition matrix and closes
Sequence 2. The program owner accepted the shared facts-versus-projections
boundary in `POS-003`, closing Sequence 3 without choosing a physical schema.
The accepted HF time model closes `POS-001` for selected-month,
latest-reported, campaign-opening interval, and watermark meanings. The
separate coverage companion now implements the accepted HF/month and bounded
universal-product denominator without claiming historical as-of reconstruction.
The accepted small HF inventory logical contract closes Sequence 5 without
choosing a universal stock table or reopening source assessment. The accepted
source-to-output thin slice closes Sequence 6. Sequence 7's durable bounded HF
inventory tables pass independent checks and reproduce identical business
fingerprints on the isolated local mirror and `postgresql.lab`. The deployed
standing is explicit: routine adapters end on 2026-07-03 while synced `public`
submissions extend through 2026-07-13, so production refresh readiness remains
owned by `OPS-001`. Pre-existing Task36/Task37 consumer tables and Superset
remain unchanged.
The bounded Sequence 9 latest-position, monthly-change, and reporting-coverage semantic products
are now implemented and validated in both environments without consuming
Task36/Task37 reporting or adding optional Sequence 8 workflow policy.
Sequence 10 now exposes those products through the unpublished dashboard
`HF Stock, Use & Reporting Coverage` (dashboard 191). It leads with exact
expected, submitted, usable, and follow-up HF reporting counts, places bounded
universal-product coverage beside product/unit-specific apparent-use charts,
and drills to the responsible HF evidence. All three datasets, compatible
cross-filters, denominator exclusions, and trace fields pass technical
validation. User presentation review is the current stop point; no additional
source assessment or modeling gate precedes it.

The downstream service-alignment extension now exposes the exact
HF/stock-interval/comparison-family projection and dashboard 192. It uses only
exact canonical HF codes, derives its latest ready month at rebuild time, and
keeps strict management metrics separate from a cross-filterable diagnostic
view of excluded-row effects. It changes no routine object or meaning.

Accepted evidence and handoffs:

- [RTN-001 routine activity/template authority](provenance/rtn001_routine_activity_template_authority_assessment_2026-07-12.md)
- [RTN-002 invoice temporal/identity evidence](provenance/rtn002_invoice_temporal_identity_assessment_2026-07-13.md)
- [RTN-002 routine holder/source evidence](provenance/rtn002_routine_holder_source_assessment_2026-07-13.md)
- [RTN-003 routine product/UOM/applicability evidence](provenance/rtn003_routine_product_uom_applicability_assessment_2026-07-13.md)
- [RTN-004 stocktake selection/correction evidence](provenance/rtn004_routine_stocktake_selection_correction_assessment_2026-07-13.md)
- [RTN-001 through RTN-004 Airbyte dependency audit](provenance/rtn001_to_rtn004_airbyte_dependency_audit_2026-07-13.md)
- [RTN-005 routine time/period evidence](provenance/rtn005_routine_time_period_semantics_assessment_2026-07-13.md)
- [RTN-005 timing-issue quantity/campaign-leakage evidence](provenance/rtn005_timing_issue_quantity_quality_assessment_2026-07-13.md)
- [ADR-005 accepted routine time/period semantics](decisions/ADR-005-ROUTINE-TIME-PERIOD-AND-ELIGIBILITY-SEMANTICS.md)
- [RTN-006 routine receipt coverage/allocation evidence](provenance/rtn006_routine_receipt_coverage_allocation_assessment_2026-07-13.md)
- [ADR-006 accepted routine receipt coverage/allocation semantics](decisions/ADR-006-ROUTINE-RECEIPT-COVERAGE-ALLOCATION-AND-STATUS.md)
- [RTN-007 expected-population/completeness evidence](provenance/rtn007_expected_population_completeness_assessment_2026-07-13.md)
- [ADR-007 accepted HF/month population and reporting states](decisions/ADR-007-ROUTINE-HF-MONTH-POPULATION-AND-REPORTING-STATES.md)
- [RTN-008 negative/gap evidence](provenance/rtn008_negative_gap_interpretation_assessment_2026-07-13.md)
- [RTN-008 reproducible profile](discovery/sql/13_profile_rtn_008_negative_gap_interpretation.sql)
- [ADR-008 accepted negative/gap treatment](decisions/ADR-008-ROUTINE-NEGATIVE-RESIDUAL-AND-GAP-TREATMENT.md)
- [Accepted technology-neutral routine handoff](models/ROUTINE_DOMAIN_FACT_HANDOFF.md)
- [RTN-009 handoff/divergence assessment](provenance/rtn009_routine_handoff_divergence_assessment_2026-07-13.md)
- [RTN-009 current-implementation profile](discovery/sql/14_profile_rtn_009_current_implementation_divergence.sql)
- [ADR-009 routine handoff and Sequence 1 exit](decisions/ADR-009-ROUTINE-DOMAIN-HANDOFF-AND-SEQUENCE-1-EXIT.md)
- [Sequence 2 AMDD assessment brief](discovery/AMDD_DOMAIN_ASSESSMENT_BRIEF.md)
- [AMDD-003 source-authority/lane-map profile](discovery/sql/15_profile_amdd_003_source_authority_lane_map.sql)
- [AMDD-003 source-authority/lane-map assessment](provenance/amdd003_source_authority_lane_map_assessment_2026-07-13.md)
- [ADR-010 accepted AMDD source authority/lane map](decisions/ADR-010-AMDD-SOURCE-AUTHORITY-AND-LANE-MAP.md)
- [AMDD-004 holder/counterparty identity profile](discovery/sql/16_profile_amdd_004_holder_counterparty_identity_role.sql)
- [AMDD-004 holder/counterparty identity assessment](provenance/amdd004_holder_counterparty_identity_role_assessment_2026-07-13.md)
- [AMDD-004 context/cardinality/shared-template profile](discovery/sql/17_profile_amdd_004_context_cardinality_shared_template_compatibility.sql)
- [ADR-011 accepted AMDD holder/counterparty identity roles](decisions/ADR-011-AMDD-HOLDER-COUNTERPARTY-IDENTITY-AND-ROLE.md)
- [AMDD-005 product/quantity/UOM profile](discovery/sql/18_profile_amdd_005_product_quantity_uom_readiness.sql)
- [AMDD-005 product/quantity/UOM assessment](provenance/amdd005_product_quantity_uom_readiness_assessment_2026-07-13.md)
- [ADR-012 accepted AMDD product/quantity/UOM readiness](decisions/ADR-012-AMDD-PRODUCT-QUANTITY-AND-UOM-READINESS.md)
- [AMDD-006 observation/selection/correction profile](discovery/sql/19_profile_amdd_006_observation_selection_correction.sql)
- [AMDD-006 observation/selection/correction assessment](provenance/amdd006_observation_selection_correction_assessment_2026-07-14.md)
- [ADR-013 accepted AMDD stock-observation/selection/correction semantics](decisions/ADR-013-AMDD-STOCK-OBSERVATION-SELECTION-AND-CORRECTION.md)
- [AMDD-007 movement-side/time/coverage profile](discovery/sql/20_profile_amdd_007_movement_sides_time_coverage.sql)
- [AMDD-007 movement-side/time/coverage assessment](provenance/amdd007_movement_sides_time_coverage_assessment_2026-07-14.md)
- [ADR-014 accepted AMDD movement-side/time/coverage semantics](decisions/ADR-014-AMDD-MOVEMENT-SIDES-EFFECTIVE-TIME-AND-COVERAGE.md)
- [AMDD-008 accountability/comparability profile](discovery/sql/21_profile_amdd_008_accountability_components_comparability.sql)
- [AMDD-008 accountability/comparability assessment](provenance/amdd008_accountability_components_comparability_assessment_2026-07-14.md)
- [ADR-015 accepted AMDD accountability components/comparability](decisions/ADR-015-AMDD-ACCOUNTABILITY-COMPONENTS-AND-COMPARABILITY.md)
- [AMDD-009 campaign-boundary/middle-chain review](provenance/amdd009_campaign_boundary_middle_chain_review_2026-07-14.md)
- [ADR-016 accepted AMDD visit boundary/middle-chain disposition](decisions/ADR-016-AMDD-CAMPAIGN-VISIT-BOUNDARY-AND-MIDDLE-CHAIN.md)
- [Accepted technology-neutral AMDD handoff](models/AMDD_DOMAIN_FACT_HANDOFF.md)
- [ADR-017 AMDD handoff and Sequence 2 exit](decisions/ADR-017-AMDD-DOMAIN-HANDOFF-AND-SEQUENCE-2-EXIT.md)
- [Accepted Sequence 3 shared conceptual model](models/CONCEPTUAL_MODEL.md)
- [Accepted Sequence 4 HF inventory time model](models/TIME_AND_POPULATION_MODEL.md)

The unresolved invoice direction remains parked with no routine stock effect.
Routine primaquine uses receipt strip ×10 to tablet and stocktake tablet ×1;
AMDD primaquine remains independently unit-unresolved. Selective-product
applicability remains open under narrowed `REF-001`; due/late/finality is tracked by
`POL-003`. RTN-008 consumed only accepted as-of coverage meanings, not the
parked completeness `_mvp`. RTN-009 adopts no current physical object as the
target model and keeps all RTN-007 exclusions visible. ADR-012 keeps current
AMDD product/UOM objects investigative where they diverge. ADR-013 likewise
keeps the current stocktake selector investigative. ADR-014 does not use
transformed timestamps or `properties_map`, does not grant middle-chain stock
effect, ADR-015 accepts only supported component calculations, and ADR-016
retains the existing visit-boundary concept with narrow corrections. ADR-017
consolidates current work as the starting point. `POS-003` accepts the shared
conceptual model, and the active path is now the bounded HF-inventory time
model, contract, thin slice, and implementation. Other registered gates do not
become prerequisites merely because they remain open. The physical contract
must explicitly choose reuse, narrow correction, companion surface, or
deliberate replacement for current checked work; no blank-slate rebuild is
assumed.
