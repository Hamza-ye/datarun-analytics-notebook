# Supply Work Area

Date started: 2026-06-29

This folder contains the current supply candidate scripts and routing docs.
Contract docs live under
[contracts/](/home/hamza/datarun_analytics/activities/supply/contracts), and
task notes, profiling notes, investigation notes, and other provenance docs live
under [provenance/](/home/hamza/datarun_analytics/activities/supply/provenance).
Stress-test-derived surfaces are either conformed to the durable layer
convention or explicitly parked as temporary candidates.
Pre-contract and JSON-backed work under
[archive/2026-07-02_legacy_json_path/](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_legacy_json_path)
is removal-bound for the current path.
The retired combined routine authority input scripts under
[archive/2026-07-02_combined_authority_input_retired/](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_combined_authority_input_retired)
are also removal-bound and must not be used as active inputs.
The retired assignment roster scripts under
[archive/2026-07-02_assignment_roster_retired/](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_assignment_roster_retired)
are removal-bound; assignment scope now comes from `ref_core.relationship`.

The durable stock-domain requirements, accepted HF inventory model, and current
consumer path are governed from
[stock_domain/README.md](/home/hamza/datarun_analytics/activities/supply/stock_domain/README.md).
Sequences 0 through 7 and the bounded Sequence 9 semantic products are now
implemented and validated. Older Task36/Task37/dashboard work remains
investigative and does not define the current HF inventory model.

The current authority is upstream:

