# Work Schema Disposition Audit

Date: 2026-07-02

Status: hard disposition audit under
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

Read-only check:
[03_check_work_schema_disposition.sql](/home/hamza/datarun_analytics/scripts/upstream/03_check_work_schema_disposition.sql).

Disposition values:

- `candidate`: current candidate for the durable upstream/reference path.
- `removal_bound`: not a candidate and not allowed as input to new work.

There is no evidence-only or superseded class. If new work still needs a
`removal_bound` object, the candidate path has failed and must be fixed before
more surfaces are added.

## Supply Work

| object | disposition | reason | next action |
| --- | --- | --- | --- |
| `supply_work.supply_routine_stock_event_fact_canonical` | `candidate` | Canonical observed stock event projection from `events` + `tall_canonical`; uses a temporary projection stage during build. | Keep as the active observed-work candidate until the durable observed-work surface is accepted. |
| `supply_work.supply_routine_authority_exception` | `candidate` | Small controlled exception artifact. | Keep only if converted into the curated exception layer. |
| `supply_work.supply_routine_authority_exception_active` | `candidate` | Current active view over controlled exceptions. | Keep only as exception-layer view. |
| `supply_work.supply_routine_ledger_join_trial_canonical` | `candidate` | Current canonical join candidate for stock detail rows plus authority context. | Must be renamed/reframed before durable promotion; "trial" is not a durable surface name. |
| `supply_work.supply_hf_reporting_observed_overlay` | `candidate` | HF stocktake observed-participation input. | Collapse into observed participation view. |
| `supply_work.supply_hf_reporting_completeness_month_mvp` | `candidate` | Current monitoring completeness output for 2026-01 onward. | Keep only if the declared monitoring-window policy remains accepted. |
| `supply_work.supply_regular_assignment_roster` | `removal_bound` | Old regular-supply assignment enrichment table. Active observed stock work now reads assignment scope from `ref_core.relationship`. | Drop after dependency check; do not use as validation, comparison, or downstream input. |
| `supply_work.supply_regular_stock_canonical_value_projection` | `removal_bound` | Old persistent support table. The active routine observed-work build now uses a temporary projection stage. | Drop after dependency check; do not use as validation, comparison, or downstream input. |
| `supply_work.supply_regular_stock_event_fact_canonical_trial` | `removal_bound` | Old regular-named canonical trial. Replaced by `supply_routine_stock_event_fact_canonical`. | Drop after dependency check; do not use as validation, comparison, or downstream input. |
| `supply_work.supply_regular_stock_event_fact` | `removal_bound` | Legacy JSON-backed observed stock fact. | Drop after dependency check. |
| `supply_work.supply_routine_mu_authority_input` | `removal_bound` | Old combined routine authority input. Its target-HF, source-MU, and target-HF route/group responsibilities have moved to `ref_core.target_list` and `ref_core.relationship`. | Drop after dependency check; do not use as validation, comparison, or downstream input. |
| `supply_work.supply_routine_ledger_join_trial` | `removal_bound` | Legacy join over JSON-backed stock fact. | Drop after dependency check. |
| `supply_work.supply_routine_hf_bridge_review` | `removal_bound` | Decision gate, not a runtime/reference surface. | Move unresolved bridge decisions into identifier bridge/exception path or stop if still needed. |
| `supply_work.supply_hf_reporting_scope_input` | `removal_bound` | Replaced by `ref_core.target_list` for the HF stocktake reporting target-list question. | Build script drops it; do not use it as a downstream input. |
| `supply_work.supply_facility_commodity_period_fact` | `removal_bound` | Downstream mart, not an upstream/reference candidate. | Rebuild later from accepted durable surfaces if still needed. |
| `supply_work.supply_stocktake_completeness_fact` | `removal_bound` | Overlaps with the current HF reporting completeness candidate and is not a separate candidate. | Drop or rebuild later from accepted durable surfaces if still needed. |

Supply stop conditions:

- If `supply_routine_hf_bridge_review` is still needed as a table, the
  identifier-bridge path is incomplete.
- If `supply_routine_mu_authority_input` is still needed as a table, the
  routine receipt authority split failed and must be fixed in `ref_core`.
