# Task 28: Routine Inventory Consumer Contract Exploration

Date: 2026-07-04

Status: exploratory note only. This is not an accepted contract and must not be
used as authority for SQL, BI, completeness, or downstream behavior.

## Purpose

Explore the consumer contract needed before BI-facing or operational use of:

```text
supply_work.supply_routine_inventory_period_inference
```

The checked inference surface is technically valid for its contract, but it is
not yet a consumer-facing contract. A consumer contract must prevent later work
from quietly turning inferred/apparent stock movement math into source truth,
final consumption authority, reporting completeness, or a BI mart with hidden
quality assumptions.

## Current Standing

Accepted upstream/lower-layer standing:

- [`SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md`](../contracts/SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md) is accepted.
- `supply_routine_inventory_period_inference` is built and checked.
- The inference surface uses only checked routine movement handoff rows.
- It excludes open periods.
- It excludes closed nonconsecutive stocktake gaps.
- It keeps negative inferred values visible.
- It keeps no-receipt windows visible through `receipt_window_status`.

Current checked inference profile:

| evidence | count |
| --- | ---: |
| closed consecutive inference rows | 19,308 |
| rows with receipt rows | 53 |
| rows without receipt rows | 19,255 |
| negative inferred rows | 1,488 |
| zero inferred rows | 10,609 |
| positive inferred rows | 7,211 |
| closed nonconsecutive gaps excluded from inference | 578 |
| open nonfinal stocktake rows excluded from inference | 82 |

The high share of no-receipt windows is evidence that a consumer contract must
be explicit. Excluding no-receipt rows by default would leave only 53 rows.
Including them without clear labeling risks implying that no supply arrived.

## Problem To Solve

A BI or operational consumer needs stable presentation semantics:

- what quantity is safe to aggregate;
- what label is used for inferred/apparent consumption;
- whether negative values appear in default charts;
- whether rows without recorded receipts appear in default charts;
- how warning rows are included, filtered, or segmented;
- what the output does not claim.

The consumer contract should not change source extraction, product meaning,
inventory formula, stocktake selection, completeness, or nonconsecutive-gap
logic. It should define how a consumer may read the checked inference surface
without losing warning evidence or inventing authority.

## Hard Constraints

These are already settled by the current context:

- The metric is inferred/apparent consumption, not source-reported
  consumption.
- The accepted formula remains:

```text
previous selected stocktake balance
+ accepted receipt quantity between selected stocktakes
- current selected stocktake balance
```

- Missing receipt rows are zero recorded receipt quantity for the formula, not
  proof that no supply arrived.
- Negative inference is QA/status evidence, not an automatic build failure.
- Open periods stay out of finalized inference.
- Nonconsecutive stocktake gaps stay out until a separate decision accepts gap
  handling.
- Completeness/readiness stays out until a separate contract accepts it.
- AMDD/campaign and ICCM stay out.
- Removal-bound objects stay out.

## Proposed Contract Shape

The eventual contract should probably be small and consumer-focused:

- accepted input: `supply_work.supply_routine_inventory_period_inference`;
- accepted grain: HF + product + current business month;
- accepted metric label: inferred/apparent consumption, not consumption truth;
- default row-set rules;
- QA/status fields a consumer must carry;
- allowed aggregations;
- explicit exclusions.

It should not create a new inventory formula or new lower-layer dependency.

## Proposed Consumer Defaults

Recommended starting point:

- include all checked closed-consecutive inference rows by default;
- label the main signed metric as inferred/apparent consumption;
- carry `inference_status`, `receipt_window_status`, and
  `negative_inference_flag` in any BI/operational output;
- expose a high-confidence filter rather than making it the only output;
- do not join completeness/readiness;
- do not infer across nonconsecutive gaps;
- do not hide negative rows silently.

Reason: this preserves the checked surface and keeps the dashboard from
becoming a source of hidden business rules. A high-confidence filter can be
useful, but making it the only default would discard most available evidence
without a separate accepted reason.

## Options And Tradeoffs

### Row Inclusion

Option A: include all checked inference rows with visible statuses.

Pros:

