# AMDD-008 Accountability Components And Comparability Assessment

Date: 2026-07-14

Status: bounded read-only profile complete; all six treatments accepted by the
program owner under the availability clarification in ADR-015. No persistent
database, existing contract, or consumer object changed.

## Owned Question

Which accepted AMDD observations and four-lane movements can support
target-holder, distribution-Team, and store-point accountability components or
comparisons, and which components remain partial, review-required, or
noncomparable?

This pass does not define the campaign cleanup/opening boundary, completeness,
final responsibility, or store closeout. AMDD-009 owns the boundary and parked
middle chain.

## Evidence Method

The
[reproducible profile](../discovery/sql/21_profile_amdd_008_accountability_components_comparability.sql)
last replayed against the local mirror at `2026-07-13 23:15:56+00`
(`2026-07-14 02:15:56+03`) in a repeatable-read transaction.

The current five-lane observed-detail object is used only as a raw source
adapter after proving exact conservation against active source events: 2,840
active submissions, 17,542 source detail events, 17,542 adapter rows, and
17,542 distinct event IDs. The profile ignores that object's reference,
product, holder, time, and readiness interpretations and reconstructs them from
ADR-011 through ADR-014. All 11 technical stop checks returned zero.

No `properties_map`, Airbyte field, transformed timestamp, parked middle-chain
form, or submission-absence-as-zero rule is used.

## Accepted-Source Component Population

| form | detail rows | submissions with detail | accepted component role |
| --- | ---: | ---: | --- |
| `hf_receipt_902` | 8,939 | 1,393 | distribution Team to target-holder delivery |
| `hf_return_904` | 293 | 49 | target-holder damaged/expired removal |
| `wh_stocktake_901` | 7,577 | 1,195 | target/store stock observation |
| `wh_team_receipt_902` | 536 | 83 | store issue to selected distribution Team |
| `wh_team_returns_904` | 197 | 31 | selected distribution-Team return to store |

The remaining 89 active submissions have no detail and remain status evidence,
not zero components.

Primaquine remains unit-unresolved under ADR-012. It accounts for 1,106
stock-observation details, 1,425 target-delivery details, 49 removal details,
69 store-issue details, and 25 Team-return details; the one `DRDT25` removal is
also unit-unresolved. These rows remain component evidence but cannot enter a
unit-dependent comparison.

## Aggregation Readiness

Exact event details remain source facts. A submitted movement/product quantity
is comparable only when the form supplies an additive subgrain or exactly one
detail exists.

| component | comparable treatment | review-required evidence |
| --- | --- | --- |
| target delivery | one detail per submission/product | 30 effect-ready repeated groups / 62 details lack an additive subgrain |
| damaged/expired removal | expiry-bearing details remain additive | unit-unresolved rows remain excluded |
| store issue to Team | one detail per submission/product | 27 effect-ready repeated groups / 66 details lack an additive subgrain |
| Team return to store | one detail per submission/product | 14 effect-ready repeated groups / 64 details lack an additive subgrain |
| stock observation | one value; identical repeats produce one warned value | seven differing-repeat candidates / 14 details expose no logical quantity |

If any review-required movement group contributes to a party/product component,
the full component quantity remains unavailable. A comparable subset may be
shown for investigation but cannot be labelled the component total.

## Target-Holder Components

AMDD-008 supports three separately named target-holder components:

- campaign delivery received from a distribution Team;
- damaged/expired removal to its separate disposition boundary; and
- latest-reported stock observation when ADR-013 selection status permits it.

Across the seven effect-ready non-primaquine products, the source contains:

| observed pattern | holder/product cells |
| --- | ---: |
| delivery only | 1,495 |
| delivery + observation | 5,621 |
| delivery + removal | 27 |
| delivery + removal + observation | 178 |
| observation only | 238 |
| removal + observation | 24 |

Forty target-holder/product cells have no authoritative latest-reported
observation because the latest date is conflicting or review-required. This
pass does not add observation and delivery. That boundary arithmetic and its
on-arrival meaning belong to AMDD-009.

## Distribution-Team Comparison

The supported comparison grain is:

```text
campaign/activity
+ distribution Team
+ product
+ accepted base unit
```

Its components are recorded store issue to the Team, recorded delivery from
that Team to target holders, and recorded return from the Team to store.

| standing | Team/product cells |
| --- | ---: |
| all three observed and aggregation-safe | 81 |
| all three observed but aggregation-review required | 20 |
| only a subset observed | 468 |

For the 81 comparable cells, the bounded recorded-component residual is:

```text
recorded issue to Team
- recorded delivery by Team
- recorded return from Team
```

