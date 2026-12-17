# Supply AMDD Routine Campaign Boundary Interface Contract

Date: 2026-07-12

Status: accepted for build on 2026-07-12. User review not done; later review
may patch this narrow interface contract and rerun downstream surfaces.

## Purpose

This contract defines the Task36 AMDD/routine campaign-boundary interface.

It answers this narrow question:

```text
How may accepted AMDD campaign target-holder visit context be carried beside
routine holder/product/month inference windows without mutating routine
inference or pretending AMDD is routine source truth?
```

Task36 is not a negative-only repair. Routine negative inferred/apparent
consumption rows are an important QA class, but the interface must also carry
zero and positive routine windows where AMDD supplies campaign-boundary context.

The domain interpretation behind this slice is:

- AMDD campaign receipt is often the main HF/CHV supply event for the period
  after a campaign.
- Routine receipts are sparse and commonly represent stockout or near-stockout
  top-up/exception deliveries before the next campaign.
- Later campaigns may increase stock for HFs that reached stockout before the
  next campaign.

Those statements are context for the interface. They are not hidden
calculation rules.

This contract does not define final stock truth, routine adjustment,
source-reported consumption, BI output, completeness, a generic campaign model,
or the official routine opening balance.

## Accepted Inputs

Task36 may consume only:

```text
supply_work.supply_routine_inventory_period_inference
supply_work.supply_routine_inventory_movement_handoff
supply_work.supply_routine_stocktake_snapshot_selection
supply_work.supply_amdd_reconciliation_accountability_candidate
supply_work.supply_amdd_stocktake_snapshot_selection
```

Input roles:

| input | role |
| --- | --- |
| `supply_routine_inventory_period_inference` | Routine inferred/apparent period windows and signed inference values. |
| `supply_routine_inventory_movement_handoff` | Routine selected-stocktake source row keys and receipt-window lineage already carried by routine inference. |
| `supply_routine_stocktake_snapshot_selection` | Routine stocktake timing evidence only. |
| `supply_amdd_reconciliation_accountability_candidate` | AMDD target-holder visit context and AMDD candidate quantities. |
| `supply_amdd_stocktake_snapshot_selection` | AMDD activity planned-window metadata. |

Task36 must not consume:

- raw `public.events`, `public.tall_canonical`, pivot facts, or submission JSON;
- AMDD observed detail/handoff rows directly when Task35 already carries the
  accepted aggregate components;
- parked AMDD middle-chain templates as accepted stock effects;
- routine completeness/readiness candidates;
- archived legacy JSON-path, BI, ICCM, or removal-bound objects.

## Required Input Standing

The current profiled standing from
[`63_profile_supply_amdd_routine_negative_interface.sql`](../scripts/63_profile_supply_amdd_routine_negative_interface.sql) is evidence, not a
permanent threshold:

| evidence | count |
| --- | ---: |
| AMDD target visit context rows | 9,076 |
| AMDD target holders | 1,310 |
| AMDD products | 9 |
| AMDD target receipt quantity | 1,509,797 |
| AMDD selected on-arrival quantity | 51,907 |
| AMDD target visit available quantity | 1,316,831 |
| routine inference rows | 19,308 |
| routine negative rows | 1,488 |
| routine holders | 1,124 |
| routine products | 9 |

Accepted AMDD campaign window for the current slice:

```text
planned_start_date: 2026-01-09
planned_end_date: 2026-01-15
campaign_month: 2026-01-01
```

## Output Standing

The first Task36 build should create:

```text
supply_work.supply_amdd_routine_campaign_boundary_interface
```

This table is an interface candidate. It is not a ledger, not a routine
adjustment table, not final AMDD closeout, and not BI.

Required grain:

```text
activity_uid
target_hf_code
stock_org_unit_uid
product_key
base_unit_key
previous_business_month
business_month
```

