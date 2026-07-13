# AMDD-004 Holder And Counterparty Identity Role Assessment

Date: 2026-07-13

Status: reviewed and accepted by the program owner on 2026-07-13 through
[ADR-011](../decisions/ADR-011-AMDD-HOLDER-COUNTERPARTY-IDENTITY-AND-ROLE.md).
No persistent database, existing contract, or consumer object was changed.

## Question

Which assignment ceiling, target org unit, declared store org unit,
operational Team, selected counterparty, and stocktake holder applies to each
accepted AMDD source context?

This pass classifies identity roles and relationship evidence. It does not
accept custody, ownership, movement sign, product applicability, stocktake
selection precedence, denominator membership, or accountability arithmetic.

## Independence Rule

Identity was reconstructed from the accepted AMDD-003 source roles in this
order:

```text
exact activity + template role
-> exact assignment forms + assigned-team ADD_SUBMISSIONS permission
-> exact assignment target/ceiling org unit and assigned Team
-> January assignment party/store/plan manifest when present
-> native store-Team/managed-target-Team relationship and status
-> org-unit group/type as subtype only
---------------- planned/configured context boundary ----------------
-> submitted org unit + submitting team as observed lineage
-> selected Team value as an observed counterparty
-> comparison with current investigative objects
```

Submission presence, absence, or frequency was not used to establish or
invalidate any planned identity, assignment context, eligibility, or
relationship. The old holder status was not used to classify the source.
`_airbyte_*` fields and transformed timestamps were excluded from identity
evidence.

## Identity Grains

| identity | durable key | supported role evidence | not implied |
| --- | --- | --- | --- |
| assignment ceiling/target | activity UID + assignment UID + assignment `org_unit.uid` | operational target/access context for the assignment | physical store identity in every template context |
| target-holder org unit | activity UID + assignment UID + assignment `org_unit.uid` | target-only eligible-template bundle plus January campaign party manifest `hf` or `chv` | observed participation, denominator membership, custody before/after the event |
| store/issuing stock context | activity UID + declared store `org_unit.uid` + assigned store `team.uid` | store-only eligible-template bundle plus January manifest `party_type=wh`, `team_type=wh_management`, planned balances, native distribution reach, and program-owner role confirmation | assignment ceiling, permanent warehouse master, observed stock/custody, or a platform-global role |
| distribution-team context | activity UID + assignment UID + assigned `team.uid` | target-only work package and assigned Team; January manifest/native manager edge qualify upstream store relationship | a team-global business role, proof of physical issue/delivery, custody |
| store-work-team context | activity UID + declared store UID + assigned `team.uid` + source assignment | campaign Team accountable for its assigned planned stock context and intended issuing work to managed distribution Teams | distinct user, permanent store keeper, actual quantity custody without evidence, ownership outside the campaign, or general cardinality policy |
| selected counterparty team | selected Team UID | observed Team value on `wh_team_*` plus managed-access corroboration | direction or sign by itself |
| stocktake holder context | activity + exact stocktake assignment + explicit target/store party context + holder UID | target-only, store-only, cross-lane, historical, or unresolved configuration | precedence from template alone, Team fallback, org-unit group, or observation presence |
| planned product quantity | campaign/activity + explicit assignment party context + product property key | January assignment manifest product values | stock observation, movement, accepted UOM, or permanent contract |

Org-unit group, org-unit level, code/name, and team-user occupancy are
classification/enrichment. They never replace the UID or establish the role by
themselves.

## Upstream Semantic Reconstruction

The platform structures must not be collapsed into one generic "assignment
holder":

```text
campaign activity
-> work/access assignment
   -> assignment target or administrative ceiling org unit
   -> exact eligible-template bundle
   -> assigned operational Team
   -> January campaign party/plan manifest (when present)

store Team
-> native team_managed_teams selectability/reach
-> target distribution Team
-> target work assignments
```

