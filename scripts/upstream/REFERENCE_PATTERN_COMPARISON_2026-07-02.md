# Reference Pattern Comparison

Date: 2026-07-02

Status: historical comparison note. The reusable activity/layer naming and
onboarding convention has been promoted into
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md);
use this note as evidence, not as the active rule.

This note compares the routine supply stress test, the ICCM/TFC/CHV stress
test, and the HF reporting completeness denominator candidate after they have active source-authority
inputs and observed overlays. It is intended to
support forward thinking before changing
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

## Slices Compared

### Supply Routine

Main current surfaces:

- `ref_core.target_list` for
  `source_authority_key = 'supply_routine_receipt_scope'`
- `ref_core.relationship` for
  `relationship_type = 'team_position_source_mu_context'`
- `ref_core.relationship` for
  `relationship_type = 'target_org_unit_mu_route_group_context'`
- `supply_work.supply_routine_stock_movement_observed_detail`
- `supply_work.supply_routine_stock_movement_authority_projection`

Question being tested:

```text
For routine MU -> HF stock movement, can we join observed stock events to
planned scope, source MU context, target HF identity, and route/group
evidence without turning any one source into hidden custody truth?
```

### ICCM/TFC/CHV

Main current surfaces:

- `iccm_work.iccm_chv_scope_input`
- `iccm_work.iccm_tfc_chv_authority_input`
- `iccm_work.iccm_chv_admin_district_input`
- `iccm_work.iccm_observed_work_overlay`

Question being tested:

```text
For CHV direct reporting and TFC monthly target support, can we separate current
CHV actor identity, work-area catchment scope, durable admin district, TFC
target responsibility, and observed work?
```

### HF Reporting Completeness

Main current surfaces:

- `ref_core.target_list` for
  `source_authority_key = 'supply_hf_stocktake_reporting_scope'`
- `supply_work.supply_hf_reporting_observed_overlay`
- `supply_work.supply_hf_reporting_completeness_month_mvp`

Question being tested:

```text
For routine HF stocktake reporting, can we generate expected HF/month
denominator rows from planned assignment scope, bridge target HFs explicitly,
and join observed root-event participation without letting observed submissions
define the target list?
```

## Reusable Pattern That Survived The Slices

The shared shape is not a single table. It is a sequence:

```text
domain question
-> source authority declaration
-> generated authority/scope input
-> identifier bridge or target bridge
-> observed overlay from canonical projections
-> authority projection with explicit quality state
```

Reusable parts:

| concern | supply slice observation | ICCM slice observation | HF reporting slice observation | candidate reusable rule |
| --- | --- | --- | --- | --- |
| activity/template scope | receipt and stocktake are activity + template + eligibility | CHV direct and TFC monthly are activity + template + eligibility | expected HF stocktake reporting is `hf_msr` + `wh_stocktake_hf_901` + eligibility | Activity alone is not enough when forms/templates differ. |
| team semantics | team is MU/persona context only after declared source-MU relationship through user-group bridge | team is CHV or TFC persona only in activity context | team is reporting persona only; denominator comes from assignment target | `team` is platform persona/position; domain role is declared per relationship. |
| planned scope | assignment target is destination/snapshot scope | assignment target is CHV catchment or TFC target scope | assignment target is expected HF reporting membership | `assignment` is planned operational scope, not observed work. |
| identity bridge | target HF bridges to `dims` or explicit warning bridge | TFC target CHV bridges to current CHV team by normalized code when available | HF target bridges through `dims` or platform-code warning bridge; full `dims` is not the denominator | Identifier bridges need method, quality, and unresolved behavior; identity registries do not imply target-list membership. |
| source/admin/custody separation | route/group cannot fill missing source MU | assignment/TFC target district cannot override CHV admin district | reporting denominator does not imply stock custody or consumption authority | Nearby scope evidence must not silently become authority for another question. |
| observed source | canonical stock events from `events`/`tall_canonical` | root-event observed overlay from `events`/`tall_canonical` | root stocktake observed overlay from `events`/`tall_canonical` | Observed overlays follow the platform canonical source contract, not pivots or raw JSON by default. |
| coverage semantics | movement authority projection keeps missing authority visible | target-only rows do not become observed CHV work | missing reports are generated denominator rows with no observed numerator | Coverage denominator comes from target-list membership; numerator comes from observed participation. |
| quality states | valid, valid_with_warning, unresolved, bridge gate | valid, valid_with_warning, unresolved/target-only | valid, valid_with_warning, missing, pending current period | Warning/unresolved/missing states are data products, not debug leftovers. |
| maintenance strategy | bridge/exceptions only for unresolved or approved overrides | target-only/admin mismatch rows visible; no broad manual list | 51 platform-code HF bridge rows are gated, not patched automatically | Manual maintenance should be small and decision-triggered. |