The output should start from routine period inference rows in or after the AMDD
campaign month and left-join AMDD target-holder visit context. It must preserve
routine rows that do not match AMDD holder/product evidence.

## Period Scope And Relation

For each accepted AMDD campaign activity, derive:

```text
campaign_month = date_trunc('month', planned_start_date)::date
```

Task36 period scope for the current candidate:

```text
routine.business_month >= campaign_month
```

Required `campaign_period_relation` values:

| value | meaning |
| --- | --- |
| `campaign_month_current_snapshot` | Routine current `business_month` is the AMDD campaign month. |
| `post_campaign_month_window` | Routine previous month is the campaign month and current month is the next routine snapshot window. |
| `after_campaign_window` | Routine window starts after the campaign month. |
| `pre_campaign_window` | Routine current month is before the campaign month; should not appear in the scoped output. |
| `crosses_campaign_month` | Routine window cannot be classified by the above rules. |

Current evidence:

| relation | routine rows | negative rows |
| --- | ---: | ---: |
| `campaign_month_current_snapshot` | 11 | 0 |
| `post_campaign_month_window` | 4,110 | 273 |
| `after_campaign_window` | 15,187 | 1,215 |

The first meaningful post-campaign routine window is the
`2026-01-01 -> 2026-02-01` window. AMDD must be used as boundary context for
that window, not as a same-day routine stocktake replacement.

## Holder And Product Join

Primary join:

```text
routine.stock_org_unit_uid = amdd.accountability_holder_uid
AND routine.product_key = amdd.product_key
AND routine.base_unit_key = amdd.base_unit_key
```

Required `amdd_match_status` values:

| value | meaning |
| --- | --- |
| `holder_product_match` | Routine holder/product/base-unit has accepted AMDD target-holder visit context. |
| `holder_match_product_missing` | Routine holder exists in AMDD target-holder context, but the routine product/base-unit does not match an AMDD target visit row. |
| `no_amdd_target_holder_match` | Routine holder does not match AMDD target-holder context. |

No-match rows must stay visible. They are not errors by themselves and must not
be dropped from the interface.

CHV target holders must not be collapsed into routine HF holders without a
separate accepted reference bridge. If a Task36 build needs that bridge, stop
and open the reference-layer question.

## Routine Quantities

Carry routine values as routine values:

| output column | source |
| --- | --- |
| `previous_snapshot_base_unit_quantity` | `supply_routine_inventory_period_inference` |
| `routine_receipt_window_base_unit_quantity` | `receipt_window_base_unit_quantity` from routine inference |
| `current_snapshot_base_unit_quantity` | `supply_routine_inventory_period_inference` |
| `routine_inferred_consumption_base_unit_quantity` | `inferred_consumption_base_unit_quantity` from routine inference |
| `routine_negative_inference_flag` | `negative_inference_flag` from routine inference |
| `routine_inference_status` | `inference_status` from routine inference |
| `routine_receipt_window_status` | `receipt_window_status` from routine inference |

`routine_inferred_consumption_base_unit_quantity` must remain signed. Negative
values must remain visible. Task36 must not cap, overwrite, or reinterpret the
routine value.

Routine receipt-window quantity is sparse exception/top-up evidence in this
interface. It must not be treated as proof that AMDD did not supply the holder,
and a missing routine receipt row must not be treated as proof that no supply
arrived.

## AMDD Quantities

Carry AMDD values as AMDD campaign-boundary context:

| output column | source |
| --- | --- |
| `amdd_target_receipt_quantity` | `target_receipt_quantity` from Task35 target visit context. |
| `amdd_selected_on_arrival_quantity` | `selected_target_on_arrival_snapshot_quantity` from Task35. |
| `amdd_campaign_boundary_available_quantity` | `target_visit_available_quantity` from Task35. |
| `amdd_damaged_expired_removed_quantity` | `damaged_expired_removed_quantity` from Task35, side evidence only. |
| `amdd_component_status` | `component_status` from Task35. |
| `amdd_component_warning_reasons` | `component_warning_reasons` from Task35. |
| `amdd_selected_stocktake_snapshot_status` | `selected_stocktake_snapshot_status` from Task35. |
| `amdd_selected_stocktake_warning_reasons` | `selected_stocktake_warning_reasons` from Task35. |

