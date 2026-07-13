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
-> exact assignment target org unit and assigned team
-> exact assignment's configured/current source-context set
-> submitted org unit
-> selected Team value
-> managed-team corroboration
-> candidate store property
-> org-unit group/type as subtype only
-> comparison with current investigative objects
```

The old holder status was not used to classify the source. `_airbyte_*` fields
and transformed timestamps were excluded from identity evidence.

## Identity Grains

| identity | durable key | supported role evidence | not implied |
| --- | --- | --- | --- |
| target-holder org unit | `org_unit.uid` | assignment target under exact target-work template; submitted org unit validates observed work | HF/CHV subtype, denominator membership, custody before/after the event |
| store-point org unit | `org_unit.uid` | assignment target under exact store/team template | malaria-unit type, permanent warehouse status, ownership |
| target-work team context | assignment UID + assigned `team.uid` | assigned team on a target-work assignment | a team-global business role, selected counterparty occurrence, custody |
| store-work team context | assignment UID + assigned `team.uid` | assigned team on a store/team assignment | a team-global business role, distinct user, permanent store keeper |
| selected counterparty team | selected Team UID | observed Team value on `wh_team_*` plus managed-access corroboration | direction or sign by itself |
| stocktake holder context | exact stocktake assignment UID + target org-unit UID + assignment context set | target-work, store-work, cross-lane, historical, or unresolved configuration on that assignment | precedence from org-unit group or the Team UID's use elsewhere |

Org-unit group, org-unit level, code/name, and team-user occupancy are
classification/enrichment. They never replace the UID or establish the role by
themselves.

## Current Planned Role Picture

The fresh profile found 1,327 current target-work assignments and 1,327
distinct target org units:

| org-unit subtype | assignments / org units |
| --- | ---: |
| AMDD HF group | 1,221 |
| AMDD CHV group | 104 |
| malaria-unit group | 1 |
| other platform org unit | 1 |

The exact target-work template role establishes the target-holder role
candidate. The group classifies subtype. This keeps the two non-HF/CHV rows
visible rather than allowing a manual group to veto configured role evidence:

- malaria-unit org unit `eeRl0TyVvXg` has a current target-work assignment but
  no active target-work submission;
- other org unit `gcm2mYaS43a` has one active `hf_receipt_902` submission.

The latter remains review-visible as an unclassified target-holder subtype.
Identity classification alone does not make its quantity stock-effect-ready.

Store/team assignments define 30 current assignment rows across 29 store-point
org units and 29 store-point teams. Store-point subtypes include admin/high
level, AMDD/generic HF, malaria-unit, and other platform org units. Org-unit
type does not override the exact store assignment role.

At org-unit identity grain:

- 1,321 org units have target-holder role only;
- 23 have store-point role only; and
- 6 carry both role candidates.

Both assignment contexts are observed and must not be flattened. This is an
org-unit identity fact, not a conclusion that one operational persona performs
both roles.

## Team And Counterparty Picture

There are 90 Team UIDs used by current target-work assignments and 29 used by
current store-work assignments. The data contains two different overlap
patterns:

- 11 platform Team UIDs are used by assignments in both lanes: 4 have observed
  submissions in both lanes, 3 only in target work, 1 only in store work, and
  3 in neither lane;
- 26 users are members of teams used across both lanes;
- 16 of those users occupy distinct target-context and store-context Team UIDs
  (15 use only distinct pairs, while 1 also occupies a cross-lane Team UID);
  and
- 11 users occupy a cross-lane Team UID (10 without a distinct target/store
  pair and 1 with a distinct pair as well).

This validates that separate-team user occupancy exists. It also proves that
same-Team-UID cross-lane configuration and use exist in the platform data. It
does **not** establish whether those 11 Team UIDs intentionally represent one
operational persona with two business roles or reflect overly broad
configuration. No independent persona-role authority was found in this pass.
The safe interpretation is therefore assignment-scoped team context plus an
explicit cross-lane configuration/review status. Shared Team UID or user
occupancy never merges assignments, org units, or roles.

Managed-team evidence contains 83 store-team-to-managed-team edges covering 25
store teams, 25 store points, and 80 managed teams. Every managed team has
current target-work assignments.

Of the 90 current target-work teams:

- 80, covering 1,290 target-holder org units, are reachable from a current
  store-point team; and
- 10, covering 37 target-holder org units, are not reachable through the
  current managed-team relation.

Lack of managed reachability does not erase target-work assignment identity.
It is an access/relationship status.

All 115 observed `wh_team_*` Team values resolve cleanly:

| template | submissions | selected teams | managed-access matches | selected rows with current target work |
| --- | ---: | ---: | ---: | ---: |
| `wh_team_receipt_902` | 84 | 65 | 84 | 84 |
| `wh_team_returns_904` | 31 | 21 | 31 | 31 |

No selected Team is unresolved, lacks managed access, or selects the submitting
store team itself.

## Candidate Store Relationship

All 1,327 current target-work assignments carry a candidate store UID from the
assignment or assigned-team property:

- 1,290 assignments / 80 teams / 25 store org units have both a current store
  assignment and the expected store-team-managed-target-team link;
- 36 assignments / 9 teams / 9 store org units have a current store assignment
  but no manager link; and
- 1 team-property-only row resolves to a current store assignment but has no
  manager link.

No assignment/team store UID conflicts and no unresolved store UIDs were
found. The property can therefore supply candidate store context with explicit
relationship status. It cannot independently establish custody or movement
direction.

## Stocktake Holder Role Set

Stocktake holder context must be classified from the context set of the exact stocktake
assignment:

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
the exact assignment has store-point work and no target work. All four should
therefore remain store-point observations:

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
drifted, but the source cannot establish that Team UID `1705` legitimately has
two business roles. The exact disputed assignment is unambiguously store-only.
Entity-global context flags cannot override the context set of the stocktake
assignment.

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

## Classification

| finding | classification | disposition |
| --- | --- | --- |
| Separate org-unit, assignment, team, selected Team, property, group, and user identities | `F0` surviving principle | Retain as technology-neutral identity discipline. |
| Exact target/store template assignment defines role; OU group defines subtype | `F2` correction to current role authority | Accept at domain level; defer physical migration to contract/thin-slice stage. |
| Exact assignment context set defines stocktake holder context | `F2` narrow semantic defect correction | Reclassify four submissions only through a versioned later rebuild. |
| Six org units occur in both assignment contexts | `F0` supported domain fact | Preserve both org-unit contexts; do not infer one multi-role persona. |
| Eleven Team UIDs are configured cross-lane; four have observed work in both lanes | `F3` explicit configuration/review status | Preserve source use without accepting or rejecting a team-global business role. |
| Sixteen users occupy distinct target/store Team UID pairs; eleven occupy cross-lane Team UIDs | `F0` identity-membership evidence | Keep user membership and assignment-scoped team contexts separate; do not infer business persona intent. |
| Ten target teams lack current store-team reachability | `F3` explicit companion relationship status | Do not reject target assignments; retain access gap status. |
| Candidate store property with assignment/manager status | `F0` bounded relationship evidence | Preserve as relationship context, not custody. |
| Non-HF/CHV target-work assignment subtypes | `F3` review status, not algorithm blocker | Preserve configured/observed role and subtype; decide stock effect later. |

## Reproducibility

[16_profile_amdd_004_holder_counterparty_identity_role.sql](../discovery/sql/16_profile_amdd_004_holder_counterparty_identity_role.sql)
ran successfully against local mirror `datarun_meta` at
`2026-07-13 05:26:50+00`.

All six stop-condition checks passed. The script used session-local temporary
tables and a terminal `ROLLBACK`; no persistent object was changed.

## Recommendation And Decision Needed

Accept these six bounded AMDD-004 treatments:

1. Keep org-unit, assignment, team, selected Team, user, and relationship
   identities separate at their natural UIDs/grains.
2. Let the exact accepted template assignment establish target-holder or
   store-point role. Use org-unit group/type only as subtype and review status,
   not as a role veto or override.
3. Treat the assigned team as an assignment-scoped distribution-team or
   store-work-team candidate, and selected Team as the observed counterparty.
   Managed-team links corroborate selectable access but are not required to
   preserve the assignment context.
4. Preserve org-unit context overlap, separate-team user occupancy, and
   cross-lane Team UID use as distinct evidence. Do not infer that a Team UID
   legitimately has two business roles or impose exclusivity without an
   independent persona-role authority; retain cross-lane use as a review
   status.
5. Classify stocktake holder context from the exact assignment context set.
   Keep target-only, store-only, cross-lane configuration, historical, and
   unresolved states separate;
   accept the four-row target-to-store correction for later versioned rebuild.
6. Preserve candidate store properties with resolved-store, store-assignment,
   and manager-link statuses. They provide relationship context, not custody or
   movement direction.

If accepted, AMDD-004 closes. The next pass is AMDD product identity, raw
quantity, UOM, and readiness. No inventory-staff answer is required before the
AMDD-004 decision; movement direction and stocktake-selection policy remain in
their later owning passes.
