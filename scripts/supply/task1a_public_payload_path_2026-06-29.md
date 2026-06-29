# Task 1A Public Payload Source Path Addendum

Date: 2026-06-29

Script:

- [03_profile_supply_public_payload_path.sql](/home/hamza/datarun_analytics/scripts/supply/03_profile_supply_public_payload_path.sql)

No database objects were created.

## Source Decision

For the regular supply lane, build the atomic fact from:

- `public.events` for event grain, root/detail structure, and lineage.
- `public.data_submission` for submission headers and current `form_data`
  business values.

Use pivot facts as reconciliation and schema-discovery references, not as the
authoritative source for business values.

Reason: the regular pivots currently reconcile to `public.events`, but pivots
can be less fresh than `public`. Also, regular HF stocktake has 211 detail
events that still have pivot values but are absent from the current
`data_submission.form_data` detail array. Using pivot values as fallback would
count stale/replaced detail rows.

## Public Path Results

| lane | submissions | root events | detail events | current payload detail items | payload items matching detail events |
| --- | ---: | ---: | ---: | ---: | ---: |
| regular HF receipt | 75 | 75 | 180 | 180 | 180 |
| regular HF stocktake | 5,541 | 5,541 | 33,275 | 33,064 | 33,064 |

All regular submissions currently have `form_data`.

The public event counts still reconcile exactly to the refreshed pivots:

| lane | pivot events | public events | public missing from pivot | pivot missing from public |
| --- | ---: | ---: | ---: | ---: |
| receipt | 255 | 255 | 0 | 0 |
| stocktake | 38,816 | 38,816 | 0 | 0 |

## Payload Field Paths

Receipt template `z0xxGWenaov` / `hf_receipt_902`:

- business date: `invoice.DateOnly`
- voucher number: `invoice.wh_vouchernumber`
- detail array: `invoice.invoiceDetails`
- detail event id: `invoice.invoiceDetails[]._id`
- category: `invoice.invoiceDetails[].wh_category`
- raw quantity: `invoice.invoiceDetails[].wh_quantity`

Stocktake template `eKCIxhng48k` / `wh_stocktake_hf_901`:

- business date: `invoice.DateOnly`
- detail array: `invoice.invoiceDetails`
- detail event id: `invoice.invoiceDetails[]._id`
- category: `invoice.invoiceDetails[].wh_category_hf`
- reported balance/raw quantity: `invoice.invoiceDetails[].wh_quantity`
- consumed quantity, when present: `invoice.invoiceDetails[].consumed_quantity`

`consumed_quantity` is present on 8,238 stocktake payload detail items, not all
stocktake detail items.

## Stocktake Event/Payload Mismatch

Regular HF stocktake has detail events absent from the current payload:

| template version | detail events absent from current payload |
| ---: | ---: |
| 2 | 35 |
| 3 | 105 |
| 4 | 71 |

These 211 rows are not marked deleted in `public.events`, and the refreshed
pivot still has category and quantity values for them. Treat them as event
lineage rows with missing current detail payload, not as valid quantity rows by
default.

Implementation implication for `supply_regular_stock_event_fact`:

- keep the public event rows for traceability.
- extract detail business fields only by joining current payload detail items on
  `invoice.invoiceDetails[]._id = public.events.event_id`.
- add a detail payload quality flag, for example:
  - `ROOT_ROW`
  - `OK`
  - `MISSING_CURRENT_PAYLOAD`
- default quantity metrics should filter to detail rows with payload quality
  `OK`.

## Canonical Metadata

The regular templates have usable canonical metadata:

| template | current version | canonical elements | configured elements |
| --- | ---: | ---: | ---: |
| `wh_stocktake_hf_901` | 4 | 5 | 4 |
| `hf_receipt_902` | 10 | 15 | 15 |

The known required field paths are already visible in
`public.canonical_element.json_data_paths` and safe-name overrides. Do not build
a broad metadata table unless the final fact cannot be maintained without it.

## Next Step

Task 2 remains commodity/UOM mapping. It should now profile commodity codes from
current public payload fields, with pivots and option metadata used only to
resolve labels, UIDs, and reconciliation.
