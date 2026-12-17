# Stock Domain Current-State Baseline

Baseline date: 2026-07-12

Status: Sequence 0 evidence baseline. This document records current standing;
it does not accept a target model or authorize changes.

## Evidence Timestamp And Confidence

This baseline combines:

- repository inspection performed on 2026-07-12;
- checked row counts and replay results recorded by existing contracts and
  provenance documents; and
- the session handoff's current operational notes.

Sequence 0 did not query or rebuild the database and did not validate Superset.
Database counts below therefore mean **last recorded checked replay**, not a
fresh as-of-now verification. This distinction must be retained until a later
authorized evidence-refresh task runs.

## Repository Standing

| item | baseline |
| --- | --- |
| repository | `/home/hamza/datarun_analytics` |
| branch | `main` |
| HEAD | `9c5f46a Close AMDD stocktake UOM gate` |
| worktree at Sequence 0 start | clean |
| upstream relationship | local `main` ahead of `origin/main` by 10 commits |
| relevant database | `datarun_meta` on `192.168.1.210` |
| last recorded database replay | completed through Task40/Task39 on 2026-07-12 |
| Superset dashboard | ID `190`, `AMDD/Routine Boundary Investigation` |
| dashboard review standing | checked investigative build; user review not done; user has made it draft |

Do not use the previously discussed public API host for database work. The
database connection may be intermittent.

## Governing Upstream Contracts

The current durable authority chain is:

