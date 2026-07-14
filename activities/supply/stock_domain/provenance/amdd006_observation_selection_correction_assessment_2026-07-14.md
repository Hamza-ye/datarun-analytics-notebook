# AMDD-006 Observation, Selection, And Correction Assessment

Date: 2026-07-14

Status: accepted through ADR-013 after source-read-only assessment, direct
confirmation of the stocktake effective-date convention, and program-owner
review of the six bounded treatments. No persistent database, contract, or
consumer object was changed.

## Owned Question

What are the natural AMDD stock-observation grains, which submissions/details
compete for the same campaign/holder/product context, and what selection and
correction states are supportable without overwriting evidence?

This pass consumes ADR-010 source scope, ADR-011 holder contexts, and ADR-012
product/unit readiness. The existing selected-stocktake contract and physical
objects are comparison evidence, not accepted input authority.

## Evidence Method

The
[reproducible profile](../discovery/sql/19_profile_amdd_006_observation_selection_correction.sql)
last replayed against the local mirror at `2026-07-13 22:09:47+00`
(`2026-07-14 01:09:47+03`) in a repeatable-read transaction. It uses source
submission, canonical value, event identity, exact assignment/form/permission,
and current reference rows. It creates only temporary tables and ends with
`ROLLBACK`.

The profile does not use `_airbyte_*` columns or transformed `event.created_at`
and `tall_canonical.created_at/updated_at` as business chronology. All eight
technical stop checks returned zero.

## Observed Source Grain

The active source contains 1,217 `wh_stocktake_901` submissions and 7,577
repeat details:

| holder context | submissions | no-detail submissions | details |
| --- | ---: | ---: | ---: |
| target holder | 1,173 | 22 | 7,328 |
| store point | 44 | 0 | 249 |

Every submission has exactly one parseable `DateOnly` value. The version-11/12
field label is `تاريخ الحركة` / `DateOnly`. The program owner confirmed that it
is the effective date on which the reported stock quantity was counted or
observed, not a routine month or transformed event timestamp. Observed dates range from
`2025-12-31` through `2026-01-18` for target holders and from `2026-01-01`
through `2026-02-01` for store contexts.

The source-preserving detail grain is:

```text
campaign/activity UID
+ accepted holder-context key
+ submission UID
+ repeat-detail event UID
+ product/category and submitted-unit evidence
+ raw quantity
+ recorded business date and source/platform trace
```

The holder-context key is not only role + org-unit UID:

- target holder: campaign + target-holder org-unit UID; and
- store point: campaign + store org-unit UID + accountable store-Team UID.

Assignment remains provenance. Campaign/activity is part of the durable grain
even though the current database has only one AMDD campaign.

## Submission-Level Observation Candidates

A submission-level product observation candidate groups details at:

```text
campaign/activity UID
+ holder-context key
+ product identity
+ comparison unit or unresolved submitted unit
+ submission UID
```

No-detail submissions remain submission-status evidence and cannot create zero
stock observations.

The form exposes product and quantity but no batch, location, owner, or other
additive detail subgrain in versions 11 and 12. Repeated rows for the same
submission/product/unit therefore cannot be assumed additive.

| holder | within-submission status | candidates | details | current raw sum | one-value quantity |
| --- | --- | ---: | ---: | ---: | ---: |
| store | single detail | 249 | 249 | 121,050 | 121,050 |
| target | single detail | 7,214 | 7,214 | 53,372 | 53,372 |
| target | repeated identical | 46 | 94 | 811 | 390 |
| target | repeated differing | 10 | 20 | 226 | unavailable |

Summing the repeated-identical rows adds 421 unsupported raw units. The ten
repeated-different candidates contain ACT40, artesunate injection, `MRDT25`,
and primaquine categories; no single quantity can be selected from their
source structure alone.

## Competing Submission Evidence

After keeping campaign and accepted holder context explicit, the source has
7,247 holder/product/unit groups and 7,519 submission-level candidates.

| holder | competition state | groups | candidate rows | max candidates |
| --- | --- | ---: | ---: | ---: |
| store | multiple recorded dates | 70 | 170 | 3 |
| store | same date, different quantity | 7 | 14 | 2 |
| store | same date, same quantity | 2 | 4 | 2 |
| store | single candidate | 61 | 61 | 1 |
| target | candidate contains differing repeated rows | 2 | 4 | 2 |
| target | multiple recorded dates | 23 | 57 | 3 |
| target | same date, different quantity | 34 | 87 | 5 |
| target | same date, same quantity | 65 | 139 | 5 |
| target | single candidate | 6,983 | 6,983 | 1 |

The 41 same-date/different-quantity groups span 13 holder contexts. Their
candidate values range from zero to 4,184. These are material alternatives,
not harmless UID duplicates.

Every competing group stays within one assignment, submitting Team, and
creator. That pattern is consistent with repeat observation, re-entry, or an
attempted correction, but it proves none of them.

Recorded-date-first and platform-created-first ordering disagree in 13
multiple-date groups: eight store groups and five target groups. Platform
created and modified ordering choose the same candidate in all current
competing groups. This current agreement does not turn modified time into
correction authority.

## Correction And Chronology Evidence

All 1,217 active submissions have `submission_version = 1`. Of these:

