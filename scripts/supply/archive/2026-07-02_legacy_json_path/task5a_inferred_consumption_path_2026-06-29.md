# Task 5A Inferred Consumption Path Profile

Date: 2026-06-29

Status: historical note. The profiling script has been switched to canonical
observed work. Do not use references to the legacy JSON-backed stock fact in
this note as active source authority.

Script:

- [11_profile_supply_inferred_consumption_path.sql](/home/hamza/datarun_analytics/scripts/supply/11_profile_supply_inferred_consumption_path.sql)

No database objects were created.

## Conclusion

The regular lane can support a formal inferred stock movement / consumption
surface, but only as a flagged inference surface. It should not be exposed as
unqualified actual consumption.

The clean grain is:

```text
stock org unit + commodity key + current stocktake month
```

The formula is:

```text
inferred consumption units =
previous selected stocktake balance
+ receipts between previous and current selected stocktake month
- current selected stocktake balance
```

This should be built from `supply_regular_stock_event_fact`, not from
`supply_facility_commodity_period_fact`, because the period mart sums stocktake
balances and is not suitable for selecting one inventory snapshot.

## Required Selection Rule

For inferred consumption:

1. Aggregate stocktake detail rows to one submission-level snapshot per:
   `stock org unit + commodity + business month + submission`.
2. If a submission has duplicate rows for the same commodity, sum them inside
   the submission snapshot and flag it.
3. Select the latest submission snapshot per:
   `stock org unit + commodity + business month`.
4. Pair each selected current snapshot with the previous selected snapshot for
   the same stock org unit and commodity.
5. Use only consecutive month pairs for the standard monthly inference.
6. Add receipt quantities where receipt month is after the previous stocktake
   month and on/before the current stocktake month.

## Profile Results

All eligible stocktake months:

| measure | count |
| --- | ---: |
| stock org + commodity + month groups | 25,974 |
| single-submission months | 22,739 |
| multi-submission months | 3,235 |
| months with date-quality issue flags | 10,778 |
| max submissions in one month | 14 |

Duplicate rows inside one submission:

| measure | count |
| --- | ---: |
| submission + commodity + month groups | 30,909 |
| single detail row groups | 29,260 |
| duplicate detail row groups | 1,649 |
| max detail rows in one submission/commodity/month | 13 |

Current-window selected snapshots, January-June 2026:

| measure | count |
| --- | ---: |
| selected monthly snapshots | 25,867 |
| consecutive monthly pairs | 17,261 |
| pairs with recorded receipts between months | 48 |

Inference quality, consecutive monthly pairs:

| quality flag | pairs |
| --- | ---: |
| `OK` | 4,521 |
| `OK_WITH_LATE_ENTRY_FLAG` | 7,753 |
| `MULTIPLE_STOCKTAKES_IN_PAIR` | 3,395 |
| `DUPLICATE_COMMODITY_ROWS_IN_SNAPSHOT` | 983 |
| `NEGATIVE_INFERRED_CONSUMPTION` | 609 |

`OK` plus `OK_WITH_LATE_ENTRY_FLAG` gives 12,274 usable pairs, about 71% of
consecutive pairs. The late-entry flag is retained because a report submitted
late can still have a valid stocktake month.

## Interpretation

The stocktake side is strong enough to support inventory-change analysis after
snapshot selection rules are applied.

The receipt side is sparse in the regular lane. Only 48 consecutive stocktake
pairs have recorded receipt quantities between the previous and current
stocktake month. Therefore the inferred metric will often behave like:

```text
previous balance - current balance
```

with receipt adjustment only where regular receipts are recorded.

This does not invalidate the method, but it changes the interpretation:

- It can estimate apparent consumption / net stock movement from stocktake
  changes.
- It can incorporate recorded receipts when present.
- It can identify negative inferred consumption, likely from missing receipts,
  stock correction, recounting, or data-entry issues.
- It cannot prove that no supply arrived when no receipt is recorded.

## Recommended Future Surface

If built, use a separate surface such as:

```sql
supply_work.supply_stock_movement_inference_fact
```

Recommended grain:

```text
stock org unit + commodity key + current stocktake month
```

Core fields:

- previous stocktake month
- current stocktake month
- previous selected stocktake submission/event
- current selected stocktake submission/event
- previous balance convention units
- receipt convention units between stocktakes
- current balance convention units
- inferred consumption convention units
- count of receipt events/submissions between stocktakes
- current/previous stocktake submission counts
- duplicate detail flags
- late-entry flags
- inference quality flag

Recommended quality flags:

- `OK`
- `OK_WITH_LATE_ENTRY_FLAG`
- `MULTIPLE_STOCKTAKES_IN_PAIR`
- `DUPLICATE_COMMODITY_ROWS_IN_SNAPSHOT`
- `NEGATIVE_INFERRED_CONSUMPTION`
- `UNUSABLE_BUSINESS_MONTH`

## BI Guidance

Default dashboards should not call this actual consumption.

Safer labels:

- inferred consumption
- apparent consumption
- inferred net stock movement
- stocktake-derived consumption estimate

For high-confidence summaries, filter to:

```sql
inference_quality_flag IN ('OK', 'OK_WITH_LATE_ENTRY_FLAG')
```

For data-quality dashboards, keep all flags visible.
