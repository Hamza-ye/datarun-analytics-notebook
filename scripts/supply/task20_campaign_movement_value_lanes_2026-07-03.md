# Task 20 Campaign Movement Value Lanes

Date: 2026-07-03

Created object:

- None.

Script:

- [34_profile_campaign_movement_value_lanes.sql](/home/hamza/datarun_analytics/scripts/supply/34_profile_campaign_movement_value_lanes.sql)

## Purpose

Profile campaign movement product/quantity evidence without building a ledger,
stock balance, product master, reconciliation surface, closeout, or custody
policy.

This is a read-only pressure test for the campaign custody boundary. It uses
activity/template UIDs as selectors; codes are labels only.

## Result

Profiled slices:

| slice | activity UID | templates | observed rows in this DB |
| --- | --- | --- | --- |
| AMDD team receipt/return | `JD0PHjVL1r5` | `KyX2QVNHAy5`, `PBPpagrcHRm` | yes |
| ITN Phase 3 planned scope | `fKKNnWExj5l` | `A3Ao5Dsxyac`, `pBLU5LcKCVF`, `oHpNiSgUOT4`, `Tcf3Ks9ZRpB` | no |

Template metadata confirms both AMDD and ITN carry movement-value lanes:

| lane | quantity candidate fields | option/value candidate fields | Team fields | repeat fields |
| --- | ---: | ---: | ---: | ---: |
| AMDD team receipt | 1 | 2 | 1 | 1 |
| AMDD team return | 1 | 1 | 1 | 1 |
| ITN manager issue | 1 | 2 | 1 | 1 |
| ITN manager review/reconciliation | 5 | 0 | 1 | 1 |
| ITN holder-team receipt | 0 | 2 | 0 | 1 |
| ITN field distribution | 4 | 1 | 0 | 1 |

Observed AMDD coverage:

| lane | root events | detail events | detail submissions |
| --- | ---: | ---: | ---: |
| team receipt | 84 | 536 | 83 |
| team return | 31 | 197 | 31 |

Observed AMDD quantity fields:

| lane | canonical path | rows | min | max | sum |
| --- | --- | ---: | ---: | ---: | ---: |
| team receipt | `invoiceDetails.wh_quantity` | 536 | 0 | 2,657 | 167,715 |
| team return | `invoiceDetails.wh_quantity` | 197 | 0 | 524 | 4,726 |

Observed AMDD category values:

| lane | distinct values | rows with resolvable option UID | note |
| --- | ---: | ---: | --- |
| team receipt | 9 | 50 | only `ARTINJ` resolved to `public.option_value.uid` |
| team return | 9 | 18 | only `ARTINJ` resolved to `public.option_value.uid` |

The other category values were present as `value_text` with
`value_ref_type = 'Option'`, but without a resolved `public.option_value.uid`:

```text
ACT20, ACT40, ACT60, ACT80, DRDT10, MRDT25,
PMQ15MGTape10Tablets, PMQTape10Tablets
```

The AMDD receipt template has a `wh_uom` option field in metadata, but no
observed tall rows for that field in the scoped submissions.

## Decision

Keep product/quantity evidence out of the campaign authority projection for
now.

The campaign authority projection can identify movement actors, store/work
context, selected team counterparty, and observed submission context. It should
not become a product master or quantity ledger.

Before any campaign stock quantity projection or ledger-like downstream work,
product identity and unit semantics need an explicit bridge/reference decision.
Option UID alone is not enough for current AMDD observed rows because most
category values do not resolve to `public.option_value.uid`.

## Next Viable Work

1. Keep `34_profile_campaign_movement_value_lanes.sql` as a read-only profile.
2. Do not add quantity/product columns to
   `supply_campaign_team_movement_authority_projection` yet.
3. Use the shared supply product/unit convention profile before any downstream
   stock movement quantity work:
   [task21_supply_product_unit_conventions_2026-07-03.md](/home/hamza/datarun_analytics/scripts/supply/task21_supply_product_unit_conventions_2026-07-03.md).
4. Re-run this profile after ITN submissions/events/tall are synced before
   deciding whether ITN uses the same quantity/value shape.

## Questions for Hamza

None. Hamza answered that AMDD campaign and routine categories share product
meaning. Remaining PMQ unit-policy questions are tracked in
[task21_supply_product_unit_conventions_2026-07-03.md](/home/hamza/datarun_analytics/scripts/supply/task21_supply_product_unit_conventions_2026-07-03.md).
