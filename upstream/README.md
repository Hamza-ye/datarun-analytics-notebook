# Upstream Reference Layer Index

This folder defines the upstream and reference-layer working surface for
downstream analytics.

Keep this README stable. It is an index and routing guide, not a progress log.
Use [DECISION_GATE_REGISTER.md](/home/hamza/datarun_analytics/upstream/DECISION_GATE_REGISTER.md)
for active non-blocking decision gates. Use `checkpoints/` for dated snapshots
and parking-point status. Update this file only when the document map or
governance pattern changes.

## Authority Order

Use documents in this order:

1. [PLATFORM_CANONICAL_SOURCE_CONTRACT.md](/home/hamza/datarun_analytics/upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
2. [REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md)
3. [LAYER_SURFACE_RECONCILIATION_2026-07-03.md](/home/hamza/datarun_analytics/upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md)
4. [REF_CORE_MINIMAL_SPINE.md](/home/hamza/datarun_analytics/upstream/REF_CORE_MINIMAL_SPINE.md)
5. [ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md](/home/hamza/datarun_analytics/upstream/ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md) when onboarding or reassessing an activity
6. Domain worksheets and comparison notes in this folder
7. Dated checkpoints in [../../checkpoints/](/home/hamza/datarun_analytics/checkpoints)

When a checkpoint conflicts with a contract, the contract wins unless the
contract is deliberately patched.

## Chronological Document Index

2026-07-01:

- [PLATFORM_CANONICAL_SOURCE_CONTRACT.md](/home/hamza/datarun_analytics/upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md): contract for platform metadata, submission state, `events`, `tall_canonical`, and pivots.
- [REFERENCE_LIST_LAYERING_CONTRACT.md](/home/hamza/datarun_analytics/upstream/REFERENCE_LIST_LAYERING_CONTRACT.md): contract for identities, bridges, relationships, target lists, observed overlays, new activity onboarding, and layer definitions of done.
- [CANONICAL_LISTS_STRATEGY_RESEARCH.md](/home/hamza/datarun_analytics/upstream/CANONICAL_LISTS_STRATEGY_RESEARCH.md): strategy research and external modeling parallels.
- [SUPPLY_CUSTODY_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/upstream/SUPPLY_CUSTODY_SOURCE_AUTHORITY_WORKSHEET.md): routine supply authority slice evidence.

2026-07-02:

- [REF_CORE_MINIMAL_SPINE.md](/home/hamza/datarun_analytics/upstream/REF_CORE_MINIMAL_SPINE.md): current minimal `ref_core` candidate spine.
- [WORK_SCHEMA_DISPOSITION_AUDIT.md](/home/hamza/datarun_analytics/upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md): candidate/removal-bound status for work-schema objects.
- [ICCM_TFC_CHV_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/upstream/ICCM_TFC_CHV_SOURCE_AUTHORITY_WORKSHEET.md): ICCM/TFC/CHV authority slice evidence.
- [HF_REPORTING_COMPLETENESS_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/upstream/HF_REPORTING_COMPLETENESS_SOURCE_AUTHORITY_WORKSHEET.md): HF stocktake reporting denominator slice evidence.
- [REFERENCE_PATTERN_COMPARISON_2026-07-02.md](/home/hamza/datarun_analytics/upstream/REFERENCE_PATTERN_COMPARISON_2026-07-02.md): cross-slice comparison note.
- [CAMPAIGN_CUSTODY_MOVEMENT_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/upstream/CAMPAIGN_CUSTODY_MOVEMENT_SOURCE_AUTHORITY_WORKSHEET.md): campaign custody/team movement boundary probe.

2026-07-03:

- [LAYER_SURFACE_RECONCILIATION_2026-07-03.md](/home/hamza/datarun_analytics/upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md): dated standing record for conformed and parked stress-test-derived surfaces before further inventory/ledger or downstream work.
- [DECISION_GATE_REGISTER.md](/home/hamza/datarun_analytics/upstream/DECISION_GATE_REGISTER.md): non-contract register for provisional decisions that should be triggered by later durable work.

2026-07-09:

- [AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/upstream/AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md): AMDD reference-first problem definition and source-authority worksheet.

2026-07-12:

- Generic activity/template semantic extension:
  `ref_core.activity_template_scope`, `ref_core.activity_semantic_role`, and
  `ref_core.activity_template_semantic_role` promote reusable DataRun
  activity/template mechanics and declared semantic-role rows. AMDD medicine
  distribution is the first declared supply work family using these generic
  surfaces. AMDD inventory, stocktake, product/unit, and accountability
  semantics remain downstream supply contracts.

2026-07-14:

- [ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md](/home/hamza/datarun_analytics/upstream/ACTIVITY_OPERATIONAL_TOPOLOGY_DISCOVERY_PLAYBOOK.md): reusable read-only activity onboarding procedure covering planned eligibility, assignment/team/target topology, occupancy, managed-team selectability, template/reference-field structure, observed participation, candidate semantics, and next-layer ownership.

2026-07-15:

- [LSM_20260124_ACTIVITY_OPERATIONAL_TOPOLOGY_PROFILE_2026-07-15.md](/home/hamza/datarun_analytics/upstream/LSM_20260124_ACTIVITY_OPERATIONAL_TOPOLOGY_PROFILE_2026-07-15.md): Step 0 source/configuration standing for the July 2026 LSM activity, including planned eligibility, supervisor/field-team topology, template structure, training/test observations, and the next observed-extraction boundary.

2026-07-27:

- [DENGUE_OUTBREAK_INVESTIGATION_ALJAWF_JUL_AUG_2026_ACTIVITY_OPERATIONAL_TOPOLOGY_PROFILE_2026-07-27.md](/home/hamza/datarun_analytics/upstream/DENGUE_OUTBREAK_INVESTIGATION_ALJAWF_JUL_AUG_2026_ACTIVITY_OPERATIONAL_TOPOLOGY_PROFILE_2026-07-27.md): post-sync source/reference/repeat-tree profile for the Al Jawf dengue emergency campaign, including the five active templates, declared test observations, supplied target plan, parent-answer propagation, minimal `dengue_work` surface, and remaining owner questions.
- [data_submission_review](/home/hamza/datarun_analytics/upstream/data_submission_review/README.md): reusable source-only, one-sheet review export path for existing submissions; future import work remains in the same folder.

SQL checks and builds:

- `01_check_platform_canonical_contract.sql`
- `02_profile_reference_list_contracts.sql`
- `03_check_work_schema_disposition.sql`
- `04_build_ref_core_minimal_spine.sql`
- `05_check_ref_core_minimal_spine.sql`
- `06_profile_campaign_custody_boundary.sql`
- `07_profile_amdd_campaign_source_authority.sql`
- `08_profile_amdd_reference_candidate_shapes.sql`
- `09_profile_amdd_campaign_pivot_context.sql`
- `10_build_ref_core_activity_template_semantics.sql`
- `11_check_ref_core_activity_template_semantics.sql`
- `12_refresh_ref_core_target_list.sql`: separate manual concurrent refresh
  after settled assignment, team-permission, or form-eligibility changes; not
  part of routine activity observation refreshes.
- `13_build_ref_core_org_unit_geospatial.sql`: reusable organization-unit
  WGS84 point companion from the accepted shared village/location dimension.
- `14_check_ref_core_org_unit_geospatial.sql`: point-grain uniqueness,
  coordinate parity, extent, and geometry acceptance.
- `15_refresh_ref_core_org_unit_geospatial.sql`: separate manual concurrent
  point-reference refresh after a settled shared coordinate-source advance.
- `16_refresh_ref_core_activity_template_semantics.sql`: operational
  concurrent refresh of the generic activity/template scope and declared
  semantic-role family. Use this after settled activity/configuration changes;
  keep script `10` for installation or schema migration only.
- [operations/repair_surfaces.sh](operations/repair_surfaces.sh): rebuilds the relations of `ref_core` and of each
  activity that a sync dropped, from their `operations/surfaces.tsv` lists; `--check` only reports. Its timer is
  installed by `operations/install_repair_surfaces_timer.sh`, on the owner's go.

## Working Boundary

This folder should define source contracts, reference-layer strategy,
source-authority declarations, identity bridges, relationship rules, target-list
rules, and observed-overlay boundaries.

Do not put final downstream marts, dashboards, inventory ledgers, campaign
custody policy, or metric-specific calculation rules here unless they are
needed to clarify the upstream contract boundary.

Product identity, submitted category bridges, unit conventions, and base-unit
multipliers belong with the owning domain until a shared product surface is
accepted. The current supply bridge lives in
[../supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md](/home/hamza/datarun_analytics/activities/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md).

## Update Rule

Patch contracts only when the durable rule changes or an existing detail is
outdated.

Patch worksheets when slice evidence changes.

Patch the decision gate register when a provisional decision must be triggered,
closed, or carried forward.

Add checkpoints for dated status, Git reconciliation, parking-point summaries,
and next-action notes.
