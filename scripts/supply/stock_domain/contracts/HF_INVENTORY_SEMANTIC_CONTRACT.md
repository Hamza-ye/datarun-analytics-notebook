# HF Inventory Consumer Semantic Contract

Date: 2026-07-14

Status: accepted-by-derivation bounded Sequence 9 contract. It exposes the
implemented Sequence 7 HF inventory positions and intervals without adding a
new quantity, selection policy, or operational workflow.

## Purpose

Provide two small analysis-safe products for HF inventory consumers:

1. one row per evidenced HF/product/comparison-unit group showing separately
   the latest evidence, latest supported position, and latest accepted routine
   report; and
2. one row per routine closing interval showing its basis, recorded routine
   top-ups, closing, bounded residual, and evidence status.

These products are not a complete ledger, historical-as-of reconstruction,
HF/product completeness denominator, stockout or replenishment policy,
correction case, or dashboard-specific mart.

## Inputs

Only the implemented lower-layer contracts may be consumed:

```text
supply_work.supply_hf_inventory_position
supply_work.supply_hf_inventory_interval
supply_work.supply_hf_inventory_build_metadata
ref_core.platform_org_unit
```

No older Task36/Task37 reporting projection, dashboard presentation table,
raw submission table, or ad hoc campaign manifest is an input.

`ref_core.platform_org_unit` contributes only current governorate/district
labels and keys for management filtering. It does not change HF identity,
quantity, selection, time, or historical topology. The carried reference
watermark makes that current-reference standing explicit.

## Latest Position Product

Physical surface:

```text
supply_work.supply_hf_inventory_latest_position_semantic
```

Grain:

```text
HF + product + comparison unit + semantic-rule version
```

The population is the distinct HF/product/comparison-unit population already
present in the accepted position layer. It does not generate absent products.

The surface keeps three meanings separate:

- `latest_evidence_*`: the position-layer row with the greatest effective
  date, whether or not that row supports a quantity;
- `latest_supported_*`: the row selected by the accepted
  `latest_supported_flag`; and
- `latest_reported_routine_*`: the accepted routine closing selected by the
  accepted `latest_reported_routine_flag`.

`latest_supported_quantity` is unavailable when the lower layer has no
supported position. A newer review-required evidence row never overwrites or
masquerades as the older supported position. Method, effective date, age,
evidence status, reason codes, source position key, source context, and AMDD
activity context remain explicit.

For management consumption, current governorate/district reference fields,
plain-language source and age labels, and an exact
`latest_supported_zero_quantity_flag` are added as direct presentation
derivations. Zero quantity remains a reported/supported quantity of zero; this
contract does not relabel it as a policy-defined stockout.

## Monthly Change Product

Physical surface:

```text
supply_work.supply_hf_inventory_monthly_change_semantic
```

Grain:

```text
accepted routine closing position + prior basis position (or missing basis)
+ interval-rule version
```

Every lower-layer interval is represented exactly once. Consumer-facing
quantity names are direct aliases of accepted lower-layer values:

| semantic field | lower-layer value |
| --- | --- |
| `basis_position_quantity` | `basis_quantity` |
| `recorded_routine_topup_quantity` | `included_topup_quantity` |
| `reported_closing_quantity` | `closing_quantity` |
| `bounded_signed_residual_quantity` | `signed_residual` |
| `bounded_apparent_consumption_quantity` | `apparent_consumption_quantity` |
| `unexplained_stock_increase_quantity` | `unexplained_increase_quantity` |

`interval_type` is a label over the existing basis method:

- `campaign_opening_to_routine_closing`;
- `consecutive_routine_closing`; or
- `basis_unavailable_or_gap`.

The product may not relabel the residual as actual consumption. Review or gap
rows remain visible with no calculated quantity where the lower layer has none.

The product also exposes plain-language comparison-basis and comparison-result
labels plus exact zero-closing and recorded-top-up-present flags. These labels
partition or describe existing lower-layer states; they do not introduce an
attention threshold or operational policy.

## Aggregation Safety

- Never sum position quantities across effective dates, position methods, or
  repeated rows for the same HF/product.
- Latest-position totals, if required later, must expose the mixed effective
  dates and ages contributing to them.
- Monthly quantities may be grouped only over disjoint rows at their declared
  HF/product/comparison-unit/closing-month grain. Status and interval type must
  remain available as filters or dimensions.
- `NULL` means unavailable under the accompanying status/reason; it is never
  converted to zero.
- Product absence means neither zero stock, missing reporting, nor
  inapplicability.

## Trace And Freshness

Latest rows retain lower position keys. Monthly rows retain basis, closing,
included-top-up, and review-top-up keys. Drill-through follows those keys into
the accepted lower facts and their submission/event traces.

Both products carry the lower-layer source-standing key, routine/AMDD source
watermarks, reference watermark, lower build timestamp, semantic rule version,
and semantic build timestamp. A consumer must not claim freshness beyond these
watermarks.

## Required Checks

The Sequence 9 implementation must prove:

- uniqueness and population equality at both declared grains;
- exact copying of lower selected positions and interval quantities/statuses;
- latest evidence is the greatest effective-date position row;
- unsupported latest rows contain no supported quantity;
- interval labels correspond exactly to basis method and availability;
- management source/age/comparison labels and boolean flags are direct,
  exhaustive derivations of accepted fields;
- current governorate/district enrichment does not multiply either grain;
- all carried keys resolve to lower-layer rows;
- source-standing metadata equals the lower build; and
- unchanged lower standing reproduces deterministic business fingerprints.

## Boundary

Sequence 8 correction/case workflow is not required by these two read-only
consumer products and remains nonblocking. Operational issue lifecycle,
stockout/near-stockout, replenishment, reporting due/finality, product
applicability denominators, and Superset presentation retain their named later
owners and do not enter this contract.
