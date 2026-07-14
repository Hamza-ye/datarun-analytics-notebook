# ADR-010: Accept AMDD Source Authority And Lane Map

Date: 2026-07-13

Status: accepted by the program owner after AMDD-003 independent reconstruction
and fresh local-mirror profiling. This ADR accepts bounded source roles only;
it does not authorize implementation or accept movement signs, final holder
roles, product/UOM rules, snapshot selection, accountability arithmetic, or a
campaign-boundary equation.

## Context

AMDD-003 reconstructed activity/template scope, assignment/form/permission
eligibility, submitted org-unit context, Team-field counterparties,
managed-team corroboration, workaround store-point properties, and current
configuration alignment before comparing the result with existing AMDD work.

The fresh profile found 2,892 active submissions across eight templates under
the January 2026 AMDD activity. It also distinguished historical observations
from later configuration changes: one receipt submission belongs to an
assignment now marked deleted, and all 50 invoice submissions resolve to
matching assignment targets although none of their historical assignments now
carries the invoice template.

The program owner accepted all five recommended treatments on 2026-07-13.

## Decision

1. Scope the current AMDD campaign instance by exact project, activity, and
   template UIDs. `amdd202601` is the January 2026 instance. Preserve older
   AMDD-project activities as historical configuration outside this slice.
   Disabled state never erases historical evidence.
2. Accept five coarse source roles:
   - target-holder receipt;
   - target-holder damaged/expired removal;
   - mixed-holder stocktake observation;
   - store/team receipt movement candidate; and
   - store/team return movement candidate.
   This accepts no movement sign or final holder classification.
3. Preserve invoice, inbound-receipt, and transfer submissions as observed
   middle-chain candidates with no current stock effect. Assess parties,
   directions, and chain coverage in their scheduled movement/accountability
   pass.
4. Keep assignment target, submitted org unit, selected Team, managed-team
   link, `wh_org_unit_uid`, org-unit groups, and team-user occupancy as
   separate evidence roles.
5. Preserve active historical submissions across later assignment, form, and
   team configuration changes. Carry explicit alignment status rather than
   inferring invalidity, source deletion, planned-current scope, or correction.

## Consequences

- AMDD-003 closes.
- AMDD-004 may classify target holders, store points, store-point teams,
  distribution teams, selected counterparties, and mixed stocktake holders.
- Current `ref_core` and `supply_work` roles remain evidence until later
  divergence and contract stages; this ADR certifies no physical object.
- Middle-chain evidence remains visible and scheduled, not discarded or
  deferred indefinitely.
- Product, time, movement direction, snapshot selection, accountability
  completeness, and campaign-boundary semantics remain in named later
  Sequence 2 passes.

## Evidence

- [AMDD-003 assessment](../provenance/amdd003_source_authority_lane_map_assessment_2026-07-13.md)
- [AMDD-003 profile](../discovery/sql/15_profile_amdd_003_source_authority_lane_map.sql)
- [Sequence 2 assessment brief](../discovery/AMDD_DOMAIN_ASSESSMENT_BRIEF.md)
