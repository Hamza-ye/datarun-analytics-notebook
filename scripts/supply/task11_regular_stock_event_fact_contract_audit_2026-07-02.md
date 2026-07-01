# Task 11 Regular Stock Event Fact Source Contract Audit

Date: 2026-07-02

Question: does `supply_work.supply_regular_stock_event_fact` respect
[PLATFORM_CANONICAL_SOURCE_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)?

Answer: not fully. It is a useful MVP/evidence surface, but it is not a
durable upstream-contract-compliant fact.

## What It Respects

- Uses `public.events` for event grain, root/detail lineage, `event_id`, and
  `parent_event_id`.
- Joins active `public.data_submission` rows for submission header context.
- Filters `public.events.deleted_at IS NULL`.
- Carries important lineage identifiers: `submission_uid`, `event_id`,
  `activity_uid`, `template_uid`, `submission_template_version_uid`,
  `assignment_uid`, `team_uid`, and `org_unit_uid`.
- Uses pivots only as reconciliation/reference tables, not as business-value
  fallback.

Current quick database check:

| movement | role | rows | submissions |
| --- | --- | ---: | ---: |
| receipt | root | 76 | 76 |
| receipt | detail | 182 | 76 |
| stocktake | root | 5,916 | 5,916 |
| stocktake | detail | 35,689 | 5,446 |

The current fact has no rows where the joined `public.data_submission.deleted_at`
is populated.

## What It Does Not Respect

The fact parses `public.data_submission.form_data::jsonb` directly for business
values, including:

- `invoice.DateOnly`
- `invoice.wh_vouchernumber`
- `invoice.invoiceDetails[].wh_category`
- `invoice.invoiceDetails[].wh_category_hf`
- `invoice.invoiceDetails[].wh_quantity`
- `invoice.invoiceDetails[].consumed_quantity`

That violates the upstream contract default:

```text
metadata dictionary + active tall/events projections + submission state
```

The fact also lacks required durable lineage columns for field-backed values:

| required contract field | current fact status |
| --- | --- |
| `source_layer` | missing |
| `canonical_element_id` | missing |
| `canonical_path` | missing |
| extraction/build timestamp | missing |

It also filters `COALESCE(ds.deleted, false) = false` but does not explicitly
filter `ds.deleted_at IS NULL` in the build SQL.

## Canonical Rebuild Feasibility

The needed regular-lane fields exist in metadata and are representable through
`public.tall_canonical`:

| movement | root fields | detail fields |
| --- | --- | --- |
| receipt | `DateOnly`, `wh_vouchernumber` | `invoiceDetails.wh_category`, `invoiceDetails.wh_quantity` |
| stocktake | `DateOnly` | `invoiceDetails.wh_category_hf`, `invoiceDetails.wh_quantity`, `invoiceDetails.consumed_quantity` |

Earlier narrow profiling showed the root/detail grains needed by the current
fact are present in active `tall_canonical` for the required fields. The slow
part is not the contract; it is the projection-join shape. A later indexing or
materialized narrow-projection strategy can make canonical rebuilds fast enough
without changing source precedence.

## Decision

Do not treat `supply_regular_stock_event_fact` as a durable canonical source
fact in its current form.

Use it as:

- MVP evidence for the routine authority and ledger-join trial.
- A reconciliation target for a canonical rebuild.
- A reminder of the old supply extraction approach that predates
  `scripts/upstream`.

Do not use it as:

- The reusable platform extraction pattern.
- Evidence that raw `form_data` parsing is acceptable for new durable surfaces.
- A source to promote into shared reference/list/authority strategy without a
  canonical rebuild or an explicit documented exception.

## Next Practical Step

Before downstream durable work depends on regular receipt/stocktake values,
build a canonical trial version from:

```text
public.data_template
public.data_template_version
public.canonical_element
public.tall_canonical
public.events
public.data_submission
```

Compare that canonical trial against the current JSON-backed fact for row
counts, root/detail parentage, dates, commodity values, quantities, and optional
consumed quantity. Keep receipt and stocktake authority paths separate until the
overlap is intentionally analyzed.

## Questions for Hamza

None for this audit. The contract implication is clear: the current fact can
continue as MVP evidence, but a durable surface should be rebuilt from
`tall_canonical` and `events`.