For this January campaign, `assignment.properties_map` was manually populated
as an ad hoc denormalized campaign manifest. It is not a durable DataRun
contract. It is still valid evidence of the campaign's intended party type,
declared store UID, manager link, target plan ID, and per-product planned
quantity. Future topology/plan interfaces must express those semantics through
normalized, versioned relationships and facts rather than make the JSON shape
permanent.

Team properties are a different grain. They agree with all 232 product cells
on the 29 explicit store contexts, but only 824 of 10,608 target product cells;
9,784 target cells differ. Team product values therefore cannot replace
assignment-level target-plan quantities. In the property-less cross-lane
assignment, Team properties are enrichment only and cannot create a second
plan or choose stocktake-holder precedence.

## Current Planned Role Picture

Form eligibility alone produces 1,327 target-signature assignment candidates
and 30 store-signature assignment candidates. The full manifest/context pass
classifies them as:

| exact bundle and January manifest | assignments | org units | Teams | treatment |
| --- | ---: | ---: | ---: | --- |
| target-only + `hf / hf_distribution` | 1,212 | 1,212 | 89 | explicit HF target-plan context |
| target-only + `chv / distribution_target` | 114 | 114 | 34 | explicit CHV target-plan context |
| store-only + `wh / wh_management` | 29 | 29 | 29 | explicit store/issuing stock context |
| target-and-store + no assignment manifest | 1 | 1 | 1 | cross-lane work/access context; no accepted holder precedence or plan |

All explicit target contexts carry `hf_receipt_902` and `wh_stocktake_901`;
1,212 also carry `hf_return_904`, including three with the parked invoice.
All 29 explicit store contexts carry `wh_stocktake_901` and both `wh_team_*`
templates.

At explicit declared org-unit role grain:

- 1,321 org units are target-only;
- 24 are store-only; and
- 5 are both target and store in separate declared contexts.

The single property-less cross-lane assignment is excluded from those explicit
party counts and remains source-visible. Identity classification alone does
not make any quantity stock-effect-ready.

## Team And Counterparty Picture

There are 89 Team UIDs used by the 1,326 explicit target-only contexts and 29
used by the 29 explicit store-only contexts. One of those store Teams also
appears on the property-less cross-lane assignment. Configuration and the
January party manifest—not observation—establish these bounded contexts. At
exact assignment grain the eligible-template patterns are:

| configured context | assignments | meaning in this pass |
| --- | ---: | --- |
| `hf_receipt_902` + `hf_return_904` + `wh_stocktake_901` | 1,209 | explicit target-holder/distribution-team context |
| `hf_receipt_902` + `wh_stocktake_901` | 114 | target-holder/distribution-team context |
| preceding target templates plus `disbursement_invoice_903` | 3 | target context; invoice remains parked |
| `wh_stocktake_901` + both `wh_team_*` templates | 29 | explicit store/issuing-stock + store-work-Team context |
| target and store families plus parked transfer | 1 | property-less cross-lane work/access context |

The configuration contains two different identity/occupancy patterns:

- 11 platform Team UIDs are used by assignments in both target and store lanes;
- 10 of the 29 explicit `wh_management` Teams also hold 38 explicit
  `hf / hf_distribution` target assignments;
- 26 users are members of teams used across both lanes;
- 16 of those users occupy distinct target-context and store-context Team UIDs
  (15 use only distinct pairs, while 1 also occupies a cross-lane Team UID);
  and
- 11 users occupy a cross-lane Team UID (10 without a distinct target/store
  pair and 1 with a distinct pair as well).

This validates that separate-Team-UID user occupancy and same-Team-UID
cross-lane configuration both exist. Neither is an upstream mistake or a
team-global business-role declaration. DataRun teams are operational
personas/positions whose configured capabilities are assignment/activity
scoped. Shared Team UID or user occupancy never merges assignments, org units,
or contexts.

One explicit store Team has a native self-selectability edge:

