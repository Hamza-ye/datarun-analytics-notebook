# Stock Domain Glossary

Date: 2026-07-12

Status: controlled draft vocabulary for Sequence 0. `accepted_bounded` means an
existing contract supports the meaning only in its stated slice; it does not
make the term a universally accepted stock-domain definition.

## How To Read This Glossary

Each entry separates:

- **assertion class**: whether a value is observed, referenced, derived,
  policy-calculated, or user-decided;
- **candidate grain**: the entity/time level at which the term can be unique;
- **decision state**: whether the meaning is accepted in a bounded existing
  contract or remains proposed/unresolved; and
- **limitations**: what the term must not imply.

The glossary is not a physical table design. Logical and physical grains will
be accepted in later sequences.

## Core Parties And Places

| term | controlled candidate definition | class | candidate grain | current source/derivation | decision state | limitations |
| --- | --- | --- | --- | --- | --- | --- |
| Stock holder | The domain party or place whose stock quantity is being observed or whose position is being described. | referenced | holder identity + effective context | Accepted source-authority and identity mapping | `accepted_bounded` for current routine target HF and AMDD classified holder roles; shared definition proposed | Must not be inferred only from submitter, assignment org unit, or a field name. |
| Custodian | The party accountable for physical control of stock during an effective interval. | referenced / user-decided | custodian + stock scope + effective interval | Accepted relationship or explicit operational declaration | `unresolved` | A holder, submitter, managing team, user, and custodian may differ. |
| Store point | A temporary or persistent location at which campaign stock is held, issued, returned, or counted. | referenced | activity/campaign + store-point identity + effective interval | AMDD classification evidence and accepted downstream statuses | `accepted_bounded` for AMDD classification; generic relationship unresolved | May be HF, MU-like, administrative, or synthetic and may have no managing team. |
| Distribution team | A campaign operational persona receiving stock from a store point and distributing it onward. | referenced | activity/campaign + team-position identity | Platform team plus accepted AMDD role classification | `accepted_bounded` | The same user may occupy several personas; team is not the person. |
| Target holder | An intended HF or CHV holder in the accepted campaign/routine target context. | referenced | activity/scope + holder identity + effectivity | Accepted target-list or domain classification authority | `accepted_bounded` | Observed participation cannot create target membership. |
| MU context | A route/group or source-MU context attached through an accepted relationship. | referenced | target/source context + effective relationship | `ref_core.relationship` | `accepted_bounded` | Route/group context is not proof of custody, ownership, or physical stock location. |

## Facts And Evidence

| term | controlled candidate definition | class | candidate grain | current source/derivation | decision state | limitations |
| --- | --- | --- | --- | --- | --- | --- |
| Stock observation | A reported/measured quantity on hand for one holder, product/UOM, and observation or business-time context. | observed | holder + product + unit + observation/snapshot context + source submission | Stocktake source facts after accepted product/UOM mapping | `accepted_bounded` | It is a balance observation, not a signed movement or proof of all prior movements. |
| Stock movement | A recorded quantity crossing an accepted domain boundary from a source side to a destination side. | observed | movement source record + product + unit + accepted sides | Receipt, issue, return, transfer, or removal source fact | `proposed_shared`; several lane meanings are `accepted_bounded` | A template called receipt/return does not establish sides without a lane contract. |
| Inbound receipt | A recorded stock movement that increases quantity at the accepted destination holder. | observed | receipt source record + destination holder + product/unit | Routine receipt or accepted campaign receipt lane | `accepted_bounded` | No recorded receipt is not proof that no real receipt occurred. |
| Issue/distribution | A recorded movement from a store point or custodian to another accepted party. | observed | issue source record + source/destination + product/unit | AMDD `wh_team_receipt_902` lane | `accepted_bounded` | Requires explicit side semantics; form submitter is not automatically the source side. |
| Return | A recorded movement from a distribution team or holder back to an accepted receiving side. | observed | return source record + source/destination + product/unit | AMDD `wh_team_returns_904` for team-to-store return | `accepted_bounded` | `hf_return_904` is not this normal return; it currently represents damaged/expired removal. |
| Damaged/expired removal | Older damaged or expired stock recorded as removed from a target holder. | observed | removal record + holder + product/unit | AMDD `hf_return_904` accepted lane meaning | `accepted_bounded` | It is side evidence and is not currently subtracted from campaign consumable availability. |
| Adjustment | A stock-domain fact that changes a derived accountable quantity without pretending a physical transfer occurred. | observed / user-decided | adjustment record + holder/accountability scope + product/unit + effective time | Future explicit correction/adjustment source | `unresolved` | No accepted adjustment source currently exists; analytics must not fabricate one. |
| Correction | A later observed fact that corrects, supersedes, or explains a prior submitted value under an accepted linkage rule. | observed | correction source record + target fact/issue + effective time | Future DataRun corrective-action template or source correction semantics | `unresolved` | Must not overwrite or delete historical analytical evidence. |
| Stock decision | A human or policy decision such as requested, approved, or dispatched replenishment. | user-decided | decision + subject holder/product + effective period | Future workflow or planning source | `proposed` | Must remain distinct from observed movement and calculated need. |

