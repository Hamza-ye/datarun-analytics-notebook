# Supply Lane Context For ETL

Date: 2026-06-29

Status: historical pre-upstream-contract context. Use this file only as
evidence for how earlier supply work reasoned. The current source authority is
the upstream contract plus the current README disposition. Do not copy any
`public.data_submission.form_data` or JSON-backed surface rule from this file
into active MVP work.

This document captures the first-pass background for supply, stock, receipt,
return, and campaign-related ETL work. It is intentionally source-facing and
does not define final database objects yet.

The scan used the current-system tables in `public` and the related pivot facts
in `pivot`. The preferred regular-lane build path is now `public.events` plus
current `public.data_submission.form_data`, with pivots used for profiling and
reconciliation. It did not create database objects.

## Operating Rules

- Start with the regular health facility lane:
  - `pivot.fact_hf_receipt_902`
  - `pivot.fact_wh_stocktake_hf_901`
- Treat campaign and old/invoice forms as surrounding context until profiling
  proves they belong in a durable surface.
- Preserve root/detail event structure. The regular forms have one root row per
  submission plus commodity detail rows.
- Do not build a single stock table that mixes routine HF stocktake, HF receipt,
  campaign temporary stores, team custody, returns, and old forms without a
  validated role model.
- Do not manually populate `team.properties` or `assignment.properties` as the
  durable path.
- Use `public` entities for activity, team, assignment, org-unit, event, and
  submission identity. Use current `public.data_submission.form_data` for
  selected regular-lane business values when possible.
- Use pivot facts as profiling, reconciliation, and schema-discovery references.
  Do not use pivot business values as an unqualified fallback when current
  submission payload values are missing.
- Avoid unnecessary intermediate tables. Build only final/support surfaces that
  answer validated questions.

## Source Role Summary

| source | role | current use |
| --- | --- | --- |
| `public.events` | system event rows exploded from `public.data_submission` | Atomic event grain, root/detail structure, lineage, and freshness. |
| `public.data_submission` | submission header and form payload | Submission identity, lineage, and current form business values. |
| `public.activity` | activity/workflow | Separates regular HF supply work from campaign and old forms. |
| `public.data_template` | form/template identity | Confirms pivot form identity. |
| `public.team` | submitting/actor team | Actor differs by activity: regional unit, HF, campaign team, or warehouse team. |
| `public.assignment` | team-to-org-unit work assignment | Connects actor team to the assigned/target org unit. |
| `public.org_unit` | facility, unit, store, or geography target | Assigned org unit is the stockholding/receiving context in observed regular lanes. |
| `public.canonical_element` / `public.canonical_element_config` | form field metadata | Confirms selected JSON field paths and safe-name mappings. |
| `pivot.*` facts | pivoted business columns | Profiling, reconciliation, and field-discovery reference; not the preferred source for current regular-lane values. |

## Relationship Chart

```mermaid
flowchart LR
  P[public.project] --> A[public.activity]
  A --> DT[public.data_template]
  A --> T[public.team]
  A --> ASG[public.assignment]
  T --> ASG
  ASG --> OU[public.org_unit]

  DS[public.data_submission] --> E[public.events]
  DS --> FD[current form_data payload]
  CE[public.canonical_element/config] --> FD
  A --> DS
  DT --> DS
  T --> DS
  ASG --> DS
  OU --> DS

  E -. reconcile .-> PIVOT[pivot supply facts]
  FD --> FACT[future supply_work facts]
  E --> FACT
```

## Lane Chart

```mermaid
flowchart TB
  subgraph Regular["regular HF supply lane"]
    REG_UNIT["regional/malaria-unit team"] --> HF_RECEIPT["hf_receipt_902<br/>receipt rows"]
    HF_TEAM["health facility team"] --> HF_STOCKTAKE["wh_stocktake_hf_901<br/>monthly stocktake rows"]
    HF_OU["assigned HF org unit"] --> HF_RECEIPT
    HF_OU --> HF_STOCKTAKE
  end

  subgraph Campaign["campaign/temporary custody lane"]
    CAMP_TEAM["campaign or warehouse team"] --> CAMP_RECEIPT["team receipt / HF receipt"]
    CAMP_TEAM --> CAMP_STOCKTAKE["warehouse/team/HF stocktake"]
    CAMP_TEAM --> CAMP_RETURN["returns"]
    TEMP_STORE["temporary store / team custody / HF store"] --> CAMP_STOCKTAKE
  end

  subgraph Old["old or currently low-priority forms"]
    OLD_SUPPLY["health_facility_supply_301"]
    OLD_REPORT["facility_stock_reporting_801"]
    INVOICE["invoice forms 903/904"]
  end
```

