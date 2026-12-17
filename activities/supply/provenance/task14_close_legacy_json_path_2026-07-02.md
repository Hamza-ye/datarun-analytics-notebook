# Task 14 Close Legacy JSON Path

Date: 2026-07-02

## Purpose

Close the old supply observed-work path built from
`public.data_submission.form_data`.

The active upstream contract requires metadata + `public.tall_canonical` +
`public.events` for submitted values and event lineage. The legacy JSON-backed
path is now historical evidence only.

## Audit Result

Objects and scripts that depended on the JSON-backed fact were found and handled:

| item | action |
| --- | --- |
| `supply_work.supply_regular_stock_event_fact` | Marked removal-bound historical artifact. |
| `supply_work.supply_routine_ledger_join_trial` | Marked removal-bound historical artifact. |
| `supply_work.supply_facility_commodity_period_fact` | Rebuilt during the closure pass, then marked removal-bound as a downstream mart. |
| `supply_work.supply_stocktake_completeness_fact` | Rebuilt during the closure pass, then marked removal-bound as a downstream mart. |
| [`11_profile_supply_inferred_consumption_path.sql`](../archive/2026-07-02_legacy_json_path/11_profile_supply_inferred_consumption_path.sql) | Switched to observed work built from the platform source contract, validated, then archived outside the active surface. |
| Source-contract check scripts | Removed old-table parity joins from active validation. |
| Pre-contract profiles and notes | Moved to [`archive/2026-07-02_legacy_json_path/`](../archive/2026-07-02_legacy_json_path/). |

## Completed Evidence Checks From 2026-07-02 Legacy Closure

Observed detail evidence:

- `41,863` event rows.
- Exact active source-event coverage.
- `223` stocktake detail rows recovered from `tall_canonical` where the
  JSON-backed fact had missing current payload values.

Routine ledger authority:

- `35,871` detail rows.
- `0` authority-status mismatches during the completed old-vs-canonical check.
- `0` target-HF or route-context mismatches during the completed check.
- The only change was metric eligibility and quantity on the same `223`
  recovered stocktake rows.

Monthly facility/commodity mart:

- Rebuilt row count: `27,854`.
- Atomic-to-period validation: `0` detail-row delta and `0` event delta for
  receipt and stocktake.
- The completed old-vs-canonical check showed the old mart missed `1,797`
  facility/month/commodity keys and `2,625` stocktake detail rows.

Stocktake completeness:

- Rebuilt row count: `10,584`.
- Duplicate keys: `0`.
- Duplicate grain rows: `0`.
- Missing calendar/org/district rows: `0`.
- Active-scope root coverage delta: `0`.
- Old `current_payload` columns were removed from the active surface and
  replaced with observed-detail semantics.

## Decision

The legacy JSON-backed path is closed.

Do not use these as active inputs:

- `supply_work.supply_regular_stock_event_fact`
- `supply_work.supply_routine_ledger_join_trial`
- [`07_build_supply_regular_stock_event_fact.sql`](../archive/2026-07-02_legacy_json_path/07_build_supply_regular_stock_event_fact.sql)
- [`08_check_supply_regular_stock_event_fact.sql`](../archive/2026-07-02_legacy_json_path/08_check_supply_regular_stock_event_fact.sql)
- [`20_build_supply_routine_ledger_join_trial.sql`](../archive/2026-07-02_legacy_json_path/20_build_supply_routine_ledger_join_trial.sql)
- [`21_check_supply_routine_ledger_join_trial.sql`](../archive/2026-07-02_legacy_json_path/21_check_supply_routine_ledger_join_trial.sql)

Use these for active routine work:

- `supply_work.supply_routine_stock_movement_observed_detail`
- `supply_work.supply_routine_stock_movement_authority_projection`

Do not use the rebuilt period/completeness marts as active inputs. They are
downstream artifacts and are now removal-bound until rebuilt from accepted
durable surfaces.

Historical notes and old profiles under `scripts/supply/` are context only.
They now live under [`archive/2026-07-02_legacy_json_path/`](../archive/2026-07-02_legacy_json_path/) and are not
authority where they conflict with `scripts/upstream/`.

## Questions for Hamza

None.
