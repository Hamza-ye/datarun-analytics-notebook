# RTN-001: Routine Activity And Template Authority Assessment

Date: 2026-07-12
Last updated: 2026-07-13

Status: independent evidence and current-state comparison complete. Routine
activity/template semantic roles accepted on 2026-07-13 in ADR-001; RTN-001 is
closed. No implementation authorized or performed.

## Objective

Independently determine which configured activities, templates, assignments,
and permissions define possible routine supply work, then compare that evidence
with the current two-pair routine extraction without assuming the extraction is
complete or correct.

## Authorized Changes

- Add read-only, reproducible profile SQL.
- Query the isolated local mirror.
- Document evidence, divergences, finding classifications, and open decisions.
- Document the local-mirror-first database workflow.

## Explicit Non-Goals

- No SQL build, delete, or database mutation.
- No patch to current routine, reference, product, completeness, AMDD, boundary,
  or dashboard contracts.
- No target physical model.
- No decision about stocktake selection, product/UOM, period inference,
  stockout, or replenishment.
- No claim that a currently configured form is automatically a stock-domain
  fact.

## Evidence Environment

Profiles ran against the program-owner-provided local mirror:

```text
container: datarun_meta_mirror_pg18
database: datarun_meta
database user: postgres
PostgreSQL: 18.4
profile time: 2026-07-12 18:16-18:18 UTC
```

Latest source extraction timestamps at profile time:

| source | latest extraction |
| --- | --- |
| `public.activity` | 2026-07-11 17:26:20 UTC |
| `public.assignment` | 2026-07-12 03:01:10 UTC |
| `public.team` | 2026-07-12 10:18:11 UTC |
| `public.data_template` | 2026-07-02 20:20:53 UTC |
| `public.data_submission` | 2026-07-12 01:14:45 UTC |
| `public.events` | 2026-07-12 01:23:23 UTC |
| `public.tall_canonical` | 2026-07-12 01:23:23 UTC |

The mirror is synchronized periodically from an operational database. Row
growth between analytics builds is expected. Counts in this note are therefore
evidence at the stated watermarks, not permanent thresholds.

## Profile SQL

- [01 activity/template authority](../discovery/sql/01_profile_rtn_001_routine_activity_template_authority.sql)
- [02 focused current/historical scope](../discovery/sql/02_profile_rtn_001_routine_scope_followup.sql)
- [03 surrounding template roles](../discovery/sql/03_profile_rtn_001_surrounding_template_roles.sql)
- [04 current pipeline parity](../discovery/sql/04_profile_rtn_001_current_pipeline_parity.sql)

All scripts use `BEGIN TRANSACTION READ ONLY` and end with `ROLLBACK`.

All four profiles completed with `ON_ERROR_STOP=1` against the local mirror.
The finalized profile 01 and profile 04 were rerun after query-label and scope
refinement and exited successfully. No database object or row was changed.

## Pass A: Independent Configured Scope

### Candidate routine activities

| project | activity | enabled | planned dates | independent reading |
| --- | --- | --- | --- | --- |
| `omLa3qfpQ9O` / project code null / `MUs activities` | `OKP7MWeEEZe` / `malariaunits_hfs` | project and activity enabled | none | Continuing MU-to-HF operational work family with several currently configured templates. |
| `EpzHffJoQNA` / `hfs_reports` / `MUs activities` | `c1bnCUk9Ywi` / `hf_msr` | project and activity enabled | none | Continuing HF monthly-reporting work family. |

The lack of planned dates does not make the activities invalid. It means the
current configuration does not itself provide date-effective routine scope;
that question belongs to RTN-005/RTN-007.

### Current assignment-and-permission scope

| activity | template | active assignments | active teams | target org units | current scope reading |
| --- | --- | ---: | ---: | ---: | --- |
| `hf_msr` | `wh_stocktake_hf_901` | 1,512 | 1,505 | 1,512 | Current configured HF monthly stocktake/report template. |
| `malariaunits_hfs` | `disbursement_invoice_903` | 2,478 | 22 | 1,106 | Current configured supply-shaped template; business role unresolved. |
| `malariaunits_hfs` | `health_facility_supply_301` | 2,478 | 22 | 1,106 | Current configured supply-monitoring template; business role unresolved. |
| `malariaunits_hfs` | `hf_receipt_902` | 2,478 | 22 | 1,106 | Current configured receipt template. |
| `malariaunits_hfs` | `hf_supervision_laboratory_402` | 1,239 | 11 | 1,106 | Current supervisory context; no stock-domain role asserted here. |
| `malariaunits_hfs` | `hf_supervision _physcian_401` | 1,239 | 11 | 1,106 | Current supervisory context; no stock-domain role asserted here. |

