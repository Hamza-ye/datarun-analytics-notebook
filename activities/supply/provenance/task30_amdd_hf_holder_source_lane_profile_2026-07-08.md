# Task 30: AMDD HF Holder Source Lane Profile

Date: 2026-07-08

Status: read-only profile completed against `datarun_meta`. Build/check SQL for
the observed detail candidate is prepared locally but was not executed because
it would write a persistent `supply_work` table over SSH and needs explicit
write approval.

Scripts:

- [49_profile_supply_amdd_hf_holder_source_lanes.sql](/home/hamza/datarun_analytics/activities/supply/scripts/49_profile_supply_amdd_hf_holder_source_lanes.sql)
- [50_build_supply_amdd_hf_holder_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/50_build_supply_amdd_hf_holder_observed_detail.sql)
- [51_check_supply_amdd_hf_holder_observed_detail.sql](/home/hamza/datarun_analytics/activities/supply/scripts/51_check_supply_amdd_hf_holder_observed_detail.sql)

## Purpose

Validate the AMDD HF-holder source-lane split after the lab database connection
returned.

This note does not accept product/base-unit meaning, movement signs, holder
authority, closeout, routine adjustment, or BI output. It records the first
source-scope decision and the stop points before build or product work.

## Source Schema

The restored lab DB keeps the required platform source tables in `public`:

```text
public.canonical_element
public.canonical_element_config
public.events
public.tall_canonical
```

This matches the current lab path and differs from the temporary read-only
replica where config/events/tall were under `analytics`.

## Source-Lane Decision

The read-only profile supports this source split:

| lane | template | current handling |
| --- | --- | --- |
| direct HF-holder receipt | `hf_receipt_902` | first observed source-slice candidate |
| direct HF-holder stock snapshot | `wh_stocktake_901` | first observed source-slice candidate, but product bridge is not ready |
| damaged/expired stock destruction | `hf_return_904` | separate destruction/removal lane; not a normal HF return and not in the first receipt/stocktake slice |
| team/store movement context | `wh_team_receipt_902`, `wh_team_returns_904` | keep as team/store context, not direct HF-holder stock by default |
| campaign chain-point context | `disbursement_invoice_903`, `inbound_receipt_902`, `stock_transfer_905` | keep as first/middle-level campaign context until a later slice needs them |

This matches the real-world clarification: malaria units may appear as campaign
store context, but a store point is not automatically the HF receiving party.
Some store points may be synthetic or have no store keeper. The model must keep
store context, receiving holder, stock snapshot, and campaign team responsibility
separate.

## Direct HF-Holder Evidence

Active source footprint:

| lane | template | submissions | detail rows | raw quantity sum | target = observed |
| --- | --- | ---: | ---: | ---: | ---: |
| direct HF-holder receipt | `hf_receipt_902` | 1,414 | 8,939 | 218,109 | 1,414 |
| direct HF-holder stock snapshot | `wh_stocktake_901` | 1,217 | 7,577 | 175,459 | 1,217 |

Both lanes have clean category/quantity pairing:

- all detail rows have category and quantity;
- no nonparsed quantities;
- no duplicate category or quantity source values at detail-event grain.

`wh_stocktake_901` declares `wh_entry_type`, but the profile found no observed
stocktake-context values. Stocktake role must therefore come from the accepted
source slice and holder context, not from `entry_type` values.

## Holder Context Evidence

Assignment target and observed submission org unit align for all profiled rows.
That makes source context strong, but it still does not settle the holder role
without a context projection.

| lane | submissions | AMDD HFS target signal | generic HF signal | AMDD CHV signal | MU group signal | admin-level signal |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `hf_receipt_902` | 1,414 | 1,302 | 264 | 111 | 823 | 0 |
| `wh_stocktake_901` | 1,217 | 1,083 | 243 | 99 | 739 | 10 |

Implication: the AMDD direct HF-holder lanes cannot use a simple generic
`health_facilities` filter. They need status-bearing holder/context columns
because the same platform org-unit universe carries AMDD HFS target, CHV, MU,
and admin-like signals.

