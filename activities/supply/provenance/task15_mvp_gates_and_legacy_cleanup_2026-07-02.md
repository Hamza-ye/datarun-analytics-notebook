# Task 15 Candidate Gates And Legacy Cleanup

Date: 2026-07-02

## Purpose

Run the current candidate gates without adding hidden assumptions or broad audit
columns.

These checks prove only that generated surfaces still match their declared
contracts:

- source-event and canonical-value coverage.
- generated planned-scope grain.
- unresolved or warning rows staying visible.
- bridge rows routed to a decision path.
- old removal-bound objects having no PostgreSQL dependencies.

They do not prove that every domain decision is complete.

## Freshness Gate Result

Active checks were re-run against `datarun_meta`.

| surface | result |
| --- | --- |
| `supply_routine_authority_exception` | `0` manual exceptions; no conflicting active exceptions. |
| `supply_routine_stock_movement_observed_detail` | `42,218` rows; receipt and stocktake root/detail events match active source events with `0` delta; no missing canonical values, duplicate event/source keys, or missing assignment-scope matches. |
| `supply_routine_stock_movement_authority_projection` | `36,179` detail rows; `0` unresolved authority rows; warnings remain explicit. |

The routine observed-work fact was rebuilt under the durable routine name:
`supply_routine_stock_movement_observed_detail`. The old persistent
`supply_regular_stock_canonical_value_projection` and
`supply_regular_stock_event_fact_canonical_trial` tables are absent from the
database after the rebuild.

The period and stocktake-completeness marts are removal-bound downstream
artifacts. Their scripts are archived and should not be used as active inputs.

Removal-bound closure evidence from earlier checks:

| surface | closure evidence |
| --- | --- |
| `supply_routine_mu_authority_input` | Historical pre-split checkpoint: `2,476` assignment rows, `22` teams, `1,105` target HFs. This combined input is now removal-bound after target-HF, source-MU, and route/group context moved to `ref_core`. |
| `supply_facility_commodity_period_fact` | `27,854` rows; atomic-to-period detail and event deltas were `0` during closure. Date-quality and multi-stocktake flags remained visible. |
| `supply_stocktake_completeness_fact` | `10,584` rows; duplicate keys/grain were `0`; active-scope root/submission delta was `0` during closure. |

## HF Bridge Gate

Historical object:

- `supply_work.supply_routine_hf_bridge_review`

Archived scripts:

- [18_build_supply_routine_hf_bridge_review.sql](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_combined_authority_input_retired/18_build_supply_routine_hf_bridge_review.sql)
- [19_check_supply_routine_hf_bridge_review.sql](/home/hamza/datarun_analytics/activities/supply/archive/2026-07-02_combined_authority_input_retired/19_check_supply_routine_hf_bridge_review.sql)

The review table is removal-bound. Current bridge evidence comes from
`ref_core.target_list` plus `ref_core.identifier_bridge` checks. It does not
patch `dims.dim_health_facilities` and does not insert manual exceptions.

Current result:

| measure | count |
| --- | ---: |
| platform-code HF bridge target org units | 36 |
| assignment rows covered | 84 |
| unresolved rows among them | 10 |
| rows now present in `dims.dim_health_facilities` | 0 |

All `36` rows are still:

```text
dim_hf_current_status = missing_from_dim_health_facilities
decision_gate = decide_dim_patch_or_target_hf_bridge
review_status = pending_dim_hf_patch_or_target_hf_bridge_decision
```

Interpretation:

- if a row later appears in `dims.dim_health_facilities`, rebuild generated
  authority surfaces and the platform-code bridge should disappear.
- if it stays missing, decide later whether it is a facility-dimension patch or
  a reviewed `target_hf_bridge` exception.
- the `10` unresolved rows are also affected by team `1202`; that remains a
  separate source-MU context gate.

## Legacy Cleanup Gate

Added script:

- [26_check_supply_legacy_removal_dependencies.sql](/home/hamza/datarun_analytics/activities/supply/scripts/26_check_supply_legacy_removal_dependencies.sql)
- [30_drop_supply_removal_bound_objects.sql](/home/hamza/datarun_analytics/activities/supply/scripts/30_drop_supply_removal_bound_objects.sql)

Removal-bound objects dropped from `datarun_meta`:

| object | size | status |
| --- | ---: | --- |
| `supply_work.supply_regular_assignment_roster` | 3560 kB | removal-bound assignment roster |
| `supply_work.supply_regular_stock_event_fact` | 46 MB | removal-bound historical artifact |
| `supply_work.supply_routine_mu_authority_input` | 2048 kB | removal-bound combined authority input |
| `supply_work.supply_routine_hf_bridge_review` | 56 kB | removal-bound decision gate |
| `supply_work.supply_routine_ledger_join_trial` | 16 MB | removal-bound historical artifact |
| `supply_work.supply_facility_commodity_period_fact` | 12 MB | removal-bound downstream mart |
| `supply_work.supply_stocktake_completeness_fact` | 9088 kB | removal-bound downstream mart |

PostgreSQL dependency result:

| dependency class | rows |
| --- | ---: |
| view/materialized view/function text references | 0 |
| PostgreSQL rewrite dependencies | 0 |

The work-schema disposition audit also returned `0` unclassified live objects,
`10` candidate objects totaling 122 MB, `9` live removal-bound objects totaling
50 MB, and `0` database dependencies on removal-bound objects.

Gate status:

```text
removed_without_cascade
```

The drop script ran without `CASCADE`. Post-drop supply dependency check found
`0` live supply removal-bound objects and `0` database dependencies.

## Questions for Hamza

None.