## Activity Context

Observed supply-related activities:

| project_uid | activity_uid | activity_code | role from profiling | teams | assignments |
| --- | --- | --- | --- | ---: | ---: |
| `omLa3qfpQ9O` | `OKP7MWeEEZe` | `malariaunits_hfs` | regular malaria-unit to HF work; also old supply form context | 22 | 2,476 |
| `EpzHffJoQNA` | `c1bnCUk9Ywi` | `hf_msr` | regular HF monthly stock reporting | 1,506 | 1,515 |
| `n6fHFcVEpvR` | `JD0PHjVL1r5` | `amdd202601` | January 2026 campaign supply work | 108 | 1,369 |
| `BnAhSgRsGKR` | `ioKjJVjZkfy` | `warehouse_movement` | warehouse movement tests/low-volume context | 25 | 204 |
| `pBLU5LcKCvF` | `kNxb0kEW4aA` | `test25` | test activity | 1 | 1 |

## Pivot Table Classification

### Priority Regular Lane

| fact table | activity_code | rows | events | submissions | teams | org units | business date range | created date range |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- | --- |
| `fact_hf_receipt_902` | `malariaunits_hfs` | 255 | 255 | 75 | 3 | 73 | 2026-01-18 to 2026-06-24 | 2026-02-11 to 2026-06-27 |
| `fact_wh_stocktake_hf_901` | `hf_msr` | 38,816 | 38,816 | 5,541 | 1,252 | 1,258 | 2024-11-01 to 2027-12-01 | 2026-02-11 to 2026-06-28 |

The regular receipt table is smaller than expected but current and clean against
`public.events`. The same receipt template is also used heavily in the January
campaign activity, so activity scoping is required.

The regular stocktake table is the main routine inventory source. Its business
date field parses on all rows, but some entered dates are outside the expected
period. A future fact must carry date-quality flags.

### Campaign And Other Movement Tables

| fact table | activity_code | rows | events | submissions | teams | org units | business date range |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| `fact_hf_receipt_902` | `amdd202601` | 10,353 | 10,353 | 1,414 | 86 | 1,308 | 2026-01-09 to 2026-01-19 |
| `fact_wh_stocktake_901` | `amdd202601` | 8,794 | 8,794 | 1,217 | 97 | 1,148 | 2025-12-31 to 2026-02-01 |
| `fact_hf_return_904` | `amdd202601` | 387 | 387 | 94 | 17 | 88 | 2026-01-07 to 2026-01-15 |
| `fact_wh_team_receipt_902` | `amdd202601` | 620 | 620 | 84 | 21 | 21 | 2026-01-09 to 2026-01-24 |
| `fact_wh_team_returns_904` | `amdd202601` | 228 | 228 | 31 | 13 | 13 | 2026-01-09 to 2026-01-26 |
| `fact_wh_stocktake_901` | `hf_msr` | 310 | 310 | 56 | 24 | 24 | 2026-01-01 to 2026-01-31 |
| `fact_wh_stocktake_901` | `warehouse_movement` | 147 | 147 | 25 | 9 | 11 | 2025-12-23 to 2026-01-28 |
| `fact_hf_receipt_902` | `warehouse_movement` | 18 | 18 | 2 | 1 | 1 | 2026-01-10 to 2026-01-10 |
| `fact_hf_return_904` | `warehouse_movement` | 3 | 3 | 1 | 1 | 1 | 2025-12-18 to 2025-12-18 |

Campaign forms are real and internally consistent, but they involve temporary
custody and mixed stockholding roles. They should not be pulled into the regular
facility lane until their role model is profiled separately.

### Old Or Currently Low-Priority Tables

| fact table | activity_code | rows | events | submissions | teams | org units | business date range | note |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- | --- |
| `fact_health_facility_supply_301` | `malariaunits_hfs` | 876 | 876 | 177 | 13 | 112 | 2025-08-25 to 2025-12-24 | old form; pivot stale versus `public.events` |
| `fact_health_facility_supply_301` | null activity | 5 | 5 | 1 | 0 | 0 | 2025-12-15 to 2025-12-15 | source anomaly/context |
| `fact_disbursement_invoice_903` | none observed | 0 | 0 | 0 | 0 | 0 |  | probably unused in current destination |
| `fact_return_invoice_904` | none observed | 0 | 0 | 0 | 0 | 0 |  | probably unused in current destination |
| `fact_facility_stock_reporting_801` | none observed | 0 | 0 | 0 | 0 | 0 |  | probably old/unpopulated |

