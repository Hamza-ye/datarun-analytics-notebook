# Campaign Custody Movement Source Authority Worksheet

Date: 2026-07-02

Status: boundary/probe worksheet under
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

Read-only profile:
[06_profile_campaign_custody_boundary.sql](/home/hamza/datarun_analytics/upstream/06_profile_campaign_custody_boundary.sql).

Current AMDD source-authority work starts from
[AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/upstream/AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md).
The cross-campaign comparison material in this older worksheet is provenance
only and must not gate or shape AMDD-specific reference work.

## Goal

Define the smallest campaign/custody movement slice before promoting generic
`ref_core` rules.

This worksheet does not define a stock ledger, balance reconciliation, campaign
closeout, or product-specific campaign policy. It defines where source evidence
belongs and what must stay separate while the slice is tested.

## Smallest Slice To Start

Start with AMDD team receipt/return movement:

```text
activity UID: JD0PHjVL1r5
activity label: amdd202601
templates:
- KyX2QVNHAy5 / wh_team_receipt_902
- PBPpagrcHRm / wh_team_returns_904
```

Activity/template UIDs are the source selectors. Codes shown here are labels
for review and should not be treated as durable keys.

Why this is the smallest useful slice:

- both templates have an explicit data-template field with semantic type
  `Team`;
- observed `Team` field values resolve to platform teams;
- observed selected teams have `public.team_managed_teams` links from the
  submitting team;
- AMDD `team.properties_map` and `assignment.properties_map` carry store-like
  keys that corroborate the resolved assignment target;
- the slice tests temporary team/store responsibility without requiring balance
  math or campaign closeout.

Do not include routine MU/HF receipt, HF stocktake reporting, warehouse
movement, MIDS-specific policy, corrupted/expired HF returns, or stock-transfer
closeout in the first custody slice.

Keep ITN Phase 3 as a separate comparison slice for planned scope, assignment
target context, form eligibility, and managed-team structure. It is evidence for
later generic campaign reference-layer promotion only; it must not gate
AMDD-specific projection, product quantity, or future AMDD-only
custody/inventory/closeout design. Do not use ITN as an observed movement slice
yet because current public submissions/events/tall rows have not been synced
into this database for ITN.

## Boundary Contract

### Upstream Platform Boundary

The platform can answer these source questions:

- which activity and template were used;
- which templates a team/assignment can submit through `assignment.forms` and
  `team.form_permissions`;
- which org unit was recorded on the submission;
- which team submitted the record;
- which selected team was recorded by a data-template field of semantic type
  `Team`;
- which teams are linked through `public.team_managed_teams`;
- which raw source keys exist in `team.properties_map` and
  `assignment.properties_map`.

The platform source does not by itself decide settled custody ownership,
inventory balance, loss, return reason, closeout, or campaign-specific business
policy.

### Reference-Layer Boundary

Reference-layer work may model candidate relationships such as:

- campaign activity/template eligibility;
- submitting team-position to temporary store/location context;
- submitting team-position to selectable managed team-position;
- selected team-position as a movement counterparty;
- store org-unit bridge to platform org unit or later domain store identity.

These relationships must declare source authority and quality status. They must
not inherit routine MU source rules, route/group rules, or HF reporting
denominator rules.

### Downstream/Future Boundary

Keep these out of the upstream/reference slice:

- stock balances;
- issue/receipt reconciliation;
- return reconciliation;
- campaign closeout;
- product-specific quantity policy;
- expired/corrupted stock policy;
- settled custody/legal ownership;
- dashboard metrics and marts.

Those outputs may consume reviewed reference relationships later, but should
not define upstream authority inside the same table.

## Evidence From Current Profile

Profile run against `datarun_meta` on 2026-07-02.

Movement templates found:

| template | team fields | repeat fields |
| --- | ---: | ---: |
| `wh_team_receipt_902` | 1 | 1 |
| `wh_team_returns_904` | 1 | 1 |
| `disbursement_invoice_903` | 0 | 1 |
| `hf_receipt_902` | 0 | 1 |
| `hf_return_904` | 0 | 1 |
| `inbound_receipt_902` | 0 | 1 |
| `stock_transfer_905` | 0 | 1 |
| `wh_stocktake_901` | 0 | 1 |
| `wh_stocktake_hf_901` | 0 | 1 |

Observed AMDD movement:

| template | active submissions | submitting teams | submission org units |
| --- | ---: | ---: | ---: |
| `wh_team_receipt_902` | 84 | 21 | 21 |
| `wh_team_returns_904` | 31 | 13 | 13 |
| `hf_receipt_902` | 1,414 | 86 | 1,308 |
| `hf_return_904` | 94 | 17 | 88 |
| `wh_stocktake_901` | 1,217 | 97 | 1,148 |

Observed `Team` field behavior:

| template | selected-team rows | selected teams | unresolved selected teams | rows with `team_managed_teams` link |
| --- | ---: | ---: | ---: | ---: |
| `wh_team_receipt_902` | 84 | 65 | 0 | 84 |
| `wh_team_returns_904` | 31 | 21 | 0 | 31 |

Store/location alignment for AMDD team receipt/return, after resolving
`assignment.org_unit_id` through `public.org_unit.id`:

| template | rows | submission OU = resolved assignment target UID | `assignment.properties_map.wh_org_unit_uid` = assignment target/submission OU | `team.properties_map.wh_org_unit_uid` = submission OU |
| --- | ---: | ---: | ---: | ---: |
| `wh_team_receipt_902` | 84 | 84 | 84 | 84 |
| `wh_team_returns_904` | 31 | 31 | 31 | 31 |

Implication: for AMDD team receipt/return, the planned store-point context is
the resolved assignment target org unit. The observed submission org unit and
the AMDD `wh_org_unit_uid` properties fully corroborate that target in the
current profile. Do not compare raw `assignment.org_unit_id` to org-unit UID
fields; it is an internal FK to `public.org_unit.id`.

AMDD `wh_org_unit_uid` store-point classification:

| template | class | submission rows | store points |
| --- | --- | ---: | ---: |
| `wh_team_receipt_902` | `mu_group_match` | 50 | 10 |
| `wh_team_receipt_902` | `name_suggests_mu_without_group` | 4 | 1 |
| `wh_team_receipt_902` | `admin_level_org_unit` | 20 | 6 |
| `wh_team_receipt_902` | `health_facility_bridge` | 10 | 4 |
| `wh_team_returns_904` | `mu_group_match` | 24 | 7 |
| `wh_team_returns_904` | `name_suggests_mu_without_group` | 1 | 1 |
| `wh_team_returns_904` | `admin_level_org_unit` | 3 | 3 |
| `wh_team_returns_904` | `health_facility_bridge` | 3 | 2 |

Implication: AMDD `wh_org_unit_uid` should be treated as a corroborating
store-point key even when the platform org unit is not a malaria-unit
org-unit-group match. Store-point type/classification remains separate
relationship/profile evidence. Do not reject a store point because it is a
facility-like, admin-like, or temporary building org unit.

Operational note from Hamza: malaria units are rarely used as distribution
points unless their location is optimal as a distribution site store. Therefore,
for campaign custody, do not model "store point" as "malaria unit". Model store
point identity first; classify it separately as MU, health facility,
admin-level/area placeholder, temporary building, or other platform org unit
only when evidence supports that classification.

`public.team_managed_teams` is used beyond AMDD:

| manager activity | managed activity | rows |
| --- | ---: | ---: |
| `ITNs_2024_PHASE_2` | `ITNs_2024_PHASE_2` | 410 |
| `ITNs_2024_PHASE_1` | `ITNs_2024_PHASE_1` | 396 |
| `ITNs_2024_PHASE_3` | `ITNs_2024_PHASE_3` | 270 |
| `ITNSMovement202412Phase2DTS` | `ITNs_2024_PHASE_2` | 182 |
| `ITNDDec2024DTS` | `ITNs_2024_PHASE_1` | 158 |
| `amdd202601` | `amdd202601` | 80 |