- [../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md](/home/hamza/datarun_analytics/upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
- [../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md)
- [../upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md](/home/hamza/datarun_analytics/upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md)

Active supply work must keep identity, planned scope, observed work, product
meaning, and downstream metrics separate. Observed submitted values come from
metadata + `public.events` + `public.tall_canonical`, not
`public.data_submission.form_data`.

Supply conformance to the observed-work boundary:

- `supply_work.supply_routine_stock_movement_observed_detail` is the observed-work
  source for routine receipt and stocktake rows. Its canonical-element lineage
  columns mean platform canonical-projection lineage, not domain truth or final
  business authority.
- Event/submission assignment, team, org-unit, activity, and template columns in
  that object are lineage from submitted work. Assignment-scope
  enrichment from `ref_core.relationship` is not carried on this observed
  object.
- Routine target-list membership, MU source authority, assignment-scope
  context, reporting denominators, custody, consumption, and stock-balance
  ledger semantics are not observed-extraction responsibilities.
- Those authority questions are joined separately through `ref_core.target_list`,
  `ref_core.relationship`, and explicit bridges in the movement authority
  projection.

Current standing:

- The current HF inventory path is scripts 70 through 73. It materializes
  accepted routine observations, exceptional routine top-ups, separate AMDD
  visit components, campaign-derived routine opening, positions, bounded
  intervals, latest-position semantics, monthly-change semantics, and the
  bounded reporting-coverage companion. It is validated locally and on
  `postgresql.lab` at explicit adapter watermarks.
- Routine assignment-scope enrichment is not carried by
  `supply_routine_stock_movement_observed_detail`; it is now read by
  `supply_routine_stock_movement_authority_projection`.
- The routine observed, routine authority, routine product quantity, and product
  bridge surfaces now have the intended layer shape. No new routine table family
  is implied by the closure work.
- The routine stocktake snapshot selector and routine inventory movement
  handoff are checked inventory-path candidates under the accepted routine
  inventory/ledger handoff contract.
- The routine inventory period inference is checked for closed consecutive
  stocktake periods and remains labeled as inferred/apparent consumption, not
  source-reported consumption.
- The AMDD campaign observed/detail status candidate now covers the five active
  supply lanes with reference statuses, no-detail submission visibility, and
  product bridge readiness statuses. It is an AMDD inventory/accountability
  input only through the accepted AMDD handoff contract.
- The AMDD inventory/accountability handoff contract is accepted in
  [contracts/SUPPLY_AMDD_INVENTORY_ACCOUNTABILITY_HANDOFF_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_INVENTORY_ACCOUNTABILITY_HANDOFF_CONTRACT.md).
- Task32 AMDD inventory/accountability input profiling is complete in
  [provenance/task32_amdd_inventory_accountability_input_profile_2026-07-09.md](/home/hamza/datarun_analytics/activities/supply/provenance/task32_amdd_inventory_accountability_input_profile_2026-07-09.md).
  It produced no error findings and served as the accepted Task33 input
  boundary.
- Task33 AMDD inventory/accountability handoff is complete in
  [56_build_supply_amdd_inventory_accountability_handoff.sql](/home/hamza/datarun_analytics/activities/supply/scripts/56_build_supply_amdd_inventory_accountability_handoff.sql)
  and
  [57_check_supply_amdd_inventory_accountability_handoff.sql](/home/hamza/datarun_analytics/activities/supply/scripts/57_check_supply_amdd_inventory_accountability_handoff.sql).
  The checked output is
  `supply_work.supply_amdd_inventory_accountability_handoff`.
- Task34 AMDD stocktake policy profiling, contract acceptance, and selected
  snapshot build/check are complete. The accepted contract is
  [contracts/SUPPLY_AMDD_STOCKTAKE_SNAPSHOT_SELECTION_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_STOCKTAKE_SNAPSHOT_SELECTION_CONTRACT.md).
  `activity.start_date/end_date` is accepted as the planned AMDD activity
  window `2026-01-09..2026-01-15` for timing/status only. It is not a row
  exclusion rule and does not select stocktake snapshots.
  `wh_stocktake_hf_901` is shared: it supplies routine HF monthly closing
  observations in routine context and target-HF visit stock observations in
  the accepted AMDD context. Context and party role determine meaning.
- The upstream generic activity/template semantic reference candidate is now
  landed in `ref_core.activity_template_scope`,
  `ref_core.activity_semantic_role`, and
  `ref_core.activity_template_semantic_role`. AMDD has 1 accepted activity
  scope, 5 accepted active template roles, and 3 parked middle-chain template
  roles as rows in those generic surfaces. Downstream AMDD observed/handoff and
  stocktake work should consume those role/status rows instead of hardcoding
  template codes as permanent business logic.
- Downstream AMDD observed/status, inventory handoff, and stocktake profile
  scripts have been patched to consume the accepted generic semantic-role
  candidate where practical. Rebuild/check reruns preserved current row counts
  and review classes: 17,542 observed detail rows, 2,840 submission-status
  rows, 17,631 inventory handoff rows, 43 product issue rows, 89 no-detail
  submissions, 0 stocktake unit-warning rows after product bridge closure, and
  11 target-holder reference issue detail rows.
- Task34 AMDD stocktake snapshot selection is built and checked in
  [59_build_supply_amdd_stocktake_snapshot_selection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/59_build_supply_amdd_stocktake_snapshot_selection.sql)
  and
  [60_check_supply_amdd_stocktake_snapshot_selection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/60_check_supply_amdd_stocktake_snapshot_selection.sql).
  The checked outputs are
  `supply_work.supply_amdd_stocktake_snapshot_selection` and
  `supply_work.supply_amdd_stocktake_snapshot_selection_source`.
- Task35 AMDD reconciliation/accountability candidate contract is accepted in
  [contracts/SUPPLY_AMDD_RECONCILIATION_ACCOUNTABILITY_CANDIDATE_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_RECONCILIATION_ACCOUNTABILITY_CANDIDATE_CONTRACT.md).
- Task35 AMDD reconciliation/accountability candidate is built and checked in
  [61_build_supply_amdd_reconciliation_accountability_candidate.sql](/home/hamza/datarun_analytics/activities/supply/scripts/61_build_supply_amdd_reconciliation_accountability_candidate.sql)
  and
  [62_check_supply_amdd_reconciliation_accountability_candidate.sql](/home/hamza/datarun_analytics/activities/supply/scripts/62_check_supply_amdd_reconciliation_accountability_candidate.sql).
  The checked output is
  `supply_work.supply_amdd_reconciliation_accountability_candidate`.
  Task35 remains retained evidence for the accepted campaign-visit component
  shape; the current stock-domain path no longer pauses on or consumes the
  later Task36/Task37 reporting structure.
- Layer and naming rules are recorded in
  [../upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md](/home/hamza/datarun_analytics/upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md).

Work-schema objects have only two dispositions:

- `candidate`: current candidate for the active durable path in its lane.
- `removal_bound`: not a candidate and not allowed as input to new work.

There is no standing evidence-only or superseded category. If new supply work
still needs a `removal_bound` object, stop and fix the candidate path instead
of carrying the old surface forward.

## Active Scripts

Current bounded HF inventory path:

- [70_build_supply_hf_inventory_lower_layers.sql](/home/hamza/datarun_analytics/activities/supply/scripts/70_build_supply_hf_inventory_lower_layers.sql)
- [71_check_supply_hf_inventory_lower_layers.sql](/home/hamza/datarun_analytics/activities/supply/scripts/71_check_supply_hf_inventory_lower_layers.sql)
- [72_build_supply_hf_inventory_semantic_products.sql](/home/hamza/datarun_analytics/activities/supply/scripts/72_build_supply_hf_inventory_semantic_products.sql)
- [73_check_supply_hf_inventory_semantic_products.sql](/home/hamza/datarun_analytics/activities/supply/scripts/73_check_supply_hf_inventory_semantic_products.sql)

Observed work:

- [22_build_supply_routine_stock_movement_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/22_build_supply_routine_stock_movement_observed_detail.sql)
- [23_check_supply_routine_stock_movement_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/23_check_supply_routine_stock_movement_observed_detail.sql)

Planned assignment/scope and authority:

- [16_create_supply_routine_authority_exceptions.sql](/home/hamza/datarun_analytics/activities/supply/scripts/16_create_supply_routine_authority_exceptions.sql)
- [17_check_supply_routine_authority_exceptions.sql](/home/hamza/datarun_analytics/activities/supply/scripts/17_check_supply_routine_authority_exceptions.sql)

Routine stock movement authority projection:

- [24_build_supply_routine_stock_movement_authority_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/24_build_supply_routine_stock_movement_authority_projection.sql)
- [25_check_supply_routine_stock_movement_authority_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/25_check_supply_routine_stock_movement_authority_projection.sql)

Receipt target-HF identity in this projection now comes from
`ref_core.target_list` with `source_authority_key =
'supply_routine_receipt_scope'`. Receipt source-MU context now comes from
`ref_core.relationship` with
`relationship_type = 'team_position_source_mu_context'`. Receipt target-HF to
MU route/group context comes from `ref_core.relationship` with
`relationship_type = 'target_org_unit_mu_route_group_context'`. Do not call
this a catchment relation in active supply docs; catchment is reserved for
village/population work unless a source explicitly uses it.

AMDD campaign source-authority and value-lane evidence:

- [../upstream/AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/upstream/AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md)
- [../upstream/08_profile_amdd_reference_candidate_shapes.sql](/home/hamza/datarun_analytics/upstream/08_profile_amdd_reference_candidate_shapes.sql)
- [31_build_supply_campaign_team_movement_authority_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/31_build_supply_campaign_team_movement_authority_projection.sql)
- [32_check_supply_campaign_team_movement_authority_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/32_check_supply_campaign_team_movement_authority_projection.sql)
- [34_profile_campaign_movement_value_lanes.sql](/home/hamza/datarun_analytics/activities/supply/scripts/34_profile_campaign_movement_value_lanes.sql)
- [35_profile_supply_product_unit_conventions.sql](/home/hamza/datarun_analytics/activities/supply/scripts/35_profile_supply_product_unit_conventions.sql)

The current AMDD source-authority surface starts upstream from planned
DataRun context: activity/template scope, `assignment.forms`,
`team.form_permissions`, assignment target org units, `team_managed_teams`,
and observed rows only as validation or consumption. The older AMDD campaign
team movement projection remains evidence only until the AMDD reference pass
accepts its holder/store/team relationships. It is not a ledger, stock balance,
closeout, or final custody policy.

Non-AMDD campaign comparison/profiling notes are provenance only for possible
generic campaign promotion. They are not prerequisites for AMDD-specific
source-authority, observed, product, or inventory work.

Product/quantity evidence is projected separately after joining the campaign
authority projection to the product bridge. Do not add product/base-unit
meaning to the campaign authority projection.

Routine and AMDD campaign category values share product meaning. The supply
product/unit bridge is built in this folder and consumed by both routine and
AMDD campaign quantity projections. The current AMDD HF-boundary stocktake
rules are accepted at base multiplier `1` for RDT, PMQ, and ACT-family
stocktake balances. Receipt/movement pack rules remain separate; future
evidence of pack/kit stocktake must add a new scoped bridge rule instead of
reopening the current HF-boundary rule.

Supply product/unit bridge:

- [SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md)
- [36_build_supply_product_unit_bridge.sql](/home/hamza/datarun_analytics/activities/supply/scripts/36_build_supply_product_unit_bridge.sql)
- [37_check_supply_product_unit_bridge.sql](/home/hamza/datarun_analytics/activities/supply/scripts/37_check_supply_product_unit_bridge.sql)
- [provenance/task40_amdd_stocktake_uom_gate_closure_2026-07-12.md](/home/hamza/datarun_analytics/activities/supply/provenance/task40_amdd_stocktake_uom_gate_closure_2026-07-12.md)

Routine stock product quantity projection:

- [38_build_supply_routine_stock_product_quantity_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/38_build_supply_routine_stock_product_quantity_projection.sql)
- [39_check_supply_routine_stock_product_quantity_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/39_check_supply_routine_stock_product_quantity_projection.sql)

This projection joins observed routine stock detail to the product bridge and
keeps raw source quantity beside base-unit quantity. It is not a ledger,
consumption method, completeness surface, or BI mart.

Routine inventory/ledger handoff:

- [SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md)

This accepted contract defines the routine-only handoff boundary for later
selected stocktake snapshots, receipt movement rows, and inferred/apparent
consumption work. It creates no database object.

Routine stocktake snapshot selection:

- [42_build_supply_routine_stocktake_snapshot_selection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/42_build_supply_routine_stocktake_snapshot_selection.sql)
- [43_check_supply_routine_stocktake_snapshot_selection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/43_check_supply_routine_stocktake_snapshot_selection.sql)

This surface selects one routine stocktake snapshot per HF/product/month using
the accepted handoff contract. It is not inferred consumption, completeness, or
BI.

Routine inventory movement handoff:

- [44_build_supply_routine_inventory_movement_handoff.sql](/home/hamza/datarun_analytics/activities/supply/scripts/44_build_supply_routine_inventory_movement_handoff.sql)
- [45_check_supply_routine_inventory_movement_handoff.sql](/home/hamza/datarun_analytics/activities/supply/scripts/45_check_supply_routine_inventory_movement_handoff.sql)

This surface combines accepted routine receipt movement rows and selected
routine stocktake snapshots into one routine-only inventory handoff shape. It
is not inferred consumption, a balance table, completeness, or BI.

Routine inventory period inference:

- [46_profile_supply_routine_inventory_period_inference.sql](/home/hamza/datarun_analytics/activities/supply/scripts/46_profile_supply_routine_inventory_period_inference.sql)
- [47_build_supply_routine_inventory_period_inference.sql](/home/hamza/datarun_analytics/activities/supply/scripts/47_build_supply_routine_inventory_period_inference.sql)
- [48_check_supply_routine_inventory_period_inference.sql](/home/hamza/datarun_analytics/activities/supply/scripts/48_check_supply_routine_inventory_period_inference.sql)

This surface calculates closed-consecutive inferred/apparent routine
consumption periods from the checked movement handoff. It is not
source-reported consumption, a balance ledger, completeness, or BI.

AMDD campaign product quantity projection:

- [40_build_supply_campaign_team_movement_product_quantity_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/40_build_supply_campaign_team_movement_product_quantity_projection.sql)
- [41_check_supply_campaign_team_movement_product_quantity_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/41_check_supply_campaign_team_movement_product_quantity_projection.sql)

This projection joins observed AMDD receipt/return detail rows to campaign
authority context and the product bridge. It keeps movement type, raw source
quantity, and base-unit quantity side by side. It is not a ledger, stock
balance, campaign closeout, custody policy, completeness surface, or BI mart.

AMDD direct holder source-lane evidence and current observed/status candidate:

- [49_profile_supply_amdd_hf_holder_source_lanes.sql](/home/hamza/datarun_analytics/activities/supply/scripts/49_profile_supply_amdd_hf_holder_source_lanes.sql)
- [50_build_supply_amdd_hf_holder_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/50_build_supply_amdd_hf_holder_observed_detail.sql)
- [51_check_supply_amdd_hf_holder_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/51_check_supply_amdd_hf_holder_observed_detail.sql)
- [52_profile_supply_amdd_observed_reference_consumption.sql](/home/hamza/datarun_analytics/activities/supply/scripts/52_profile_supply_amdd_observed_reference_consumption.sql)
- [53_build_supply_amdd_campaign_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/53_build_supply_amdd_campaign_observed_detail.sql)
- [54_check_supply_amdd_campaign_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/54_check_supply_amdd_campaign_observed_detail.sql)

The 49-52 profile/evidence files and old 50/51 HF-holder build pair are parked
evidence. `wh_stocktake_901` is now known to be mixed
`target_holder_snapshot` / `store_point_snapshot` / `classification_issue`
context, not an HF-only lane. `hf_return_904` is a separate damaged/expired
stock removal lane at the targeted HF, not a normal HF return. Team/store and
transfer/invoice templates remain context until their source-authority
questions are accepted upstream.

The `supply_amdd_hf_holder_observed_detail` build/check pair remains parked
because it is HF-holder only and predates the mixed holder/reference pass. Do
not execute or use it as an input to new work.

The current AMDD observed/detail status pair is built by 53/54. It creates:

- `supply_work.supply_amdd_campaign_observed_detail`: 17,542 detail rows across
  the five active AMDD supply lanes.
- `supply_work.supply_amdd_campaign_observed_submission_status`: 2,840 active
  submissions, including 89 no-detail submissions carried at submission grain.

The check passes with no structural errors. It intentionally surfaces three
review/status classes: 11 target-holder reference issue detail rows, 89
no-detail submissions, and 43 accepted direct-HF product issue rows. The former
AMDD stocktake RDT/PMQ unit gate is closed in the product bridge and no longer
appears as a stocktake warning gate.

AMDD inventory/accountability handoff contract:

- [SUPPLY_AMDD_INVENTORY_ACCOUNTABILITY_HANDOFF_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_INVENTORY_ACCOUNTABILITY_HANDOFF_CONTRACT.md)
- [55_profile_supply_amdd_inventory_accountability_inputs.sql](/home/hamza/datarun_analytics/activities/supply/scripts/55_profile_supply_amdd_inventory_accountability_inputs.sql)
- [provenance/task32_amdd_inventory_accountability_input_profile_2026-07-09.md](/home/hamza/datarun_analytics/activities/supply/provenance/task32_amdd_inventory_accountability_input_profile_2026-07-09.md)
- [56_build_supply_amdd_inventory_accountability_handoff.sql](/home/hamza/datarun_analytics/activities/supply/scripts/56_build_supply_amdd_inventory_accountability_handoff.sql)
- [57_check_supply_amdd_inventory_accountability_handoff.sql](/home/hamza/datarun_analytics/activities/supply/scripts/57_check_supply_amdd_inventory_accountability_handoff.sql)
- [provenance/task33_amdd_inventory_accountability_handoff_2026-07-10.md](/home/hamza/datarun_analytics/activities/supply/provenance/task33_amdd_inventory_accountability_handoff_2026-07-10.md)

This accepted contract defines the AMDD-only boundary for stock-effect,
stock-snapshot, and accountability-edge handoff rows from the current 53/54
surfaces. Task32 profiling passed with no error findings. Task33 build/check
passed and created
`supply_work.supply_amdd_inventory_accountability_handoff` with all detail,
issue, warning, and no-detail status rows carried in one surface.

AMDD stocktake snapshot selection policy:

- [58_profile_supply_amdd_stocktake_snapshot_policy.sql](/home/hamza/datarun_analytics/activities/supply/scripts/58_profile_supply_amdd_stocktake_snapshot_policy.sql)
- [provenance/task34_amdd_stocktake_snapshot_policy_profile_2026-07-10.md](/home/hamza/datarun_analytics/activities/supply/provenance/task34_amdd_stocktake_snapshot_policy_profile_2026-07-10.md)
- [SUPPLY_AMDD_STOCKTAKE_SNAPSHOT_SELECTION_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_STOCKTAKE_SNAPSHOT_SELECTION_CONTRACT.md)
- [59_build_supply_amdd_stocktake_snapshot_selection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/59_build_supply_amdd_stocktake_snapshot_selection.sql)
- [60_check_supply_amdd_stocktake_snapshot_selection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/60_check_supply_amdd_stocktake_snapshot_selection.sql)
- [provenance/task34_amdd_stocktake_snapshot_selection_build_2026-07-12.md](/home/hamza/datarun_analytics/activities/supply/provenance/task34_amdd_stocktake_snapshot_selection_build_2026-07-12.md)

The stocktake policy contract is accepted. It uses source business date as the
primary selected-snapshot ordering signal and keeps competing, warning,
out-of-window, and no-detail rows visible. The selected snapshot build passed
with no error findings and created one selected snapshot per holder role,
holder, product, and base unit. The companion source table retains selected
and non-selected submission-level evidence. The next AMDD step is to pause for
the reconciliation/accountability candidate contract before building Task35
aggregate logic.
The profile uses current `public`/handoff evidence as authority. Pivot facts
are compatibility/provenance context only because they are manually synced and
may be stale or absent.

AMDD reconciliation/accountability candidate contract:

- [SUPPLY_AMDD_RECONCILIATION_ACCOUNTABILITY_CANDIDATE_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_RECONCILIATION_ACCOUNTABILITY_CANDIDATE_CONTRACT.md)
- [61_build_supply_amdd_reconciliation_accountability_candidate.sql](/home/hamza/datarun_analytics/activities/supply/scripts/61_build_supply_amdd_reconciliation_accountability_candidate.sql)
- [62_check_supply_amdd_reconciliation_accountability_candidate.sql](/home/hamza/datarun_analytics/activities/supply/scripts/62_check_supply_amdd_reconciliation_accountability_candidate.sql)
- [provenance/task35_amdd_reconciliation_accountability_candidate_2026-07-12.md](/home/hamza/datarun_analytics/activities/supply/provenance/task35_amdd_reconciliation_accountability_candidate_2026-07-12.md)

The Task35 contract is accepted. It defines three candidate lanes:
target-holder visit stock context, distribution-team accountability
comparison, and store-point component status. It explicitly forbids another
detail-grain copy of the handoff and keeps the AMDD/routine campaign-boundary
interface as Task36/future work. The Task35 build/check passed with no errors
and created `9,927` aggregate rows.

AMDD/routine campaign-boundary interface:

- [63_profile_supply_amdd_routine_negative_interface.sql](/home/hamza/datarun_analytics/activities/supply/scripts/63_profile_supply_amdd_routine_negative_interface.sql)
- [SUPPLY_AMDD_ROUTINE_CAMPAIGN_BOUNDARY_INTERFACE_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_ROUTINE_CAMPAIGN_BOUNDARY_INTERFACE_CONTRACT.md)
- [64_build_supply_amdd_routine_campaign_boundary_interface.sql](/home/hamza/datarun_analytics/activities/supply/scripts/64_build_supply_amdd_routine_campaign_boundary_interface.sql)
- [65_check_supply_amdd_routine_campaign_boundary_interface.sql](/home/hamza/datarun_analytics/activities/supply/scripts/65_check_supply_amdd_routine_campaign_boundary_interface.sql)
- [provenance/task36_amdd_routine_campaign_boundary_profile_and_plan_2026-07-12.md](/home/hamza/datarun_analytics/activities/supply/provenance/task36_amdd_routine_campaign_boundary_profile_and_plan_2026-07-12.md)

Task36 is now framed as a campaign-boundary interface, not a negative-only
repair. Routine negatives remain an important review class, but the interface
must also carry zero and positive routine windows where AMDD supplies the
trusted campaign boundary context. The Task36 contract is accepted for build
with user review not done. The build/check passed with no errors and created
`19,308` interface rows. Review findings remain visible: `1,488` routine
negative inferred rows, `4,113` no-AMDD-target-holder-match rows, `432`
holder-match/product-missing rows, and `175` rows carrying damaged/expired
side evidence.

AMDD/routine boundary reporting projection and investigation queue:

- [SUPPLY_AMDD_ROUTINE_BOUNDARY_REPORTING_PROJECTION_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_ROUTINE_BOUNDARY_REPORTING_PROJECTION_CONTRACT.md)
- [66_build_supply_amdd_routine_boundary_reporting_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/66_build_supply_amdd_routine_boundary_reporting_projection.sql)
- [67_check_supply_amdd_routine_boundary_reporting_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/67_check_supply_amdd_routine_boundary_reporting_projection.sql)
- [provenance/task37_amdd_routine_boundary_reporting_projection_2026-07-12.md](/home/hamza/datarun_analytics/activities/supply/provenance/task37_amdd_routine_boundary_reporting_projection_2026-07-12.md)

Task37 is built and checked with no errors. It produced `19,308` BI-ready
reporting projection rows, `65,549` source-trace rows for drilldown, and
`20,462` issue/action queue rows. Headline open issue classes include `2,797`
stockout candidates, `2,236` near-stockout candidates, `371` routine negative
boundary gaps remaining, `4,113` no-AMDD-target-holder matches, `432`
holder-match/product-missing rows, `3,970` AMDD source-component review rows,
and no active product/UOM review rows from the former stocktake unit gate.

AMDD boundary dashboard presentation layer:

- [contracts/SUPPLY_AMDD_BOUNDARY_DASHBOARD_PRESENTATION_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_BOUNDARY_DASHBOARD_PRESENTATION_CONTRACT.md)
- [68_build_supply_amdd_boundary_dashboard_presentation.sql](/home/hamza/datarun_analytics/activities/supply/scripts/68_build_supply_amdd_boundary_dashboard_presentation.sql)
- [69_check_supply_amdd_boundary_dashboard_presentation.sql](/home/hamza/datarun_analytics/activities/supply/scripts/69_check_supply_amdd_boundary_dashboard_presentation.sql)
- [provenance/task39_supply_amdd_boundary_dashboard_presentation_2026-07-12.md](/home/hamza/datarun_analytics/activities/supply/provenance/task39_supply_amdd_boundary_dashboard_presentation_2026-07-12.md)

Task39 is built and checked with no errors. It produced `19,308`
stock-position dashboard rows and `457` MU/product/month summary rows. These
remain investigative Task39 outputs and are not the active stock-domain BI
grain. New HF inventory consumers must use scripts 70 through 73 and their
accepted stock-domain contracts.

Current stock-domain Superset layer:

- [dashboards/apply_supply_hf_inventory_superset_dashboard.py](/home/hamza/datarun_analytics/activities/supply/dashboards/apply_supply_hf_inventory_superset_dashboard.py)
- [dashboards/validate_supply_hf_inventory_superset_dashboard.py](/home/hamza/datarun_analytics/activities/supply/dashboards/validate_supply_hf_inventory_superset_dashboard.py)
- [dashboards/HF_INVENTORY_DASHBOARD_GUIDE.md](/home/hamza/datarun_analytics/activities/supply/dashboards/HF_INVENTORY_DASHBOARD_GUIDE.md)
- [dashboards/HF_STOCK_DASHBOARD_GLOSSARY_AR.md](/home/hamza/datarun_analytics/activities/supply/dashboards/HF_STOCK_DASHBOARD_GLOSSARY_AR.md)
- [dashboards/HF_STOCK_MANAGEMENT_REVIEW_BRIEF.md](/home/hamza/datarun_analytics/activities/supply/dashboards/HF_STOCK_MANAGEMENT_REVIEW_BRIEF.md)
- [stock_domain/provenance/sequence10_hf_stock_management_dashboard_2026-07-14.md](/home/hamza/datarun_analytics/activities/supply/stock_domain/provenance/sequence10_hf_stock_management_dashboard_2026-07-14.md)

The unpublished `HF Stock Use & Position Evidence` draft is dashboard 191 at
`https://analytics.nmcpye.org/superset/dashboard/191/`. It consumes only the
two script-72 semantic products, leads with product/unit-specific apparent
stock use, and cross-filters visual signals to HF evidence. Publication is
pending user review.

Downstream HF malaria service/stock alignment:

- [contract](stock_domain/contracts/HF_MALARIA_SERVICE_ALIGNMENT_CONTRACT.md)
- [build](scripts/74_build_supply_hf_malaria_service_alignment.sql)
- [checks](scripts/75_check_supply_hf_malaria_service_alignment.sql)
- [dashboard automation](dashboards/apply_supply_hf_malaria_service_alignment_dashboard.py)
- [dashboard validation](dashboards/validate_supply_hf_malaria_service_alignment_dashboard.py)
- [Arabic guide](dashboards/HF_MALARIA_SERVICE_ALIGNMENT_GUIDE_AR.md)

The unpublished dashboard 192 at
`https://analytics.nmcpye.org/superset/dashboard/192/` consumes one periodic
HF/stock-interval/comparison-family projection. It uses exact canonical HF
identity and exact overlapping surveillance weeks, then provides national,
governorate, district, and HF cross-filter drill. Strict metrics and
counterfactual exclusion-effect metrics remain separate. No routine source or
routine semantic object is changed by this extension.

Investigative AMDD boundary Superset layer:

- [dashboards/apply_supply_amdd_boundary_superset_dashboard.py](/home/hamza/datarun_analytics/activities/supply/dashboards/apply_supply_amdd_boundary_superset_dashboard.py)
- [dashboards/validate_supply_amdd_boundary_superset_dashboard.py](/home/hamza/datarun_analytics/activities/supply/dashboards/validate_supply_amdd_boundary_superset_dashboard.py)
- [dashboards/SUPPLY_AMDD_BOUNDARY_DASHBOARD_GLOSSARY_EN.md](/home/hamza/datarun_analytics/activities/supply/dashboards/SUPPLY_AMDD_BOUNDARY_DASHBOARD_GLOSSARY_EN.md)
- [provenance/task38_supply_amdd_boundary_superset_dashboard_2026-07-12.md](/home/hamza/datarun_analytics/activities/supply/provenance/task38_supply_amdd_boundary_superset_dashboard_2026-07-12.md)

Task38 created the investigative Superset dashboard
`AMDD/Routine Boundary Investigation` at
`https://analytics.nmcpye.org/superset/dashboard/190/`. It uses only the
checked Task37 projection, issue queue, and source trace tables. Post-install
validation should be rerun when the Superset k8s SSH path is stable.

Next path:

The active path is user review of dashboard 191, followed by Sequence 11
refresh/ownership operationalization. Dashboard 190 and Task36/Task37/Task39
must not be used to revise or validate the active HF stock-domain model.

Completed in `fbbbd66`: lower routine layers now keep observed source values
and authority context separate from product/base-unit meaning.

Completed in `df5947b`: AMDD campaign movement rows now have a checked product
quantity projection through the same product bridge.

1. For the routine inventory path, pause before completeness/readiness
   dependency, BI outputs, ICCM stock work, generalized inventory naming, or any
   decision to infer across nonconsecutive stocktake gaps.
2. If BI-facing routine outputs are needed, define their accepted input and
   status semantics from the checked routine inference surface first.
3. AMDD campaign inventory/accountability has a checked Task33 handoff, a
   checked Task34 selected-stocktake surface, a checked Task35
   reconciliation/accountability candidate, and a checked Task36
   AMDD/routine campaign-boundary interface, and checked Task37 reporting
   projection/source-trace/issue-queue surfaces. Pause before treating
   Task36/Task37 as official routine opening/reset truth or before building
   consumers that collapse review/status columns.
   Direct-HF alias gate rows for `MRDT`, `DRDT`, `PMQ`, and `DRDT25` remain
   visible product issue rows, and reference/no-detail rows remain carried with
   status instead of being dropped. The active sequencing/onboarding surface is
   [task31_amdd_inventory_accountability_work_plan_2026-07-09.md](/home/hamza/datarun_analytics/activities/supply/provenance/task31_amdd_inventory_accountability_work_plan_2026-07-09.md).
   Non-AMDD campaign comparison is relevant only if promoting reusable
   campaign relationships into `ref_core`.

Retired downstream marts:

- [archive/2026-07-02_downstream_marts_retired/](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_downstream_marts_retired)

These scripts are removal-bound. Rebuild period or completeness outputs later
from accepted durable surfaces instead of reusing the old mart path.

Temporary HF reporting completeness downstream candidate:

- [27_profile_supply_hf_reporting_completeness_slice.sql](/home/hamza/datarun_analytics/activities/supply/scripts/27_profile_supply_hf_reporting_completeness_slice.sql)
- [28_build_supply_hf_reporting_completeness_mvp.sql](/home/hamza/datarun_analytics/activities/supply/scripts/28_build_supply_hf_reporting_completeness_mvp.sql)
- [29_check_supply_hf_reporting_completeness_mvp.sql](/home/hamza/datarun_analytics/activities/supply/scripts/29_check_supply_hf_reporting_completeness_mvp.sql)

The HF stocktake reporting denominator now comes from
`ref_core.target_list` with `source_authority_key =
'supply_hf_stocktake_reporting_scope'`. The old
`supply_work.supply_hf_reporting_scope_input` table is removal-bound and is
dropped by the build.

This completeness pair has useful downstream monitoring semantics. It is not
part of the current product or inventory lower-layer path. When the
inventory/ledger handoff is designed, extract or refactor the needed findings
there instead of letting these tables define product, quantity, source
extraction, or ledger behavior.

Removal-bound legacy cleanup gate:

- [26_check_supply_legacy_removal_dependencies.sql](/home/hamza/datarun_analytics/activities/supply/scripts/26_check_supply_legacy_removal_dependencies.sql)
- [30_drop_supply_removal_bound_objects.sql](/home/hamza/datarun_analytics/activities/supply/scripts/30_drop_supply_removal_bound_objects.sql)

## Provenance Notes

- [task31_amdd_inventory_accountability_work_plan_2026-07-09.md](/home/hamza/datarun_analytics/activities/supply/provenance/task31_amdd_inventory_accountability_work_plan_2026-07-09.md)
- [task34_amdd_stocktake_snapshot_policy_profile_2026-07-10.md](/home/hamza/datarun_analytics/activities/supply/provenance/task34_amdd_stocktake_snapshot_policy_profile_2026-07-10.md)
- [task34_amdd_stocktake_snapshot_selection_build_2026-07-12.md](/home/hamza/datarun_analytics/activities/supply/provenance/task34_amdd_stocktake_snapshot_selection_build_2026-07-12.md)
- [task33_amdd_inventory_accountability_handoff_2026-07-10.md](/home/hamza/datarun_analytics/activities/supply/provenance/task33_amdd_inventory_accountability_handoff_2026-07-10.md)
- [task32_amdd_inventory_accountability_input_profile_2026-07-09.md](/home/hamza/datarun_analytics/activities/supply/provenance/task32_amdd_inventory_accountability_input_profile_2026-07-09.md)
- [task30_amdd_hf_holder_source_lane_profile_2026-07-08.md](/home/hamza/datarun_analytics/activities/supply/provenance/task30_amdd_hf_holder_source_lane_profile_2026-07-08.md)
- [task29_amdd_hf_holder_problem_definition_2026-07-07.md](/home/hamza/datarun_analytics/activities/supply/provenance/task29_amdd_hf_holder_problem_definition_2026-07-07.md)
- [task28_routine_inventory_consumer_contract_exploration_2026-07-04.md](/home/hamza/datarun_analytics/activities/supply/provenance/task28_routine_inventory_consumer_contract_exploration_2026-07-04.md)
- [task27_routine_inventory_period_inference_build_plan_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task27_routine_inventory_period_inference_build_plan_2026-07-03.md)
- [task26_routine_inventory_movement_handoff_build_plan_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task26_routine_inventory_movement_handoff_build_plan_2026-07-03.md)
- [task25_routine_stocktake_snapshot_selection_build_plan_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task25_routine_stocktake_snapshot_selection_build_plan_2026-07-03.md)
- [task24_routine_observed_authority_boundary_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task24_routine_observed_authority_boundary_2026-07-03.md)
- [../upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md](/home/hamza/datarun_analytics/upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md)
- [task23_campaign_team_movement_product_quantity_projection_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task23_campaign_team_movement_product_quantity_projection_2026-07-03.md)
- [task22_routine_stock_product_quantity_projection_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task22_routine_stock_product_quantity_projection_2026-07-03.md)
- [task21_supply_product_unit_conventions_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md)
- [task20_campaign_movement_value_lanes_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task20_campaign_movement_value_lanes_2026-07-03.md)
- [task19_itn_phase3_campaign_planned_scope_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task19_itn_phase3_campaign_planned_scope_2026-07-03.md)
- [task18_campaign_team_movement_authority_projection_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task18_campaign_team_movement_authority_projection_2026-07-03.md)
- [task17_drop_supply_removal_bound_objects_2026-07-02.md](/home/hamza/datarun_analytics/activities/supply/provenance/task17_drop_supply_removal_bound_objects_2026-07-02.md)
- [task16_hf_reporting_completeness_mvp_2026-07-02.md](/home/hamza/datarun_analytics/activities/supply/provenance/task16_hf_reporting_completeness_mvp_2026-07-02.md)
- [task15_mvp_gates_and_legacy_cleanup_2026-07-02.md](/home/hamza/datarun_analytics/activities/supply/provenance/task15_mvp_gates_and_legacy_cleanup_2026-07-02.md)
- [task14_close_legacy_json_path_2026-07-02.md](/home/hamza/datarun_analytics/activities/supply/provenance/task14_close_legacy_json_path_2026-07-02.md)
- [task13_routine_stock_movement_authority_projection_2026-07-02.md](/home/hamza/datarun_analytics/activities/supply/provenance/task13_routine_stock_movement_authority_projection_2026-07-02.md)
- [task12_routine_stock_movement_observed_detail_2026-07-02.md](/home/hamza/datarun_analytics/activities/supply/provenance/task12_routine_stock_movement_observed_detail_2026-07-02.md)
- [task8_routine_authority_exceptions_2026-07-02.md](/home/hamza/datarun_analytics/activities/supply/provenance/task8_routine_authority_exceptions_2026-07-02.md)

## Object Disposition

Candidate:

- `supply_work.supply_hf_inventory_build_metadata`
- `supply_work.supply_hf_inventory_routine_observation`
- `supply_work.supply_hf_inventory_routine_topup`
- `supply_work.supply_hf_inventory_amdd_component`
- `supply_work.supply_hf_inventory_campaign_opening`
- `supply_work.supply_hf_inventory_position`
- `supply_work.supply_hf_inventory_interval`
- `supply_work.supply_hf_inventory_latest_position_semantic`
- `supply_work.supply_hf_inventory_monthly_change_semantic`
- `supply_work.supply_routine_stock_movement_observed_detail`
- `supply_work.supply_routine_authority_exception`
- `supply_work.supply_routine_authority_exception_active`
- `supply_work.supply_product_unit_bridge`
- `supply_work.supply_routine_stock_movement_authority_projection`
- `supply_work.supply_routine_stock_product_quantity_projection`
- `supply_work.supply_routine_stocktake_snapshot_selection`
- `supply_work.supply_routine_inventory_movement_handoff`
- `supply_work.supply_routine_inventory_period_inference`
- `supply_work.supply_campaign_team_movement_authority_projection`
- `supply_work.supply_campaign_team_movement_product_quantity_projection`
- `supply_work.supply_amdd_campaign_observed_detail`
- `supply_work.supply_amdd_campaign_observed_submission_status`
- `supply_work.supply_amdd_inventory_accountability_handoff`
- `supply_work.supply_amdd_stocktake_snapshot_selection`
- `supply_work.supply_amdd_stocktake_snapshot_selection_source`
- `supply_work.supply_amdd_reconciliation_accountability_candidate`

Downstream candidate, not an input to the current product/inventory lower-layer
path:

- `supply_work.supply_hf_reporting_observed_overlay`
- `supply_work.supply_hf_reporting_completeness_month_mvp`

Removal-bound and dropped from `datarun_meta`:

- `supply_work.supply_routine_stock_event_fact_canonical`
- `supply_work.routine_stock_canonical_value_projection_stage`
- `supply_work.supply_regular_assignment_roster`
- `supply_work.supply_regular_stock_canonical_value_projection`
- `supply_work.supply_regular_stock_event_fact_canonical_trial`
- `supply_work.supply_regular_stock_event_fact`
- `supply_work.supply_routine_mu_authority_input`
- `supply_work.supply_routine_ledger_join_trial_canonical`
- `supply_work.supply_routine_ledger_join_trial`
- `supply_work.supply_routine_hf_bridge_review`
- `supply_work.supply_hf_reporting_scope_input`
- `supply_work.supply_facility_commodity_period_fact`
- `supply_work.supply_stocktake_completeness_fact`

Do not re-open the JSON-backed path or retired combined authority input for
validation, comparison, or downstream input. Archived files are not candidates
for the current path.
