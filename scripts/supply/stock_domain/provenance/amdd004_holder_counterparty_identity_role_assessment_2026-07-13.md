# AMDD-004 Holder And Counterparty Identity Role Assessment

Date: 2026-07-13

Status: independent read-only evidence complete; recommended identity-role
treatments await the program owner's decision. No persistent database,
existing contract, or consumer object was changed.

## Question

Which platform org unit or team is the target holder, store point, store-point
team, assigned distribution-team candidate, selected counterparty, and
stocktake holder for each accepted AMDD source context?

This pass classifies identity roles and relationship evidence. It does not
accept custody, ownership, movement sign, product applicability, stocktake
selection precedence, denominator membership, or accountability arithmetic.

## Independence Rule

Identity was reconstructed from the accepted AMDD-003 source roles in this
order:

```text
exact activity + template role
-> exact assignment forms + assigned-team ADD_SUBMISSIONS permission
-> exact assignment target org unit and assigned team
-> candidate store property + managed/selectable-team relationship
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
| target-holder org unit | activity UID + assignment UID + `org_unit.uid` | assignment target with exact target-work template eligibility | observed participation, HF/CHV subtype, denominator membership, custody before/after the event |
| store-point org unit | activity UID + `org_unit.uid` + source relationship | assignment target with exact store-work eligibility or declared AMDD candidate-store reference, with separate relationship status | submission, malaria-unit type, permanent warehouse status, ownership, or a required responsible team |
| distribution-team context | activity UID + assignment UID + assigned `team.uid` | assigned team on target-holder work including `hf_receipt_902` eligibility | a team-global business role, proof of physical issue/delivery, custody |
| store-work-team context | activity UID + assignment UID + assigned `team.uid` | assigned team on store work including `wh_team_*` eligibility; optional relative to store-point identity | a team-global business role, distinct user, permanent store keeper |
| selected counterparty team | selected Team UID | observed Team value on `wh_team_*` plus managed-access corroboration | direction or sign by itself |
| stocktake holder context | exact stocktake assignment UID + target org-unit UID + assignment context set | target-work, store-work, cross-lane, historical, or unresolved configuration on that assignment | precedence from org-unit group or the Team UID's use elsewhere |

Org-unit group, org-unit level, code/name, and team-user occupancy are
classification/enrichment. They never replace the UID or establish the role by
themselves.

## Current Planned Role Picture

The configuration-only profile found 1,327 current target-work assignments and
1,327 distinct target org units. Every one carries `hf_receipt_902` eligibility
through both `assignment.forms` and assigned-team `ADD_SUBMISSIONS` permission:

| org-unit subtype | assignments / org units |
| --- | ---: |
| AMDD HF group | 1,221 |
| AMDD CHV group | 104 |
| malaria-unit group | 1 |
| other platform org unit | 1 |

The exact target-work eligibility establishes the target-holder and assigned
distribution-team contexts. The group classifies subtype. The malaria-unit and
other-platform rows remain review-visible regardless of whether either has an
observation. Identity classification alone does not make a quantity
stock-effect-ready.

Store/team assignments define 30 current assignment rows across 29 store-point
org units and 29 store-point teams. Store-point subtypes include admin/high
level, AMDD/generic HF, malaria-unit, and other platform org units. Org-unit
type does not override the exact store assignment role.

At org-unit identity grain:

- 1,321 org units have target-holder role only;
- 23 have store-point role only; and
- 6 carry both role candidates.

Both assignment contexts are configured and must not be flattened. This is an
org-unit context fact, not a conclusion that one operational persona performs
both roles.

## Team And Counterparty Picture

There are 90 Team UIDs used by current target-work assignments and 29 used by
current store-work assignments. Configuration—not observation—establishes
these contexts. At exact assignment grain the eligible-template patterns are:

| configured context | assignments | meaning in this pass |
| --- | ---: | --- |
| `hf_receipt_902` + `hf_return_904` + `wh_stocktake_901` | 1,209 | target-holder/distribution-team context |
| `hf_receipt_902` + `wh_stocktake_901` | 114 | target-holder/distribution-team context |
| preceding target templates plus `disbursement_invoice_903` | 3 | target context; invoice remains parked |
| `wh_stocktake_901` + both `wh_team_*` templates | 29 | store-point/store-work-team context |
| target and store families plus parked transfer | 1 | cross-lane configuration context |

The configuration contains two different identity/occupancy patterns:

- 11 platform Team UIDs are used by assignments in both target and store lanes;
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

An observed-use overlay shows four cross-lane Team UIDs submitted in both
lanes, three only in target work, one only in store work, and three in neither.
That overlay measures use and lineage only. It has no role-classification
effect.

Managed-team evidence contains 83 selectable-team edges covering 25 store-work
teams, 25 store points, and 80 selected-side teams. Every selected-side team
has current target-work assignments.

Of the 90 current target-work teams:

- 80, covering 1,290 target-holder org units, are selectable from a current
  store-work team; and
- 10, covering 37 target-holder org units, are not selectable through the
  current managed-team relation.

At candidate-store/target-Team pair grain, 80 pairs have a selectability edge
and 10 do not. Lack of a managed/selectable edge does not erase target-work
assignment identity. It is an access relationship status, not custody,
ownership, or distribution responsibility by itself.

All 115 observed `wh_team_*` Team values resolve cleanly:

| template | submissions | selected teams | managed-access matches | selected rows with current target work |
| --- | ---: | ---: | ---: | ---: |
| `wh_team_receipt_902` | 84 | 65 | 84 | 84 |
| `wh_team_returns_904` | 31 | 21 | 31 | 31 |

No observed selected Team is unresolved, lacks the corresponding selectable
edge, or selects the submitting store team itself. This validates observed
lineage only; it does not create planned topology.

## Candidate Store Relationship

All 1,327 current target-work assignments carry a candidate store UID from the
assignment or assigned-team property. They reference 29 store-point org units.
In today's configuration all 29 also have store-work assignment context, but
that coincidence is not a cardinality rule:

- 1,290 assignments / 80 teams / 25 store org units have both a current store
  assignment and a store-team selectable-target-team link;
- 36 assignments / 9 teams / 9 store org units have a current store assignment
  but no selectability link; and
- 1 team-property-only row resolves to a current store assignment but has no
  selectability link.

One store-point org unit has two store-work assignments and two assigned Team
UIDs. The model must therefore allow a store point to have zero, one, or
multiple responsible-team contexts. A resolved candidate store reference with
no current store-work assignment must remain
`referenced_store_without_store_work_assignment`, not be rejected or silently
given a team.

No assignment/team store UID conflicts and no unresolved store UIDs were
found. The property can therefore supply candidate store context with explicit
relationship status. It establishes candidate AMDD store context, not custody,
ownership, a required responsible team, or movement direction.

## Stocktake Holder Role Set

AMDD uses the same `wh_stocktake_901` template for target-holder and store-point
stocktakes. There is no separate AMDD HF stocktake template. Stocktake holder
context must therefore be classified from the eligible template-family context
of the exact assignment, never from `wh_stocktake_901` alone, org-unit type, or
submission presence:

| exact assignment context set | current eligible assignments | observed submissions | treatment |
| --- | ---: | ---: | --- |
| target-holder assignment context | 1,326 | 1,173 | target-holder stock observation candidate |
| store-point assignment context | 29 | 44 | store-point stock observation candidate |
| target and store configuration context | 1 | 0 | preserve as cross-lane configuration requiring review; select no business role or precedence |
| historical target context | 12 configured/non-current | 0 | historical configuration only |
| unresolved observed context | 0 | 0 | none currently blocking |

Org-unit group and a Team UID's use on other assignments are not valid precedence
rules for the exact stocktake assignment.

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

A version-aware campaign-topology interface is an `F3` missing companion
interface, tracked by `REF-002-campaign-topology-basis-and-version`, for later
contract and implementation stages. Future logical
contracts must be able to carry a topology basis/version, effective interval,
capture time, source authority, and relationship/quality status. The adapter
may later consume DataRun revisions if they exist or a bounded captured
campaign manifest if they do not.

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
| Exact target/store template assignment defines context; OU group defines subtype | `F2` correction to current role authority | Accept at domain level; defer physical migration to contract/thin-slice stage. |
| Exact assignment context set defines stocktake holder context | `F2` narrow semantic defect correction | Reclassify four submissions only through a versioned later rebuild. |
| Six org units occur in both assignment contexts | `F0` supported domain fact | Preserve both org-unit contexts; do not infer one multi-role persona. |
| Eleven Team UIDs are configured cross-lane; four have observed work in both lanes | `F0` assignment-scoped operational context | Preserve configuration and observed use separately; infer neither error nor a team-global business role. |
| Sixteen users occupy distinct target/store Team UID pairs; eleven occupy cross-lane Team UIDs | `F0` identity-membership evidence | Keep user membership and assignment-scoped team contexts separate; do not infer business persona intent. |
| Ten target-context teams lack current store-team selectability | `F3` explicit companion relationship status | Do not reject target assignments; retain access relationship status. |
| Store-point identity and store-work-team assignment are not one-to-one | `F0` relationship cardinality principle | Allow zero, one, or multiple store-work-team contexts. |
| Candidate store property with assignment/selectability status | `F0` bounded relationship evidence | Preserve as store context, not custody or required team assignment. |
| Non-HF/CHV target-work assignment subtypes | `F3` review status, not algorithm blocker | Preserve configured/observed role and subtype; decide stock effect later. |
| Exact historical January assignment topology is unavailable | `F4` missing source fact | Label current reconstruction; do not fabricate campaign-start/close topology. |
| Version-aware campaign topology input/output | `F3` missing companion interface | Require in Sequences 5–7 before certified historical accountability or deterministic cross-campaign replay; do not build now. |

## Reproducibility

[16_profile_amdd_004_holder_counterparty_identity_role.sql](../discovery/sql/16_profile_amdd_004_holder_counterparty_identity_role.sql)
ran successfully against local mirror `datarun_meta` at
`2026-07-13 18:02:20+00`.

All seven stop-condition checks passed. The script used session-local temporary
tables and a terminal `ROLLBACK`; no persistent object was changed.

## Recommendation And Decision Needed

Accept these six bounded AMDD-004 treatments:

1. Keep org-unit, assignment, team, selected Team, user, and relationship
   identities separate at their natural UIDs/grains. Planned topology comes
   from activity, exact assignment/template eligibility, team permission,
   properties, and declared relationships; submissions are observations only.
2. Treat exact target-work eligibility, including `hf_receipt_902`, as the
   target-holder assignment and assigned distribution-team context. Treat exact
   `wh_team_*` eligibility as store-point/store-work-team context. Org-unit
   group/type is subtype/review evidence, never a role veto or override.
3. Keep team capabilities assignment/activity scoped. Preserve same-Team-UID
   cross-lane configuration and separate-Team-UID user occupancy without
   inferring an upstream mistake, a team-global role, or exclusivity.
4. Keep store-point identity independent of responsible-team assignment.
   Preserve `wh_org_unit_uid` as a statused AMDD candidate-store reference;
   allow zero, one, or multiple store-work-team contexts. A missing store-work
   assignment or managed edge does not invalidate the referenced store context.
5. Treat `team_managed_teams` as selectable/sync-access relationship evidence
   and selected Team as an observed counterparty. Neither establishes custody,
   ownership, movement direction, or planned topology from observation.
6. Classify shared `wh_stocktake_901` holder context from the exact assignment
   template-family context. Keep target-only, store-only, cross-lane,
   historical, and unresolved states separate; accept the four-row
   target-to-store correction for a later reconciled rebuild. Label this pass
   `current_configuration_reconstruction` and carry the `F3` version-aware
   topology-interface requirement into Sequences 5–7 without building it now.

If accepted, AMDD-004 closes. The next pass is AMDD product identity, raw
quantity, UOM, and readiness. No inventory-staff answer is required before the
AMDD-004 decision. Exact historical January topology remains unavailable and
is not fabricated; movement direction and stocktake-selection policy remain in
their later owning passes.