| store Team | declared store | selectable Team edges | explicit HF-distribution assignments | active `wh_team_*` submissions | observed self-selections |
| --- | --- | ---: | ---: | ---: | ---: |
| `2301 / ViYihOB78qE` (`فرع البرنامج صنعاء`) | `sXngQLzRhvX` | 1 | 2 | 0 | 0 |

This is the only `team_managed_teams` self-edge in the current mirror. The
Team's only selectable Team is itself, and the same Team UID occupies both the
explicit store context and two explicit HF-distribution contexts. The
relationship is valid configuration evidence independently of observed use.
Zero submissions neither invalidate nor downgrade it. A later movement
contract must preserve source and destination **contexts** even when their
Team UIDs are equal; equal Team identity alone neither proves a physical
movement to self nor authorizes dropping, netting, or rejecting a future
observation.

An observed-use overlay shows four cross-lane Team UIDs submitted in both
lanes, three only in target work, one only in store work, and three in neither.
That overlay measures use and lineage only. It has no role-classification
effect.

Managed-team evidence contains 83 selectable-team edges covering 25 explicit
store Teams/store points and 80 target-side Teams. Against the 1,326 explicit
target contexts:

- the manifest manager and native edge agree for 1,288 assignments / 79 Teams;
- a unique native edge supplies the relationship for another 2 assignments /
  1 Team where the manifest manager is blank; and
- 36 assignments / 9 Teams retain a declared store UID but have neither a
  manifest manager nor matching native edge.

The native normalized path therefore reconstructs 1,290 target assignments
and the ad hoc manifest preserves the remaining 36 store references. Missing
native reach does not erase the target plan; it is an explicit relationship
gap. Managed access supports selectability/distribution reach, while the
campaign manifest supplies intended topology evidence for this campaign. The
future contract must distinguish these source/status roles.

All 115 observed `wh_team_*` Team values resolve cleanly:

| template | submissions | selected teams | managed-access matches | selected rows with current target work |
| --- | ---: | ---: | ---: | ---: |
| `wh_team_receipt_902` | 84 | 65 | 84 | 84 |
| `wh_team_returns_904` | 31 | 21 | 31 | 31 |

No observed selected Team is unresolved, lacks the corresponding selectable
edge, or selects the submitting store team itself. This validates observed
lineage only; it does not create planned topology.

## Store Context And Administrative Ceiling

The 29 explicit store assignments contain 29 declared store UIDs and 29 store
Teams. In every explicit store context, the manifest store UID equals the
assignment org unit. Current AMDD therefore demonstrates exactly one store
Team per explicit declared store context; it demonstrates neither zero nor
multiple Teams at that grain.

The work contexts under assignment ceiling `eeRl0TyVvXg` demonstrate why the
ceiling and physical store identity remain separate:

| work context | assignment ceiling | declared store | Team | native reach |
| --- | --- | --- | --- | ---: |
| explicit store `E8pIK8higsq` | `eeRl0TyVvXg` | `eeRl0TyVvXg` | `1704` | 82 targets referencing `eeRl0TyVvXg` |
| cross-lane `yMJ0t7LqUiE` | `eeRl0TyVvXg` | no assignment manifest; Team points to `yEUPyEz7vf4` | `1705` | 53 targets referencing `yEUPyEz7vf4` |
| explicit store `cH3RUZaerG9` | `yEUPyEz7vf4` | `yEUPyEz7vf4` | `1705` | same Team/context represented explicitly |

This corroborates the program owner's description of two distinct
stock/issuing contexts under one operational ceiling while preserving their
separate store identities and campaign-accountable Teams. That responsibility
is an intended role over assigned/planned stock; actual custody, issued
quantity, and closing balance still require accepted observation/movement
facts. `yMJ0t7LqUiE` has no assignment manifest, and its Team-level quantities
duplicate the explicit
`cH3RUZaerG9` store context. It must not create a second `1705/yEUPyEz7vf4`
store or plan.

