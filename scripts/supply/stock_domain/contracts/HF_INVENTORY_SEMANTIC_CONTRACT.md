# HF Inventory Consumer Semantic Contract

Date: 2026-07-14

Status: accepted-by-derivation bounded Sequence 9 contract. It exposes the
implemented Sequence 7 HF inventory positions and intervals without adding a
new quantity, selection policy, or operational workflow.

## Purpose

Provide three small analysis-safe products for HF inventory consumers:

1. one row per evidenced HF/product/comparison-unit group showing separately
   the latest evidence, latest supported position, and latest accepted routine
   report; and
2. one row per routine closing interval showing its basis, recorded routine
   top-ups, closing, bounded residual, and evidence status; and
3. one row per expected HF/month/reporting-item obligation showing whether a
   submission arrived and whether the required report/item is analytically
   usable at the displayed data watermark.

These products are not a complete ledger, historical-as-of reconstruction,
selective-product completeness denominator, stockout or replenishment policy,
correction case, or dashboard-specific mart.

## Inputs

Only the implemented lower-layer contracts may be consumed:

```text
supply_work.supply_hf_inventory_position
supply_work.supply_hf_inventory_interval
supply_work.supply_hf_inventory_build_metadata
supply_work.supply_hf_inventory_routine_observation
supply_work.supply_routine_stock_movement_observed_detail
supply_work.supply_routine_stock_product_quantity_projection
ref_core.platform_org_unit
ref_core.target_list
```

No older Task36/Task37 reporting projection, dashboard presentation table,
raw submission table, or ad hoc campaign manifest is an input.

`ref_core.platform_org_unit` contributes only current governorate/district
labels and keys for management filtering. It does not change HF identity,
quantity, selection, time, or historical topology. The carried reference
watermark makes that current-reference standing explicit.

`ref_core.target_list` contributes the accepted 1,512-HF declared reporting
roster. The routine observed-detail and product-projection inputs establish
submission and recognized product-line presence; the accepted routine
observation establishes usable product evidence. They do not infer expected
scope from observed participation.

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

## Reporting Coverage Product

Physical surface:

```text
supply_work.supply_hf_reporting_coverage_semantic
```

Grain:

```text
expected HF + completed business month + reporting item + semantic-rule version
```

The denominator starts in January 2026 and uses the accepted, declared
1,512-HF roster. It ends with the month before the routine adapter build month,
so it never manufactures an expectation for the current/incomplete month.

The accepted reporting items are deliberately bounded:

- one monthly-stocktake obligation per HF/month;
- exact universal product obligations for mRDT and ACT20/40/60/80; and
- one primaquine-family obligation, satisfied by recognized 15 mg or 7.5 mg
  evidence, because universal primaquine is accepted while strength-specific
  applicability is not.

dRDT, artesunate injection, and primaquine strength-specific denominators are
not generated. Their observed stock and apparent-use rows remain available in
the other semantic products.

The coverage product keeps three questions separate:

- did an HF stocktake submission arrive for the month;
- did the expected product/product-family line appear; and
- did accepted selection rules produce usable evidence?

Its plain reporting states are `reported_usable`,
`reported_usable_with_warning`, `reported_needs_review`,
`report_received_item_not_reported`, and `no_submission_as_of`. These are
watermarked participation/usability states. They do not mean timely, late,
overdue, final, or certified complete.

For the management trend only, those detailed states roll up deterministically
to three plain results: usable; report received but needs review; and no report
received as of the data refresh. A usable-with-warning row remains usable in
that trend while its detailed warning stays available in the follow-up data.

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

All products carry the lower-layer source-standing key, routine/AMDD source
watermarks, reference watermark, lower build timestamp, semantic rule version,
and semantic build timestamp. A consumer must not claim freshness beyond these
watermarks.

## Required Checks

The Sequence 9 implementation must prove:

- uniqueness and population equality at their declared grains;
- exact copying of lower selected positions and interval quantities/statuses;
- latest evidence is the greatest effective-date position row;
- unsupported latest rows contain no supported quantity;
- interval labels correspond exactly to basis method and availability;
- management source/age/comparison labels and boolean flags are direct,
  exhaustive derivations of accepted fields;
- current governorate/district enrichment does not multiply any grain;
- the declared coverage roster contains exactly 1,512 HFs and expands exactly
  across completed months and the seven accepted reporting items;
- selective products never enter the reporting denominator;
- coverage states agree with submission, item-presence, and usable-evidence
  flags;
- the three-state management result is a direct roll-up of the same accepted
  flags and does not introduce timeliness or finality policy;
- all carried keys resolve to lower-layer rows;
- source-standing metadata equals the lower build; and
- unchanged lower standing reproduces deterministic business fingerprints.

## Boundary

Sequence 8 correction/case workflow is not required by these read-only
consumer products and remains nonblocking. Operational issue lifecycle,
stockout/near-stockout, replenishment, reporting due/finality,
selective-product applicability, and Superset presentation retain their named
later owners and do not enter this contract.
