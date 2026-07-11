# Task 34: AMDD Stocktake Snapshot Policy Profile

Date: 2026-07-10

Status: complete. Profile ran against the checked Task33 AMDD handoff on
2026-07-11. Policy draft is in
[../contracts/SUPPLY_AMDD_STOCKTAKE_SNAPSHOT_SELECTION_CONTRACT.md](/home/hamza/datarun_analytics/scripts/supply/contracts/SUPPLY_AMDD_STOCKTAKE_SNAPSHOT_SELECTION_CONTRACT.md).

## Purpose

Task34 must decide the AMDD stocktake snapshot policy before reconciliation or
balance comparison uses selected stocktake rows.

The policy must be evidence-first. Do not route this as a free user preference
before profiling the data, and do not copy the routine monthly selection rule
by default.

Prepared profile script:

```text
scripts/supply/58_profile_supply_amdd_stocktake_snapshot_policy.sql
```

The script is read-only in the work-schema sense: it consumes only
`supply_work.supply_amdd_inventory_accountability_handoff`, creates
session-local temp tables, and contains no persistent table writes or drops.

## Profile Result

| profile item | result |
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
| warning-ready stocktake detail rows | 2,729 |

The evidence supports source business date as the primary ordering signal for
both target-holder and store-point stocktakes. Store-point stocktakes have more
competing submissions, which is expected for store/accountability operations;
that does not require a different algorithm.

Ordering disagreements and competing submissions must surface as warnings.
They do not define the algorithm.

## What The Profile Must Answer

The profile is designed to answer:

- how many AMDD stocktake rows are target-holder snapshots vs store-point
  snapshots;
- whether `source_business_date_text` is parseable and usable for ordering;
- whether stocktake rows aggregate cleanly at submission + holder + product +
  base-unit grain;
- how often a holder/product has competing stocktake submissions;
- whether source-date, submission-last-modified, and submission-created
  ordering choose the same submission;
- whether target-holder and store-point snapshots need different policies;
- how warning-ready stocktake rows and no-detail stocktake submissions remain
  visible.

## Decision Boundary

Do not build a selected stocktake table until the policy contract is reviewed
and accepted.

The drafted policy is:

```text
one selected stocktake snapshot per
stocktake_holder_role + stocktake_holder_uid + product_key + base_unit_key
using source business date first, then platform last-modified/event time as
tie-breaker, with non-selected rows retained as source evidence.
```

## User Decision Points

No blocking user decision surfaced from the profile. Review is still required
because the policy affects downstream reconciliation. The review should focus
on whether AMDD has an official closeout date/window that should replace the
source-date ordering rule.

If no closeout date/window is required, the drafted source-date-first policy is
the clean next policy.

No AMDD/routine reconciliation should start before this policy is accepted.
