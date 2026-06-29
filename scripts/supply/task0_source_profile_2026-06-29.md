# Task 0 Supply Source Profile

Date: 2026-06-29

Script:

- [01_profile_supply_context.sql](/home/hamza/datarun_analytics/scripts/supply/01_profile_supply_context.sql)

No database objects were created.

The script was run with `ON_ERROR_STOP=1` after creation.

## Profile Scope

Priority regular lane:

- `pivot.fact_hf_receipt_902`
- `pivot.fact_wh_stocktake_hf_901`

Surrounding campaign/old/context tables:

- `pivot.fact_disbursement_invoice_903`
- `pivot.fact_facility_stock_reporting_801`
- `pivot.fact_health_facility_supply_301`
- `pivot.fact_hf_return_904`
- `pivot.fact_return_invoice_904`
- `pivot.fact_wh_stocktake_901`
- `pivot.fact_wh_team_receipt_902`
- `pivot.fact_wh_team_returns_904`

## Key Findings

The priority regular lane is identifiable by activity:

| lane | fact table | activity_uid | activity_code | role |
| --- | --- | --- | --- | --- |
| regular HF receipt | `fact_hf_receipt_902` | `OKP7MWeEEZe` | `malariaunits_hfs` | regional/malaria-unit teams submit receipts to assigned HFs |
| regular HF stocktake | `fact_wh_stocktake_hf_901` | `c1bnCUk9Ywi` | `hf_msr` | health facilities submit periodic stocktake reports |

The same receipt/stocktake/return family is also used in campaign activities,
especially `amdd202601`. Activity scoping is required.

## Regular Lane Counts

| lane | rows | events | submissions | teams | org units | date range |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| regular HF receipt | 255 | 255 | 75 | 3 | 73 | 2026-01-18 to 2026-06-24 |
| regular HF stocktake | 38,816 | 38,816 | 5,541 | 1,252 | 1,258 | 2024-11-01 to 2027-12-01 |

Grain and row structure:

| lane | root rows | detail rows | median rows/submission | max rows/submission |
| --- | ---: | ---: | ---: | ---: |
| regular HF receipt | 75 | 180 | 3 | 11 |
| regular HF stocktake | 5,541 | 33,275 | 7 | 52 |

Root rows have no category or quantity. Commodity metrics should normally use
detail rows.

## Relationship Coverage

For the regular lane, every profiled row resolved to:

- `public.activity`
- `public.team`
- `public.assignment`
- `public.org_unit`
- `public.events`
- `public.data_submission`

No assignment-to-team or assignment-to-org-unit mismatches were observed.

## Date Quality

Receipt dates are mostly plausible, with a small number of rows where entered
business date differs from created date by more than 45 days.

Stocktake dates parse but include clear anomalies:

- 44 future dated detail rows.
- 87 pre-2025 detail rows.
- 12,342 detail rows where business date differs from created date by more than
  45 days.

This does not block use of the stocktake table, but a canonical surface must
carry date-quality flags.

## Commodity Mapping Need

Receipt and stocktake commodity labels differ. A narrow reporting mapping will
be needed before durable metrics are named across both forms.

Examples:

| receipt label style | stocktake label style |
| --- | --- |
| `MRDT25` | `mrdt_cassette` |
| `DRDT10` | `drdt_cassette` |
| `ACT20` | `act20_tape` |
| `ACT40` | `act40_tape` |
| `ACT60` | `act60_tape` |
| `ACT80` | `act80_tape` |
| primaquine labels | `Primaquin_15_mg_tablet`, `Primaquin_7.5_mg_tablet` |
| `ARTINJ` | `Artesunate_60_mg_ampoule` |

## Freshness

Fresh against `public.events`:

- regular `fact_hf_receipt_902`
- regular `fact_wh_stocktake_hf_901`
- January campaign movement pivots checked in the profile

Stale:

- `fact_health_facility_supply_301` for activity `malariaunits_hfs` has 876
  pivot events versus 2,263 public events.

## Task 0 Decision

Proceed with the regular lane first.

The first build should not attempt a complete campaign stock-cycle model. It
should first define and validate the regular HF receipt + HF stocktake surface,
with campaign forms left for a later support lane assessment.
