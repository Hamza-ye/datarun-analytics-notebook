# Al Jawf Dengue Emergency Campaign Analytics

This activity folder owns the July/August 2026 Al Jawf dengue campaign
analytics.

## Authority

Shared DataRun source and reference semantics are governed by
[upstream](../../upstream/README.md), especially the
[platform source contract](../../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md),
[reference layering contract](../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md),
and
[activity topology playbook](../../upstream/ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md).

## Start Here

- [Activity note](dengue-campaign-activity.md): supplied activity and project
  identifiers.
- [Current topology profile](../../upstream/DENGUE_OUTBREAK_INVESTIGATION_ALJAWF_JUL_AUG_2026_ACTIVITY_OPERATIONAL_TOPOLOGY_PROFILE_2026-07-27.md):
  dated source/reference/repeat-tree standing and planning evidence.
- [Operational analytics contract](DENGUE_OPERATIONAL_ANALYTICS_CONTRACT.md):
  accepted grains, selectors, planning boundary, source-to-BI model, and
  implementation sequence.
- [Target-plan loader](scripts/01_load_dengue_target_plan.sql):
  idempotent load of the selected 57-row population/indoor-house input.
- [Target-plan check](scripts/02_check_dengue_target_plan.sql):
  compact acceptance check for the loaded plan.
- [Atomic event-fact build](scripts/03_build_dengue_event_fact.sql):
  one-time installation or deliberate schema migration.
- [Atomic event-fact check](scripts/04_check_dengue_event_fact.sql):
  compact source/event/root-propagation acceptance checks.
- [Operational observation refresh](scripts/refresh_dengue_operational_analytics.sh):
  the frequent executable command for new or changed submissions/events.
- [Manual scope/reference refresh](scripts/refresh_dengue_campaign_scope_and_references.sh):
  the separate command for settled campaign configuration, coordinate, or
  target-plan changes.
- [Declared-test projection validation](scripts/06_validate_declared_test_projection.sql):
  optional one-time validation against the six current test submissions; not
  part of routine refresh.
- [Topology profiling SQL](scripts/00_profile_dengue_campaign_operational_topology.sql):
  replayable read-only queries for `postgresql.lab / datarun_meta`.
- [Campaign target-scope profiling SQL](scripts/07_profile_dengue_campaign_target_scope.sql):
  current assignment, population-plan, and coordinate reconciliation.
- [Management presentation concept](suggested%20initial%20bi%20facing%20by%20managment/dashboard_data.html):
  synthetic dashboard-facing layout intent, not source or metric authority.
- [Superset BI work](dashboards/README.md): management-dashboard specification,
  virtual-dataset SQL, and saved-asset registry.

The contract records the owner-confirmed dynamic nine-day calendar, the shared
campaign population target, the indoor-only house plan, the still-unavailable
outdoor/larval/entomology plan quantities, one atomic materialized-fact
boundary, parent-answer propagation, and the owner-declared test exclusions.
Campaign-time auditing is outside the initial surface.

## Refresh

If the event fact is missing after a sync recreated a source table, the refresh cannot restore it: run the shared
[repair_surfaces.sh](../../upstream/operations/repair_surfaces.sh), which reads
[operations/surfaces.tsv](operations/surfaces.tsv).

After a source sync, the frequent campaign-time command is:

```bash
./activities/dengue\ campaign/scripts/refresh_dengue_operational_analytics.sh
```

It refreshes only the atomic event fact and its acceptance checks. Assignment,
team, target, permission, and user surfaces are regular views over the synced
source and do not need a materialized refresh.

After settled assignment/form eligibility, template metadata, coordinate, or
tracked target-plan changes, run the separate manual door:

```bash
./activities/dengue\ campaign/scripts/refresh_dengue_campaign_scope_and_references.sh
```

The manual door refreshes the activity/template semantics, organization-unit
points, and tracked plan, then invokes the observation refresh so copied
reference values reach the fact. Both commands default to
`nmcp@postgresql.lab / datarun_meta`, preserve live relation identities, and
stop on the first failed acceptance check. Neither command initiates a source
sync.
