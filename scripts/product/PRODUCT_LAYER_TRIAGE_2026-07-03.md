# Product Layer Triage

Date: 2026-07-03

Status: strategy triage, not a product contract.

This note parks the reference-layer work and inventories product-adjacent
material from supply, ICCM, and upstream documents. Older work is context only.
Nothing here promotes archived assumptions into a product bridge, projection,
ledger, completeness surface, or BI metric.

## Intended Final Picture

The durable stack should stay split:

| layer | owner | owns | does not own |
| --- | --- | --- | --- |
| platform source | `scripts/upstream` | metadata, events, tall values, submission state, platform identifiers | product identity, consumption, BI metrics |
| reference layer | `scripts/upstream` / `ref_core` | entity identity, target lists, assignment scope, relationships, exact bridges | product/unit rules, stock balances, completeness metrics |
| product layer | `scripts/product` | product identity, source category bridge, unit/base-unit multiplier, product quality gates | observed extraction, activity scope, custody, consumption, completeness |
| projection layer | future domain folder or schema | observed detail rows joined to reference and product context at source-faithful grain | ledger math or BI aggregation |
| inventory/ledger layer | future downstream contract | stocktake selection, receipts between snapshots, returns, reconciliation, closeout | source identity rules or product bridge definitions |
| analytics/BI layer | future downstream contract | completeness, service volume, stock pressure, correlation, dashboards, aggregate marts | upstream/reference/product authority |

The point is to let one layer be wrong and be fixed without collapsing the
others. A product bridge can be corrected without rewriting target lists. A
consumption method can be replaced without changing product identity.

## Inventory And Boundary Triage

### Current Supply Work

| artifact | useful evidence | transfer risk | boundary owner | action |
| --- | --- | --- | --- | --- |
| `supply_work.supply_routine_stock_movement_observed_detail` from `22_build_supply_routine_stock_movement_observed_detail.sql` | Active observed routine receipt/stocktake detail rows from `events` + `tall_canonical`; carries raw category, raw quantity, option metadata, and source quality. | Re-adding product CASE mapping or convention quantities here would blur observed source values with product meaning. | observed work now; product/projection later | Keep as source-faithful observed candidate. Product meaning comes from the product bridge and product-aware projection. |
| `supply_work.supply_routine_stock_movement_authority_projection` | Joins observed routine stock rows to reference context. | Adding product identity or base-unit quantity here would mix authority context with product meaning. | projection layer | Keep as authority projection candidate. New downstream product quantity work should consume the product-aware quantity projection. |
| `supply_work.supply_campaign_team_movement_authority_projection` | AMDD team receipt/return actor, store/work context, selected Team, and managed-team relation. | Adding product columns would mix campaign reference/custody with product/quantity. | campaign projection/reference candidate | Keep product/quantity out. |
| `supply_work.supply_campaign_team_movement_product_quantity_projection` | Checked AMDD receipt/return product quantity rows through the same product bridge as routine. | The current build also extracts observed detail rows internally, so it should not become the durable extraction pattern. | projection layer, transitional extraction shape | Keep as checked product evidence; reconcile layer shape before inventory/ledger. |
| `34_profile_campaign_movement_value_lanes.sql` and task 20 | Confirms AMDD and ITN have movement value lanes; AMDD observed category values mostly do not resolve to option UID. | Option UID alone could be over-trusted; ITN has metadata but no observed rows in this DB. | product stress-test evidence | Keep read-only. Re-run after ITN observed projections are synced. |
| `35_profile_supply_product_unit_conventions.sql` and task 21 | Strongest current evidence for shared routine + AMDD product meanings, pack-to-base multipliers, unresolved option UID behavior, and PMQ split. | The profile itself is evidence only; the active bridge is under `scripts/product`. | product layer | Seed evidence for the supply product/unit contract and bridge. |
| `supply_work.supply_hf_reporting_completeness_month_mvp` | Current downstream monitoring completeness candidate. | Completeness can be mistaken for product or stock quality. | analytics/downstream contract | Keep outside product. It may consume product later only if a product-aware completeness question is defined. |

### Archived Supply Work

| artifact | useful evidence | transfer risk | boundary owner | action |
| --- | --- | --- | --- | --- |
| `archive/2026-07-02_legacy_json_path/04_profile_supply_commodity_uom.sql` and task 2 | Historical commodity/UOM evidence; early RDT pack conversion and raw category mapping. | Uses raw payload and pivot comparison from the retired path; chose inline mapping for a first build. | product evidence only | Do not use as authority. Revalidate any carried rule through current `events`/`tall_canonical` profiles. |
| `archive/2026-07-02_legacy_json_path/11_profile_supply_inferred_consumption_path.sql` and task 5A | Useful thinking for snapshot selection and inferred consumption quality flags. | It is inventory/consumption logic, not product identity. | future inventory/ledger contract | Keep as context only when designing consumption. |
| `archive/2026-07-02_downstream_marts_retired/*` | Shows old facility/commodity period mart and stocktake completeness approach. | Old mart aggregated stocktake balances and product keys before the layer split. | analytics/downstream only | Do not recreate. Rebuild later from reviewed product + projection + downstream contracts. |
| archived assignment/authority inputs | Historical reference-layer context. | No product ownership. | reference archive | No product action. |

### Current ICCM Work

| artifact | useful evidence | transfer risk | boundary owner | action |
| --- | --- | --- | --- | --- |
| `iccm_work.iccm_observed_work_overlay` | Current active observed root-event overlay from `events` + `tall_canonical`. | Root overlay does not expose product/stock detail values. | observed-work layer | Keep as observed participation input, not product input. |
| `iccm_work.iccm_chv_scope_input`, `iccm_tfc_chv_authority_input`, `iccm_chv_admin_district_input` | CHV identity/scope/admin context. | Product work could accidentally inherit CHV scope as stock denominator or product owner. | reference layer | Keep separate. Product bridge should not define CHV scope. |

