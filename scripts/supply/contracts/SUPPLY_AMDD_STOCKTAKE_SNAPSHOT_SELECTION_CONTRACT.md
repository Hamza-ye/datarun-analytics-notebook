# Supply AMDD Stocktake Snapshot Selection Contract

Date: 2026-07-11

Status: accepted on 2026-07-12 after review. Selected AMDD stocktake build SQL
may now be drafted from this contract. The AMDD activity/template semantic
reference candidate is accepted in `ref_core.activity_template_scope`,
`ref_core.activity_semantic_role`, and
`ref_core.activity_template_semantic_role`.

## Purpose

This contract defines the AMDD stocktake snapshot selection policy after the
checked AMDD inventory/accountability handoff.

It answers this narrow question:

```text
When multiple AMDD wh_stocktake_901 submissions exist for the same stocktake
holder and product, which submission-level snapshot is the accountable selected
snapshot for later AMDD reconciliation?
```

It does not define final stock balance truth, closeout reconciliation,
routine monthly inference, routine adjustment, BI output, completeness,
product-unit changes, or parked middle-chain movement semantics.

## Accepted Input

The selection may consume only:

```text
supply_work.supply_amdd_inventory_accountability_handoff
```

Eligible stocktake source rows are detail rows where:

```text
inventory_row_type in (
  'target_holder_stocktake_snapshot',
  'store_point_stocktake_snapshot'
)
and inventory_effect_ready_flag = true
and snapshot_base_unit_quantity is not null
and snapshot_holder_uid is not null
and product_key is not null
and base_unit_key is not null
```

No-detail stocktake submissions remain status-only. They must not become zero
quantity snapshots.

Reference or product issue rows remain visible in the upstream handoff. They
are not eligible for selected stocktake snapshot calculation until their owning
reference or product layer changes.

## Evidence Basis

Task34 profile results from the current handoff:

| evidence | result |
| --- | ---: |
| eligible target-holder stocktake detail rows | 7,339 |
| eligible store-point stocktake detail rows | 238 |
| target-holder holder/product groups | 7,110 |
| store-point holder/product groups | 132 |
| all source business dates parse as `YYYY-MM-DD` | yes |
| target-holder competing holder/product groups | 130 |
| store-point competing holder/product groups | 76 |
| source-date vs platform ordering disagreement groups | 13 |
| no-detail stocktake submissions | 22 |
| warning-ready stocktake detail rows | 0 |
| accepted planned activity window | `2026-01-09..2026-01-15` |
| stocktake detail rows outside planned activity window | 217 |
| `wh_stocktake_hf_901` eligible for AMDD activity | no |
| repeated `wh_stocktake_901` target holders | 30 of 1,133 holders |

The normal data pattern supports using the source business date as the primary
stocktake ordering signal. The ordering disagreements are review-visible
exceptions; they do not define the algorithm.

The former AMDD stocktake RDT/PMQ unit gate is closed in the product bridge.
Current `wh_stocktake_901` RDT and PMQ balances are accepted at multiplier `1`
for this snapshot-selection layer. If a future source context records pack/kit
stocktake counts, it must be represented by a new product bridge rule or source
quantity context before this selection contract consumes it.

The AMDD activity planned window is accepted from upstream
`activity.start_date/end_date`: `2026-01-09..2026-01-15`. This window is
activity semantic reference metadata for timing classification, QA, and
late/exception review. It is not a row-exclusion rule and it does not select
the accountable stocktake snapshot. The profile found 217 stocktake detail
rows outside that planned window; those rows remain visible review evidence.
Window comparison is date-grain and inclusive of `activity.end_date`, because
AMDD source `tx_date` is day-grain.

Selected stocktake build is no longer paused by upstream activity/template
reference work. Downstream stocktake logic should consume template role/status
from the accepted generic reference candidate rather than branching permanently
on template codes.

`wh_stocktake_hf_901` is excluded from this AMDD contract because the current
AMDD activity has zero `assignment.forms` eligibility, zero AMDD team add
permissions, zero AMDD submissions, and zero AMDD handoff rows for that
template. It is a routine HF monthly stocktake template that asks a similar
stock-on-hand question under a different activity/submitter context.

## Selection Grain

Select one submission-level stocktake snapshot per:

```text
stocktake_holder_role
stocktake_holder_uid
product_key
base_unit_key
```

