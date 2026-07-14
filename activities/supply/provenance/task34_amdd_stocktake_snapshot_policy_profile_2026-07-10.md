# Task 34: AMDD Stocktake Snapshot Policy Profile

Date: 2026-07-10

Status: complete. Profile ran against the checked Task33 AMDD handoff on
2026-07-11, then reran on 2026-07-12 after downstream AMDD scope was patched
to consume `ref_core.activity_semantic_role` and
`ref_core.activity_template_semantic_role`.
Policy draft is in
[../contracts/SUPPLY_AMDD_STOCKTAKE_SNAPSHOT_SELECTION_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_AMDD_STOCKTAKE_SNAPSHOT_SELECTION_CONTRACT.md).

## Purpose

Task34 must decide the AMDD stocktake snapshot policy before
reconciliation/accountability context uses selected stocktake rows.

The policy must be evidence-first. Do not route this as a free user preference
before profiling the data, and do not copy the routine monthly selection rule
by default.

Prepared profile script:

```text
activities/supply/scripts/58_profile_supply_amdd_stocktake_snapshot_policy.sql
```

The script is read-only in the work-schema sense: it consumes
`supply_work.supply_amdd_inventory_accountability_handoff` plus
`ref_core.activity_semantic_role` for accepted activity-window metadata,
creates session-local temp tables, and contains no persistent table writes or
drops.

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
| warning-ready stocktake detail rows | 1,627 |
| accepted planned activity window | `2026-01-09..2026-01-15` |
| stocktake detail rows outside planned activity window | 217 |

The 2026-07-12 ref-aware/product-bridge rerun produced the same profile
finding counts except for the narrowed warning-gate count:
206 competing holder/product groups, 13 ordering-disagreement groups, 22
stocktake no-detail status-only rows, 217 stocktake rows outside the planned
campaign window, and 1,627 warning-ready stocktake detail rows.

The evidence supports source business date as the primary ordering signal for
both target-holder and store-point stocktakes. Store-point stocktakes have more
competing submissions, which is expected for store/accountability operations;
that does not require a different algorithm.

Ordering disagreements and competing submissions must surface as warnings.
They do not define the algorithm.

## Date And Eligibility Investigation

The AMDD activity row was corrected upstream and verified in the mirror on
2026-07-11. It now defines the accepted planned AMDD activity window:

| field | current value |
| --- | --- |
| activity uid | `JD0PHjVL1r5` |
| activity code | `amdd202601` |
| disabled | `true` |
| start_date | `2026-01-09 00:00:00` |
| end_date | `2026-01-15 00:00:00` |
| planned_duration_days | `NULL` |
| created_date | `2025-11-06 23:47:28.186383` |
| last_modified_date | `2026-07-11 20:21:37.9` |

The planned activity window is reference metadata for timing classification,
QA, and late/exception review. It does not exclude observed rows, select
stocktake snapshots, or define stock truth.
The comparison is date-grain and inclusive of the end date because AMDD
`tx_date` values are source business dates, not timestamp instants.

The rerun stocktake profile showed:

| holder role | detail rows | source dates in window | source dates before window | source dates after window | submission-created in window | submission-created after window |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `target_holder` | 7,339 | 7,286 | 19 | 34 | 7,243 | 96 |
| `store_point` | 238 | 74 | 69 | 95 | 81 | 157 |

Out-of-window rows remain review evidence. They do not define the selection
algorithm and must not be dropped.

Authoritative AMDD timing evidence comes from `public` plus the current
`supply_work` handoff, not pivot facts. Pivot tables are manually synced
compatibility/provenance context and may be stale or absent.

Condensed current-source profile:

| template | active submissions | submissions with handoff detail | tx_date range | p50 tx_date | p90 tx_date | p95 tx_date | submission creation range |
| --- | ---: | ---: | --- | --- | --- | --- | --- |
| `hf_receipt_902` | 1,414 | 1,393 | `2026-01-09..2026-01-19` | `2026-01-12` | `2026-01-14` | `2026-01-15` | `2026-01-09 13:19:06..2026-02-12 13:31:35` |
| `hf_return_904` | 94 | 49 | `2026-01-07..2026-01-15` | `2026-01-12` | `2026-01-14` | `2026-01-15` | `2026-01-08 04:47:48..2026-01-15 14:41:00` |
| `wh_stocktake_901` | 1,217 | 1,195 | `2025-12-31..2026-02-01` | `2026-01-12` | `2026-01-14` | `2026-01-14` | `2026-01-09 13:18:50..2026-02-12 13:15:28` |
| `wh_team_receipt_902` | 84 | 83 | `2026-01-09..2026-01-24` | `2026-01-10` | `2026-01-10` | `2026-01-11` | `2026-01-09 22:37:46..2026-02-05 18:32:37` |
| `wh_team_returns_904` | 31 | 31 | `2026-01-09..2026-01-26` | `2026-01-15` | `2026-01-18` | `2026-01-19` | `2026-01-16 04:58:55..2026-02-05 22:02:32` |
| `disbursement_invoice_903` | 50 | 0 | not in current handoff | NULL | NULL | NULL | `2026-01-05 05:52:54..2026-01-13 19:03:38` |
| `inbound_receipt_902` | 1 | 0 | not in current handoff | NULL | NULL | NULL | `2026-01-24 15:29:46` |
| `stock_transfer_905` | 1 | 0 | not in current handoff | NULL | NULL | NULL | `2026-01-14 13:50:25` |
| `wh_stocktake_hf_901` | 0 | 0 | not AMDD | NULL | NULL | NULL | NULL |

`wh_stocktake_hf_901` is not part of the AMDD activity surface in the current
database: it has zero AMDD `assignment.forms` eligibility, zero AMDD team add
permissions, zero AMDD submissions, and zero AMDD handoff/pivot rows. It is a
routine HF monthly stocktake template that asks a similar stock-on-hand
question under a different activity/submitter context.

For a planned campaign, HF-touching target submissions are expected to be close
to one responsible-team visit per targeted HF/CHV holder. This is not a hard
rule, but repeat submissions for the same target holder are important review
signals because they may indicate a repeat visit, correction, late sync,
duplicate, or upstream planning issue. This applies only to submissions that
touch an HF/CHV as the campaign target holder. It is not a generic rule for
store-point or middle-chain work. Repeats stay visible as source evidence and
must not define the stocktake selection algorithm by themselves:

| template | holders | submissions | holders with one submission | holders with repeats | max submissions per holder |
| --- | ---: | ---: | ---: | ---: | ---: |
| `hf_receipt_902` | 1,307 | 1,413 | 1,219 | 88 | 9 |
| `hf_return_904` | 88 | 94 | 83 | 5 | 3 |
| `wh_stocktake_901` | 1,133 | 1,177 | 1,103 | 30 | 5 |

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

Do not build a selected stocktake table until:

1. the AMDD activity/template semantic-role reference candidate is accepted;
2. this policy contract is reviewed and accepted.

The drafted policy is:

```text
one selected stocktake snapshot per
stocktake_holder_role + stocktake_holder_uid + product_key + base_unit_key
using source business date first, then platform last-modified/event time as
tie-breaker, with non-selected rows retained as source evidence.
```

## User Decision Points

The activity-date decision is closed for this campaign: use
`2026-01-09..2026-01-15` as the accepted planned activity window for timing
status only.

The next pause is a reference-layer pause, not an inventory-policy question:
accept an AMDD activity/template semantic-role candidate before selected
stocktake build SQL is created.

No AMDD/routine reconciliation should start before this policy is accepted.
