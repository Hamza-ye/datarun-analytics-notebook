# Task 4 Regular Stock Event Fact

Date: 2026-06-29

Created object:

- `supply_work.supply_regular_stock_event_fact`

Scripts:

- [07_build_supply_regular_stock_event_fact.sql](/home/hamza/datarun_analytics/scripts/supply/07_build_supply_regular_stock_event_fact.sql)
- [08_check_supply_regular_stock_event_fact.sql](/home/hamza/datarun_analytics/scripts/supply/08_check_supply_regular_stock_event_fact.sql)

## Result

The atomic fact is built from `public.events` joined to active
`public.data_submission` rows and current `form_data` payload values. Pivot
facts are used only for reconciliation.

| movement | root rows | detail rows | submissions | pivot event delta | pivot submission delta |
| --- | ---: | ---: | ---: | ---: | ---: |
| receipt | 75 | 180 | 75 | 0 | 0 |
| stocktake | 5,541 | 33,275 | 5,541 | 0 | 0 |

Total rows: 39,071.

## Quality Checks

| check | count |
| --- | ---: |
| duplicate event ID | 0 |
| duplicate source row ID | 0 |
| rows without roster match | 0 |
| rows without business date | 0 |
| detail rows missing current payload | 211 |
| quantity metric ineligible detail rows | 211 |

The 211 stocktake detail rows are event lineage rows absent from current
`data_submission.form_data`. They are retained with
`detail_payload_quality_flag = 'MISSING_CURRENT_PAYLOAD'` and excluded from
quantity metrics by default.

## Date Quality

| movement | date quality | rows |
| --- | --- | ---: |
| receipt | `OK` | 248 |
| receipt | `FAR_FROM_CREATED_DATE` | 7 |
| stocktake | `OK` | 24,391 |
| stocktake | `FAR_FROM_CREATED_DATE` | 14,274 |
| stocktake | `FUTURE_DATE` | 51 |
| stocktake | `PRE_2025_DATE` | 100 |

The stocktake date issues are source data quality issues, not build failures.

## Commodity And Quantity

RDT receipt quantities are converted to convention units:

| movement | commodity | raw quantity | convention units |
| --- | --- | ---: | ---: |
| receipt | mRDT | 1,133 | 28,325 |
| receipt | dRDT | 51 | 510 |
| stocktake | mRDT | 1,371,288 | 1,371,288 |
| stocktake | dRDT | 39,473 | 39,473 |

For non-RDT rows, `quantity_convention_units = quantity_raw` for aggregation
convenience, with `quantity_normalization_status =
'not_normalized_no_explicit_uom'`.

## Use

Use this as the atomic drilldown surface for regular HF receipt and HF stocktake.
Default quantity metrics should filter:

```sql
row_role = 'detail'
AND quantity_metric_eligible_flag
```

Do not treat this fact as an inventory ledger. Receipt and stocktake quantities
remain separate movement/snapshot measures.
