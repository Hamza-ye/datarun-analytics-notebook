# Task 25: Routine Stocktake Snapshot Selection Build Plan

Date: 2026-07-03

Status: built and checked in `datarun_meta`.

## Purpose

Build the first routine inventory-path SQL surface after the accepted handoff
contract:

```text
supply_work.supply_routine_stocktake_snapshot_selection
```

This surface selects one stocktake snapshot per HF/product/month from accepted
routine stocktake detail rows. It does not infer consumption, build BI output,
create zero rows for missing reports, or consume the parked completeness
candidate.

## Sequence From Current Standing

1. Build selected stocktake snapshots.
2. Check selected snapshot grain, row conservation, selector behavior, warning
   visibility, and dependency isolation.
3. Commit the selected snapshot surface and checks.
4. Build routine inventory movement handoff rows from accepted receipts plus
   selected stocktake snapshots.
5. Commit the movement handoff.
6. Build inferred/apparent consumption only after selected snapshots and
   receipt handoff rows are checked.
7. Pause before BI outputs, completeness/readiness dependency, campaign
   inventory, ICCM stock work, or generalized inventory naming.

## Output Grain

One selected stocktake snapshot per:

```text
target_hf_code + product_key + business_month
```

Submission-level aggregation grain inside the build:

```text
target_hf_code + product_key + business_month + submission_uid
```

Duplicate product rows inside one submission are summed before selecting the
monthly snapshot.

## Accepted Input Tables

Use only:

- `supply_work.supply_routine_stock_product_quantity_projection`
- `supply_work.supply_routine_stock_movement_observed_detail`

Do not consume:

- `supply_work.supply_hf_reporting_completeness_month_mvp`
- AMDD/campaign surfaces
- ICCM surfaces
- archived legacy JSON-path facts, period marts, or ledger trials
- removal-bound objects

## Eligibility Rules

Input stocktake detail rows are eligible when:

```sql
movement_type = 'stocktake'
AND authority_status IN ('valid', 'valid_with_warning')
AND product_quantity_eligible_flag = true
```

The current profile has zero unresolved authority rows and zero unresolved or
ineligible product quantity rows. If unresolved or ineligible rows appear in a
future run, they are not selected into the core snapshot output and must be
reported by the check.

`valid_with_warning` rows remain eligible. Their warning context stays visible.

## Selection Order

Select the latest platform submission state for each HF/product/month:

```sql
ORDER BY
    submission_last_modified_date DESC,
    root_event_created_at DESC,
    submission_uid DESC
```

`submission_last_modified_date` is
`public.data_submission.last_modified_date` carried by the observed detail
surface. It is not a build timestamp.

The output must carry:

- selected `submission_uid`
- selected `business_date`
- selected `business_month`
- `submission_created_date`
- `submission_last_modified_date`
- `root_event_created_at`
- selected detail row count
- competing submission count
- selected duplicate product row flag/count
- created-order disagreement flag

## Period State

The first inventory-path build owns simple calendar period state:

```text
period_state = 'open'   when business_month >= date_trunc('month', CURRENT_DATE)
period_state = 'closed' when business_month <  date_trunc('month', CURRENT_DATE)
```

Open periods are selected and retained, but any later finalized inference
output must exclude them by default.

## Warning And QA Columns

The snapshot selection output should carry compact status, not a large audit
surface.

Required warning/status fields:

- `authority_status`
- `target_hf_status`
- `business_date_quality_flag`
- `period_state`
- `selected_submission_detail_row_count`
- `competing_submission_count`
- `duplicate_product_rows_in_submission_flag`
- `created_order_disagreement_flag`
- `snapshot_selection_status`

Suggested `snapshot_selection_status` values:

- `selected`
- `selected_with_warning`

Blocking unresolved/ineligible rows are not selected into this output; the
check must report them.

## Check Requirements

The check script must prove:

1. output grain has no duplicate `target_hf_code + product_key + business_month`
   rows;
2. selected row count equals the count of eligible stocktake
   HF/product/month groups from the product quantity projection;
3. every selected row points to one selected submission snapshot;
4. selected base-unit balance equals the sum of eligible detail rows inside the
   selected submission for the same HF/product/month;
5. `valid_with_warning` rows remain visible;
6. unresolved or ineligible stocktake rows are counted and reported;
7. open-period rows are carried with `period_state = 'open'`;
8. created-order disagreement rows are visible;
9. no dependency exists on parked completeness, AMDD/campaign, ICCM, archived,
   or removal-bound objects.

## Expected Current Profile

The accepted contract profile expects approximately:

| evidence | count |
| --- | ---: |
| eligible stocktake detail rows | 36,498 |
| selected stocktake snapshots | 28,364 |
| selected current calendar-month snapshots | 56 |
| selected snapshots with date warnings | 11,073 |
| selected snapshots with future dates | 26 |
| selected snapshots with pre-2026 dates | 81 |

These are live evidence, not permanent thresholds. Checks should assert
contract invariants, not exact historical counts.

## Stop Points

Stop before writing later SQL if any of these appear:

- unresolved or product-ineligible stocktake rows are nonzero and cannot be
  kept out of the selected core output cleanly;
- the selected snapshot grain requires a different holder than `target_hf_code`;
- period state needs reporting denominator/completeness logic rather than the
  accepted simple calendar rule;
- selected snapshot semantics need to consume the parked completeness candidate.

No open question blocks the selected stocktake snapshot build.

## Build And Check Result

Build:

- [42_build_supply_routine_stocktake_snapshot_selection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/42_build_supply_routine_stocktake_snapshot_selection.sql)

Check:

- [43_check_supply_routine_stocktake_snapshot_selection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/43_check_supply_routine_stocktake_snapshot_selection.sql)

Database table:

```text
supply_work.supply_routine_stocktake_snapshot_selection
```

Executed on 2026-07-03 against `datarun_meta`.

| period_state | snapshot_selection_status | selected snapshots |
| --- | --- | ---: |
| closed | selected | 13,034 |
| closed | selected_with_warning | 15,248 |
| open | selected_with_warning | 82 |

Check result:

| check | result |
| --- | --- |
| selected snapshots | 28,364 |
| duplicate selection keys | 0 |
| duplicate HF/product/month grain | 0 |
| row count vs eligible HF/product/month groups | matched |
| modified-date selection recomputation | matched |
| blocking stocktake input rows | 0 |
| missing required values | 0 |
| invalid snapshot selection statuses | 0 |
| period-state mismatch | 0 |
| hidden warning conditions | 0 |
| missing source event or product quantity keys | 0 |
| check failures | 0 |

The selected surface includes open-period rows as nonfinal status. Under the
accepted contract, later finalized inference output must exclude
`period_state = 'open'` by default.