## Regular Lane Relationship Findings

For the priority regular lane:

| lane | rows | events | submissions | teams | org units | categories | median rows/submission | max rows/submission | public relationship issues |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| `hf_receipt_regular` | 255 | 255 | 75 | 3 | 73 | 1 category UID present; several category labels | 3 | 11 | none observed |
| `hf_stocktake_regular` | 38,816 | 38,816 | 5,541 | 1,252 | 1,258 | 9 | 7 | 52 | none observed |

Every profiled regular-lane row resolves to:

- `public.activity`
- `public.team`
- `public.assignment`
- `public.org_unit`
- `public.events`
- `public.data_submission`

The `assigned_assignment_uid` resolves to the same team and org unit carried on
the pivot rows.

## Regular Lane Public Payload Findings

The regular supply event fact should be built from `public.events` joined to
active `public.data_submission`, extracting selected values from current
`form_data`.

Current public payload paths:

| lane | business date | detail array | category field | quantity field | extra useful field |
| --- | --- | --- | --- | --- | --- |
| regular HF receipt | `invoice.DateOnly` | `invoice.invoiceDetails` | `wh_category` | `wh_quantity` | `wh_vouchernumber` |
| regular HF stocktake | `invoice.DateOnly` | `invoice.invoiceDetails` | `wh_category_hf` | `wh_quantity` | `consumed_quantity`, when present |

Detail payload rows carry `_id`, `_parentId`, `_submissionUid`, and `_index`.
The detail `_id` is the join key to `public.events.event_id`.

Public path counts from the regular templates:

| lane | submissions | root events | detail events | current payload detail items | payload items matching detail events |
| --- | ---: | ---: | ---: | ---: | ---: |
| regular HF receipt | 75 | 75 | 180 | 180 | 180 |
| regular HF stocktake | 5,541 | 5,541 | 33,275 | 33,064 | 33,064 |

Stocktake has 211 public detail events absent from the current payload:

- 35 rows from template version 2.
- 105 rows from template version 3.
- 71 rows from template version 4.

Those 211 rows are not marked deleted in `public.events`, and the refreshed
pivot still has category and quantity values for them. Treat them as event
lineage rows with `MISSING_CURRENT_PAYLOAD`, not as valid quantity rows by
default. Quantity metrics should use detail rows where the current payload join
is present.

## Regular Lane Row Structure

| lane | row role | rows | submissions | rows without category | rows without qty | future date rows | pre-2025 date rows | rows where business date differs from created date by more than 45 days |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `hf_receipt_regular` | root | 75 | 75 | 75 | 75 | 0 | 0 | 3 |
| `hf_receipt_regular` | detail | 180 | 75 | 0 | 0 | 0 | 0 | 4 |
| `hf_stocktake_regular` | root | 5,541 | 5,541 | 5,541 | 5,541 | 7 | 13 | 2,076 |
| `hf_stocktake_regular` | detail | 33,275 | 5,096 | 0 | 0 | 44 | 87 | 12,342 |

Modeling implication:

- Root rows represent the submission header/event.
- Detail rows represent commodity quantities.
- A regular atomic fact should preserve both or explicitly mark `row_role`.
- Quantity metrics should normally filter to detail rows.

## Regular Lane Commodity Findings

Regular receipt and stocktake use different category codes, but the regular
lane can be mapped with a small inline CASE expression in the first build.

| receipt category | stocktake category | commodity key | commodity family |
| --- | --- | --- | --- |
| `MRDT25` | `mrdt_cassette` | `mrdt` | `mRDT` |
| `DRDT10` | `drdt_cassette` | `drdt` | `dRDT` |
| `ACT20` | `act20_tape` | `act20` | `ACT` |
| `ACT40` | `act40_tape` | `act40` | `ACT` |
| `ACT60` | `act60_tape` | `act60` | `ACT` |
| `ACT80` | `act80_tape` | `act80` | `ACT` |
| `PMQ15MGTape10Tablets` | `Primaquin_15_mg_tablet` | `primaquine_15mg` | `primaquine` |
| `PMQTape10Tablets` | `Primaquin_7.5_mg_tablet` | `primaquine_other_or_7_5mg` | `primaquine` |
| `ARTINJ` | `Artesunate_60_mg_ampoule` | `artesunate_injection` | `artesunate_injection` |