### Archived ICCM Work

| artifact | useful evidence | transfer risk | boundary owner | action |
| --- | --- | --- | --- | --- |
| `archive/2026-07-02_pre_upstream_contract_work/05_build_chv_submitted_work_fact.sql` and task 4 | Historical stock-consumption field names and observed product values such as `mrdt_cassette`, ACT tapes, received/consumed/balance fields, and ACT80 extreme flag. | Removal-bound fact extracted selected values from `data_submission.form_data`, conflicting with the current platform source contract for new work. | product evidence only; future ICCM projection | Do not revive. If ICCM stock/product work starts, first profile stock-consumption detail from metadata + `events` + `tall_canonical`. |
| `chv_stock_pressure_month_fact` archived build and stock-pressure notes | Shows an old analytics question: cases beside latest known stock position. | Mixes product shortcuts, stock pressure, service volume, and dashboard flags. | analytics/downstream contract | Keep as context only after a clean product bridge and observed detail projection exist. |
| `chv_service_volume_month_fact` archived build | Service aggregate, not product. | Could be mistaken as current BI/product surface. | analytics/downstream contract | Leave archived. |
| `chv_reporting_readiness_month_fact` and removed completeness archive | Completeness/readiness history. | Completeness assumptions were already rejected/removed. | analytics/downstream contract | Do not use for product. |

### Upstream And Reference-Layer Leftovers

| artifact | useful evidence | transfer risk | boundary owner | action |
| --- | --- | --- | --- | --- |
| `DECISION_GATE_REGISTER.md` product gates | No current product/unit gate remains after PMQ closure. | Product gates should not live upstream unless they cross boundaries. | product layer, with upstream pointer only if cross-layer | Keep future product gates in `scripts/product` unless they affect reference or downstream boundary decisions. |
| `HF_REPORTING_COMPLETENESS_SOURCE_AUTHORITY_WORKSHEET.md` | Correctly says stocktake/receipt dates matter later for inventory/consumption. | Completeness can drift into stock/product quality. | analytics/downstream contract | Keep outside product except for any future product-aware QA question. |
| `CAMPAIGN_CUSTODY_MOVEMENT_SOURCE_AUTHORITY_WORKSHEET.md` product section | Correctly parks product/quantity outside campaign authority. | Campaign custody could absorb product rules. | campaign/reference plus product boundary | Keep product/quantity outside campaign authority. |
| `REFERENCE_LIST_LAYERING_CONTRACT.md` downstream candidate language | Defines lane separation and observed-work boundary. | Product layer should not be retrofitted into reference contract casually. | upstream contract | No contract patch now. |

## Chosen Strategy For This Pass

Status update: this triage led to the product contract and bridge. The active
bridge now covers all profiled routine and AMDD supply categories; PMQ 15 mg
and PMQ 7.5 mg are split into distinct valid product keys. Routine stock detail
and AMDD campaign movement detail rows now also have checked product-aware
quantity projections that use the bridge instead of embedded product CASE
logic.

The boundary remains:

```text
raw observed category/value
-> product/category bridge
-> submitted unit and base-unit multiplier
-> product-aware quantity projection
-> layer surface reconciliation
-> inventory/ledger or analytics surface
```

The product layer should be small. It should maintain only the rows that cannot
be safely derived from platform metadata and observed values:

- source category value to product key.
- source category value to submitted unit.
- submitted unit to base unit multiplier.
- product family/reporting group.
- quality status and decision gate when a real product/unit gate exists.

It should not maintain generated event rows, target lists, full product facts,
or dashboard aggregates.

## Candidate Work Items

| priority | item | boundary owner | this pass? | notes |
| --- | --- | --- | --- | --- |
| 1 | Write a supply product/unit contract | product | done | Defines bridge grain, required columns, quality states, and valid rows. |
| 2 | Create a supply product/unit bridge build/check | product | done | Seeded from task 21 evidence, not from archived inline CASE logic. |
| 3 | Close PMQ product/unit gates | product | done | PMQ 15 mg and PMQ 7.5 mg are distinct valid products in the product/unit bridge. |
| 4 | Replace hard-coded routine product CASE logic | projection | done | Built `supply_work.supply_routine_stock_product_quantity_projection`; lower routine observed and authority surfaces no longer carry product/convention columns. |
| 5 | Product-aware AMDD quantity projection | projection | done | Built `supply_work.supply_campaign_team_movement_product_quantity_projection`; depends on product bridge and does not change campaign custody/reference. |
| 6 | Layer surface reconciliation | observed/projection | current | Settle observed extraction, authority projection, product quantity, and naming conventions before inventory/ledger. |
| 7 | ITN product/value re-profile | product stress test | later | Trigger after ITN submissions/events/tall are synced. |
| 8 | ICCM stock-consumption product profile | product stress test | later | Must start from metadata + `events` + `tall_canonical`, not archived `form_data` extraction. |
| 9 | Inventory/consumption strategy | inventory/ledger | later | Depends on product-aware quantity projection and settled layer boundaries. |
| 10 | Completeness/readiness strategy | analytics/downstream | later | Not product. It consumes reviewed reference and observed inputs. |
| 11 | Case-stock overlap identity/scope preparation | reference future slice | later | Already gated upstream; product layer may provide product identity for RDT/ACT comparisons after reference overlap is profiled. |

## Questions For Hamza

None blocking before reviewing this triage.

The first decision after review is the layer surface reconciliation boundary
for the accepted routine and AMDD product quantity projections.
