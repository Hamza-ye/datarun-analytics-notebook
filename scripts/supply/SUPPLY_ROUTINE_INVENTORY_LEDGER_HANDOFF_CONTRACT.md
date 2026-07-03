# Supply Routine Inventory/Ledger Handoff Contract

Date: 2026-07-03

Status: accepted. This document defines the routine-only handoff boundary
before any inventory, ledger, or inferred-consumption build SQL is accepted.

## Purpose

This contract defines how accepted routine receipt and stocktake lower-layer
surfaces may be consumed by later inventory, ledger, stock snapshot, or
inferred-consumption work.

It does not create a database object. It does not promote BI outputs,
completeness outputs, AMDD/campaign work, ICCM work, or archived legacy marts
into the routine inventory path.

## Accepted Inputs

The routine handoff may consume only these current routine lower-layer
surfaces:

- `supply_work.supply_routine_stock_movement_observed_detail`
- `supply_work.supply_routine_stock_movement_authority_projection`
- `supply_work.supply_product_unit_bridge`
- `supply_work.supply_routine_stock_product_quantity_projection`

The product quantity projection is the preferred row source for product-aware
receipt and stocktake quantities. The observed detail surface remains an
accepted input for platform submission timestamps and source lineage that are
not carried on the product quantity projection.

The handoff must not consume:

- `supply_work.supply_hf_reporting_completeness_month_mvp`, unless that
  completeness candidate is later accepted or refactored under its own
  contract;
- AMDD/campaign movement projections;
- ICCM surfaces;
- archived legacy JSON-path facts, period marts, or ledger trials;
- removal-bound objects.

## Current Evidence Snapshot

These counts describe the live `datarun_meta` profile used while accepting
this contract. They are evidence, not permanent thresholds.

| evidence | count |
| --- | ---: |
| routine receipt product rows | 182 |
| routine stocktake product rows | 36,498 |
| routine authority unresolved rows | 0 |
| routine product unresolved/ineligible rows | 0 |
| receipt `valid_with_warning` rows | 10 |
| stocktake `valid_with_warning` rows | 1,310 |
| stocktake detail rows with day-of-month = 1 | 35,394 |
| stocktake HF/product/month/submission snapshots | 33,830 |
| stocktake HF/product/month groups with multiple submissions | 3,609 |
| stocktake snapshots with duplicate product rows inside one submission | 2,036 |
| current calendar-month routine stocktake input rows | 74 |
| current calendar-month selected stocktake snapshots | 56 |
| current calendar-month pending rows in parked completeness candidate | 1,503 |

`valid_with_warning` rows are eligible for the handoff. The warning remains
visible and must not be rewritten as clean `valid`.

## Eligibility Policy

Rows with `authority_status IN ('valid', 'valid_with_warning')` and
`product_quantity_eligible_flag = true` are eligible handoff rows.

Future unresolved rows are not eligible for core inventory or inferred
consumption calculations until their state is decided. They must remain visible
in a check, QA, or exception output rather than disappearing silently.

The current routine profile has zero unresolved authority rows and zero
unresolved or ineligible product quantity rows.

## Warning Criticality

Warnings are not all equivalent.

Blocking conditions:

- unresolved authority rows;
- unresolved or ineligible product quantity rows;
- missing target HF holder for a row intended for core inventory;
- missing product/base-unit quantity for a row intended for product-aware
  inventory.

These are not present in the current routine handoff profile. If they appear in
future runs, they are not eligible for core inventory or inferred-consumption
calculations until decided.

Eligible-with-warning conditions:

- receipt `cross_mu_route`;
- receipt `no_target_mu_route_group`;
- receipt or stocktake `platform_org_unit_code_warning_bridge`;
- `authority_status = 'valid_with_warning'`.

These rows may enter the handoff because the holder/product quantity remains
usable under the current contract. The warning must remain visible. Route/group
warnings must not replace source-MU context, and HF warning bridges should not
be presented as reviewed HF identity.

