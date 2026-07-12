# ADR-001: Accept Routine Activity And Template Semantic Roles

Date: 2026-07-13

Status: accepted from source/reference evidence, program-owner operational
context, and inventory-staff clarification. Movement direction for the routine
disbursement invoice remains unresolved and parked under RTN-002.

## Context

RTN-001 independently profiled configured activity/template scope before
comparing the current routine extraction. It found:

- one currently eligible HF monthly stocktake template and one retained retired
  predecessor under `hf_msr`;
- several currently eligible templates under `malariaunits_hfs`;
- continuing use of `health_facility_supply_301` and
  `disbursement_invoice_903`; and
- no routine work-family/template-role declarations in the generic semantic
  reference surfaces.

Inventory staff clarified:

- the latest `health_facility_supply_301` removed “quantity dispensed during
  the visit”; the form is not a supply/disbursement form and instead records a
  retrospective monthly aggregation/supervision summary; and
- `disbursement_invoice_903` records disbursed quantity associated with main
  warehouses.

Local-mirror evidence also shows that all 23 nondeleted routine invoice
submissions use assignments that resolve to receipt-scope HF targets, while the
submitting teams resolve to one MU context. This does not settle whether the
main/MU warehouse is the source or destination side.

## Decision

Accept this routine semantic-role map:

| activity | template | semantic role | stock-domain treatment | current standing |
| --- | --- | --- | --- | --- |
| `malariaunits_hfs` | `hf_receipt_902` | Routine receipt recorded against the assigned target HF. | Recorded inbound-movement candidate under the existing bounded lane. | current accepted role |
| `malariaunits_hfs` | `disbursement_invoice_903` | Main-warehouse-associated disbursement record. | Recorded movement candidate; source/destination/custody direction and relationship to HF receipt remain RTN-002 decisions. | current accepted role with gated direction |
| `malariaunits_hfs` | `health_facility_supply_301` | Retrospective monthly HF supply supervision/aggregation summary. | Source-reported aggregate evidence only; no direct stock movement or authoritative receipt/stocktake effect. A later companion summary fact may consume it under its own contract. | current accepted non-stock-effect role |
| `malariaunits_hfs` | `hf_supervision_laboratory_402` | Laboratory supervision context. | Outside current stock-domain facts. | current non-stock context |
| `malariaunits_hfs` | `hf_supervision _physcian_401` | Physician supervision context. | Outside current stock-domain facts. | current non-stock context |
| `malariaunits_hfs` | `hf_return_904` | Retained historical return-form evidence. | No current routine role; no stock effect from mere source presence. | historical retired role |
| `hf_msr` | `wh_stocktake_hf_901` | Routine monthly HF stock-on-hand report/observation. | Recorded stock-observation candidate under the existing bounded lane. | current accepted role |
| `hf_msr` | `wh_stocktake_901` | Retained predecessor stocktake evidence. | Historical source evidence only; not current template scope. | historical retired role |

The semantic map classifies role and current/historical scope. It does not
accept product/UOM rules, monthly snapshot selection, effectivity, movement
direction, consumption truth, or derived stock arithmetic.

## Consequences

1. RTN-001 is closed.
2. The current two-pair calculations remain unchanged during assessment.
3. `health_facility_supply_301` must not be added to receipt, stocktake, ledger,
   or apparent-consumption calculations. Its monthly values remain visible
   source evidence and may justify a separately contracted companion summary.
4. Documentation describing `health_facility_supply_301` as simply old or
   inactive is stale and should be corrected in bounded reconciliation work.
5. `disbursement_invoice_903` must remain visible as a movement candidate. It
   must not receive a sign, source/destination party, holder effect, or UOM
   treatment until RTN-002/RTN-003 decisions support them.
6. Later reference implementation may add routine work-family/activity/template
   semantic declarations using this map. This ADR does not authorize that SQL.
7. RTN-002 becomes active with this precise question:

> Does `disbursement_invoice_903` represent stock issued from the main/MU
> warehouse to the assignment-target HF, or stock issued from an upstream party
> to the main warehouse? If another interpretation applies, identify both
> accountable sides and the meaning of the assignment target.

Subsequent RTN-002 profiling found no source authority for either direction.
The invoice is therefore parked as preserved source evidence with no current
routine stock effect, allowing receipt/stocktake holder assessment to continue.
See the [RTN-002 invoice assessment](../provenance/rtn002_invoice_temporal_identity_assessment_2026-07-13.md).

## Evidence

- [RTN-001 assessment](../provenance/rtn001_routine_activity_template_authority_assessment_2026-07-12.md)
- [Surrounding-template profile](../discovery/sql/03_profile_rtn_001_surrounding_template_roles.sql)
- Program-owner inventory-staff response received 2026-07-13
