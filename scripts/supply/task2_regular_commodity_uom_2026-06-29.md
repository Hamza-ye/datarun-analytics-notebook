# Task 2 Regular Commodity And UOM Profile

Date: 2026-06-29

Script:

- [04_profile_supply_commodity_uom.sql](/home/hamza/datarun_analytics/scripts/supply/04_profile_supply_commodity_uom.sql)

No database objects were created.

## Decision

For the regular lane, keep commodity mapping inline in the first build. Do not
create a persistent commodity/UOM mapping table yet.

Expose both:

- raw category payload value and raw quantity.
- conservative commodity key/family.
- convention-unit quantity for RDT rows where the category code carries the pack
  size.
- quantity normalization status.

This is enough for the first regular event fact and period mart.

## Regular Payload Fields

Receipt `hf_receipt_902`:

- category: `invoice.invoiceDetails[].wh_category`
- quantity: `invoice.invoiceDetails[].wh_quantity`
- UOM field `wh_uom` exists in metadata but is disabled and is absent from
  current detail payload rows.

Stocktake `wh_stocktake_hf_901`:

- category: `invoice.invoiceDetails[].wh_category_hf`
- reported balance: `invoice.invoiceDetails[].wh_quantity`
- consumed quantity: `invoice.invoiceDetails[].consumed_quantity`, present on
  some detail rows only.
- no UOM field is present in current detail payload rows.

## RDT Convention

Regular HF receipt currently uses only pack-coded RDT categories:

| receipt category | raw rows | raw quantity meaning | convention-unit rule | convention units |
| --- | ---: | --- | --- | ---: |
| `MRDT25` | 70 | packs of 25 | `qty * 25` | 28,325 |
| `DRDT10` | 47 | packs of 10 | `qty * 10` | 510 |

Regular HF stocktake uses cassette/test-unit categories:

| stocktake category | rows | raw quantity meaning | convention-unit rule | convention units |
| --- | ---: | --- | --- | ---: |
| `mrdt_cassette` | 5,143 | cassette/test units | `qty` | 1,371,288 |
| `drdt_cassette` | 939 | cassette/test units | `qty` | 39,473 |

So for the regular lane:

- raw receipt quantity remains the submitted pack count.
- `quantity_convention_units` converts `MRDT25` and `DRDT10` to cassette/test
  units.
- stocktake RDT quantities can use raw quantity as convention units.
- RDT receipt and stocktake can be compared only through
  `quantity_convention_units`, not through raw quantity.

## Commodity Mapping

Recommended first-build mapping:

| raw receipt category | raw stocktake category | commodity key | commodity family |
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

For non-RDT commodities, keep `quantity_convention_units = raw quantity` for
now, but mark `quantity_normalization_status = 'not_normalized_no_explicit_uom'`
unless a later owner decision validates the unit convention for those categories.

## Option Metadata Notes

Stocktake categories match the regular stocktake option set and have stable
option UIDs.

Receipt payload categories do not consistently match the receipt template's
configured old option set:

- `ARTINJ` matches.
- pack-coded values like `MRDT25`, `DRDT10`, `ACT20`, and `PMQ15MGTape10Tablets`
  are present in payload/pivot values but not as exact values in the configured
  old receipt option set.

For the first build, treat the raw receipt category code as the stable
reporting key. Preserve `category_option_uid` only when an exact relevant
option-set match exists; otherwise leave it null.

## Later Work Not In Scope

Campaign and older supply forms contain additional RDT variants such as plain
`MRDT`, `DRDT`, and `DRDT25`. Do not pull those variants into the regular lane.
They belong to the later campaign/context assessment.

## Build Implication

Add these fields to `supply_regular_stock_event_fact` detail rows:

- `commodity_raw_code`
- `commodity_option_uid`
- `commodity_key`
- `commodity_family`
- `quantity_raw`
- `quantity_convention_units`
- `quantity_normalization_status`

Default RDT trend/comparison metrics should use `quantity_convention_units`.
