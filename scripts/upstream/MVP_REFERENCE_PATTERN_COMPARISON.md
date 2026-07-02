# MVP Reference Pattern Comparison

Date: 2026-07-02

Status: comparison note, not a binding contract patch.

This note compares the routine supply MVP and the ICCM/TFC/CHV MVP after both
have active source-authority inputs and observed overlays. It is intended to
support forward thinking before changing
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

## Slices Compared

### Supply Routine

Main current surfaces:

- `supply_work.supply_routine_mu_authority_input`
- `supply_work.supply_routine_hf_bridge_review`
- `supply_work.supply_regular_stock_event_fact_canonical_trial`
- `supply_work.supply_routine_ledger_join_trial_canonical`

Question being tested:

```text
For routine MU -> HF stock movement, can we join observed stock events to
planned scope, source MU context, target HF identity, and route/catchment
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

## Reusable Pattern That Survived Both Slices

The shared shape is not a single table. It is a sequence:

```text
domain question
-> source authority declaration
-> generated authority/scope input
-> identifier bridge or target bridge
-> observed overlay from canonical projections
-> join trial with explicit quality state
```

Reusable parts:

| concern | supply evidence | ICCM evidence | candidate reusable rule |
| --- | --- | --- | --- |
| activity/template scope | receipt and stocktake are activity + template + eligibility | CHV direct and TFC monthly are activity + template + eligibility | Activity alone is not enough when forms/templates differ. |
| team semantics | team is MU/persona evidence only after user-group bridge | team is CHV or TFC persona only in activity context | `team` is platform persona/position; domain role is declared per relationship. |
| planned scope | assignment target is destination/snapshot scope | assignment target is CHV catchment or TFC target scope | `assignment` is planned operational scope, not observed work. |
| identity bridge | target HF bridges to `dims` or explicit MVP bridge | TFC target CHV bridges to current CHV team by normalized code when available | Identifier bridges need method, quality, and unresolved behavior. |
| source/admin/custody separation | route/catchment cannot fill missing source MU | assignment/TFC target district cannot override CHV admin district | Nearby scope evidence must not silently become authority for another question. |
| observed source | canonical stock events from `events`/`tall_canonical` | root-event observed overlay from `events`/`tall_canonical` | Observed overlays follow the platform canonical source contract, not pivots or raw JSON by default. |
| quality states | valid, valid_with_warning, unresolved, bridge gate | valid, valid_with_warning, unresolved/target-only | Warning/unresolved states are data products, not debug leftovers. |
| maintenance strategy | bridge/exceptions only for unresolved or approved overrides | target-only/admin mismatch rows visible; no broad manual list | Manual maintenance should be small and decision-triggered. |

## Pattern Elements Not Yet Safe To Generalize

Do not promote these as generic rules yet:

- Supply's team-user/user-group-to-MU bridge. It is a supply routine authority
  candidate, not a universal team responsibility rule.
- ICCM's legacy monthly district/code-prefix admin rule. It is strong for CHV
  admin district, but not a universal admin rule for facilities, villages, or
  other role types.
- Normalized leading-`9` CHV target code matching. It is an ICCM CHV bridge
  rule, not a general platform code normalization rule.
- `valid_with_warning` meaning by itself. The status is shared, but each warning
  type must keep its domain-specific reason.
- Join-trial table shapes. Supply needs detail movement rows; ICCM currently
  needs root-event participation rows. The shared pattern is the separation of
  inputs, not the physical grain.

## Candidate Contract Ideas To Revisit Later

These ideas have evidence from two slices, but should still be tested against a
third or meaningfully different slice before becoming generic contract text:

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

## Future Slice Tests Before Contract Promotion

Useful next slices should stress different risks:

| future slice | why it matters |
| --- | --- |
| supervision/support visit where CHV is target | Tests target entity context where observed actor is neither CHV nor TFC monthly actor. |
| campaign custody / temporary store team | Tests temporary responsibility and stock custody that should not inherit routine MU rules. |
| HF reporting/readiness denominator | Tests target list, observed participation, and facility bridge without stock movement detail. |
| village/catchment boundary mapping | Tests many-to-many admin/service relationships and whether weights/primary flags are needed. |

## Current Recommendation

Do not patch the generic reference contract yet beyond the already documented
principles. The two MVPs agree on the separation of identity, planned scope,
admin/profile authority, and observed work, but they do not yet prove one
generic physical surface shape.

The next durable move should be a small pilot of shared naming and required
columns, not a full `ref_core` implementation:

- source authority record shape;
- bridge record shape;
- relationship record shape;
- observed overlay minimum columns;
- quality-state vocabulary.

Then test those shapes on one more slice before promoting them into the shared
contract.

## Questions for Hamza

None for this pass.