Every listed assignment/form row also has current enabled-team
`ADD_SUBMISSIONS` permission. Activity scope alone is not used as template
authority.

The receipt target list has advanced from the earlier 2,476-assignment snapshot
to 2,478 assignments and from 1,105 to 1,106 target org units. The two latest
assignments were created on 2026-07-10 for one HF under teams `1102` and `1103`.
This is expected operational source growth, not a contract defect.

### Current versus retained historical templates

| activity/template | nondeleted root submissions | current configured scope | evidence reading |
| --- | ---: | --- | --- |
| `hf_msr` / `wh_stocktake_hf_901` | 6,467 through 2026-07-11 | yes | Current template. |
| `hf_msr` / `wh_stocktake_901` | 56, all submitted 2026-01-30..31 | no assignment form or team add permission | Retained historical submissions from a retired template. The program owner's operational note confirms it is no longer active. |
| `malariaunits_hfs` / `hf_receipt_902` | 76 through 2026-06-30 | yes | Current configured receipt lane. |
| `malariaunits_hfs` / `health_facility_supply_301` | 396 through 2026-07-11 | yes | Current data collection; the historical “old form” label is no longer reliable. |
| `malariaunits_hfs` / `disbursement_invoice_903` | 23 through 2026-07-10 | yes | Current data collection; not unused. |
| `malariaunits_hfs` / `hf_return_904` | 1 submitted 2025-12-26 | no assignment form or team add permission | Retained historical submission, not current configured scope. |

“Nondeleted” describes retained source state. It does not mean the template is
currently enabled.

## Surrounding Template Role Evidence

### `health_facility_supply_301`

The form contains 396 nondeleted root submissions. Its `supply` repeat contains
1,879 populated product-period rows across 374 submissions, with:

- product field `amd` using the same nine medicine/RDT category families seen
  in routine stock work;
- `available_quantity`;
- `received_quantity`;
- `consumed_quantity`;
- `expired_quantity`;
- `redistributed_quantity`;
- `stockout_days`;
- `month_name`;
- `supply_date`; and
- root `visit_date_time` and `supply_team_type`.

Source dates extend through 2026-07-09. The source therefore contradicts the
old archived description of this template as merely an old, low-priority form.

The quantities cannot yet be classified as authoritative stock observations,
movements, consumption, or supervision-only context. The form structure and
activity eligibility prove that the data exist and remain in use; they do not
settle business meaning or double-counting risk.

### `disbursement_invoice_903`

The routine activity has 23 nondeleted invoice submissions with 57 detail rows.
The form contains category, quantity, UOM, batch/lot, expiry, voucher, receiver,
and voucher-date fields.

Only one submission populated UOM rows. Category evidence includes current
pack-style values plus several aliases/new categories. None of the 23 invoices
shares the same assignment and business date with an `hf_receipt_902`
submission. This rules out simple same-assignment/same-day duplication, but it
does not prove a movement side or independent accountable effect.

All 23 invoice submissions use assignments that resolve to receipt-scope HF
targets across 20 HFs. Their submitting teams resolve to one source-MU context.
This strengthens the evidence that assignment target and MU team context are
material, but it does not settle which side is the main warehouse or whether
the invoice duplicates another movement at a different recording time.

## Inventory-Staff Clarification And Decision

On 2026-07-13, inventory staff clarified through the program owner:

- the latest `health_facility_supply_301` removed “quantity dispensed during
  the visit”; it is not a supply/disbursement form and is a retrospective
  monthly aggregation/supervision report; and
- `disbursement_invoice_903` records quantity disbursed in association with
  main warehouses.

This closes the activity/template role question. The accepted interpretation
is recorded in
[ADR-001](../decisions/ADR-001-ROUTINE-ACTIVITY-TEMPLATE-SEMANTIC-ROLES.md).
The invoice movement direction is deliberately routed to RTN-002 because the
staff wording and platform assignment context do not yet identify both sides.

## Pass B: Comparison With Current Routine Work

The current observed-detail build hard-codes only:

```text
OKP7MWeEEZe / z0xxGWenaov  -> receipt
c1bnCUk9Ywi / eKCIxhng48k  -> stocktake
```

That boundary correctly excludes currently retired `hf_msr/wh_stocktake_901`
and `malariaunits_hfs/hf_return_904` source rows. It also excludes two
currently configured and used supply-shaped routine templates whose domain
roles were parked by the old narrow-first task sequence.

The current generic `ref_core.activity_template_scope` represents operational
eligibility correctly, but `ref_core.activity_semantic_role` and
`ref_core.activity_template_semantic_role` contain no routine work-family,
activity-role, or template-role declarations. AMDD is currently the only
supply work family declared in those generic semantic surfaces.

