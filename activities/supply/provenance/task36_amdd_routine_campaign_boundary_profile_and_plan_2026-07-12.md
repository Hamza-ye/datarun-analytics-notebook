# Task 36: AMDD/Routine Campaign-Boundary Profile And Plan

Date: 2026-07-12

Status: profiled, accepted for build with user review not done, built, and
checked. Persistent interface table:
`supply_work.supply_amdd_routine_campaign_boundary_interface`.

## Purpose

Task36 should not be framed as only "AMDD fixes routine negatives".

The better framing is an AMDD/routine campaign-boundary interface:

```text
AMDD campaign target-holder visit context
-> routine holder/product/month inference windows
-> visible boundary/context classification
```

Routine negative inferred/apparent consumption remains an important QA class,
but it is not the only reason to build this interface. AMDD appears to be the
more trusted campaign reset/opening/supply boundary for many target holders,
while routine MU receipts are sparse and may represent exceptions or larger
facilities rather than the main supply path between campaigns.

## Upstream Consistency Review

The Task35 correction did not invalidate the active upstream AMDD reference
work.

The active upstream AMDD layer classifies:

- DataRun activity/template scope;
- accepted AMDD activity and template roles;
- target-holder/store-point context candidates;
- `hf_return_904` as damaged/expired removal, not a normal return;
- `wh_stocktake_901` holder role as target-holder/store-point/classification
  status.

It does not define target-holder stocktake as closing stock after receipt, and
it does not define `hf_return_904` subtraction in routine/accountability math.
The corrected Task35 interpretation is therefore downstream inventory semantics,
not a reference-layer reversal.

Minor downstream wording was cleaned so older onboarding text no longer says
"balance comparison" for the current AMDD reconciliation/accountability lane.

## Profile Script

Read-only profile:

```text
activities/supply/scripts/63_profile_supply_amdd_routine_negative_interface.sql
```

Despite the historical filename, the script now profiles the broader
campaign-boundary interface, not only negative rows.

Executed against `datarun_meta` on `192.168.1.210`.

## Build And Check Result

Implementation scripts:

```text
activities/supply/scripts/64_build_supply_amdd_routine_campaign_boundary_interface.sql
activities/supply/scripts/65_check_supply_amdd_routine_campaign_boundary_interface.sql
```

Executed against `datarun_meta` on `192.168.1.210`.

Build result:

- `19,308` interface rows;
- grain: `activity_uid + stock_org_unit_uid + target_hf_code + product_key +
  base_unit_key + previous_business_month + business_month`;
- routine inferred/apparent quantities copied unchanged;
- AMDD target-holder visit context copied from Task35 for holder/product/base
  matches only;
- damaged/expired rows carried as side evidence and not subtracted from AMDD
  campaign-boundary available quantity.

Check result: no errors.

Review findings retained by the check:

| review class | rows |
| --- | ---: |
| routine negative inferred/apparent rows | 1,488 |
| no AMDD target-holder match | 4,113 |
| AMDD holder match but product/base-unit missing | 432 |
| damaged/expired side-evidence rows | 175 |

## Current Input Standing

| surface | rows | holders | products | key quantities |
| --- | ---: | ---: | ---: | --- |
| AMDD target visit context | 9,076 | 1,310 | 9 | receipt 1,509,797; on-arrival 51,907; visit-available 1,316,831 |
| routine period inference | 19,308 | 1,124 | 9 | 1,488 negative rows |

Accepted AMDD campaign window:

```text
planned_start_date: 2026-01-09
planned_end_date: 2026-01-15
campaign_month: 2026-01-01
```

## Routine Period Evidence

Routine inference rows by current `business_month`:

| business_month | rows | negative rows | holders | products |
| --- | ---: | ---: | ---: | ---: |
| 2026-01-01 | 11 | 0 | 2 | 6 |
| 2026-02-01 | 4,110 | 273 | 677 | 9 |
| 2026-03-01 | 4,108 | 269 | 675 | 9 |
| 2026-04-01 | 3,771 | 414 | 629 | 9 |
| 2026-05-01 | 5,104 | 375 | 850 | 9 |
| 2026-06-01 | 2,204 | 157 | 367 | 9 |