All 29 declared store UIDs resolve, and every one has an explicit store
context. Zero/multiple general cardinality remains unproven. If future
normalized input exposes a missing or multiple relationship, preserve its
explicit status rather than reject it or fabricate a Team.

## Stocktake Holder Role Set

AMDD uses the same exact `QBVcGxiko2q / wh_stocktake_901` template for
target-holder and store-point stocktakes. There is no separate AMDD HF
stocktake template. It is the only current AMDD template eligible in both
target-only and store-only bundles; the other target/store forms merely
co-occur on one cross-lane assignment. Stocktake holder context must therefore
be classified from the eligible companion-template family and explicit
assignment party/store context. It can never come from `wh_stocktake_901`
alone, template version, Team-level fallback, org-unit type, or submission
presence:

| exact assignment context set | current eligible assignments | observed submissions | treatment |
| --- | ---: | ---: | --- |
| target-holder assignment context | 1,326 | 1,173 | target-holder stock observation candidate |
| store-point assignment context | 29 | 44 | store-point stock observation candidate |
| target and store configuration context without assignment manifest | 1 | 0 | preserve as cross-lane work/access configuration; select no holder role, plan, or precedence |
| historical target context | 12 configured/non-current | 0 | historical configuration only |
| unresolved observed context | 0 | 0 | none currently blocking |

Org-unit group and a Team UID's use on other assignments are not valid precedence
rules for the exact stocktake assignment.

## Shared Templates And Routine Compatibility

### Shared across AMDD holder contexts

`wh_stocktake_901` is the only current template eligible in both target-only
and store-only bundles:

| template | target-only assignments | store-only assignments | cross-lane assignments | bounded source role |
| --- | ---: | ---: | ---: | --- |
| `wh_stocktake_901` | 1,326 | 29 | 1 | mixed-holder stock observation candidate |
| `hf_receipt_902` | 1,326 | 0 | 1 | target-side receipt/movement candidate |
| `hf_return_904` | 1,212 | 0 | 1 | target-side return/removal candidate |
| `wh_team_receipt_902` | 0 | 29 | 1 | store/team movement candidate |
| `wh_team_returns_904` | 0 | 29 | 1 | store/team return candidate |
| `disbursement_invoice_903` | 3 | 0 | 0 | parked movement candidate |
| `stock_transfer_905` | 0 | 0 | 1 | parked cross-lane middle-chain candidate |
| `inbound_receipt_902` | 0 | 0 | 0 | one separate middle-chain-only assignment |

The other target/store forms co-occur only on the single property-less
cross-lane assignment. That does not make them generally shared templates or
select a business role for that assignment.

### Exact template UID reused across activities

Platform template reuse is a different kind of sharing:

- `z0xxGWenaov / hf_receipt_902` is the exact current form in AMDD
  (`1,327` eligible assignments; `1,414` active submissions) and routine
  `malariaunits_hfs` (`2,478`; `76`). Its 15 canonical fields and repeating
  detail shape are identical, but activity/assignment party context still
  distinguishes campaign delivery from routine exceptional top-up.
- `TL8aYAW2SkP / disbursement_invoice_903` is exactly reused by AMDD and
  routine and has the same 15 safe field names as `hf_receipt_902`. Both
  assessments nevertheless park stock effect. This proves that equal form
  shape cannot establish equal domain meaning.
- `QBVcGxiko2q / wh_stocktake_901` is current in AMDD, survives as 56 retired
  `hf_msr` submissions, and is current in the separate
  `warehouse_movement` activity. Current routine uses the distinct
  `eKCIxhng48k / wh_stocktake_hf_901` template.

Activity/campaign, assignment, template, submission, and detail identity must
therefore remain in source provenance even when a template UID is identical.

### Same source grain versus same domain fact

Every profiled quantity template places product and quantity under the same
single repeat parent. This supports a common raw source-detail grain:

```text
activity + template + submission UID + repeat/detail event
```