- 1,214 have `lock_version = 0` and unchanged created/modified timestamps;
- three have `lock_version = 1`, were modified by the original creator, and
  changed within 26 seconds to 2 minutes 14 seconds after creation;
- zero are deleted or carry `deleted_at`; and
- no submission history, revision, or version table is present.

The three modified rows show that an in-place save can occur. The source mirror
contains only the current row, so it cannot reconstruct prior values or prove
what changed. `last_modified_date` is not an immutable correction fact.

Likewise, transformed event/tall timestamps in this mirror are February replay
times for January submissions. They are excluded from observation ordering and
correction meaning.

## Candidate Selection Semantics

The source supports several distinct concepts that must not be collapsed:

1. **Observed detail:** immutable analytical copy of each visible source detail
   at the profile/build watermark.
2. **Submission observation candidate:** one logical product quantity only when
   the submission has one detail or repeated identical details.
3. **Latest-reported observation projection:** the candidate with the greatest
   accepted recorded observation date, for a declared campaign/holder/product
   context.
4. **Deterministic representative:** a stable display choice among otherwise
   equivalent candidates; it is not a correction or truth decision.
5. **Unresolved competition:** same-date different quantities or a submission
   with differing repeated details; no authoritative quantity is selectable
   without operational resolution.

Multiple recorded dates are distinct observations. A latest projection may
choose the greatest recorded date, while retaining earlier observations; it
must not describe earlier rows as corrected or invalid. Same-date/same-quantity
submissions may share one logical value with all trace retained. A stable UID
or created-time tie-breaker can choose a display representative only.

## Current-Implementation Divergence

The existing selected surface remains useful investigative evidence, but it is
not the AMDD-006 target contract:

| comparison | current object | independent position |
| --- | ---: | ---: |
| target holder/product/unit groups | 7,110 | 7,107 |
| store holder/product/unit groups | 132 | 140 |
| total groups | 7,242 | 7,247 |
| submission-level source candidates | 7,519 | 7,519 |

The +8 store/-3 target shift is the group-level consequence of applying the
accepted AMDD-004 holder classification to the four previously misclassified
store-context submissions.

Additional divergence is bounded and explicit:

- the current selector sums repeated product rows, including the 46 identical
  and ten differing candidates above;
- its published unique grain omits campaign and the assignment-scoped store
  Team context;
- all 7,242 selected rows carry transformed event time and the current SQL
  includes it as a fallback ordering expression, although removing it changes
  zero source-date, modified-time, or created-time selections in the current
  data;
- 1,532 selected pack-category rows use the pre-ADR-012 ×1 bridge result; and
- the current build timestamp is `2026-07-12 03:19:51+00`, before ADR-011/012
  reconciliation.

These findings do not authorize an in-place patch. They are contract/thin-slice
inputs for the later rebuild.

## Classification

| finding | classification | disposition |
| --- | --- | --- |
| Exact detail and submission trace | `F0` surviving fact structure | Carry into the AMDD handoff. |
| Campaign + holder-context observation grain | `F0` accepted-reference consequence | Use as the AMDD-006 candidate grain proposal. |
| Forty-six identical repeated candidates | `F2` current aggregation defect | One value with duplicate warning; preserve every detail. |
| Ten differing repeated candidates | `F1` source-review condition | No logical candidate quantity until resolved. |
| Multiple-date submissions | `F0` distinct observation evidence | Retain all; latest projection is separate. |
| Same-date/different-quantity competition | `F5` operational resolution need | Do not certify one quantity by timestamp alone. |
| Missing immutable correction history | `F4` missing source capability | No supersession/correction authority is available. |
| Current physical selector divergence | `F2`/`F3` later contract/build correction | Rebuild only after accepted contracts and thin-slice proof. |

## Accepted Bounded Treatments

1. Accept the source-detail and submission-candidate grains above, including
   campaign and accepted holder context; keep no-detail submissions status-only.
2. For repeated rows inside one submission, use one identical value with a
   duplicate warning; classify differing values as review-required and expose
   no candidate quantity.
3. Preserve every competing submission. Treat different effective stock-count
   dates as distinct observations; allow a latest-reported projection by
   greatest eligible effective observation date without calling earlier rows
   corrections or treating the projection as campaign-final truth.
4. For same-date/same-quantity candidates, allow a deterministic display
   representative while retaining all trace. For same-date/different-quantity
   candidates, expose unresolved competition and no authoritative selection.
5. Treat submission created/modified times as platform timing only. Use them or
   UID only for deterministic representation, never correction authority;
   exclude transformed event/tall timestamps from grouping, business ordering,
   tie-breaking, and correction meaning.
6. Treat the current selected surfaces as investigative and carry the bounded
   grain, aggregation, holder, time, and unit divergences to later contract and
   thin-slice work.

## Accepted Decision And Next Repository Step

On 2026-07-14, the program owner confirmed the effective stock-count/
observation-date convention and accepted all six treatments. AMDD-006 is
closed through
[ADR-013](../decisions/ADR-013-AMDD-STOCK-OBSERVATION-SELECTION-AND-CORRECTION.md).

AMDD-007 now owns movement sides, movement-effective time, and source coverage.
It may consume the accepted observation grain and time roles but must not turn
a latest-reported observation into the campaign cleanup/opening boundary.