Implication: the first meaningful routine window after the January AMDD
campaign is the `2026-01-01 -> 2026-02-01` routine inference window. January
itself has only 11 routine inferred rows and no negative rows.

Negative rows by relation to AMDD campaign month:

| relation | negative rows | holders | products | negative magnitude |
| --- | ---: | ---: | ---: | ---: |
| `post_campaign_month_window` | 273 | 162 | 8 | 22,414 |
| `after_campaign_window` | 1,215 | 502 | 9 | 101,786 |

`post_campaign_month_window` means routine `previous_business_month =
2026-01-01` and current `business_month = 2026-02-01`.

## AMDD Match Evidence

Routine negative rows matched to AMDD target holder/product:

| relation | match status | rows | holders | products | negative magnitude |
| --- | --- | ---: | ---: | ---: | ---: |
| `post_campaign_month_window` | `holder_product_match` | 237 | 133 | 8 | 21,799 |
| `post_campaign_month_window` | `holder_match_product_missing` | 4 | 4 | 2 | 115 |
| `post_campaign_month_window` | `no_amdd_target_holder_match` | 32 | 26 | 7 | 500 |
| `after_campaign_window` | `holder_product_match` | 1,017 | 412 | 9 | 92,641 |
| `after_campaign_window` | `holder_match_product_missing` | 27 | 25 | 5 | 1,351 |
| `after_campaign_window` | `no_amdd_target_holder_match` | 171 | 79 | 8 | 7,794 |

All routine inference rows matched to AMDD target holder/product show that
Task36 must not be negative-only:

| relation | sign | holder-product matched rows |
| --- | --- | ---: |
| `post_campaign_month_window` | negative | 237 |
| `post_campaign_month_window` | positive | 1,494 |
| `post_campaign_month_window` | zero | 1,373 |
| `after_campaign_window` | negative | 1,017 |
| `after_campaign_window` | positive | 5,092 |
| `after_campaign_window` | zero | 5,544 |

## Routine Receipt Scarcity

Routine receipt movements are sparse relative to the routine inference surface:

| business_month | routine receipt rows | holders | products | quantity |
| --- | ---: | ---: | ---: | ---: |
| 2026-01-01 | 4 | 3 | 2 | 255 |
| 2026-02-01 | 6 | 1 | 6 | 63 |
| 2026-03-01 | 16 | 4 | 5 | 405 |
| 2026-04-01 | 123 | 55 | 8 | 25,060 |
| 2026-05-01 | 24 | 7 | 9 | 998 |
| 2026-06-01 | 9 | 6 | 3 | 2,448 |

For routine receipts after the campaign, AMDD holder/product matches are zero
in January, February, and March. The first material AMDD-matched routine
receipt activity appears in April: 62 rows, 46 holders, 7 products, and 22,281
quantity.

Implication: it is plausible that AMDD campaign receipt is the main supply
event for the period after campaign for most holders/products, while routine
receipts are sparse exceptions. Task36 should profile that as a boundary
relationship, not only as a negative-row repair.

Domain note from Hamza on 2026-07-12: routine receipts are usually ordered for
HFs reporting zero stock or approaching stockout before the next campaign. They
are not the main expected HF supply path between campaigns. The next campaign
may then target those HFs with larger stock. This matches the profile evidence
that routine receipts are sparse, but Task36 should carry it as domain context
and visible receipt/top-up evidence, not as a hidden algorithmic rule.

## Timing Evidence

Routine negative current stocktake timing is outside the AMDD campaign visit
window:

| relation | rows | current business dates | current submission created |
| --- | ---: | --- | --- |
| `post_campaign_month_window` | 273 | 2026-02-01..2026-02-28 | 2026-02-04..2026-05-13 |
| `after_campaign_window` | 1,215 | 2026-03-01..2026-06-01 | 2026-03-29..2026-07-03 |

This supports using AMDD as a campaign boundary/context input, not as a same-day
routine stocktake replacement.

## Quantity Coverage Evidence

For matched negative rows, AMDD quantities often cover the routine negative
magnitude, but coverage is evidence only. It is not accepted explanation or
adjustment.

Post-campaign window:

| coverage band | rows | negative magnitude |
| --- | ---: | ---: |
| `target_receipt_covers_negative_magnitude` | 153 | 10,279 |
| `visit_available_covers_negative_magnitude` | 21 | 647 |
| `on_arrival_snapshot_covers_negative_magnitude` | 3 | 8 |
| `amdd_quantity_below_negative_magnitude` | 60 | 10,865 |

After-campaign windows:

| coverage band | rows | negative magnitude |
| --- | ---: | ---: |
| `target_receipt_covers_negative_magnitude` | 584 | 41,399 |
| `visit_available_covers_negative_magnitude` | 115 | 3,661 |
| `on_arrival_snapshot_covers_negative_magnitude` | 7 | 145 |
| `amdd_quantity_below_negative_magnitude` | 311 | 47,436 |

Implementation note: the checked Task36 table names the
`visit_available_covers_negative_magnitude` band
`campaign_boundary_available_covers_negative_magnitude` to match the accepted
contract name `amdd_campaign_boundary_available_quantity`.

## Accepted Task36 Contract Direction

Draft the next contract as:

```text
SUPPLY_AMDD_ROUTINE_CAMPAIGN_BOUNDARY_INTERFACE_CONTRACT.md
```

Status: accepted for build with user review not done at
[../contracts/SUPPLY_AMDD_ROUTINE_CAMPAIGN_BOUNDARY_INTERFACE_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_ROUTINE_CAMPAIGN_BOUNDARY_INTERFACE_CONTRACT.md).
Do not call it a negative adjustment contract.

Accepted candidate inputs should be:

- `supply_work.supply_routine_inventory_period_inference`;
- `supply_work.supply_routine_inventory_movement_handoff`;
- `supply_work.supply_routine_stocktake_snapshot_selection` for stocktake timing
  evidence only;
- `supply_work.supply_amdd_reconciliation_accountability_candidate`;
- `supply_work.supply_amdd_stocktake_snapshot_selection` for AMDD activity
  window metadata.

Primary join candidate:

```text
routine.stock_org_unit_uid = amdd.accountability_holder_uid
AND routine.product_key = amdd.product_key
AND routine.base_unit_key = amdd.base_unit_key
```

Candidate output grain:

```text
activity_uid
routine stock_org_unit_uid / target_hf_code
product_key
base_unit_key
previous_business_month
business_month
```

Required carried quantities:

- routine previous stocktake quantity;
- routine receipt window quantity as sparse exception/top-up evidence;
- routine current stocktake quantity;
- routine inferred/apparent consumption quantity and negative flag;
- AMDD target receipt quantity;
- AMDD selected on-arrival/current consumable stocktake quantity;
- AMDD target visit available quantity;
- AMDD damaged/expired side evidence quantity, carried for possible future
  campaign-boundary or legacy-stock cleanup/reconciliation;
- routine and AMDD status/warning columns.

Candidate classifications:

- `campaign_month_current_snapshot`;
- `post_campaign_month_window`;
- `after_campaign_window`;
- `holder_product_match`;
- `holder_match_product_missing`;
- `no_amdd_target_holder_match`;
- signed routine inference class: `negative`, `zero`, `positive`;
- AMDD quantity coverage band for negative rows only.

## Stop Points

Stop before extending or consuming this layer if Task36 would need to:

- mutate or overwrite routine inferred/apparent consumption;
- hide routine negative QA rows;
- treat AMDD quantities as routine submitted receipt rows;
- treat AMDD target visit available as source-reported patient consumption or
  final closeout;
- use AMDD as the official routine opening balance without a reviewed contract;
- consume parked AMDD middle-chain templates;
- collapse CHV target holders into routine HF holders without a reference
  bridge.

## Next Work

1. User review of the accepted-for-build contract and output is still pending.
2. Use the checked Task36 table as a candidate analytics interface, not as
   official routine opening/reset truth.
3. Pause before building BI-facing consumers that collapse review/status
   columns or before any layer mutates routine inference values.
4. If review changes the interpretation, patch this narrow Task36 layer and
   rerun downstream surfaces.

The contract uses `amdd_campaign_boundary_available_quantity` as the candidate
name for Task35 `target_visit_available_quantity`. It remains a boundary
quantity, not routine stock truth.