That is structural compatibility, not permission to merge meanings:

| comparison | later shared candidate | treatment before shared modeling |
| --- | --- | --- |
| AMDD versus routine `hf_receipt_902` | stock movement supertype | High structural viability; preserve campaign/routine provenance and different source/destination party roles. Await AMDD party/direction/time and AMDD-005 product/UOM readiness. |
| AMDD `wh_stocktake_901` versus routine `wh_stocktake_hf_901` | stock observation supertype | Viable with explicit holder role and time meaning. Routine is HF month-end; AMDD is campaign target/store observation. Product option sets and time policy differ. |
| AMDD `wh_team_*` and `hf_return_904` versus routine receipt | generic stock movement family only | Similar repeating quantity shape, but different lanes/parties. Await sides, sign, time, unit, and correction semantics. |
| AMDD/routine `disbursement_invoice_903` | preserved raw candidate only | Do not grant stock effect because its schema resembles receipt. |
| AMDD `inbound_receipt_902` and `stock_transfer_905` | parked middle-chain candidate | Preserve; parties, direction, coverage, and unit readiness remain unsupported. |

Later shared logical modeling may therefore union accepted observations or
movements **by contract**. It must not directly join AMDD to routine rows merely
because templates or fields match. The cross-domain relationship is an
accepted holder/product/time boundary under `POS-002`, not equality of source
submissions.

The January assignment product properties are a third candidate family:
campaign planned quantity/stock decision at the grain of campaign + explicit
party context + product. They are not submission-template facts, observed
stock, or a routine counterpart. They remain separate plan evidence for later
shared decision/plan modeling.

## Current Implementation Divergence

The current investigative observed object classifies 1,177 stocktake
submissions as target-holder and 40 as store-point. Exact-assignment role
reconstruction yields 1,173 and 44.

Four submissions on assignment `cH3RUZaerG9` are currently mislabeled
target-holder observations. The assignment target is an HF-group org unit, but
the exact current assignment configuration has store-point work and no target
work. Under the explicitly current-configuration reconstruction, all four
should therefore remain store-point observations:

```text
CUCLUs0iUWU
FA29eNz566B
padr2D7BzZU
vVwEallfCeK
```

The source overlap that could explain the old classifier was verified directly:

- the same hospital org unit `yEUPyEz7vf4` also has a separate target-work
  assignment (`YDE5HfUg2gV`) under distribution-team candidate `1705043`;
- the disputed store assignment `cH3RUZaerG9` uses store-point team `1705` and
  carries only `wh_stocktake_901`, `wh_team_receipt_902`, and
  `wh_team_returns_904`; and
- the same Team UID `1705` is also used on a different malaria-unit assignment
  (`yMJ0t7LqUiE`) configured with both target- and store-lane templates.

Thus org-unit and Team UID overlap can explain how an entity-global classifier
drifted without implying any upstream error. The exact disputed assignment is
store-only in the current configuration. Entity-global context flags cannot
override the context set of the stocktake assignment.

They contain 11 current observed-detail rows. In the current stocktake selector,
three product snapshots from two submissions are selected under the wrong
`target_holder` role:

| submission | product | selected quantity |
| --- | --- | ---: |
| `CUCLUs0iUWU` | dRDT cassette | 60 |
| `CUCLUs0iUWU` | mRDT cassette | 818 |
| `vVwEallfCeK` | artesunate ampoule | 583 |

Total selected quantity is 1,461 across product-specific units and must not be
aggregated as one universal physical unit. The total is impact shorthand only.

This is not authorization to patch current objects now. The later accepted
contract/thin-slice migration must reclassify the source assignment, rebuild
downstream candidates, and reconcile before/after holder/product rows.

## Topology Time And Replay Boundary

DataRun exposes current assignment, form-permission, property, and managed-team
configuration here; it does not expose immutable assignment-topology revisions.
AMDD-003 already demonstrated configuration change: historical invoice
submissions survive although their assignments no longer carry the invoice
template.

