# Task 5 Facility Commodity Period Fact

Date: 2026-06-29

Status: superseded historical note. The active
`supply_work.supply_facility_commodity_period_fact` was rebuilt from canonical
observed work on 2026-07-02. Use
[task14_close_legacy_json_path_2026-07-02.md](/home/hamza/datarun_analytics/activities/supply/provenance/task14_close_legacy_json_path_2026-07-02.md)
for current row counts and source disposition.

Created object:

- `supply_work.supply_facility_commodity_period_fact`

Scripts:

- [09_build_supply_facility_commodity_period_fact.sql](/home/hamza/datarun_analytics/scripts/supply/09_build_supply_facility_commodity_period_fact.sql)
- [10_check_supply_facility_commodity_period_fact.sql](/home/hamza/datarun_analytics/scripts/supply/10_check_supply_facility_commodity_period_fact.sql)

## Result

The monthly mart is built at:

```text
month + stock org unit + commodity key
```

Rows: 26,057.

It aggregates eligible detail rows from
`supply_work.supply_regular_stock_event_fact`. It does not create zero rows for
missing stocktake reports and does not duplicate root-only stocktake submissions
across commodities.

## Reconciliation

| movement | atomic detail rows | period detail rows | detail delta | atomic events | period events | event delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| receipt | 180 | 180 | 0 | 180 | 180 | 0 |
| stocktake | 33,064 | 33,064 | 0 | 33,064 | 33,064 | 0 |

Quantity sums also reconcile:

| movement | measure | atomic sum | period sum |
| --- | --- | ---: | ---: |
| receipt | raw quantity | 1,518 | 1,518 |
| receipt | convention units | 29,169 | 29,169 |
| stocktake | raw balance | 2,048,176 | 2,048,176 |
| stocktake | convention balance | 2,048,176 | 2,048,176 |
| stocktake | consumed quantity | 72,208 | 72,208 |

## Checks

| check | count |
| --- | ---: |
| duplicate period key | 0 |
| rows missing stock org unit | 0 |
| rows missing commodity | 0 |
| rows with date quality issues | 10,782 |
| rows with multiple stocktake submissions | 3,235 |

The date-quality and multiple-stocktake flags are intentionally visible for BI
filtering and interpretation.

## Use

Use this mart for monthly regular supply analytics by facility/org unit,
district, governorate, commodity, and commodity family.

Good uses:

- monthly receipt quantities by commodity.
- monthly stocktake reported balances by commodity.
- monthly consumed quantity where reported by stocktake.
- trend charts using `quantity_convention_units` for RDTs.
- identifying months with multiple stocktake submissions.

Not valid:

- treating receipt minus stocktake as a complete stock ledger.
- using absence from this table as proof of zero stock or zero reporting.
- stocktake completeness. That remains a separate Task 6 surface if needed.