- preserves all accepted closed-consecutive evidence;
- avoids hiding warnings or no-receipt windows;
- matches the current inference contract.

Cons:

- consumers may over-trust warning-heavy rows unless labels and filters are
  clear.

Option B: default to `inference_status = 'inferred'`.

Pros:

- cleaner default for simple charts;
- fewer warning caveats in headline metrics.

Cons:

- drops 14,125 warning rows from default presentation;
- can make operational coverage look better than the evidence supports.

Current recommendation: Option A, with a visible high-confidence filter.

### No-Receipt Windows

Option A: include no-receipt windows by default and label them as no recorded
receipt evidence.

Pros:

- keeps the standard inference output usable; current evidence has 19,255
  no-receipt rows;
- avoids implying that only receipt-bearing periods matter.

Cons:

- users may misread no recorded receipts as no actual receipts unless the label
  is explicit.

Option B: exclude no-receipt windows from default BI metrics.

Pros:

- avoids a weak assumption about unrecorded supply.

Cons:

- leaves only 53 receipt-bearing rows in the current profile;
- likely makes the routine stocktake inference surface too sparse for routine
  operational monitoring.

Current recommendation: Option A, with `receipt_window_status` always visible.

### Negative Inference

Option A: keep signed inferred quantity as the main metric and expose negative
rows.

Pros:

- preserves the accepted formula exactly;
- makes corrections, recounting, missing receipts, or entry issues visible.

Cons:

- aggregate totals can be reduced by negative values and may be confusing in
  consumer-facing charts.

Option B: expose both signed inferred quantity and a nonnegative display
quantity.

Pros:

- keeps formula truth while giving BI a safer visual measure;
- makes negative rows visible as QA without showing negative bars as routine
  consumption.

Cons:

- creates two metrics that must be named carefully to avoid confusion.

Option C: cap negatives at zero and hide the signed value.

Pros:

- simplest chart behavior.

Cons:

- hides important QA evidence;
- changes the accepted formula at the consumer boundary.

Current recommendation: Option B only if BI needs nonnegative visuals; otherwise
Option A. Do not use Option C.

### Consumer Surface

Option A: no new database object; dashboards read the checked inference surface
with documented filters.

Pros:

- minimal surface area;
- no extra object to maintain.

Cons:

- every dashboard or analyst must remember the same warning/default rules.

Option B: one consumer output object that reads only the checked inference
surface and adds presentation-safe labels/flags.

Pros:

- gives dashboards a stable consumer boundary;
- reduces repeated filter logic;
- keeps BI rules out of the inventory inference table.

Cons:

- adds one downstream object and must be registered/dispositioned.

Current recommendation: Option B if BI/operational use is imminent; otherwise
keep this as contract-only guidance until a concrete consumer exists.

## Naming Considerations

The eventual contract name should avoid implying source authority or final
truth. It should not use `canonical`, `fact`, `ledger`, or `mvp`.

Possible contract direction:

```text
SUPPLY_ROUTINE_INVENTORY_CONSUMER_CONTRACT.md
```

Possible object direction, only if an object is accepted later:

```text
supply_work.supply_routine_inventory_period_operational_output
```

This name is still only a candidate. It says the object is an operational
consumer output, not the inventory source, not the ledger, and not a final BI
mart.

## What The Contract Must Not Do

- It must not redefine the inference formula.
- It must not treat inferred/apparent consumption as submitted source truth.
- It must not introduce completeness/readiness as an input.
- It must not infer across nonconsecutive stocktake gaps.
- It must not hide negative values without carrying the signed evidence.
- It must not treat no-receipt windows as proof of no supply.
- It must not generalize routine inventory naming to AMDD, ICCM, or future
  activities.

## Short Open Questions

1. For BI visuals, do you want only the signed inferred/apparent quantity, or a
   paired nonnegative display quantity while still retaining the signed value?
2. Should the default consumer view include all checked inference rows with
   status filters, or default to high-confidence rows and require users to opt
   into warning rows?
3. If we accept one consumer output object later, is
   `supply_routine_inventory_period_operational_output` clear enough, or does
   the name still feel too broad?