This supports treating `team_managed_teams` as a candidate selectable-team or
managed-team source, but not as a universal custody rule until each activity
declares what the link means.

ITN comparison profile:

| activity | active assignments | teams | target org units | form UIDs | active submissions | active events | active tall rows |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `ITNs_2024_PHASE_1` | 7,451 | 198 | 7,390 | 3 | 0 | 0 | 0 |
| `ITNs_2024_PHASE_2` | 7,526 | 205 | 7,473 | 3 | 0 | 0 | 0 |
| `ITNs_2024_PHASE_3` | 5,803 | 338 | 5,481 | 6 | 0 | 0 | 0 |
| `ITNDDec2024DTS` | 39 | 39 | 33 | 3 | 0 | 0 | 0 |
| `ITNSMovement202412Phase2DTS` | 40 | 40 | 32 | 3 | 0 | 0 | 0 |
| `ITNSMovementDec2024FTL` | 396 | 396 | 56 | 0 | 0 | 0 | 0 |
| `DTSITNSDec2024VillageReports` | 5,663 | 39 | 5,657 | 0 | 0 | 0 | 0 |
| `ITNSD202412Phase2DTS` | 6,623 | 40 | 6,621 | 0 | 0 | 0 | 0 |
| `itns_supplementary_raymah_2026` | 71 | 1 | 71 | 1 | 0 | 0 | 0 |

After Hamza synced latest ITN metadata, the current standard Phase 3 activity
`fKKNnWExj5l` exposes these templates:

| template | template UID | fields | Team fields | Repeat fields |
| --- | --- | ---: | ---: | ---: |
| `itns_issue__wh_template` | `A3Ao5Dsxyac` | 8 | 1 | 1 |
| `itns_quantities_review_and_reconciliation` | `pBLU5LcKCVF` | 10 | 1 | 1 |
| `itns_reciept__holder_team_template` | `oHpNiSgUOT4` | 5 | 0 | 1 |
| `itns_distribution__team_template` | `Tcf3Ks9ZRpB` | 24 | 0 | 1 |

ITN Phase 3 assignment/form eligibility:

| template | eligible assignment rows | eligible teams | target org units | target levels | rows with properties maps |
| --- | ---: | ---: | ---: | --- | ---: |
| `itns_issue__wh_template` | 63 | 63 | 41 | 4 | 0 |
| `itns_quantities_review_and_reconciliation` | 63 | 63 | 41 | 4 | 0 |
| `itns_reciept__holder_team_template` | 278 | 273 | 46 | 4, 5 | 0 |
| `itns_distribution__team_template` | 5,442 | 273 | 5,417 | 5 | 0 |

ITN Phase 3 managed-team coverage:

| template | teams can add | teams with managed teams | reachable managed teams |
| --- | ---: | ---: | ---: |
| `itns_issue__wh_template` | 63 | 63 | 270 |
| `itns_quantities_review_and_reconciliation` | 63 | 63 | 270 |
| `itns_reciept__holder_team_template` | 273 | 0 | 0 |
| `itns_distribution__team_template` | 273 | 0 | 0 |

Implication: ITN is in the same broad campaign movement/reference family, but
it is not the same source path as AMDD. ITN Phase 3 does not use populated
assignment/team `properties_map` values. Its planned authority path is
activity + template + assignment/forms + team form permission + resolved
assignment target org unit, with `team_managed_teams` applying to manager-side
issue/review templates. Observed movement values must wait until ITN
submissions/events/tall are synced.

ITN Phase 3 planned-scope pressure test on 2026-07-03:

- `5,846` eligible template-assignment rows across the four scoped templates.
- `5,778` distinct active assignments.
- `336` eligible teams.
- `5,458` resolved target org units.
- `0` active ITN submissions/events/tall rows in this database.
- `0` assignment/team properties-map rows in the scoped eligibility rows.
- Manager-side issue/review lanes reach `270` managed teams.
- Field-side holder receipt/distribution lanes have `273` teams each; teams
  `496`, `497`, `498`, and `499` are eligible field teams but are not reachable
  from any manager-side `team_managed_teams` link.
- Activity-scoped team role grouping supports the role split: `63` `dts*`
  manager-side teams, `269` reachable field-side teams, and `4` non-reachable
  field-side teams.

This pressure test supports the same broad campaign boundary as AMDD, but not a
single forced source path. AMDD can test observed overlay now. ITN can test
planned scope and managed-team structure only until observed ITN projections are
synced.

The four non-reachable field-side teams are an edge/gap signal, not a reason to
change the generic campaign algorithm. Future relationship/projection work
should surface them as warning/exception rows unless the source is patched.

Pivot context remains compatibility/provenance only. In the profile,
`fact_wh_stocktake_hf_901` lagged active public events by 1,706 rows while the
other named pivots matched current public event counts.

## Candidate Source-Authority Questions

| domain question | candidate source | current decision |
| --- | --- | --- |
| Which team-position submitted the movement? | `data_submission.team_uid`, active `events`/`tall_canonical` lineage | observed work only |
| Which store/work point was assigned to the team-position? | `public.assignment.org_unit_id -> public.org_unit.id -> public.org_unit.uid`, after activity/template/form eligibility | candidate planned context source for AMDD and ITN |
| Which store point was recorded on an observed submission? | `data_submission.org_unit_uid`, active submission/projection lineage | observed context; validate against planned assignment target where available |
| Which store point is encoded by AMDD workaround properties? | `team.properties_map.wh_org_unit_uid` and `assignment.properties_map.wh_org_unit_uid` | AMDD corroborating source; not required for ITN |
| Which team-position was selected as counterparty? | `tall_canonical.value_ref_uid` where field semantic type is `Team` | for current AMDD, selected team is the stock-holding team named by the movement; for ITN, available on issue/review metadata but observed values are not synced |
| Which selected teams are allowed/managed by the submitting team? | `public.team_managed_teams` | candidate managed-team relationship; meaning is activity-specific |
| Which movement direction applies? | template declaration, for example team receipt vs team return | candidate relationship role; no stock balance rule yet |
| Which settled stock custody owner should be used? | not decided | deferred downstream/custody policy |

## Current Campaign Pattern

The current campaign pattern is:

```text
campaign activity/template scope
-> form eligibility
-> submitting team-position
-> resolved assignment target store/work context
-> observed submitted store-point context when submissions exist
-> selected Team stock-holder/counterparty when the template has a Team field
-> managed-team relationship evidence
-> observed movement overlay
-> authority-annotated projection, not a ledger
```

Current status:

1. AMDD team receipt/return has an observed domain projection candidate from
   active submissions/events/tall.
2. ITN Phase 3 has a planned-scope metadata pressure test only.
3. Observed ITN movement remains deferred until submissions/events/tall are
   synced.
4. Generic `ref_core` promotion remains deferred until the four ITN field teams
   outside manager-side managed-team links are explained and observed ITN
   movement is profiled when available.

This generic-promotion deferral does not block AMDD-specific work. AMDD may be
continued as its own campaign slice when the next contract declares AMDD-only
accepted inputs, observed extraction boundaries, inventory/closeout rules, and
status semantics without claiming a generic campaign model.

## Current Campaign Implementation

Implemented AMDD projection:

- [../supply/31_build_supply_campaign_team_movement_authority_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/31_build_supply_campaign_team_movement_authority_projection.sql)
- [../supply/32_check_supply_campaign_team_movement_authority_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/32_check_supply_campaign_team_movement_authority_projection.sql)
- `supply_work.supply_campaign_team_movement_authority_projection`

