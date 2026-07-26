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
  current source/reference/repeat-tree standing, proposed-BI feasibility,
  owner questions, and the minimal next-layer boundary.
- [Topology profiling SQL](scripts/00_profile_dengue_campaign_operational_topology.sql):
  replayable read-only queries for `postgresql.lab / datarun_meta`.
- [Management presentation concept](suggested%20initial%20bi%20facing%20by%20managment/dashboard_data.html):
  synthetic dashboard-facing layout intent, not source or metric authority.

The current profile records the owner-confirmed dynamic nine-day calendar, the
supplied indoor house plan, the still-unavailable outdoor/larval/entomology
plan quantities, one atomic materialized-fact boundary, parent-answer
propagation, and a separate quality surface. It also records the
owner-declared test submissions and the two plan-scope/cycle decisions that
remain before the implementation plan is fixed.