- If `supply_regular_assignment_roster` is still needed as a table, the
  assignment-scope split failed and must be fixed in `ref_core.relationship`.
- If `supply_facility_commodity_period_fact` or
  `supply_stocktake_completeness_fact` is needed by new work before `ref_core`,
  the domain-output migration path is incomplete.
- If `supply_regular_stock_canonical_value_projection` or
  `supply_regular_stock_event_fact_canonical_trial` is still needed as a table,
  the routine observed-work rename/closure failed and must be fixed before
  building downstream surfaces.

## ICCM Work

| object | disposition | reason | next action |
| --- | --- | --- | --- |
| `iccm_work.iccm_chv_scope_input` | `candidate` | Current CHV identity and catchment assignment-scope candidate. | Collapse into team-position, assignment-scope, and CHV/catchment relationship views. |
| `iccm_work.iccm_tfc_chv_authority_input` | `candidate` | Current TFC target responsibility candidate. | Collapse into TFC/CHV relationship view. |
| `iccm_work.iccm_chv_admin_district_input` | `candidate` | Candidate CHV durable admin-district input from legacy/code-prefix rule. | Collapse into admin relationship/bridge view. |
| `iccm_work.iccm_observed_work_overlay` | `candidate` | Current observed-work overlay from active events and tall canonical. | Collapse into observed participation view. |
| `iccm_work.chv_assignment_roster` | `removal_bound` | Pre-contract roster replaced by `iccm_chv_scope_input`. | Drop after dependency check. |
| `iccm_work.chv_submitted_work_fact` | `removal_bound` | Pre-contract observed fact built from old path. | Rebuild later from `iccm_observed_work_overlay` if needed. |
| `iccm_work.chv_service_volume_month_fact` | `removal_bound` | Downstream mart on old fact chain. | Rebuild later from accepted durable observed-work surface if needed. |
| `iccm_work.chv_stock_pressure_month_fact` | `removal_bound` | Downstream mart on old fact chain. | Rebuild later from accepted durable observed-work surface if needed. |
| `iccm_work.chv_reporting_readiness_month_fact` | `removal_bound` | Old readiness/completeness surface with mixed concerns. | Rebuild later from accepted target-list and observed-participation surfaces if needed. |
| `iccm_work.chv_supervision_visit_fact` | `removal_bound` | Pre-contract support fact. | Rebuild later as a separate observed/target slice if needed. |
| `iccm_work.chv_monthly_tfc_support_fact` | `removal_bound` | Pre-contract TFC support fact. | Rebuild later from accepted TFC/CHV target relationship and observed-participation surfaces if needed. |
| `iccm_work.chv_hf_catchment_support_slice` | `removal_bound` | Pre-contract catchment/HF support slice. | Rebuild later only after a village/catchment/HF relationship contract is accepted. |
| `iccm_work.chv_admin_context` | `removal_bound` | Pre-contract joined admin context. | Rebuild later as a profile view only after relationships are accepted. |

ICCM stop conditions:

- If any new ICCM work needs a `chv_*` removal-bound table, the candidate
  four-table path is incomplete.
- If the current dashboard still needs `chv_*` tables, that is a migration gap,
  not a reason to promote those tables.
- `scripts/iccm/26_profile_iccm_tfc_chv_reference_slice.sql` contains old
  comparison sections that reference removal-bound `chv_*` objects; do not use
  those sections for new candidate work without patching the script.

## Current Direction

Latest DB check result:

- unclassified live work-schema objects: 0
- candidate objects: 10, total size 122 MB
- removal-bound objects: 16, total size 138 MB
- database view dependencies on removal-bound objects: 0

The old `supply_regular_stock_canonical_value_projection` and
`supply_regular_stock_event_fact_canonical_trial` tables are absent from the
database after the routine observed-work rebuild. They remain listed as
`removal_bound` so they cannot re-enter as active surfaces.

Do not add more work-schema objects until the candidate set is collapsed toward
the reference-layer contract. `ref_core.target_list` and `ref_core.relationship`
now cover the routine receipt target-HF, source-MU, and target-HF route/group
authority questions, plus routine assignment-scope enrichment for observed
stock work. The next viable step is to collapse remaining candidate work-schema
objects toward accepted source projections or mark them `removal_bound`.
