# ADR-002: Accept Routine Holder, Source, And Stocktake Period Meaning

Date: 2026-07-13

Status: accepted from program-owner operational authority and consistent
source/reference evidence. Snapshot precedence, correction/supersession, and
broader time policy remain gated under RTN-004/RTN-005.

## Context

RTN-002 had to determine whether routine receipt and stocktake rows identify a
stock holder and accountable source without inheriting unsupported meaning from
the existing handoff.

The program owner supplied these operational meanings:

- `hf_receipt_902` is an MU dispatch/delivery recorded by the MU on behalf of
  the assigned HF;
- the submitting MU team represents the accountable issuing warehouse;
- `wh_stocktake_hf_901` is submitted through the HF team for the assigned HF;
- in current template versions the user selects a month label, while DataRun
  stores the first day of that month;
- the selected month represents the HF closing balance at that month-end;
- older template versions used an entered date, but the same closing-month
  convention applies; and
- multiple submissions for one month can be entry errors or corrections.
  Operational staff can review and correct month-selection errors, but DataRun
  does not yet provide a durable analytical correction/supersession meaning.

The read-only local-mirror profile found evidence consistent with these
meanings and no conflicting holder/source relationship.

## Decision

Accept the following bounded routine meanings.

### Routine receipt

For accepted `malariaunits_hfs/hf_receipt_902` rows:

- source holder/accountable issuer: the MU warehouse represented by the
  submitting MU team and its accepted source-MU relationship;
- destination holder: the assignment-target HF;
- direction: MU warehouse to target HF; and
- evidence meaning: recorded dispatch/delivery entered by the issuer on the
  HF's behalf.

The receipt is not an independent acknowledgment submitted by the HF. A row is
evidence of the recorded delivery transaction; it is not separate proof that
the recipient independently confirmed physical receipt.

Target route/group remains contextual validation only. It cannot replace the
submitting team's accepted MU relationship. A future receipt whose source MU
cannot be resolved must remain visible but cannot receive an authoritative
source-holder effect until resolved.

### Routine stocktake

For accepted `hf_msr/wh_stocktake_hf_901` detail rows:

- stock holder: the assignment-target HF;
- reporting persona: the HF team attached to the assignment;
- fact type: stock-on-hand observation, not a movement;
- selected month: the reporting/business period;
- stored first-of-month date in current versions: normalized month key, not
  physical count time and not submission time;
- balance meaning: closing balance for the selected calendar month; and
- physical observation timestamp: unknown unless a future accepted source
  records it explicitly.

For older entered-date versions, preserve the raw entered date and its quality
status while deriving the reporting month. The accepted business meaning is
still that month's closing balance; the entered day must not silently become a
physical count timestamp.

### Competing submissions and operational corrections

Every same-HF/same-month submission remains immutable source evidence.
Operational staff may review and correct month-selection errors, but analytics
must not infer how that correction supersedes another submission until the
upstream representation is known and RTN-004 accepts precedence rules.

Therefore:

- do not sum separate submissions into one balance;
- do not call the latest created or modified submission the corrected truth
  solely because it is latest;
- retain raw month, created time, modified time, template version, submitter,
  and source trace; and
- keep the current deterministic selector bounded to its existing checked
  output until RTN-004 reassesses it.

## Consequences

1. RTN-002 is closed for the accepted routine receipt/stocktake lane.
2. The parked `disbursement_invoice_903` direction is not needed for RTN-002
   closure and receives no routine stock effect.
3. RTN-003 product applicability/UOM becomes the next active assessment.
4. RTN-004 owns duplicate, competing, corrected, and superseded stocktake
   semantics.
5. RTN-005 retains the broader time model, including late reporting,
   modification time, correction-effective time, and as-of behavior. It must
   preserve the month-key/closing-balance decision made here.
6. Existing handoff wording is directionally aligned but should later clarify
   issuer-entered-on-behalf receipt evidence and closing-month period meaning.
   This ADR does not patch the existing contract or authorize SQL changes.

## Evidence

- [RTN-002 holder/source assessment](../provenance/rtn002_routine_holder_source_assessment_2026-07-13.md)
- [RTN-002 read-only profile](../discovery/sql/06_profile_rtn_002_receipt_stocktake_holder_source.sql)
- Program-owner operational answers received 2026-07-13
- [Routine handoff under reassessment](../../contracts/SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md)