The older source-authority registry has routine receipt and stocktake target
list declarations. It does not provide a complete routine activity/template
semantic-role map and still labels its declarations `candidate`.

## Materialization Watermarks

Current local-mirror standing:

| surface | build timestamp UTC | relevant rows |
| --- | --- | ---: |
| routine observed detail | 2026-07-04 00:09 | 182 receipt detail; 36,820 stocktake detail |
| routine authority projection | 2026-07-04 00:10 | 37,002 |
| routine product quantity projection | 2026-07-03 16:57 | 36,680 |
| routine stocktake snapshot selection | 2026-07-03 20:04 | 28,364 |
| routine movement handoff | 2026-07-03 20:15 | 28,546 |
| routine period inference | 2026-07-03 20:23 | 19,308 |

At the 2026-07-12 source watermark:

- receipt source parity with observed detail remains exact;
- 379 newer `wh_stocktake_hf_901` submissions / 2,606 events are present after
  the observed-detail build;
- the July 4 authority projection contains 322 stocktake detail events absent
  from the July 3 product projection; and
- no reverse product-only event keys exist.

Daily source growth is expected. This evidence does not by itself prove that a
refresh schedule failed. It proves that consumers cannot infer one coherent
source/as-of watermark from current object names or counts. A refresh SLA,
dependency replay rule, and visible readiness/as-of contract are missing.

## Findings And Classifications

| finding | classification | assessment |
| --- | --- | --- |
| Current `hf_msr` scope uses `wh_stocktake_hf_901`; the 56 generic stocktakes are retained historical evidence. | `F0` no change required | Current two-pair extraction is correct on this exclusion. Preserve history outside current eligibility. |
| Current `malariaunits_hfs/hf_return_904` is not configured; its one source submission is historical. | `F0` no change required | Do not add it to current routine scope merely because a source row exists. |
| Routine work has no declared generic activity/template semantic-role rows. | `F3` missing companion surface | Later accepted routine semantic declarations are needed; current operational scope and observed rows must not invent their roles. |
| Archived/current documentation calls `health_facility_supply_301` old/low-priority although it is currently configured and used through July 2026. | `F1` documentation/status correction | Patch only after its current business role is decided so the replacement wording is accurate. |
| `health_facility_supply_301` is a current retrospective monthly supervision/aggregation form, not a direct supply transaction. | `F3` missing companion surface if later needed | Keep visible as source-reported aggregate evidence, but exclude it from receipt, stocktake, ledger, and apparent-consumption effects. A later companion summary requires its own grain/time contract. |
| `disbursement_invoice_903` records main-warehouse-associated disbursed quantity. | `F3` missing movement companion plus RTN-002 direction gate | Preserve it as a movement candidate. Do not apply a sign, holder effect, or UOM rule until its accountable sides and relation to `hf_receipt_902` are accepted. |
| The current observed-detail name/boundary can be read as all routine stock movement although it is a narrow receipt/stocktake slice. | `F1` documentation/naming risk | Do not rename during assessment. Later contracts should state the bounded pair or replace it deliberately. |
| Periodically growing source and differently timed materializations have no declared consumer freshness/as-of/readiness contract. | `F3` missing companion operational contract/surface | Define replay dependency, watermark, freshness status, and consumer SLA before certifying current/latest stock. Source growth itself is expected. |
| Current active-scope counts differ from earlier dated profile counts. | `F0` no change required | Treat counts as dated evidence, not permanent thresholds. Reconcile only documents that incorrectly claim an undated current count. |
| Two nondeleted current-template stocktake roots reference assignments now deleted. | `F0` at RTN-001; route to RTN-005/007 | Historical observation remains source evidence while current target scope excludes deleted assignments. Effectivity semantics remain a later decision. |

## Accepted Safe Treatment

- Keep the current two-pair routine calculations unchanged.
- Retain surrounding source evidence and current operational eligibility.
- Do not call `health_facility_supply_301` old or inactive.
- Treat `health_facility_supply_301` as a retrospective monthly summary with no
  direct stock effect.
- Retain `disbursement_invoice_903` as a movement candidate without applying
  movement sides or stock effects.
- Do not replay or modify the current routine pipeline during this assessment.

## Next Step

1. Continue RTN-002 holder/source meaning for the accepted routine
   receipt/stocktake lane.
2. Use the [RTN-002 invoice assessment](rtn002_invoice_temporal_identity_assessment_2026-07-13.md)
   to keep unresolved invoice direction non-blocking and non-stock-effecting.
3. Retain the historical/current eligibility distinction.
4. Do not implement the semantic map until a separate contract/build task is
   authorized.