QA/status conditions:

- `business_date_quality_flag` values such as `FAR_FROM_CREATED_DATE`,
  `FUTURE_DATE`, or `PRE_2025_DATE`;
- duplicate product rows inside one stocktake submission;
- multiple stocktake submissions for one HF/product/month;
- modified-order vs created-order disagreement;
- current/open calendar month;
- missing or sparse receipt evidence between stocktakes;
- negative inferred consumption.

These conditions do not change source values or selection rules by themselves.
They must be surfaced in checks, QA output, or status columns so a consumer can
choose high-confidence filters without losing source evidence.

## Inventory Holder And Source Context

The routine inventory holder is the target HF represented by `target_hf_code`.
Carry `target_hf_name`, `stock_org_unit_uid`, `stock_org_unit_code`, and
`stock_org_unit_name` as lineage/context.

Current profile evidence shows `stock_org_unit_code = target_hf_code` for both
receipt and stocktake rows in this routine slice.

For routine receipts:

- the target HF is the receiving holder;
- `source_mu_org_unit_uid`, `source_mu_org_unit_code`, and
  `source_mu_org_unit_name` are source-MU context;
- route/group context is warning evidence, not a source-MU replacement;
- a missing receipt row must not be interpreted as proof that no supply arrived.

For routine stocktakes:

- the target HF is the inventory holder;
- the stocktake quantity is a stock-on-hand snapshot, not a movement.

## Quantity Semantics

Receipt rows use `base_unit_quantity` as inbound quantity to the HF holder.
The receipt movement sign is positive for the target HF.

Stocktake rows use `base_unit_quantity` as reported stock-on-hand balance for
the selected snapshot month. Stocktake rows do not carry a positive or negative
movement sign.

`stocktake_consumed_quantity_raw` is source-reported evidence only. No routine
inventory, ledger, or inferred-consumption calculation may depend on it in this
contract.

## Stocktake Snapshot Month

`business_month` is the inventory snapshot month. It is derived from the source
`business_date`.

The source `business_date` is retained as evidence. It is not treated as the
physical day the stock was counted, and it must not be used to choose the latest
snapshot inside a month.

Current evidence supports this boundary:

- newer stocktake template versions record day 1 consistently;
- older versions can carry non-day-1 dates;
- wrong old/future/source-selected months can still exist and must stay visible
  as quality signals.

## Stocktake Snapshot Selection

Stocktake selection must be performed after aggregating duplicate product rows
inside one submission.

Required grain for submission-level snapshots:

```text
target_hf_code + product_key + business_month + submission_uid
```

Within that grain, sum `base_unit_quantity` to produce the submission snapshot
balance and retain the duplicate-row count.

Required grain for selected monthly snapshots:

```text
target_hf_code + product_key + business_month
```

The selected snapshot is the latest platform submission state for that
HF/product/month, ordered by:

```sql
submission_last_modified_date DESC,
root_event_created_at DESC,
submission_uid DESC
```

`submission_last_modified_date` means
`public.data_submission.last_modified_date` as carried by
`supply_routine_stock_movement_observed_detail`. It is not a build timestamp.

The selector intentionally uses the current platform state of a submission. If
an old-month submission is edited later, it remains evidence for its selected
`business_month`; the edit does not make that month operationally clean.

Selection outputs must carry enough evidence to audit the choice:

- selected `submission_uid`;
- selected `business_date` and `business_month`;
- `submission_created_date`;
- `submission_last_modified_date`;
- `root_event_created_at`;
- count of product rows aggregated inside the selected submission;
- count of competing submissions for the HF/product/month;
- whether created-time selection would have picked a different submission.

## Receipt Window For Inference

Receipt quantities may be used between two selected stocktake snapshots for
the same `target_hf_code` and `product_key`.

For a current selected snapshot month, include receipt rows where:

```text
receipt business_month > previous selected stocktake business_month
and receipt business_month <= current selected stocktake business_month
```

