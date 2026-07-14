# Task 27: Routine Inventory Period Inference Build Plan

Date: 2026-07-03

Status: built and checked in `datarun_meta`.

## Purpose

Build the next routine inventory-path SQL surface:

```text
supply_work.supply_routine_inventory_period_inference
```

This surface calculates inferred/apparent routine consumption for closed,
consecutive stocktake periods from the checked movement handoff. It is not
source-reported consumption, a balance ledger, completeness/readiness output,
BI mart, AMDD/campaign path, or ICCM path.

## Sequence From Current Standing

1. Profile checked movement handoff stocktake pairs and receipt windows.
2. Build inferred/apparent period rows for closed consecutive stocktake pairs.
3. Check row count, grain, formula, period exclusion, warning visibility, and
   dependency isolation.
4. Commit the inference surface.
5. For routine continuation, pause before completeness/readiness dependency,
   BI outputs, ICCM stock work, generalized inventory naming, or accepting
   nonconsecutive-gap inference. AMDD inventory or closeout must be opened as a
   separate AMDD-only slice, not folded into this routine inference surface.

## Output Grain

One inferred period row per:

```text
target_hf_code + product_key + business_month
```

where `business_month` is the current selected stocktake month and the previous
selected stocktake month for the same HF/product is exactly one calendar month
earlier.

## Accepted Input Table

Use only:

- `supply_work.supply_routine_inventory_movement_handoff`

Do not consume:

- `supply_work.supply_hf_reporting_completeness_month_mvp`
- AMDD/campaign surfaces
- ICCM surfaces
- archived legacy JSON-path facts, period marts, or ledger trials
- removal-bound objects

## Eligibility Rules

Build rows only for stocktake pairs where:

```sql
current handoff_row_type = 'stocktake_snapshot'
AND previous handoff_row_type = 'stocktake_snapshot'
AND current period_state = 'closed'
AND previous period_state = 'closed'
AND current business_month = previous business_month + interval '1 month'
```

Open-period stocktakes are excluded from this finalized inference surface.

Closed nonconsecutive stocktake gaps are excluded from this standard monthly
output and must remain visible in the check/profile.

## Formula

Use the accepted inferred/apparent consumption formula:

```text
previous selected stocktake balance
+ accepted receipt quantity between selected stocktakes
- current selected stocktake balance
```

Receipt window:

```text
receipt business_month > previous selected stocktake business_month
and receipt business_month <= current selected stocktake business_month
```

Missing receipt rows are treated as zero recorded receipt quantity for the
formula, but they do not prove no supply arrived. The output must carry receipt
window status.

## Required Columns

The output must carry enough evidence for downstream review without becoming a
large audit surface:

- `inventory_period_inference_key`
- `target_hf_code`
- `target_hf_name`
- `stock_org_unit_uid`
- `stock_org_unit_code`
- `stock_org_unit_name`
- `product_key`
- `product_family`
- `base_unit_key`
- `previous_business_month`
- `business_month`
- `period_state`
- `previous_snapshot_base_unit_quantity`
- `receipt_window_base_unit_quantity`
- `current_snapshot_base_unit_quantity`
- `inferred_consumption_base_unit_quantity`
- `receipt_window_status`
- `negative_inference_flag`
- `previous_stocktake_handoff_status`
- `current_stocktake_handoff_status`
- `receipt_warning_row_count`
- `inference_status`
- `previous_stocktake_handoff_key`
- `current_stocktake_handoff_key`
- `receipt_handoff_keys`

`inference_status` should use:

- `inferred`
- `inferred_with_warning`

Use `inferred_with_warning` when an input handoff row is warning-bearing or the
calculated inferred consumption is negative. Keep no-receipt windows visible
through `receipt_window_status` instead of treating them as source proof.

## Profile Evidence

Profile:

- [46_profile_supply_routine_inventory_period_inference.sql](/home/hamza/datarun_analytics/activities/supply/scripts/46_profile_supply_routine_inventory_period_inference.sql)