## Derived State And Boundaries

| term | controlled candidate definition | class | candidate grain | current source/derivation | decision state | limitations |
| --- | --- | --- | --- | --- | --- | --- |
| Selected stock snapshot | One stock observation selected from eligible competing submissions under an accepted deterministic policy. | derived from observed evidence | holder + product/unit + snapshot period/context | Routine monthly or AMDD snapshot-selection contracts | `accepted_bounded` | Selection does not erase competing evidence or guarantee the selected value is physically correct. |
| Campaign boundary | The accepted combination of remaining consumable AMDD stocktake and campaign delivery at a target-HF visit. | derived + user-decided authority | activity/campaign + holder + product/unit + visit date | Task35/Task36 arithmetic plus program-owner opening-stock decision | `accepted_bounded` as official routine opening projection | Retains AMDD campaign context and separate component trace; not a new observed fact or a reconstruction of the preceding ledger. |
| Stock position | A quantity presented as stock on hand or derived available stock at a declared holder/product/time and evidence status. | observed or derived, explicitly labeled | holder + product/unit + selected period/as-of time + position method | Selected observation or accepted projection | `unresolved_shared` | “Current” must identify selected-period, latest-reported, or as-of semantics. |
| Opening balance | An accepted quantity from which forward stock tracking begins for one holder/product/unit/effective time. | observed, derived, or user-decided with explicit basis | holder + product/unit + effective start | Usable, visit-aligned AMDD stocktake plus campaign receipt | `accepted_bounded` as official routine opening stock after the AMDD visit | Retains campaign context and component provenance; does not reconstruct or validate the preceding ledger. |
| Reset balance | An accepted stock quantity that supersedes a prior position from an effective point while preserving prior history. | observed, derived, or user-decided with explicit authority | holder + product/unit + reset effective time | No accepted current source or rule | `unresolved` | Official use of the AMDD campaign boundary as routine opening stock does not itself establish reset, correction, or supersession semantics. |
| Apparent consumption | The signed residual `previous selected stock + recorded eligible receipts - current selected stock` for an accepted period pair. | derived | holder + product/unit + previous/current period | Routine period-inference contract | `accepted_bounded` | Not source-reported actual consumption; missing movements can affect the result. |
| Boundary apparent consumption | The signed residual between Task36 reporting boundary availability and current routine stocktake. | derived | AMDD activity + holder + product/unit + routine period | Task36/Task37 | `accepted_bounded` for investigation; consumer meaning unresolved | Not official consumption or proof of complete post-campaign movements. |
| Discrepancy | A signed or classified difference between quantities that are expected to reconcile under a declared comparison rule. | derived | comparison lane + parties/holder + product/unit + period | Task35 comparisons or future accepted rule | `proposed_shared`; `accepted_bounded` per Task35 lane | A discrepancy is an investigation signal, not automatic loss, misuse, or source error. |
| Reporting status | The state of expected versus observed reporting for a holder/product/period/as-of time. | derived from referenced population and observed participation | expected population member + product + period/as-of time | Future accepted completeness/population contract | `unresolved` | Missing reporting must not become zero stock. Current completeness MVP is evidence, not an accepted inventory dependency. |

## Operational Semantics