`amdd_campaign_boundary_available_quantity` is a candidate campaign-boundary
quantity:

```text
amdd_campaign_boundary_available_quantity =
  AMDD selected on-arrival/current consumable quantity
  + AMDD target receipt quantity
```

It is not routine stock truth, not source-reported patient consumption, not
final closeout, and not an automatic routine opening balance. If later work
wants to use it as an official routine opening/reset balance, stop and accept a
new contract for that consuming layer.

`amdd_damaged_expired_removed_quantity` must remain side evidence. It must not
be subtracted from `amdd_campaign_boundary_available_quantity` in Task36.
It is still boundary-relevant evidence: `hf_return_904` may describe
damaged/expired stock from an older campaign or older holder balance cleaned up
during the current campaign visit. Task36 must carry it forward so later
campaign-boundary or legacy-stock cleanup/reconciliation can use it; it is not
discarded just because it is excluded from current consumable visit-stock
arithmetic.

## Signed Routine Inference Class

Task36 must classify routine inference sign without changing the signed value:

| value | rule |
| --- | --- |
| `negative` | `routine_inferred_consumption_base_unit_quantity < 0` |
| `zero` | `routine_inferred_consumption_base_unit_quantity = 0` |
| `positive` | `routine_inferred_consumption_base_unit_quantity > 0` |

The interface should include all three classes. Negative rows are QA signals;
zero and positive rows still matter because AMDD may be the trusted
campaign-boundary context for the period.

## Negative Coverage Band

For rows with `routine_negative_inference_flag = true` and
`amdd_match_status = 'holder_product_match'`, carry a review-only coverage
band:

| value | rule |
| --- | --- |
| `target_receipt_covers_negative_magnitude` | `amdd_target_receipt_quantity >= abs(routine_inferred_consumption_base_unit_quantity)` |
| `campaign_boundary_available_covers_negative_magnitude` | `amdd_campaign_boundary_available_quantity >= abs(routine_inferred_consumption_base_unit_quantity)` |
| `on_arrival_snapshot_covers_negative_magnitude` | `amdd_selected_on_arrival_quantity >= abs(routine_inferred_consumption_base_unit_quantity)` |
| `amdd_quantity_below_negative_magnitude` | none of the above quantities cover the negative magnitude. |
| `not_negative_or_no_holder_product_match` | row is not a matched negative row. |

Coverage is a review classification only. It is not accepted explanation, not
an adjustment, and not proof that the routine row is campaign-caused.

Current evidence for matched negative rows:

| relation | coverage band | rows | negative magnitude |
| --- | --- | ---: | ---: |
| `post_campaign_month_window` | `target_receipt_covers_negative_magnitude` | 153 | 10,279 |
| `post_campaign_month_window` | `campaign_boundary_available_covers_negative_magnitude` | 21 | 647 |
| `post_campaign_month_window` | `on_arrival_snapshot_covers_negative_magnitude` | 3 | 8 |
| `post_campaign_month_window` | `amdd_quantity_below_negative_magnitude` | 60 | 10,865 |
| `after_campaign_window` | `target_receipt_covers_negative_magnitude` | 584 | 41,399 |
| `after_campaign_window` | `campaign_boundary_available_covers_negative_magnitude` | 115 | 3,661 |
| `after_campaign_window` | `on_arrival_snapshot_covers_negative_magnitude` | 7 | 145 |
| `after_campaign_window` | `amdd_quantity_below_negative_magnitude` | 311 | 47,436 |

## Timing Evidence