AMDD-004 therefore supports this explicit basis only:

```text
topology_basis = current_configuration_reconstruction
topology_as_of = 2026-07-13
historical_configuration_complete = false
```

The assessment does not claim a January campaign-start or campaign-close
topology. Raw observations remain historical evidence, but they cannot create
missing historical planned scope.

A version-aware campaign-topology and plan interface is an `F3` missing
companion interface, tracked by
`REF-002-campaign-topology-basis-and-version`, for later contract and
implementation stages. Future logical contracts must carry a topology/plan
basis and version, effective interval, capture time, party-context identity,
assignment ceiling, target/store org units, operational and manager Teams,
native-edge status, planned product quantity/unit status, source authority,
and relationship/quality status. The adapter may later consume normalized
DataRun relations/revisions if they exist or a bounded captured campaign
manifest if they do not. It must not enshrine the January JSON keys as the
permanent interface.

This requirement belongs to Sequences 5 through 7. It does not require a
snapshot table now, does not attempt to reconstruct unavailable January
history, and does not block AMDD product/UOM or the remaining Sequence 2
assessment. It blocks only certified historical topology, accountability, or
deterministic cross-campaign replay that lacks a declared topology basis.

## Classification

| finding | classification | disposition |
| --- | --- | --- |
| Separate org-unit, assignment, team, selected Team, property, group, and user identities | `F0` surviving principle | Retain as technology-neutral identity discipline. |
| Planned assignment context comes from exact forms plus team permission; observations do not define it | `F0` non-negotiable authority rule | Preserve configuration and observation as separate layers. |
| Exact eligible-template bundle plus explicit campaign party/store context defines the current target/store reconstruction; OU group is descriptive only | `F0` supported source-authority rule | Accept at domain level; defer physical migration to contract/thin-slice stage. |
| Exact assignment context set defines stocktake holder context | `F2` narrow semantic defect correction | Reclassify four submissions only through a versioned later rebuild. |
| Five org units occur in both explicit target/store contexts | `F0` supported domain fact | Preserve both declared contexts; do not infer one multi-role persona. |
| Eleven Team UIDs are configured cross-lane; four have observed work in both lanes | `F0` assignment-scoped operational context | Preserve configuration and observed use separately; infer neither error nor a team-global business role. |
| Ten explicit store Teams also hold 38 explicit HF-distribution assignments; Team `2301` is the sole platform self-selectability edge | `F0` context-overlap and selectability evidence | Preserve source/destination assignment roles when Team UID is equal; absence of submissions does not weaken the configured relationship. |
| Sixteen users occupy distinct target/store Team UID pairs; eleven occupy cross-lane Team UIDs | `F0` identity-membership evidence | Keep user membership and assignment-scoped team contexts separate; do not infer business persona intent. |
| Native normalized topology reconstructs 1,290 of 1,326 explicit target assignments; 36 retain manifest store reference without manager/native edge | `F3` companion relationship gap | Preserve source/status; do not erase target plans or make JSON the permanent contract. |
| Campaign + declared-store + store-Team grain has 29 one-Team contexts | `F0` supported relationship cardinality | Preserve the evidenced cardinality without generalizing it into a zero/one/multiple rule. |
| Assignment ceiling, declared store UID, and store Team are distinct | `F0` supported upstream semantic model | Preserve all three; do not use assignment target as universal physical store identity. |
| January assignment properties encode ad hoc party/topology/plan evidence | `F3` missing normalized companion interface | Preserve as campaign-manifest provenance; normalize identities, edges, and planned quantity in Sequences 5–7. |
| Assignment-level target plan differs from Team product values in 9,784 of 10,608 cells | `F0` source-grain evidence | Never substitute Team product values for assignment target-plan quantities. |
| Non-HF/CHV target-work assignment subtypes | `F3` review status, not algorithm blocker | Preserve configured/observed role and subtype; decide stock effect later. |
| Exact historical January assignment topology is unavailable | `F4` missing source fact | Label current reconstruction; do not fabricate campaign-start/close topology. |
| Version-aware campaign topology input/output | `F3` missing companion interface | Require in Sequences 5–7 before certified historical accountability or deterministic cross-campaign replay; do not build now. |