It is negative in 25 cells, zero in 42, and positive in 14. It is an
analytical difference among recorded components, not a final discrepancy,
loss, closing balance, or assignment of responsibility. Missing return,
delivery, or issue evidence is not zero and produces no complete residual.

## Store-Point Components

The accepted store context remains campaign + store org unit + accountable
store Team. Store issue, Team return, and latest-reported store observation are
separate components.

Of 150 effect-ready store/product cells:

- 53 have both issue and return quantities aggregation-safe;
- 21 have both but at least one movement component requires aggregation review;
- 76 expose only a component subset.

Only the 53 safe cells support `recorded issue - recorded return`. The result
is recorded net Team outflow, not store closeout. Store observation is carried
beside it and is not combined with movement without AMDD-009's opening/inbound/
boundary decision.

## Observation Comparability

The non-primaquine observation layer contains 6,183 holder/product cells:

- 6,061 target-holder cells, including six latest-review-required and 34
  latest-same-date-conflict cells; and
- 122 store-context cells, including 14 latest-same-date-conflict cells.

Multiple dates remain distinct observations. A latest-reported quantity is a
dated projection only and does not become campaign-final or a closing balance.

## Current Task35 Disposition

The current Task35 three-lane grain is useful and should be retained as the
starting physical structure. All 569 independent non-primaquine distribution-
Team/product keys match a current Task35 key.

Its arithmetic and statuses require bounded correction before certification:

| current behavior | current rows | independently supportable now |
| --- | ---: | ---: |
| Team accountability difference | 479 | 81 three-component, aggregation-safe cells |
| store net Team outflow | 165 | 53 issue+return, aggregation-safe cells |
| target visit boundary arithmetic | 6,694 | not owned or accepted in AMDD-008 |
| unit-dependent primaquine output rows | 1,652 | zero until the unit gate closes |

Among the 81 comparable Team cells, 74 current differences match exactly and
seven differ or are null. Another 20 all-component cells have current
differences although accepted repeat handling leaves their quantities under
review. The current calculation also treats absent Team returns and absent
store issue/returns as zero through `COALESCE`; that conflicts with the program
rule that missing evidence is not zero.

Existing structure and trace therefore survive. This pass does not select a
blank-slate replacement or authorize a patch.

## Classification

| finding | classification | disposition |
| --- | --- | --- |
| Three current accountability lanes and holder/product grain | `F0` surviving structure | Reuse as the starting logical/physical candidate. |
| Explicit distribution-Team source on HF delivery | `F0` accepted ADR-014 consequence | Use as the delivery edge and Team component. |
| Unit-unresolved primaquine/`DRDT25` | `F5` already-gated unit meaning | Preserve; exclude from unit-dependent comparisons. |
| Repeated non-additive movement lines | `F2` current aggregation defect | Expose review-required; no certified component total. |
| Absence treated as zero in Team/store arithmetic | `F2` current semantic defect | Require all compared components to be observed and ready. |
| Neutral observed-component subset statuses | `F1` naming/status correction | Do not call an unproven obligation `missing`. |
| Target visit addition | later owning boundary decision | Carry components to AMDD-009 without accepting arithmetic here. |
| Store final closeout | `F4` missing components | Remains unavailable before AMDD-009 resolves or contains the boundary/middle chain. |

## Recommended Bounded Treatments

1. Accept target-holder, distribution-Team, and store-point component cells at
   campaign + accepted party context + product + base-unit grain, retaining
   exact movement/observation trace.
2. For target holders, carry delivery, damaged/expired removal, and stock
   observation separately. Perform no target visit/boundary arithmetic in
   AMDD-008; pass it to AMDD-009.
3. Allow the distribution-Team recorded-component residual only when issue,
   delivery, and return are all observed, unit-ready, and aggregation-safe.
   Label it analytical recorded-component difference, never final discrepancy
   or responsibility.
4. Allow store recorded net Team outflow only when both issue and return are
   observed, unit-ready, and aggregation-safe. Carry store observation
   separately and claim no closeout.
5. Preserve unit-unresolved, repeated-line, competing-observation, no-detail,
   and component-subset statuses. Submission or component absence is not zero,
   missing obligation, or completeness failure.
6. Reuse the current Task35 lane/grain and trace structure as the starting
   implementation candidate. Carry its bounded unit, aggregation, absence,
   observation-selection, naming, and arithmetic corrections into the later
   contract/thin-slice disposition; do not patch or replace it in this gate.

## Accepted Decision

The program owner accepted all six treatments on 2026-07-14 after confirming
that `usable` is a present row-level validity predicate. The later contract and
implementation will definitely expose the conditional calculations and their
availability states. Cells whose source components remain absent or
review-required remain nonnumeric unless later accepted evidence changes their
status. AMDD-008 is closed by ADR-015; AMDD-009 starts immediately.