Task36 must carry enough timing context to avoid pretending the AMDD visit and
routine stocktake are the same event:

- `campaign_month`;
- `planned_start_date`;
- `planned_end_date`;
- `previous_business_month`;
- `business_month`;
- routine previous/current selected business dates where available;
- routine current selected submission created/modified dates where available.

Current evidence shows negative routine current stocktakes are after the AMDD
visit window:

| relation | rows | current business dates | current submission created |
| --- | ---: | --- | --- |
| `post_campaign_month_window` | 273 | 2026-02-01..2026-02-28 | 2026-02-04..2026-05-13 |
| `after_campaign_window` | 1,215 | 2026-03-01..2026-06-01 | 2026-03-29..2026-07-03 |

This means Task36 should classify period relationship, not replace routine
stocktake selection with AMDD visit dates.

## Warning And Issue Policy

Issues surface and do not define the algorithm.

Task36 must carry visible status for:

- routine `inference_status`;
- routine `receipt_window_status`;
- routine `negative_inference_flag`;
- routine warning-bearing source rows through existing routine inference
  status;
- AMDD `component_status`;
- AMDD component and selected-stocktake warning reasons;
- AMDD match status;
- period relation status;
- coverage band for negative matched rows.

Rows must not be excluded only because:

- routine inference is negative;
- routine receipt window has no receipt rows;
- AMDD component status has warning;
- AMDD selected stocktake has warning;
- the row lacks AMDD holder/product match.

Rows may be marked outside core matched-context calculation when:

- product/base-unit is missing from either side;
- AMDD holder/product match is absent;
- the period relation is outside the accepted Task36 scope.

## Required Checks

The Task36 check must prove:

1. output grain is unique at:
   `activity_uid + stock_org_unit_uid + target_hf_code + product_key +
   base_unit_key + previous_business_month + business_month`;
2. output rows equal routine inference rows in scoped campaign/post-campaign
   periods for the accepted AMDD activity;
3. routine inferred/apparent consumption values are copied unchanged;
4. routine negative flags and sign classes match the copied signed values;
5. routine receipt-window values are copied unchanged;
6. AMDD quantities are copied from Task35 only for holder/product/base-unit
   matched rows;
7. no routine value is overwritten by AMDD quantities;
8. `amdd_campaign_boundary_available_quantity` equals Task35
   `target_visit_available_quantity`;
9. `amdd_damaged_expired_removed_quantity` is carried as side evidence and not
   subtracted from boundary available quantity;
10. damaged/expired side evidence is not dropped when AMDD holder/product
    match is present;
11. no parked AMDD middle-chain template, raw source, completeness, BI, ICCM,
    archive, or removal-bound surface is consumed;
12. no rows are dropped for negative, zero, positive, no-routine-receipt, or
    no-AMDD-match status;
13. warning/status columns retain routine and AMDD issue visibility.

Checks should assert contract invariants, not exact historical row counts.

## Stop Points

Stop and ask for review before extending or consuming this layer if Task36
would need to:

- mutate `supply_routine_inventory_period_inference`;
- cap, hide, or relabel negative routine inference values as nonnegative;
- treat AMDD quantities as routine submitted receipt rows;
- make `amdd_campaign_boundary_available_quantity` an official routine opening
  balance;
- subtract `hf_return_904` damaged/expired evidence from AMDD boundary
  available quantity;
- consume `disbursement_invoice_903`, `inbound_receipt_902`, or
  `stock_transfer_905` as accepted stock effects;
- collapse CHV target holders into routine HF holders without an accepted
  reference bridge;
- build BI/completeness outputs from this interface before a downstream
  consumer contract exists.

## Implementation Surface

The SQL implementation of this contract is:

```text
activities/supply/scripts/64_build_supply_amdd_routine_campaign_boundary_interface.sql
activities/supply/scripts/65_check_supply_amdd_routine_campaign_boundary_interface.sql
```