The current object is a `domain_projection_candidate`. It is AMDD-only and uses
one observed Team-reference row per active `wh_team_receipt_902` /
`wh_team_returns_904` submission. It keeps planned assignment target, observed
submission org unit, AMDD property corroboration, selected Team, and
managed-team relation as separate columns.

Implemented ITN planned-scope profile:

- [../supply/33_profile_itn_phase3_campaign_planned_scope.sql](/home/hamza/datarun_analytics/activities/supply/scripts/33_profile_itn_phase3_campaign_planned_scope.sql)
- [../supply/provenance/task19_itn_phase3_campaign_planned_scope_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task19_itn_phase3_campaign_planned_scope_2026-07-03.md)

Do not promote a generic campaign relationship into `ref_core` yet. AMDD plus
ITN now support a candidate campaign relationship shape, but ITN still lacks
observed projection rows in this database. A reusable relationship should be
extracted only after deciding how to represent the four ITN field teams outside
manager-side managed-team links, and after observed ITN movement is profiled
when synced.

This is a generic-promotion gate only. It does not make ITN a prerequisite for
AMDD-specific candidate work, as long as that work remains explicitly AMDD-only
and does not promote AMDD behavior into shared `ref_core` campaign rules.

Reusable promotion should use activity/template/team/org unit UIDs or declared
domain bridges for source selection. Codes and names may remain in projections
as review labels and diagnostic evidence only.

## Movement Value Lane Pressure Test

Read-only profile:
[../supply/34_profile_campaign_movement_value_lanes.sql](/home/hamza/datarun_analytics/activities/supply/scripts/34_profile_campaign_movement_value_lanes.sql).

Task note:
[../supply/provenance/task20_campaign_movement_value_lanes_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task20_campaign_movement_value_lanes_2026-07-03.md).

Related product/unit convention profile:
[../supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md](/home/hamza/datarun_analytics/activities/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md).

Active product/unit bridge:
[SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md).

Implemented AMDD product quantity projection:

- [../supply/40_build_supply_campaign_team_movement_product_quantity_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/40_build_supply_campaign_team_movement_product_quantity_projection.sql)
- [../supply/41_check_supply_campaign_team_movement_product_quantity_projection.sql](/home/hamza/datarun_analytics/activities/supply/scripts/41_check_supply_campaign_team_movement_product_quantity_projection.sql)
- `supply_work.supply_campaign_team_movement_product_quantity_projection`

Current result:

- AMDD team receipt/return has observed detail quantity fields under
  `invoiceDetails.wh_quantity`.
- AMDD category values are not a durable product identity by themselves:
  only `ARTINJ` resolves to `public.option_value.uid`; the other observed
  values are text values with `value_ref_type = 'Option'`.
- ITN Phase 3 metadata has quantity/value lanes, but observed ITN
  submissions/events/tall are not synced in this database.
- Hamza confirmed AMDD campaign and routine categories share product meaning.
  Product/unit interpretation belongs to the product bridge, not this campaign
  authority worksheet.

Implication: keep product/quantity evidence out of the campaign authority
projection. The AMDD quantity projection uses the product-layer bridge;
ledger-like downstream work must still declare inventory and reconciliation
rules separately.

Current reconciliation note: the checked AMDD authority and product quantity
projections read platform source rows directly inside their builds. That was
valid for pressure-testing the campaign boundary, but it is not a durable
reason to create one observed extraction path or table family per activity.
Layer reconciliation should settle observed extraction before inventory/ledger
work.

## Deferred Decisions

- Whether `team_managed_teams` means custody responsibility, selectable
  counterparty, supervision, or only UI permission for each activity.
- Whether AMDD `wh_org_unit_uid` properties are only corroboration or become
  necessary for specific non-aligned campaign activities.
- How HF returns for expired/corrupted stock relate to campaign team returns.
- Whether ITN movement uses the same shape or needs a different authority
  declaration.
- Whether the four ITN field teams outside manager-side managed-team links are
  intentional field-team-as-store edge cases or source-maintenance gaps.

## Questions for Hamza

None blocking for campaign custody.