## Reproducibility

[16_profile_amdd_004_holder_counterparty_identity_role.sql](../discovery/sql/16_profile_amdd_004_holder_counterparty_identity_role.sql)
ran successfully against local mirror `datarun_meta` at
`2026-07-13 18:02:20+00`.

All seven stop-condition checks passed. The script used session-local temporary
tables and a terminal `ROLLBACK`; no persistent object was changed.

The
[context/cardinality/shared-template profile](../discovery/sql/17_profile_amdd_004_context_cardinality_shared_template_compatibility.sql)
ran at `2026-07-13 19:17:07+00`. Its eight stop-condition checks passed. It
profiles assignment ceiling separately from declared store context,
manifest/native topology parity, explicit store/distribution Team overlap,
self-selectability, the systematic target/store sharing of
`wh_stocktake_901`, and later routine/AMDD observation and movement
compatibility without accepting a shared physical fact.

## Accepted Treatments

The program owner accepted these six bounded AMDD-004 treatments:

1. Keep assignment ceiling, target-holder org unit, declared store org unit,
   assigned Team, selected Team, user, and relationship identities separate at
   their natural grains. Submissions remain observations only.
2. For this campaign reconstruction, use exact eligible-template bundle plus
   the January assignment party manifest to identify 1,326 explicit target
   contexts and 29 explicit store/issuing contexts. Treat the manifest as
   campaign-specific evidence, not a durable JSON contract or observed stock.
3. Keep team capabilities assignment/activity scoped. Preserve same-Team-UID
   cross-lane configuration and separate-Team-UID user occupancy without
   inferring an upstream mistake, a team-global role, or exclusivity. Preserve
   distinct source/destination assignment contexts when the same Team UID
   occupies both roles.
4. Model store/issuing stock context as declared store UID plus store Team under
   its campaign context, with assignment as provenance/access—not as the store
   identity itself. Treat the explicit `wh_management` Team as accountable for
   its assigned/planned campaign stock and intended issuing work, without
   treating plan as observed custody or accepting movement quantities/signs
   here. Current evidence has 29 one-Team contexts; accept no general
   zero/one/many rule. Preserve the property-less cross-lane assignment as one
   unresolved access context and never duplicate the explicit
   `1705 / yEUPyEz7vf4` store plan from Team fallback.
5. Treat `team_managed_teams` as selectable/sync-access relationship evidence
   and a normalized topology path when it agrees with an explicit store
   context. Preserve 36 manifest-only target/store links with gap status.
   Preserve Team `2301`'s configured self-edge regardless of submission
   presence. Selected Team remains an observed counterparty; none of these
   facts alone establishes movement direction or observed custody.
6. Classify the exact shared `wh_stocktake_901` holder context from the exact
   assignment's companion-template and explicit party/store context. It is the
   only systematic target/store-shared AMDD template. Keep target-only,
   store-only, property-less cross-lane, historical, and unresolved states
   separate; require a later reconciled rebuild to classify the four currently
   target-labeled submissions as store-context candidates. Label this pass
   `current_configuration_reconstruction` and carry the `F3` version-aware
   normalized topology/plan interface into Sequences 5–7 without building it
   now or freezing the ad hoc JSON representation.

AMDD-004 is closed through
[ADR-011](../decisions/ADR-011-AMDD-HOLDER-COUNTERPARTY-IDENTITY-AND-ROLE.md).
The next pass is AMDD-005 product identity, raw quantity, UOM, and readiness.
Exact historical January topology remains unavailable and is not fabricated;
movement direction and stocktake-selection policy remain in their later owning
passes.
