# Larval Source Management Analytics

This activity contains downstream analytical work for Larval Source Management
(LSM).

## Authority

Shared DataRun source and reference semantics are governed by
[upstream](../../upstream/README.md), especially the
[platform source contract](../../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
and [reference layering contract](../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md).
Use the [activity topology playbook](../../upstream/ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md)
when reassessing LSM configuration.

## Start Here

- [LSM 2026 operational analytics work sequence](LSM_2026_OPERATIONAL_ANALYTICS_WORK_SEQUENCE.md):
  active sequence from metric investigation and selection through contracts,
  database surfaces, target deployment, Day-1 operation, canonical-version
  conformance, cross-dataset filters, team-occupant presentation, and final
  Superset acceptance.
- [LSM 2026 brief](lsm2026.md): activity-specific operational context and
  reporting roles.
- [Step 0 topology profile](../../upstream/LSM_20260124_ACTIVITY_OPERATIONAL_TOPOLOGY_PROFILE_2026-07-15.md):
  dated source and configuration evidence for the current activity.
- [Topology profiling SQL](scripts/00_profile_lsm_2026_operational_topology.sql):
  reproducible queries supporting the Step 0 profile.
- [Metric selection assessment](provenance/lsm001_metric_selection_assessment_2026-07-15.md):
  dated observed-source and metric-candidate evidence for the bounded Step 1
  selections.
- [Operational analytics contract](contracts/LSM_2026_OPERATIONAL_ANALYTICS_CONTRACT.md)
  and [observed-layer contract](contracts/LSM_OBSERVED_LAYER_CONTRACT.md):
  durable metric, scope, classification, grain, and source-projection rules.
- [Observed-source profile](scripts/01_profile_lsm_2026_observed_source.sql) and
  [metric-candidate profile](scripts/02_profile_lsm_2026_metric_candidates.sql):
  replayable read-only evidence queries supporting the assessment.
- [Observed/readiness build](scripts/03_build_lsm_observed_and_readiness.sql),
  [checks](scripts/04_check_lsm_observed_and_readiness.sql), and
  [local build checkpoint](provenance/lsm002_observed_and_readiness_build_2026-07-15.md):
  checked source-faithful facts and zero-row-safe assignment/form readiness for
  the current activity.
- [Authority build](scripts/05_build_lsm_authority_projections.sql),
  [authority checks](scripts/06_check_lsm_authority_projections.sql),
  [operational metric build](scripts/07_build_lsm_operational_metrics.sql),
  [metric checks](scripts/08_check_lsm_operational_metrics.sql), and
  [local metric checkpoint](provenance/lsm003_operational_metric_build_2026-07-15.md):
  row-conserving responsibility projections plus Day-1-ready progress,
  supervision, larvicide, entomology, and visible quality surfaces.
- [Operational dashboard specification](dashboards/LSM_2026_OPERATIONAL_DASHBOARD_SPEC.md)
  and [Superset asset registry](dashboards/MCP_WORK_REGISTRY.md):
  implementation-ready dataset, metric, chart, layout, filter, zero-state, and
  saved-asset traceability contract for `LSM July 2026 - Daily Operations`.
- Dashboard user guides: [English](dashboards/LSM_2026_DASHBOARD_USER_GUIDE_EN.md)
  and [العربية](dashboards/LSM_2026_DASHBOARD_USER_GUIDE_AR.md): concise
  explanations of the live analytical visuals, filters, columns, units, time,
  quality, and lineage terms for first-time users.
- [First-production check](scripts/09_check_lsm_first_production_sync.sql):
  pending-safe blocking reconciliation for observed production that does not
  require every operational role to have reported.
- [First-production checkpoint](provenance/lsm004_first_production_sync_2026-07-15.md):
  accepted form-specific date boundary and the two official warehouse opening
  rows recognized by the remote first-sync checks.
- [Quality serving refresh checkpoint](provenance/lsm005_quality_serving_refresh_control_2026-07-15.md):
  remote materialized quality acceptance and installed repository-owned
  source-advance refresh control.
- [Initial Superset deferred-layout checkpoint](provenance/lsm006_superset_deferred_layout_2026-07-15.md):
  historical eight-tab staging layout, chart/filter scope preservation, and
  metadata-only target acceptance before the current management composition.
- [Serving-surface runtime checkpoint](provenance/lsm007_serving_surface_runtime_2026-07-15.md):
  browser evidence, exact six-surface materialization, sequential refresh, and
  repeat-runtime acceptance boundary.
- [Daily operations check](scripts/10_check_lsm_daily_operations.sql):
  replayable structural drift, raw operational freshness, scope-change,
  version/field, reference, and visible-quality review without stale/fresh or
  performance thresholds.
- [Serving projection refresh](scripts/11_refresh_lsm_serving_projections.sql):
  the operational door for sequential concurrent refresh of only the finalized
  field-event fact, supervision-event fact, intervention-selection companion,
  and village/workday status. Other existing LSM materializations remain
  outside the active refresh boundary.
- [Four-surface refresh acceptance](provenance/lsm030_four_surface_refresh_acceptance_2026-07-26.md):
  remote object-identity, reference parity, owning-check, and read-only
  Superset evidence for the narrowed operational door.
- [Canonical compatibility profile](scripts/13_profile_lsm_metric_field_compatibility.sql)
  and [filter/team composition profile](scripts/14_profile_lsm_filter_and_team_identity_composition.sql):
  rollback-only evidence for observed template versions, shared dimensions,
  and current team occupancy.
- [Management filter composition](scripts/15_build_lsm_management_filter_composition.sql),
  [composition check](scripts/16_check_lsm_management_filter_composition.sql),
  [campaign progress report](scripts/17_report_lsm_campaign_progress.sql), and
  [remote/Superset checkpoint](provenance/lsm008_management_filter_composition_2026-07-16.md):
  pay-once current team identity plus row-preserving dashboard compositions,
  replayable acceptance, and the compact management readout.
- [Common-dimension filter correction](provenance/lsm009_common_dimension_filter_correction_2026-07-17.md):
  explicit field-team semantics, shared operational workday date, and the
  live-state-preserving Superset native-filter migration.
- [Management dashboard story checkpoint](provenance/lsm010_management_dashboard_story_2026-07-17.md):
  historical checkpoint for the initial field-risk serving additions and
  seven-tab management composition.
- [Management story completion checkpoint](provenance/lsm011_management_story_completion_2026-07-17.md):
  current operational terminology, campaign/team progress, intervention and
  community outputs, 38-chart Superset acceptance, and source-advance refresh
  evidence.
- [Breeding-source size build](scripts/21_build_lsm_breeding_source_size_profile.sql),
  [historical pause checkpoint](provenance/lsm012_breeding_source_size_profile_pause_2026-07-17.md),
  and [completion checkpoint](provenance/lsm013_breeding_source_size_dashboard_2026-07-17.md):
  narrow one-row-per-inspection size-band serving companion, native heatmap,
  and remote/Superset acceptance.
- [Target-level event-fact profile](provenance/lsm014_target_level_event_fact_profile_2026-07-18.md):
  accepted Step 18 evidence and routing for materialized field/supervision
  event facts, complete village/workday status, and target-level drill-through.
- [Field-event-fact build](scripts/22_build_lsm_field_event_fact.sql),
  [acceptance check](scripts/23_check_lsm_field_event_fact.sql), and
  [remote checkpoint](provenance/lsm015_field_event_fact_acceptance_2026-07-18.md):
  pay-once current field root/inspection events with consumed typed-value,
  identity, target, responsibility, geography, and root-context conservation;
  the exact complete long value set remains in `lsm_observed_value`.
- [Village/workday build](scripts/24_build_lsm_village_workday_status.sql),
  [acceptance check](scripts/25_check_lsm_village_workday_status.sql), and
  [remote checkpoint](provenance/lsm016_village_workday_status_acceptance_2026-07-18.md):
  one assignment per configured Workday, complete current eligible zero state,
  repeated-report-aware field status, assignment responsibility, deduplicated
  target reach, times, and manual-refresh integration.
- [Intervention-selection build](scripts/26_build_lsm_field_intervention_selection.sql),
  [acceptance check](scripts/27_check_lsm_field_intervention_selection.sql),
  [field metric-source profile](scripts/28_profile_lsm_field_metric_sources.sql),
  and [remote checkpoint](provenance/lsm017_field_intervention_selection_and_metric_source_audit_2026-07-18.md):
  one production field inspection plus selected intervention choice, with
  metadata-lag-tolerant English/Arabic option resolution, shared dimensions,
  no multiplicable event measures, and a read-only comparison of current field
  dashboard sources.
- [Supervision-event-fact build](scripts/33_build_lsm_supervision_event_fact.sql),
  [acceptance check](scripts/34_check_lsm_supervision_event_fact.sql), and
  [remote/Superset checkpoint](provenance/lsm026_supervision_event_fact_acceptance_2026-07-19.md):
  exact supervision root/reported-team events, submitted management and
  community outputs, supporting-party text, submitting-assignment geography
  context, and virtual Superset dataset `204` without a chart or dashboard
  mutation.
- [Planned-workday field checkpoint](provenance/lsm018_planned_workday_field_context_2026-07-18.md):
  accepted assignment planned-day order/date and size-option ordering on the
  three materialized field owners without changing event grain or Superset.
- [Slim target/workday checkpoint](provenance/lsm019_slim_target_workday_status_2026-07-18.md):
  accepted target denominator, zero state, reporting status, and progress after
  removing duplicated inspection-output, ratio, and product measures.
- [Target/workday management/export checkpoint](provenance/lsm020_target_management_export_surface_2026-07-18.md):
  the current materialization restores only the minimal additive field-event
  rollup needed beside unreported targets; stored ratios and any additional
  composition surface remain excluded.
- [Direct field-management Superset checkpoint](provenance/lsm021_field_management_superset_datasets_2026-07-18.md):
  three physical datasets, complete metadata, curated event/target/selection
  metrics, common dimensions, and bounded Superset query acceptance.
- [Direct field-chart rebase checkpoint](provenance/lsm022_direct_field_chart_rebase_2026-07-18.md):
  exact old-value preservation, direct event/selection chart sources,
  sequential saved-query acceptance, and unchanged live presentation,
  filters, layout, and Raw Data tab.
- [Direct target-progress checkpoint](provenance/lsm023_direct_target_progress_2026-07-18.md):
  single target/workday metric owner, planned/actual and zero-report
  presentation, target drill/export, sequential chart acceptance, and the
  explicit stop boundary for the existing dashboard.
- [Management dashboard design options](dashboards/LSM_2026_MANAGEMENT_DASHBOARD_DESIGN_OPTIONS.md):
  campaign-first, responsibility-first, and operational-evidence paper
  prototypes for the separate management dashboard; the selected combination
  is governed by the
  [Campaign Performance Dashboard Specification](dashboards/LSM_2026_CAMPAIGN_PERFORMANCE_DASHBOARD_SPEC.md).
- [Campaign-performance dashboard checkpoint](provenance/lsm024_campaign_performance_dashboard_2026-07-18.md):
  draft dashboard 197, isolated charts 696–711, exact three-tab/filter
  acceptance, sequential saved-query results, and the user publication
  boundary.
- [Assignment/Workday usage guide](LSM_VILLAGE_WORKDAY_STATUS_USAGE_GUIDE.md)
  and [Step 21 acceptance](provenance/lsm025_field_context_and_assignment_workday_acceptance_2026-07-19.md):
  final field-context, assignment-versus-location, virtual-dataset, metric,
  sequential chart-query, and unattached target/assignment summary acceptance.
- [Operational refresh control](operations/README.md): current manual campaign
  refresh procedure; timer artifacts remain parked pending an explicit later
  operating decision.
- [Superset dataset installer](dashboards/create_lsm_superset_virtual_datasets.py),
  [metadata application](dashboards/apply_lsm_superset_dataset_metadata.py),
  bootstrap-only [dashboard application](dashboards/apply_lsm_superset_dashboard.py),
  bounded [common-filter patch](dashboards/patch_lsm_superset_common_filters.py), and
  [dashboard validation](dashboards/validate_lsm_superset_dashboard.py):
  checked dataset/bootstrap composition, bounded one-time live migrations, and
  acceptance for the operational dashboard; live dataset counts require the
  explicit `LSM_VALIDATE_LIVE_COUNTS=1` opt-in.
