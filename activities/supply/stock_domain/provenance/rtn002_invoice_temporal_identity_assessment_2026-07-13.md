# RTN-002 Routine Invoice Temporal And Identity Assessment

Date: 2026-07-13

Status: read-only evidence assessed; invoice direction remains unresolved but is
not a blocker for the accepted routine receipt/stocktake assessment.

## Purpose And Boundary

This bounded RTN-002 step tests whether `disbursement_invoice_903` can safely
receive a current routine movement role from its timing, assignment target, and
entered receiver fields.

It does not:

- delete, correct, or relabel source submissions;
- assign a source party, destination party, sign, unit conversion, or holder
  effect;
- accept a row as operational merely because it was submitted;
- declare a row to be test/training data from pattern evidence alone; or
- change existing SQL, database objects, contracts, or Superset.

The program owner supplied an operational hypothesis: the form was used before
the January AMDD campaign for movement involving main/MU warehouses; HF-facing
use should have stopped after the campaign; and recent rows appear test- or
training-like. This is relevant business evidence, but the owner described it
as a belief rather than confirmed lifecycle and counterparty authority.

## Reproducible Evidence

Profile:

- [RTN-002 invoice temporal/identity profile](../discovery/sql/05_profile_rtn_002_invoice_temporal_identity_evidence.sql)

Execution:

```text
host: 127.0.0.1
port: 5456
database: datarun_meta
container: datarun_meta_mirror_pg18
execution date: 2026-07-13
transaction: BEGIN TRANSACTION READ ONLY / ROLLBACK
```

The mirror is periodically synchronized from the operational database. Counts
are dated current-replica evidence and may increase. Airbyte-added fields were
not used in the activity/time/identity conclusions; see the
[RTN-001 to RTN-004 dependency audit](rtn001_to_rtn004_airbyte_dependency_audit_2026-07-13.md).

## Activity And Time Evidence

The one template UID `TL8aYAW2SkP` is used in four distinct activity contexts.
The activity context must therefore remain part of every interpretation.

| activity | submissions | creation range | relation to AMDD planned window |
| --- | ---: | --- | --- |
| `malariaunits_hfs` | 23 | 2025-12-26 through 2026-07-10 | 1 before; 0 during; 22 after |
| `warehouse_movement` | 6 | 2025-12-26 through 2026-03-09 | 1 before; 0 during; 5 after |
| `amdd202601` | 50 | 2026-01-05 through 2026-01-13 | 40 before; 10 during; 0 after |
| `test25` | 2 | 2026-01-17 | 2 after under an explicitly test-named activity |

The accepted AMDD planned window is 2026-01-09 through 2026-01-15. The 40 AMDD
invoice submissions created before that window are consistent with a possible
campaign-preparation role, but timing alone cannot identify both movement
parties or establish a stock effect.

The 23 `malariaunits_hfs` submissions split as follows:

| creation evidence | submissions | entered business-date evidence |
| --- | ---: | --- |
| 2025-12-26 | 1 | 2025-12-26 |
| 2026-01-19 | 4 | 2026-01-19 |
| 2026-01-19 through 2026-01-23 | 8 | back-entered dates 2026-01-01 through 2026-01-04, with 15-19 day creation lag |
| 2026-07-10 | 10 | 2026-07-04 through 2026-07-10 |

Creation time and entered business date must remain separate. Neither should be
silently substituted for the other as movement-effective time.

## Recent Cluster Evidence

The ten recent `malariaunits_hfs` submissions form one concentrated cluster:

- all were created on 2026-07-10 within 1 hour, 55 minutes, and 45 seconds;
- all use one submitting team and one creator account;
- they span ten assignments and ten assignment-target HFs;
- each submission has one detail row and all use category `DRDT10`;
- 8 of 10 quantities are `1`; the other quantities are `3` and `14`; and
- only six voucher numbers are used, producing four repeated-number rows.

These are strong reasons for operational review and are consistent with the
program owner's test/training concern. They are not, without source-owner
confirmation or an authoritative invalidation/correction fact, proof that the
submissions are test data.

All ten recent rows have a populated `wh_recievedby` value and ten distinct
receiver-name values. The local-mirror profile found no exact receiver-name
match to the creator or the currently attached submitting-team user. The same
exact-match check found zero matches across all 81 invoice submissions in the
four activities. This does not disprove the owner's observation: current
`team_user` occupancy may differ from historical occupancy, another party's
account may be relevant, and name formatting is not stable identity authority.
It does mean the exact self-name assertion was not reproduced by this check and
must not be documented as a database fact.

## Identity And Direction Finding

All 23 `malariaunits_hfs` invoice submissions resolve through their assignments
to current receipt-scope HF targets, and their submitting teams resolve to one
MU context. That identifies workflow context only.

It does not prove:

- that the assignment-target HF is the receiving movement party;
- that the submitting MU context is the issuing stock holder;
- that main warehouse and MU warehouse are one party or two parties;
- that `wh_recievedby` is a durable party identifier; or
- that the invoice is the counterpart of `hf_receipt_902`.

Observed assignment participation cannot create the missing counterparty
relationship. Movement direction and accountable sides therefore remain an
`F4` missing-source-fact finding for current modeling. The possible historical
role remains an `F5` unresolved business-meaning decision if a future consumer
requires these invoices.

## Non-Blocking Disposition

Use this treatment while the historical direction is unresolved:

| concern | safe treatment |
| --- | --- |
| Source preservation | Keep every nondeleted invoice submission and its trace visible as immutable source evidence. |
| Current routine stock effect | Exclude invoice rows from accepted routine receipt, stocktake, position, consumption, and reconciliation arithmetic. |
| Assignment-target HF | Treat as workflow/reference context, not as a movement counterparty. |
| Pre-/during-campaign rows | Retain as historical warehouse-movement candidates; do not promote them into the AMDD or shared fact model without a bounded direction/custody contract. |
| Post-campaign rows | Mark conceptually as questionable lifecycle/quality-review candidates, not authoritative routine movements. |
| Suspected test/training rows | Do not auto-delete or auto-label. Require source-owner confirmation or a durable invalidation/correction fact before an operational status changes. |
| RTN-002 progress | Continue holder/source assessment for the accepted `hf_receipt_902` and `wh_stocktake_hf_901` routine lane without waiting for invoice direction. |

This does not add a new implementation surface. It narrows the active model and
parks unsupported invoice meaning at the edge.

## Operational Follow-Up Boundary

If inventory operations confirms that the form should no longer be available
for `malariaunits_hfs` HF assignments, disabling its future assignment/form
permission is an operational source-governance change. Confirming or
invalidating suspected training submissions is a source correction action.
Neither action is required to continue the stock-domain assessment, and neither
is authorized by this read-only step.

Reopen invoice direction only when at least one of these occurs:

1. a consumer explicitly needs historical main/MU warehouse movement;
2. an authoritative owner identifies both accountable parties and the
   assignment target's role;
3. a source lifecycle/effectivity rule is provided; or
4. the form is proposed for a new operational workflow.

## Next Bounded Step

Continue RTN-002 with the accepted routine pair:

1. independently verify how `hf_receipt_902` assignment target, submitting MU
   context, and recorded receiver evidence identify holder/source roles;
2. independently verify `wh_stocktake_hf_901` holder identity and reporting
   persona; and
3. compare those findings with the existing target-HF handoff without letting
   the parked invoice determine the result.