| term | controlled candidate definition | class | candidate grain | current source/derivation | decision state | limitations |
| --- | --- | --- | --- | --- | --- | --- |
| Stockout | A policy classification that an accepted stock-position measure is at or below the accepted zero/availability threshold for a declared time meaning. | policy-calculated | stock position + policy version | Current Task39 candidate classification | `unresolved_shared` | Current rows cover consecutive reported periods, not every expected holder/product/as-of date. |
| Near stockout | A policy classification that an accepted position is insufficient for an accepted coverage horizon or threshold. | policy-calculated | stock position + demand/consumption basis + policy version | Current one-period Task37/39 rule | `unresolved` | Current apparent-consumption threshold may not express business policy. |
| Replenishment need | A calculated gap between an accepted target stock policy and an accepted position/forecast. | policy-calculated | holder + product/unit + planning horizon + policy version | Not yet defined | `unresolved` | Distinct from requested, approved, dispatched, delivered, and received quantity. |
| Recommended delivery quantity | A policy calculation or user-approved decision for quantity to deliver. | policy-calculated or user-decided | holder + product/unit + delivery cycle/policy | Not yet defined | `unresolved` | Must state rounding, pack, lead-time, safety-stock, and approval rules. |
| Issue | An immutable analytical finding produced by a rule against evidence, with a stable link to the affected subject. | derived | issue rule/version + stock subject + detection run/time | Task37 issue queue is current candidate | `accepted_bounded` as analytics rows | One stock position may have several issue classes; an issue is not an operational case. |
| Operational case | A managed unit of investigation with ownership and lifecycle state, possibly linked to one or more analytical issues. | user-decided / derived linkage | case identity + affected subjects/issues | Future corrective/reconciliation workflow | `unresolved` | Must not be inferred solely from issue-row count. |
| Reconciliation | An accepted process and result that explains or settles differences using linked evidence, adjustments, corrections, or accepted explanations. | user-decided with observed support | reconciliation case + comparison scope + effective time | Future workflow; Task35 is only a candidate comparison surface | `unresolved` | A calculated comparison is not itself a completed reconciliation. |
| Accountability | The ability to compare recorded entrusted, received, issued, returned, observed, and otherwise explained quantities for an accepted accountable party and scope. | derived under accepted policy | accountable party + activity/period + product/unit | Task35 distribution-team/store-point candidate lanes | `accepted_bounded` for comparisons; durable policy unresolved | Requires complete-enough components; must expose missing components. |

## Time Terms

| term | controlled candidate definition | class | decision state | limitation |
| --- | --- | --- | --- | --- |
| Business period | The source-declared or contract-derived period to which a fact belongs. | observed/referenced | `accepted_bounded` in routine `business_month` | Not necessarily the physical count date or submission date. |
| Recorded movement date | The business-effective movement date submitted in an accepted movement source. | observed submitted value | `accepted_bounded` for routine receipt and AMDD movement `DateOnly / تاريخ الحركة` | Not independent proof of receipt acknowledgment or platform submission time. A similarly labelled field has no role unless explicitly accepted; AMDD invoice voucher date remains uninterpreted. |
| Observation time | The time at which stock was physically observed, when explicitly supported. | observed | `accepted_bounded` for AMDD `wh_stocktake_901.DateOnly`; unresolved for much routine evidence | Must not be invented from a normalized business date or platform timestamp. |
| Submission-created time | Platform metadata recording creation of the submission record. | observed platform metadata | `documented_current` | Not movement, count, correction-effective, or physical observation time. Exact local timezone remains unconfirmed. |
| Submission-modified time | Platform metadata recording the current record's last modification. | observed platform metadata | `documented_current` | Does not prove correction, acceptance, supersession, or recover prior content. |
| Materialization time | The time at which an analytical dataset was built. | derived technical metadata | `documented_current` | Does not establish source completeness, business finality, or a true historical as-of state. |
| Calendar period state | Whether a business period is future, in progress, or elapsed relative to a declared evaluation date. | derived | `proposed` | Elapsed does not mean complete, reviewed, immutable, or final. |
| Data finality status | Whether evidence for a declared period is accepted as provisional, reviewable, or frozen under an explicit reporting/correction/refresh policy. | policy-calculated / user-decided | `unresolved` | Must not be inferred only because the calendar month elapsed. |
| Effective time | The business time from which a relationship, correction, policy, or decision applies. | referenced/user-decided | `proposed_shared` | Must be explicit for corrections and as-of projections. |
| Selected reporting month | The one business month intentionally chosen for a period-relative consumer view. | user-decided filter | `proposed` | An unfiltered sum across months is not current stock. |
| Latest reported position | The latest eligible reported observation per holder/product as of a declared cutoff. | derived | `accepted_bounded` as an AMDD observation projection; shared consumer policy unresolved | Can compare holders with differently aged reports; age/status must remain visible. It is not automatically a campaign closing/reset/opening balance. |
| As-of position | A position derived from accepted facts effective up to a declared cutoff, with completeness/status. | derived | `unresolved` | Cannot claim ledger accuracy when movements or openings are incomplete. |

## Terms To Avoid Without Qualification

Do not use these labels alone:

- `current stock` — use selected-period stock, latest-reported stock, or as-of
  position;
- `consumption` — use source-reported consumption or apparent/inferred
  consumption;
- `balance` — state observed snapshot, analytical boundary, opening basis, or
  derived ledger-like position;
- `return` — state team-to-store return or damaged/expired holder removal;
- `MU stock` — state MU route/group context, source MU, store point, or actual
  accepted custodian; and
- `open issues` — state analytical issue rows, affected stock positions, or
  operational cases.
