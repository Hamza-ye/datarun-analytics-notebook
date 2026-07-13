# RTN-002 Routine Holder And Source Assessment

Date: 2026-07-13

Status: read-only assessment completed; business meanings accepted in ADR-002;
no implementation or existing contract was changed.

## Scope

This assessment independently checks holder, submitting-party, source-MU, and
stocktake reporting-period evidence for:

- `malariaunits_hfs/hf_receipt_902`; and
- `hf_msr/wh_stocktake_hf_901`.

The parked routine invoice is covered by its separate assessment and cannot
determine these meanings.

## Business Authority Received

The program owner confirmed:

1. Routine `hf_receipt_902` is an MU dispatch/delivery recorded on behalf of
   the HF.
2. The submitting MU team is the accountable issuing warehouse.
3. The current HF stocktake UI asks the HF team to select a month label. DataRun
   stores that selected month as its first calendar day.
4. The stocktake quantity means the assigned HF's closing balance at the end of
   the selected month, even when submission occurs later or at month-end.
5. Older versions used an entered date but retained the closing-month meaning.
6. Multiple same-month submissions can be entry errors or correction attempts.
   Operational staff can review and correct month-selection errors, but DataRun
   has not supplied an analytical supersession mechanism.

## Reproducible Evidence

Profile:

- [RTN-002 holder/source profile](../discovery/sql/06_profile_rtn_002_receipt_stocktake_holder_source.sql)

Execution:

```text
host: 127.0.0.1
port: 5456
database: datarun_meta
container: datarun_meta_mirror_pg18
execution date: 2026-07-13
transaction: BEGIN TRANSACTION READ ONLY / ROLLBACK
```

The mirror grows through periodic operational synchronization. These counts are
dated current-replica evidence, not permanent thresholds. Airbyte-added fields
were not used in holder/source/period conclusions; see the
[RTN-001 to RTN-004 dependency audit](rtn001_to_rtn004_airbyte_dependency_audit_2026-07-13.md).

## Receipt Findings

The mirror contains 76 active routine receipt submissions through 2026-06-30,
covering 74 assignments, 73 distinct bridged target holders, and three
submitting teams.

All 76:

- match current `supply_routine_receipt_scope` assignment-target evidence;
- have submission team equal to the assignment team;
- have submission org unit equal to the assignment-target org unit;
- have exactly one nondeleted root event; and
- resolve the submitting team through a `valid` source-MU relationship.

The three submitting teams resolve to three MU org units using the declared
team-user/user-group relationship. This supports the program owner's source-MU
accountability meaning for observed rows.

The receipt template records date, voucher number, product/category, and
quantity. It does not contain a separate HF acknowledgment fact. The accepted
meaning is therefore an MU-recorded dispatch/delivery to the target HF, not an
independent recipient confirmation.

## Stocktake Holder Findings

The mirror contains 6,467 nondeleted stocktake submissions through 2026-07-11,
covering 1,284 assignments and 1,278 submitting teams.

- 6,465 submissions match current stocktake target-scope evidence.
- Two submissions refer to assignments now deleted, matching the already-known
  historical-scope exception.
- Every matched submission uses the assignment team and assignment-target org
  unit.
- Every submission has exactly one nondeleted root event.

This supports assignment-target HF as holder and assignment team as HF
reporting persona. It does not turn the team user into the stock holder.

Of the 6,467 roots, 5,960 contain product/category and quantity detail. Roots
without stock detail remain submission/status evidence rather than zero-stock
observations.

## Selected Month And Time Findings

All 6,467 roots contain a parseable source date. Storage behavior changes by
template version:

| version | submissions | first-of-month | other day |
| ---: | ---: | ---: | ---: |
| 1 | 171 | 7 | 164 |
| 2 | 856 | 830 | 26 |
| 3 | 3,027 | 3,027 | 0 |
| 4 | 2,413 | 2,413 | 0 |

Versions 3-4 provide complete source evidence for normalized month-start
storage. Version 1 is consistent with the older entered-date behavior. Version
2 is transitional/mixed.

Selected month relative to submission month:

| relationship | submissions |
| --- | ---: |
| previous month | 3,948 |
| same month | 985 |
| older than previous month | 1,517 |
| future month | 17 |

The distribution supports keeping selected reporting month separate from
submission time. Older/future choices are review signals, not a reason to
reinterpret the stored first day as a physical observation timestamp.

The accepted time roles at this gate are:

```text
selected month / business month
    reporting-period identity

calendar month end
    semantic effective period end for the closing balance

source raw date
    retained version-specific evidence

created / modified time
    platform submission history

physical count time
    unknown
```

RTN-005 still must define late, modified, correction-effective, and as-of
behavior.

## Competing Submission Findings

At target-HF/month grain the source contains:

| evidence | count |
| --- | ---: |
| HF/month groups | 4,757 |
| single-submission groups | 3,979 |
| competing-submission groups | 778 |
| submissions inside competing groups | 2,488 |
| maximum submissions in one group | 53 |
| competing groups with multiple creators | 6 |
| competing groups crossing template versions | 82 |

Competing rows are compatible with several meanings: repeated entry, wrong
month selection, correction, or another operational resubmission. Timestamps
cannot distinguish those meanings by themselves.

Operational staff can review and correct a month-selection error. The current
source still lacks a universal, durable analytical signal identifying which
submission was corrected, invalidated, or superseded. This is an `F5`
RTN-004 decision, not an RTN-002 holder/source blocker.

## Divergence From Current Handoff

The existing routine handoff is directionally supported on:

- assignment-target HF as receipt destination and stocktake holder;
- submitting-team source MU for receipts;
- stocktake as an observation rather than a movement;
- `business_month` as reporting month; and
- preservation of competing evidence.

It is incomplete or potentially ambiguous on:

- receipt being entered by the accountable issuer on the HF's behalf rather
  than independently acknowledged by the HF; and
- the stocktake month representing closing balance at month-end while the
  stored first day is only a normalized period key.

Primary classification: `F1` documentation/contract clarification. No current
calculation is proven defective by this gate. Patch the handoff only through a
later bounded contract task after the remaining routine gates establish product,
snapshot, and time behavior.

## Accepted Safe Treatment

- Model accepted routine receipt direction as accountable MU warehouse to
  assignment-target HF.
- Qualify it as issuer-recorded delivery evidence, not independent recipient
  acknowledgment.
- Model stocktake quantity as target-HF closing balance for the selected month.
- Never use stored month-start as physical count timestamp.
- Keep raw date, month key, semantic month end, created time, and modified time
  distinct.
- Retain every competing submission until RTN-004 accepts precedence and
  correction semantics.
- Preserve roots without detail as reporting/status evidence, not zero stock.

## Next Step

Begin the read-only RTN-003 product applicability and UOM assessment. RTN-004
will later return to duplicate rows, competing submissions, operational review,
month corrections, and supersession.
