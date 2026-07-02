# Campaign Custody Movement Source Authority Worksheet

Date: 2026-07-02

Status: boundary/probe worksheet under
[REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).

Read-only profile:
[06_profile_campaign_custody_boundary.sql](/home/hamza/datarun_analytics/scripts/upstream/06_profile_campaign_custody_boundary.sql).

## Goal

Define the smallest campaign/custody movement slice before promoting generic
`ref_core` rules.

This worksheet does not define a stock ledger, balance reconciliation, campaign
closeout, or product-specific campaign policy. It defines where source evidence
belongs and what must stay separate while the slice is tested.

## Smallest Slice To Start

Start with AMDD team receipt/return movement:

```text
activity: amdd202601
templates:
- wh_team_receipt_902
- wh_team_returns_904
```

Why this is the smallest useful slice:

- both templates have an explicit data-template field with semantic type
  `Team`;
- observed `Team` field values resolve to platform teams;
- observed selected teams have `public.team_managed_teams` links from the
  submitting team;
- `team.properties_map` and `assignment.properties_map` carry store-like keys;
- the slice tests temporary team/store responsibility without requiring balance
  math or campaign closeout.

Do not include routine MU/HF receipt, HF stocktake reporting, warehouse
movement, MIDS-specific policy, corrupted/expired HF returns, or stock-transfer
closeout in the first custody slice.

Use ITN activities as a comparison probe for planned scope and managed-team
structure, not as the first observed movement slice, because current public
submissions/events/tall rows have not yet been synced into this database for
the ITN activities found in this profile.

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

The platform source does not by itself decide final custody ownership,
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
- final custody/legal ownership;
- dashboard metrics and marts.

Those outputs may consume accepted reference relationships later, but they must
not define the upstream authority.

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

Store/location alignment for AMDD team receipt/return:

| template | rows | submission OU = assignment OU | `assignment.properties_map.wh_org_unit_uid` = submission OU | `team.properties_map.wh_org_unit_uid` = submission OU |
| --- | ---: | ---: | ---: | ---: |
| `wh_team_receipt_902` | 84 | 0 | 84 | 84 |
| `wh_team_returns_904` | 31 | 0 | 31 | 31 |

Implication: for AMDD team receipt/return, `assignment.org_unit_id` alone is not
the store-location source. The current MVP store-point source is the recorded
submission org unit plus matching `wh_org_unit_uid` in assignment/team
properties.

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

Implication: `wh_org_unit_uid` should be treated as the source store point even
when the platform org unit is not a malaria-unit org-unit-group match. Store
point type/classification remains separate relationship/profile evidence. Do
not reject a store point because it is a facility-like, admin-like, or temporary
building org unit.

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

ITN form references resolve to `public.data_template.uid`, but only
`Tcf3Ks9ZRpB` has a non-null template code
(`LLINS_DISTRIBUTION_FORM`) and only that template currently has
`canonical_element` rows. None of the six ITN form UIDs has a `Team` or
`OrgUnit` field in the current metadata profile.

Implication: ITN can pressure-test assignment scope and `team_managed_teams`
relationships, but it cannot currently pressure-test observed movement values
through active public submissions/events/tall in this database. This is a
source-readiness gap, not proof that ITN has no observed work. If ITN is used as
the second campaign movement pressure test, sync the relevant template metadata
and observed submission/projection sources first.

Pivot context remains compatibility/provenance only. In the profile,
`fact_wh_stocktake_hf_901` lagged active public events by 1,706 rows while the
other named pivots matched current public event counts.

## Candidate Source-Authority Questions

| domain question | candidate source | current decision |
| --- | --- | --- |
| Which team-position submitted the movement? | `data_submission.team_uid`, active `events`/`tall_canonical` lineage | observed work only |
| Which store point did the submitting team operate from? | `data_submission.org_unit_uid` plus matching `team.properties_map.wh_org_unit_uid` and `assignment.properties_map.wh_org_unit_uid` | use as AMDD MVP store-point source |
| Which team-position was selected as counterparty? | `tall_canonical.value_ref_uid` where field semantic type is `Team` | for AMDD MVP, selected team is the stock-holding team named by the movement |
| Which selected teams are allowed/managed by the submitting team? | `public.team_managed_teams` | candidate managed-team relationship; meaning is activity-specific |
| Which movement direction applies? | template declaration, for example team receipt vs team return | candidate relationship role; no stock balance rule yet |
| Which final stock custody owner should be used? | not decided | deferred downstream/custody policy |

## Recommended MVP Pass

Yes, use an MVP similar to the earlier slices, but keep it narrower:

```text
campaign activity/template scope
-> form eligibility
-> submitting team-position
-> submitted store-point context
-> selected Team stock-holder/counterparty
-> managed-team relationship evidence
-> observed movement overlay
-> authority-annotated projection, not a ledger
```

Ordered tasks:

1. Lock AMDD team receipt/return scope from metadata, assignment forms, team
   form permissions, and active submissions.
2. Build a generated evidence input for submitting team, store point,
   assignment properties, team properties, selected team field, and
   `team_managed_teams`.
3. Classify rows as `valid`, `valid_with_warning`, `ambiguous`, or
   `unresolved` for store-point context, store-point type, and selected-team
   relation.
4. Build an observed movement overlay from active `events`/`tall_canonical`
   values for those two templates.
5. Join evidence to observed rows as a domain projection candidate. Do not name
   it ledger, custody fact, closeout, balance, denominator, or mart.
6. Compare the managed-team relationship against ITN assignment scope before
   promoting a generic custody relationship into `ref_core`. Do not require ITN
   observed movement parity unless a current observed source is found.

## Repo Changes Needed

For this pass:

- keep this worksheet;
- keep the read-only profile script;
- do not add durable database objects yet;
- do not patch `REFERENCE_LIST_LAYERING_CONTRACT.md` until the AMDD slice and a
  second campaign slice prove the reusable relationship grain.

Potential next repo changes after review:

- add a narrow AMDD campaign custody evidence build/check pair under
  `scripts/supply/`;
- register any live candidate objects in
  `WORK_SCHEMA_DISPOSITION_AUDIT.md` with explicit surface lanes;
- update `REF_CORE_MINIMAL_SPINE_MVP.md` only if a relationship shape is
  promoted after pressure testing.

## Deferred Decisions

- Whether `team_managed_teams` means custody responsibility, selectable
  counterparty, supervision, or only UI permission for each activity.
- Whether `wh_org_unit_uid` is the durable store-point source for all campaign
  team movement activities or only AMDD.
- How HF returns for expired/corrupted stock relate to campaign team returns.
- Whether ITN movement uses the same shape or needs a different authority
  declaration.
- Whether ITN should wait for public-schema sync, or whether another current
  source should be declared for historical observed movement submissions.

## Questions for Hamza

1. Should ITN template metadata and observed submissions/projections be synced
   into this database before using ITN as the second campaign movement pressure
   test?