`stocktake_holder_role` must be one of:

| role | source row type | holder meaning |
| --- | --- | --- |
| `target_holder` | `target_holder_stocktake_snapshot` | AMDD target HF/CHV holder org unit. |
| `store_point` | `store_point_stocktake_snapshot` | AMDD store-point org unit. |

Target-holder and store-point snapshots must stay separate. A holder org unit
that appears in both roles is two different stock-accountability contexts.

Do not add routine `business_month` to the AMDD stocktake selection grain.
AMDD stocktake selection is campaign/accountability-window evidence, not
routine monthly inference.

## Submission-Level Snapshot Aggregation

Before selecting, aggregate eligible detail rows to submission level at:

```text
stocktake_holder_role
stocktake_holder_uid
product_key
base_unit_key
submission_uid
```

The submission-level snapshot quantity is:

```text
sum(snapshot_base_unit_quantity)
```

If a submission has duplicate rows for the same holder/product/base unit, carry
the summed value and mark the selected row with a warning. The duplicate rows
remain source evidence; they are not dropped.

## Ordering Policy

Select the submission-level snapshot with:

1. latest parsed `source_business_date`;
2. latest `submission_last_modified_date`;
3. latest detail `event_created_at`;
4. greatest `submission_uid` as deterministic final tie-breaker.

`source_business_date_text` must be retained beside parsed
`source_business_date`. A parsing issue is a warning/status condition, not a
reason to demote the normal source-date policy unless future profiling shows
that source dates are mostly unusable.

Use the accepted AMDD `activity.start_date/end_date` only for planned-window
status. Do not use the activity window to select, exclude, or zero stocktake
snapshots. The ordering policy remains source-business-date first.

For planned-campaign rows that touch an HF/CHV as target holder, repeated
submissions for the same target holder are review signals because the normal
domain expectation is close to one responsible-team visit per targeted holder.
This is not a hard validity rule and does not apply to store-point or
middle-chain work.

## Selection Status

Selected rows must carry a status that keeps issues visible:

| status | meaning |
| --- | --- |
| `selected` | Selected row without warning conditions. |
| `selected_with_warning` | Selected row is usable, but warning conditions exist. |

Warning conditions include:

- `inventory_effect_status = 'ready_with_warning'`;
- `product_decision_gate_id` is not null;
- more than one submission competes for the same selection grain;
- source-date ordering disagrees with platform modified/created ordering;
- duplicate detail rows exist inside the selected submission/product snapshot;
- source business date is missing or unparseable in future runs.
- selected/source dates fall outside the accepted planned activity window;
- repeated planned-campaign target-holder submissions exist for the same
  target holder.

Warning rows remain eligible. Issues surface; they do not define the algorithm.

## Non-Selected Rows

The selected stocktake surface must preserve non-selected source evidence with
at least:

- selected submission key;
- non-selected submission keys or source event keys;
- competing submission count;
- selection status and warning reason.

Non-selected rows are not selected snapshots, but they must remain auditable.
They must not be treated as zero, deleted, or hidden.

## Out Of Scope

This contract does not accept:

- AMDD reconciliation/accountability aggregation or final closeout;
- routine negative-inventory adjustment;
- routine monthly stocktake selection;
- apparent or inferred consumption;
- product bridge changes for remaining AMDD stocktake `MRDT25`/`DRDT10`/generic
  `PMQ` unit confirmation;
- parked invoice, inbound, or transfer templates as stock effects;
- BI or completeness output.

## Required Checks For The Future Build

The future build/check pair must prove:

1. selected snapshot keys are unique;
2. selected grain is unique at
   `stocktake_holder_role + stocktake_holder_uid + product_key + base_unit_key`;
3. every eligible stocktake holder/product group has exactly one selected row;
4. selected quantity equals the summed eligible detail rows for the selected
   submission-level snapshot;
5. no-detail stocktake submissions remain status-only and are not converted to
   zero snapshots;
6. warning-ready stocktake rows remain eligible and visible;
7. competing submissions are surfaced with warning status;
8. source-date/platform-ordering disagreements are surfaced with warning
   status;
9. target-holder and store-point roles do not collapse into one holder grain;
10. the build consumes only
    `supply_work.supply_amdd_inventory_accountability_handoff`.
