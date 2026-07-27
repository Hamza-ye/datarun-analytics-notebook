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
- [Indoor target-plan loader](scripts/01_load_dengue_target_plan.sql):
  idempotent load of the selected 57-row workbook input.
- [Indoor target-plan check](scripts/02_check_dengue_target_plan.sql):
  compact acceptance check for the loaded plan.
- [Topology profiling SQL](scripts/00_profile_dengue_campaign_operational_topology.sql):
  replayable read-only queries for `postgresql.lab / datarun_meta`.
- [Management presentation concept](suggested%20initial%20bi%20facing%20by%20managment/dashboard_data.html):
  synthetic dashboard-facing layout intent, not source or metric authority.

The contract records the owner-confirmed dynamic nine-day calendar, the
supplied indoor house plan, the still-unavailable outdoor/larval/entomology
plan quantities, one atomic materialized-fact boundary, parent-answer
propagation, and the owner-declared test exclusions. Campaign-time auditing is
outside the initial surface.