Executed on 2026-07-03 against `datarun_meta`.

| pair class | rows |
| --- | ---: |
| closed consecutive pair | 19,308 |
| closed nonconsecutive gap | 578 |
| current open nonfinal | 82 |
| no previous snapshot | 8,396 |

Closed consecutive inference profile:

| evidence | count |
| --- | ---: |
| inference windows | 19,308 |
| windows without receipt rows | 19,255 |
| windows with receipt rows | 53 |
| negative inference windows | 1,488 |
| zero inference windows | 10,609 |
| positive inference windows | 7,211 |

These are live evidence, not permanent thresholds. Checks should assert
contract invariants, not exact historical counts.

## Check Requirements

The check script must prove:

1. output grain has no duplicate `target_hf_code + product_key + business_month`
   rows;
2. output row count equals closed consecutive stocktake pairs from the movement
   handoff;
3. no `period_state = 'open'` rows are present;
4. inferred consumption matches the accepted formula;
5. receipt windows use only receipt rows after the previous stocktake month and
   through the current stocktake month;
6. negative inference rows remain visible;
7. no-receipt windows remain visible;
8. warning-bearing input rows remain visible as `inferred_with_warning`;
9. closed nonconsecutive gaps and open rows are counted and reported, not
   silently inferred;
10. no dependency exists on parked completeness, AMDD/campaign, ICCM, archived,
    or removal-bound objects.

## Stop Points

Stop before writing or accepting SQL if any of these appear:

- inference needs completeness/readiness denominator logic;
- nonconsecutive stocktake gaps need interpolation or carry-forward logic;
- open periods need to enter finalized inference;
- negative inference is treated as an automatic failure instead of QA status;
- missing receipts are treated as proof that no supply arrived;
- campaign, ICCM, BI, or generalized inventory naming starts to leak in.

No open question blocks the standard closed-consecutive period inference build.

## Build And Check Result

Build:

- [47_build_supply_routine_inventory_period_inference.sql](/home/hamza/datarun_analytics/activities/supply/scripts/47_build_supply_routine_inventory_period_inference.sql)

Check:

- [48_check_supply_routine_inventory_period_inference.sql](/home/hamza/datarun_analytics/activities/supply/scripts/48_check_supply_routine_inventory_period_inference.sql)

Database table:

```text
supply_work.supply_routine_inventory_period_inference
```

Executed on 2026-07-03 against `datarun_meta`.

| period_state | inference_status | receipt_window_status | negative | rows |
| --- | --- | --- | --- | ---: |
| closed | inferred | has_receipt_rows | false | 2 |
| closed | inferred | no_receipt_rows | false | 5,181 |
| closed | inferred_with_warning | has_receipt_rows | false | 44 |
| closed | inferred_with_warning | has_receipt_rows | true | 7 |
| closed | inferred_with_warning | no_receipt_rows | false | 12,593 |
| closed | inferred_with_warning | no_receipt_rows | true | 1,481 |

Check result:

| check | result |
| --- | --- |
| inference rows | 19,308 |
| closed consecutive stocktake pair count | matched |
| duplicate inference keys | 0 |
| duplicate HF/product/month grain | 0 |
| open-period rows | 0 |
| formula recomputation | matched |
| source handoff recomputation | matched |
| missing required values | 0 |
| hidden warning conditions | 0 |
| negative inference flag mismatch | 0 |
| receipt window status mismatch | 0 |
| missing source handoff keys | 0 |
| check failures | 0 |

This is the checked standard closed-consecutive inferred/apparent consumption
surface. It intentionally excludes open periods and closed nonconsecutive gaps.
The next routine step should pause before completeness/readiness dependency, BI
output, ICCM stock work, generalized inventory naming, or any decision to infer
across nonconsecutive gaps. AMDD inventory or closeout belongs in a separate
AMDD-only slice with its own accepted inputs and status semantics.