1. [Platform canonical source contract](../../../../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
2. [Reference list layering contract](../../../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md)
3. [Reference-layer reconciliation](../../../../upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md)
4. [Minimal reference spine](../../../../upstream/REF_CORE_MINIMAL_SPINE.md)
5. Domain source-authority worksheets and accepted supply contracts

Key standing rules:

- `public` is the authoritative operational mirror source.
- `events` and `tall_canonical` carry observed submitted facts.
- pivot facts are manually refreshed compatibility/provenance evidence and may
  be stale or absent.
- observed submissions do not create planned scope, conformed identity,
  expected target lists, or domain relationships.
- `ref_core` carries generic reference mechanics and accepted declarations; it
  does not own supply inventory calculations or AMDD-specific custody policy.
- product identity and UOM rules remain supply-domain-owned until a shared
  product contract is deliberately accepted.

## Platform Meaning That Must Be Preserved

DataRun records general operational mechanics, not stock-domain meaning:

| platform object | current platform meaning | stock-domain caution |
| --- | --- | --- |
| `activity` | configured body of work | Not inherently a campaign or routine stock program. |
| `data_template` | form shape | Template name alone is not a durable domain fact type. |
| `assignment` | team assigned work against an org unit | Does not automatically establish custody or holder identity. |
| `assignment.forms` | forms available in an assignment | Eligibility/reference evidence, not observed participation. |
| `team.form_permissions` | forms a team may submit | Access/eligibility, not movement or custody. |
| `team` | operational persona or position | Can differ from person, org unit, holder, and custodian. |
| `team_managed_teams` | team-selection/access relationship | Not automatically a custody or stock-ownership relationship. |
| `org_unit` | generic operational place or target | May represent HF, CHV, MU, store point, administrative, or synthetic context. |
| `events` / `tall_canonical` | observed submitted values | Cannot define planned scope or identity by their presence. |

## Reference-Layer Standing

The accepted layering direction is:

```text
source records
-> conformed identity registries
-> identifier bridges
-> relationships and effectivity
-> domain profiles and target lists
-> observed participation
-> downstream domain facts
```

Relevant current `ref_core` families include:

- `activity`;
- `team_position`;
- `team_user_occupancy`;
- `platform_org_unit`;
- `health_facility`;
- `identifier_bridge`;
- `relationship`;
- `target_list`;
- `observed_participation` where accepted; and
- generic activity/template scope and semantic-role surfaces.

The 2026-07-12 activity/template extension records the accepted AMDD activity
and five active plus three parked template roles without promoting AMDD stock
logic into `ref_core`.

AMDD holder, store-point, and selectable-team classifications have strong
profile evidence and accepted downstream statuses. They have not all been
promoted into generic `ref_core` target-list or relationship families.

## Routine Supply Path

Current checked path:

```text
observed detail
-> authority projection
-> product/base-unit projection
-> monthly stocktake selection
-> routine movement handoff
-> consecutive-period apparent-consumption inference
```

The [routine inventory/ledger handoff contract](../../contracts/SUPPLY_ROUTINE_INVENTORY_LEDGER_HANDOFF_CONTRACT.md)
is accepted for its bounded lower-layer purpose. The resulting inference is
technically checked, but the routine path has not been accepted as a complete
stock-domain or consumer model.

For Sequence 1, `accepted` is historical standing, not a presumption that the
contract is correct for the target domain. The contract, current object
structure, checks, and “do not” clauses are evidence to test after an
independent source/reference-first reconstruction. They must not anchor or
limit findings merely because current outputs were built from them.

The current bounded contract declares and implements:

- target HF as the holder for the current routine slice;
- stocktake as a stock-on-hand observation, not a movement;
- receipt as recorded inbound quantity to the target HF;
- submission-level duplicate aggregation before monthly selection;
- deterministic selected snapshot ordering by platform modification/creation
  evidence;
- receipt window `> previous stocktake month` and `<= current stocktake month`;
- closed consecutive-month inference only;
- open and nonconsecutive periods excluded from finalized inference;
- signed apparent/inferred consumption retained; and
- missing recorded receipts not interpreted as proof of no real receipt.

Last recorded routine inference evidence:

| result | rows |
| --- | ---: |
| closed consecutive inference | 19,308 |
| with recorded receipt rows | 53 |
| without recorded receipt rows | 19,255 |
| negative inferred quantity | 1,488 |
| zero inferred quantity | 10,609 |
| positive inferred quantity | 7,211 |
| closed nonconsecutive gaps excluded | 578 |
| open nonfinal stocktake rows excluded | 82 |

Routine review remains required at these boundaries:

- activity/template authority;
- holder and source interpretation;
- product/UOM applicability;
- monthly snapshot grain and selection policy;
- duplicate and competing submission meaning;
- business period, observation time, submission time, and late correction;
- receipt completeness and period allocation;
- expected HF/product/month population and missing reporting; and
- operational meaning for current stock, stockout, and negative inference.

The existing HF reporting completeness candidate is useful evidence but is not
an accepted dependency of the current routine inference path.

## AMDD Supply Path

Accepted activity scope:

| field | value |
| --- | --- |
| project UID | `n6fHFcVEpvR` |
| activity UID | `JD0PHjVL1r5` |
| activity code | `amdd202601` |
| planned window | 2026-01-09 through 2026-01-15 |

Current active template roles:

| template | accepted current meaning |
| --- | --- |
| `hf_receipt_902` | Campaign stock delivered to a target HF or CHV holder. |
| `hf_return_904` | Damaged/expired older stock removed from a target holder; not a normal warehouse return. |
| `wh_stocktake_901` | Campaign stock-on-hand observation at a target holder or store point. |
| `wh_team_receipt_902` | Store-point issue to a selected distribution team. |
| `wh_team_returns_904` | Distribution-team return to the store point. |

Parked middle-chain roles:

- `disbursement_invoice_903`;
- `inbound_receipt_902`; and
- `stock_transfer_905`.

The accepted real-world working picture is:

```text
upstream campaign stock
-> temporary store point
-> distribution team
-> target HF or CHV
-> patient/consumer use
```

Important qualifications:

- store point, target holder, org unit, team, persona, user, and custodian are
  not interchangeable identities;
- an HF may be both a target holder and temporary store point;
- a synthetic store point may have no managing team;
- a CHV org unit and CHV team are separate entities;
- one user may occupy separate store-point and distribution-team personas;
- `wh_org_unit_uid` is an AMDD workaround/context field, not a universal holder
  replacement; and
- AMDD org-unit groups are supporting classification evidence, not assignment
  authority.

For a target-holder visit, the currently accepted Task35 arithmetic is:

```text
on-arrival consumable stocktake + campaign delivered quantity
= target-visit available quantity
```

Damaged/expired older-stock cleanup remains visible beside the calculation and
is not subtracted from current consumable stock.

Task35 also carries distribution-team accountability comparisons and
store-point component status. Store-point closeout is incomplete while
middle-chain opening/inbound/invoice/transfer components remain parked.

## AMDD/Routine Meeting Point

Current checked reporting interpretation for a matched HF/product/month row:

```text
campaign boundary
= AMDD on-arrival stocktake
 + AMDD campaign receipt

reporting boundary available
= campaign boundary
 + routine receipts in the individual current monthly window

boundary apparent consumption
= reporting boundary available
 - current routine stocktake
```

This is an investigative reporting interpretation. It is not accepted as:

- an official inventory opening or reset balance;
- a complete multi-period stock ledger;
- a proof that every intervening receipt was recorded;
- an official current-stock snapshot for every expected HF/product; or
- a replacement for campaign store-point/team accountability.

The routine receipt term is scoped to each individual monthly inference window,
not an explicitly accumulated sequence of every top-up since campaign. This is
a material limitation for multi-month position modeling.

## Last Recorded Materialized Results

| surface | rows |
| --- | ---: |
| AMDD observed detail | 17,542 |
| AMDD submission status | 2,840 |
| AMDD inventory handoff | 17,631 |
| selected AMDD stocktake source evidence | 7,519 |
| AMDD reconciliation/accountability aggregates | 9,927 |
| AMDD/routine campaign-boundary interface | 19,308 |
| Task37 reporting projection | 19,308 |
| Task37 source trace | 65,549 |
| Task37 issue/action rows | 20,462 |
| Task39 stock-position rows | 19,308 |
| Task39 MU/product/month summaries | 457 |

The 20,462 issue rows are issue classes, not independent stock problems. One
stock-position row can carry several issue classes.

Task39 first-look classification at last replay:

| classification | rows |
| --- | ---: |
| Stockout | 2,797 |
| Near stockout | 2,236 |
| Current stock above modeled boundary | 5,435 |
| No AMDD holder match | 2,527 |
| Reference/product review | 273 |
| Visible modeled stock position | 6,040 |

## Dashboard 190 Standing

Dashboard 190 is a checked investigative presentation with source trace. It
can support period-relative investigation, but it is not:

- a complete inventory ledger;
- a complete expected-population reporting view;
- a campaign progress/completeness dashboard;
- a store-point closeout system;
- a correction or reconciliation workflow;
- a replenishment recommendation model;
- an official latest/as-of stock snapshot;
- a campaign planning model; or
- a surveillance/case correlation model.

Its `Current Stock Quantity` is the current side of each consecutive monthly
period row. With no selected business-month filter, an aggregate may combine
several months and must not be described as one latest stock value per
HF/product.

## Known Gaps And Review Classes

- Task36 through Task40 are built/checked as recorded, but their consumer/user
  review status is not complete.
- The AMDD campaign boundary is not official routine opening/reset truth.
- Coverage is limited to observed closed consecutive routine periods.
- Expected population and reporting completeness are outside Task36-Task39.
- No corrective-action observed overlay or operational case lifecycle exists.
- Replenishment need and recommended delivery quantity are undefined.
- Campaign progress, full operations-room reporting, and next-campaign planning
  are not represented by Dashboard 190.
- MU route/group context must not be interpreted as custody.
- Forty-three direct-HF AMDD movement rows retain product mapping gaps: 42
  `MRDT`/`DRDT`/`PMQ` aliases and one `DRDT25` damaged/expired row.
- Task37 emits no product/UOM review rows for those 43 rows because they do not
  enter its matched calculation; this is not proof that all source mappings are
  resolved.
- Repeated/competing stocktakes remain source evidence even when a deterministic
  policy selects one snapshot.

Last recorded Task37 review classes include:

- 371 routine negative boundary gaps;
- 4,113 no-AMDD-holder matches;
- 432 holder-match/product-missing rows; and
- 3,970 AMDD source-component review rows.

## Documentation Reconciliation Items

These are `F1` documentation/status findings unless later evidence shows a
deeper problem:

1. [`upstream/DECISION_GATE_REGISTER.md`](../../../../upstream/DECISION_GATE_REGISTER.md) still marks
   `amdd_stocktake_unit_confirmation` open, while Task40 and the product bridge
   record it closed for the active AMDD HF-boundary path.
2. Task31 retains older counts for 1,627 warning-gated stocktake rows; the last
   replay count is zero.
3. The early standing section of [`activities/supply/README.md`](../../README.md) contains an older
   pause-before-Task36 statement although Task36-Task39 are complete.
4. [`upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md`](../../../../upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md) classifies supply objects
   only through Task35; Task36-Task39 objects are not yet recorded there.
5. Scripts 49-52 and the old HF-only Task50/51 surface are parked evidence, not
   active AMDD inventory inputs.
6. Old campaign team authority/product projections are not inputs to the
   current Task53-Task69 AMDD path.

These inconsistencies do not, by themselves, invalidate the last database
replay. They should be corrected only in a separately bounded documentation
reconciliation task.

## Baseline Conclusions

1. There is substantial checked and reusable lower-layer work.
2. There is not yet an accepted unified stock-domain model.
3. Routine predating AMDD does not make its consumer semantics settled.
4. The current boundary supports investigation but cannot yet claim a durable
   multi-period ledger or official current position.
5. The main next risk is semantic promotion: turning technically checked
   calculations into business truth without resolving authority, population,
   time, and policy decisions.
6. The next bounded work after Sequence 0 review should therefore be a
   read-only routine-domain reassessment, not a dashboard revision or unified
   table build.