Current regular payload detail rows do not carry a UOM field. The receipt
template has a disabled `wh_uom` metadata element, but no current detail payload
row has `wh_uom`.

For regular RDT rows, unit behavior is clear by convention:

- `MRDT25` receipt quantity is a pack count. Add
  `quantity_convention_units = qty * 25`.
- `DRDT10` receipt quantity is a pack count. Add
  `quantity_convention_units = qty * 10`.
- `mrdt_cassette` and `drdt_cassette` stocktake quantities are cassette/test
  units by convention, so `quantity_convention_units = qty`.

For non-RDT rows, keep `quantity_convention_units = qty` for aggregation
convenience but mark `quantity_normalization_status =
'not_normalized_no_explicit_uom'` unless a later owner decision validates more
unit conventions.

Do not build a broad commodity master table for the first regular lane. Plain
`MRDT`/`DRDT` variants seen in campaign/context forms are not part of this
regular lane and should wait for the later campaign assessment.

## Regular Stocktake Completeness

Monthly HF stocktake completeness is a separate expectation surface:

- `supply_work.supply_stocktake_completeness_fact`

The first version uses current active `hf_msr` assignments as the denominator.
Its grain is:

```text
current active hf_msr assignment + month
```

It includes January-June 2026. January-May 2026 are completed denominator
months. June 2026 is included as the current incomplete month and should be
excluded from default completeness percentages through
`denominator_eligible_flag = true`.

Use this table for missing monthly stocktake reports. Do not use it as a stock
balance source, and do not convert missing rows into zero stock. Stock balances
and receipt quantities remain in `supply_regular_stock_event_fact` and
`supply_facility_commodity_period_fact`.

## Freshness Findings

`public.events` and pivot rows are currently aligned for event counts in:

- regular `fact_hf_receipt_902`
- regular `fact_wh_stocktake_hf_901`
- January campaign receipt, stocktake, return, team receipt, and team return
  pivots

`fact_health_facility_supply_301` is stale against `public.events`:

| table/activity | pivot events | public events | public missing from pivot | pivot missing from public |
| --- | ---: | ---: | ---: | ---: |
| `fact_health_facility_supply_301_old` | 876 | 2,263 | 1,387 | 0 |

Modeling implication:

- Do not build a final old-form supply fact from the stale pivot unless we
  either refresh the pivot or explicitly build from `public.events` and selected
  form payload values.
- For regular receipt and stocktake, prefer the public submission/event path
  even when the refreshed pivot is aligned. Pivots can lag periodic refreshes,
  while `public` tables are the system-synced source.

## First Modeling Direction

The first built surface covers regular facility supply only:

- HF receipt from `public.events` / `public.data_submission` scoped to activity
  `malariaunits_hfs` (`OKP7MWeEEZe`) and template `hf_receipt_902`
  (`z0xxGWenaov`), reconciled to `pivot.fact_hf_receipt_902`.
- HF stocktake from `public.events` / `public.data_submission` scoped to
  activity `hf_msr` (`c1bnCUk9Ywi`) and template `wh_stocktake_hf_901`
  (`eKCIxhng48k`), reconciled to `pivot.fact_wh_stocktake_hf_901`.

The first useful shapes are likely:

1. `supply_work.supply_regular_assignment_roster`
2. `supply_work.supply_regular_stock_event_fact`
3. `supply_work.supply_facility_commodity_period_fact`

The monthly period mart aggregates receipts and stocktake reports without
pretending they are one continuous ledger.

Inferred consumption / stock movement is possible, but it requires a separate
selected-snapshot method:

- aggregate duplicate commodity rows inside each stocktake submission snapshot.
- select the latest stocktake submission per stock org unit + commodity + month.
- pair consecutive selected monthly snapshots.
- add recorded regular receipt quantities between the previous and current
  selected stocktake month.

The formula is:

```text
previous selected stocktake balance
+ receipt quantity between stocktakes
- current selected stocktake balance
```

Do not derive this from `supply_facility_commodity_period_fact`, because that
mart sums stocktake balances. The regular receipt lane is sparse, so the
resulting measure should be labeled inferred/apparent consumption and always
carry quality flags.

Stocktake completeness for expected monthly HF stocktake reports remains a
separate next surface if needed.

Campaign forms should be a separate later lane after role validation.