## Pattern Elements Not Yet Safe To Generalize

Do not promote these as generic rules yet:

- Supply's team-user/user-group-to-MU bridge. It is a supply routine authority
  candidate, not a universal team responsibility rule.
- ICCM's legacy monthly district/code-prefix admin rule. It is strong for CHV
  admin district, but not a universal admin rule for facilities, villages, or
  other role types.
- Normalized leading-`9` CHV target code matching. It is an ICCM CHV bridge
  rule, not a general platform code normalization rule.
- HF reporting assignment `created_date` as effectivity. It is platform record
  setup evidence here, not the reporting expectation start.
- HF reporting assignment `start_day` as effectivity. It is not meaningful for
  the monthly HF stocktake reporting slice, though it can matter in campaign
  mechanics.
- Full health-facility registries as reporting denominators. For supply
  stocktake, only assignment scope says which HFs are expected to report.
- `valid_with_warning` meaning by itself. The status is shared, but each warning
  type must keep its domain-specific reason.
- Projection table shapes. Supply needs detail movement rows, ICCM currently
  needs root-event participation rows, and HF reporting needs target/month
  coverage rows. The shared pattern is the separation of inputs, not the
  physical grain.

## Candidate Contract Ideas To Revisit Later

These ideas now have observations from three slices and are candidates for the next
reference-contract patch:

1. `source_authority_registry` should register a domain question, not just a
   source table.
2. `identifier_bridge` should include bridge method, source domain, quality
   state, and whether the bridge is actor identity, target identity, admin
   identity, or observed-reference identity.
3. `relationship` should carry relationship type and source authority, with
   `assignment_scope` as only one relationship type.
4. Observed overlays should be canonical-projection first and should join to
   authority inputs through the declared identity path only.
5. Target-only entities can be valid responsibility/target evidence while
   remaining blocked from observed actor identity.
6. Domain admin identity should be declared separately from platform parent
   traversal whenever a stronger historical or curated authority exists.
7. Coverage surfaces should carry generated denominator rows separately from
   observed participation rows.
8. Reporting-month windows and effectivity policy should be declared source
   authority, not hidden constants in facts.

## Future Slice Tests Before Expanding The Spine

Useful next slices should stress different risks:

| future slice | why it matters |
| --- | --- |
| supervision/support visit where CHV is target | Tests target entity context where observed actor is neither CHV nor TFC monthly actor. |
| campaign custody / temporary store team | Tests temporary responsibility and stock custody that should not inherit routine MU rules. |
| village/catchment boundary mapping | Tests many-to-many admin/service relationships and whether weights/primary flags are needed. |
| HF/CHV case-stock overlap identity and scope readiness | Tests whether case and stock sources can share facility/CHV identities and in-scope membership before any consumption, reconciliation, period alignment, correlation, or BI metric is designed. |

## Current Recommendation

The three stress tests agree on the separation of identity, planned scope, observed
work, and coverage/denominator membership. They still do not prove one generic
physical surface shape, because movement projection rows, root-event overlays, and
target/month coverage rows have different grains.

The next durable move was a minimal `ref_core` spine of views for the shared
parts only, not a full domain implementation:

- source authority record shape;
- bridge record shape;
- relationship record shape;
- core platform and shared registries;
- assignment-scope and team-user occupancy relationships;
- exact identifier bridges.

Observed overlays, stock ledgers, CHV admin policy, target-list/month coverage
outputs, campaign custody, product/unit normalization, case-stock overlap, and
village/catchment boundary mapping stay outside that first spine until a slice
proves the exact reusable grain.

The first checkpoint is
[REF_CORE_MINIMAL_SPINE.md](/home/hamza/datarun_analytics/scripts/upstream/REF_CORE_MINIMAL_SPINE.md).

Future slices should expand or revise the spine only where they prove reusable
identity, bridge, target-list, source-authority, or relationship behavior. They
should not push downstream metric, ledger, or BI rules into `ref_core`.

## Questions for Hamza

None for this pass.