The direct HF lanes do not have selected `Team` fields. Team/user/campaign
management fields are lineage or status only for this slice.

## Product Bridge Stop Point

The first observed source slice can be built source-faithfully, but
product-aware quantity cannot be accepted yet.

`hf_receipt_902` product bridge pressure:

- 8,939 paired detail rows;
- 8,897 rows match the current `movement_quantity` bridge;
- 42 rows are unmapped: `DRDT` 3 rows, `MRDT` 20 rows, `PMQ` 19 rows;
- no explicit UOM rows.

`wh_stocktake_901` product bridge pressure:

- 7,577 paired detail rows;
- all 7,577 are unmapped under the current bridge because the source uses
  campaign/movement-style category values in `stocktake_balance` context;
- 101 rows carry explicit UOM evidence, including `ACT20Tape`, `ACT40Tape`,
  `ACT60Tape`, `ACT80Tape`, `ARTINJAmpoule`, `DRDTKit25Test`,
  `MRDTKit25Test`, and `PMQ15MGTape10Tablets`;
- most stocktake rows have no explicit UOM.

Stop point: do not build an AMDD product quantity projection until the AMDD
stocktake balance unit convention is declared. In particular, do not silently
reuse the routine `stocktake_balance` bridge rows because AMDD stocktake source
category values are not the same as routine stocktake category values.

## Damaged/Expired Destruction Lane

`hf_return_904` is not a normal HF return of MIDS stock. The profile treats it
as damaged/expired destruction/removal evidence:

| evidence | value |
| --- | ---: |
| submissions | 94 |
| detail rows | 293 |
| raw quantity sum | 757 |
| paired category/quantity rows | 293 |
| unmapped product rows | 1 (`DRDT25`) |

This lane may later matter for reconciliation or closeout, but it should not be
folded into the first receipt/stocktake source slice as a return movement.

## Routine Negative Interface

Routine negative inferred/apparent consumption remains a later interface, not a
current AMDD build dependency.

The restored DB currently has 1,488 routine negative inference rows across 9
products. Largest negative groups:

| product | negative rows | target HFs | negative inferred quantity |
| --- | ---: | ---: | ---: |
| `mrdt` | 332 | 289 | -81,869 |
| `primaquine_15mg` | 284 | 253 | -16,447 |
| `act80` | 225 | 199 | -11,811 |

The future AMDD/routine interface should compare accepted AMDD HF-touching rows
against routine negative rows at an accepted holder/product/period grain. It
must not overwrite routine inference or hide negative QA evidence.

## First Accepted Source Slice

The next maintainable build target is an observed-work candidate only:

```text
supply_work.supply_amdd_hf_holder_observed_detail
```

Accepted source scope for that observed layer:

```text
activity: JD0PHjVL1r5 / amdd202601
templates:
  hf_receipt_902
  wh_stocktake_901
grain:
  one active detail event row with category/quantity source values
```

The observed layer should carry:

- submission/event/tall lineage;
- template and AMDD holder lane;
- raw category, quantity, and UOM source values;
- source business date and voucher date lineage;
- observed submission org unit;
- assignment UID and submitting team UID as lineage;
- source quality flags.

It must not carry:

- assignment target resolution or org-unit group role classification;
- product/base-unit meaning;
- movement signs;
- holder authority;
- damaged/expired destruction semantics;
- closeout;
- routine negative reconciliation;
- BI output.

## Prepared But Not Executed

The following scripts are prepared locally:

- `50_build_supply_amdd_hf_holder_observed_detail.sql`
- `51_check_supply_amdd_hf_holder_observed_detail.sql`

They were not executed because they create/check a persistent `supply_work`
table in the remote lab database. Run them only after explicit approval for the
database write.

## Next Stop Points

After the observed detail build/check is approved and passes:

1. Build an AMDD holder/context projection that resolves assignment target,
   group signals, and role/status without product or signs.
2. Stop before product quantity until the AMDD stocktake balance unit bridge is
   declared.
3. Stop before inventory/closeout until signs, stocktake role, and
   damaged/expired destruction handling are contracted.
4. Stop before routine negative adjustment until AMDD has an accepted
   holder/product/period interface.