This window is for routine HF inbound receipts only. It does not prove that
unrecorded supply did not happen.

## Inferred Consumption Boundary

Calculated routine consumption is not source-reported actual consumption. If
built later, it must be labeled inferred or apparent consumption.

The only accepted inferred-consumption formula under this contract is:

```text
previous selected stocktake balance
+ accepted receipt quantity between selected stocktakes
- current selected stocktake balance
```

The standard monthly inference should use consecutive selected stocktake months
for the same `target_hf_code` and `product_key`.

Negative inferred consumption is not an automatic algorithm failure. It is a QA
signal that may indicate missing receipts, recounting, correction, stock
adjustment, or source-entry issues.

Operational explanations such as stockout-driven receipt, check-up visit,
estimated stockout timing, or rare-receipt operational reasons may be profiled
or inferred later. They must not be encoded as submitted source truth unless a
source or accepted contract supports them.

## Completeness And Period State

The parked HF reporting completeness candidate is not an input to this routine
handoff. Its current pending-period fields are evidence from that candidate,
not authority for inventory or ledger behavior.

The first inventory or inferred-consumption build should carry a simple
calendar period state without depending on the completeness candidate:

```text
period_state = 'open'   when business_month >= date_trunc('month', CURRENT_DATE)
period_state = 'closed' when business_month <  date_trunc('month', CURRENT_DATE)
```

Finalized inference outputs should exclude `period_state = 'open'` by default.
Operational or QA outputs may include open-period rows when they are clearly
marked as nonfinal.

Reporting completeness, readiness, denominator coverage, missing-report
metrics, and pending-report counts require their own accepted or refactored
contract before becoming dependencies. Inventory work must not silently depend
on `supply_hf_reporting_completeness_month_mvp`.

Missing stocktake reporting can affect QA/readiness. It must not create zero
stock rows or zero consumption rows by default.

## QA Boundary

The core handoff should stay lean. It should carry the minimum status and
lineage needed to explain row eligibility and selected snapshots.

Detailed audit and data-quality outputs should be separate if they grow beyond
minimal handoff status. At minimum, checks or QA output must expose:

- unresolved authority or product rows;
- `valid_with_warning` authority rows;
- stocktake duplicate product rows inside one submission;
- multiple stocktake submissions for the same HF/product/month;
- selected snapshot date-quality warnings;
- selected snapshot modified-order vs created-order disagreement;
- non-consecutive stocktake month pairs;
- negative inferred consumption;
- receipt-sparse inference windows.

## Naming Guidance For Future Builds

Future SQL must name the layer responsibility directly and avoid `canonical`,
`trial`, or `mvp` unless the surface is explicitly temporary or parked.

Acceptable future names should follow the layer they implement, for example:

- `supply_routine_stocktake_snapshot_selection`
- `supply_routine_inventory_movement_handoff`
- `supply_routine_inventory_period_inference`

Do not use names that imply final stock truth, final consumption truth, or
source authority when the surface is only a selected snapshot, handoff, or
inference.

## Definition Of Done Before Build

Before build SQL is accepted, the implementation plan must state:

1. the output grain;
2. whether it builds selected stocktake snapshots, movement handoff rows,
   inferred consumption periods, or QA output;
3. exact accepted input tables;
4. eligibility rules for `valid` and `valid_with_warning`;
5. unresolved-row behavior;
6. stocktake selection order;
7. receipt window behavior;
8. period-open behavior;
9. checks for row conservation, duplicate output keys, warning visibility, and
   dependency isolation from parked/removal-bound objects.

## Accepted Review Decisions

- Finalized inference outputs exclude open calendar periods by default.
  Operational or QA outputs may include them only with explicit nonfinal status.
- Simple calendar period state belongs in the first inventory or inference
  build; reporting completeness/readiness remains a separate contract boundary.
- Current `valid_with_warning` reference/context warnings are eligible and
  non-blocking. Future warnings must be classified by criticality before they
  are allowed into core calculations.
