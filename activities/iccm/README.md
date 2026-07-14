# ICCM / CHV Work Area

Date started: 2026-06-29

This folder is the working place for ICCM/CHV source understanding and current
candidate surface work.

This folder contains older pre-upstream-contract work. For the current
reference-layer path, work-schema surfaces have only two dispositions:

- `candidate`: current live work-schema candidate in its assigned lane.
- `removal_bound`: not a candidate and not allowed as input to new work.

There is no standing evidence-only or superseded category. If new ICCM work
still needs a `removal_bound` object, stop and fix the candidate path instead
of carrying the old surface forward.

The upstream contracts in [../upstream/](/home/hamza/datarun_analytics/scripts/upstream)
are the current authority for future ICCM and cross-domain work. Future durable
ICCM surfaces should follow the metadata + `public.tall_canonical` +
`public.events` platform source contract unless a documented exception is
approved.

Current work-schema disposition is tracked in
[../upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md](/home/hamza/datarun_analytics/upstream/WORK_SCHEMA_DISPOSITION_AUDIT.md).

It is intentionally not copied from the surveillance model. The CHV model starts
from the ICCM workflow:

- CHV-submitted work is the source-faithful observed grain source.
- Supervision visits are supporting work where the CHV is the target.
- District/monthly TFC reports are supporting summary/reconciliation work.
- Reporting/completeness or service-volume analytics must declare their
  denominator and observed-work authority. TFC reports are candidate supporting
  inputs only when a current contract names their role beside direct CHV
  submissions.
- Legacy `iccm` tables are pre-2026 history and enrichment context, not the
  current source of operational identity.

## Start Here

- [01_profile_iccm_context.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/01_profile_iccm_context.sql)
  is a read-only profiling script to refresh the key counts and consistency
  checks before implementation work.
- [26_profile_iccm_tfc_chv_reference_slice.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/26_profile_iccm_tfc_chv_reference_slice.sql)
  is the read-only second-slice profile for the upstream reference-list
  strategy: CHV identity, CHV catchment scope, TFC target scope, bridge quality,
  and observed participation. Its old `chv_*` comparison section has been
  replaced with a removal-bound absence gate.
- [../upstream/ICCM_TFC_CHV_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/upstream/ICCM_TFC_CHV_SOURCE_AUTHORITY_WORKSHEET.md)
  is the current source-authority worksheet for the ICCM/TFC/CHV second slice.
- [ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md](/home/hamza/datarun_analytics/activities/iccm/ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md)
  is the active boundary for the resumed ICCM database and dashboard path.
  Read it before rebuilding observed participation, service metrics, or
  Superset datasets.
- [../upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md](/home/hamza/datarun_analytics/upstream/LAYER_SURFACE_RECONCILIATION_2026-07-03.md)
  is the current cross-domain layer and naming reconciliation. It defines how
  stress-test-derived surfaces must either conform to the durable layer
  convention or remain explicitly parked before more supply, ICCM, inventory,
  ledger, or BI work.
- [31_profile_iccm_unresolved_tfc_chv_targets.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/31_profile_iccm_unresolved_tfc_chv_targets.sql)
  profiles unresolved TFC target CHV org units before any manual bridge or
  exception decision.
- [32_profile_iccm_chv_admin_district_candidate.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/32_profile_iccm_chv_admin_district_candidate.sql)
  validates legacy/code-prefix CHV admin district as the candidate durable
  authority before a registry build.
- [33_build_iccm_chv_admin_district_input.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/33_build_iccm_chv_admin_district_input.sql)
  builds the generated CHV admin-district reference candidate from legacy/code-prefix
  policy without treating assignment or TFC target district as admin truth.
- [35_build_iccm_observed_work_overlay.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/35_build_iccm_observed_work_overlay.sql)
  builds the generated observed-work overlay from active events and
  `tall_canonical`. It is checked evidence, but it is transitional because CHV
  scope, TFC authority, and admin district context are still joined into the
  observed overlay.
- [39_build_iccm_observed_participation.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/39_build_iccm_observed_participation.sql)
  builds the split source-faithful observed participation candidate for the
  resumed dashboard/database path. It intentionally carries no joined CHV
  scope, TFC responsibility, admin district, completeness, denominator, or BI
  metric meaning.
- [40_check_iccm_observed_participation.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/40_check_iccm_observed_participation.sql)
  checks the observed participation grain, source coverage, freshness, and
  source-only warning profile.
- [41_build_iccm_observed_participation_context.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/41_build_iccm_observed_participation_context.sql)
  builds the checked context projection over observed participation. It joins
  CHV scope, TFC responsibility, and admin district context while preserving the
  base observed-participation grain and source status.
- [42_check_iccm_observed_participation_context.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/42_check_iccm_observed_participation_context.sql)
  checks context grain preservation, direct CHV context, TFC target context,
  and source-unresolved row preservation.
- [43_profile_iccm_service_metric_fields.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/43_profile_iccm_service_metric_fields.sql)
  profiles broad canonical field usage for the current-path ICCM observed
  context rows before service metric implementation.
- [44_profile_iccm_service_metric_candidate_summary.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/44_profile_iccm_service_metric_candidate_summary.sql)
  summarizes candidate direct CHV awareness, case-register, stock-consumption,
  TFC support, and submitted-date fields for the first service metric decision.
- [45_build_iccm_service_metric_period.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/45_build_iccm_service_metric_period.sql)
  builds the current-path direct CHV service metric period candidate from
  `iccm_observed_participation_context` and `tall_canonical`. It accepts
  awareness and case-register values only, uses `sessiondate`/`visitdate` as
  the service period source, and carries TFC responsibility as context only.
- [46_check_iccm_service_metric_period.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/46_check_iccm_service_metric_period.sql)
  checks source coverage, additive metric totals, warning/unresolved status,
  and TFC join duplication for `iccm_service_metric_period`.
- [47_build_iccm_tfc_monthly_support_metric_period.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/47_build_iccm_tfc_monthly_support_metric_period.sql)
  builds the current-path TFC monthly support metric candidate from
  `iccm_observed_participation_context` and `tall_canonical`. It labels values
  as TFC-reported support/reconciliation metrics and keeps them separate from
  direct CHV service metrics.
- [48_check_iccm_tfc_monthly_support_metric_period.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/48_check_iccm_tfc_monthly_support_metric_period.sql)
  checks source coverage, metric totals, warning/unresolved status, and grain
  invariants for `iccm_tfc_monthly_support_metric_period`.
- [49_build_iccm_chv_tfc_monthly_service_comparison.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/49_build_iccm_chv_tfc_monthly_service_comparison.sql)
  builds the current-path CHV/month source-comparison candidate from
  `iccm_service_metric_period` and
  `iccm_tfc_monthly_support_metric_period`. It preserves direct CHV and
  TFC-reported values side by side and exposes source presence and deltas for
  QA/reconciliation.
- [50_check_iccm_chv_tfc_monthly_service_comparison.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/50_check_iccm_chv_tfc_monthly_service_comparison.sql)
  checks comparison grain, source-total preservation, source-presence statuses,
  and period/key exclusions for `iccm_chv_tfc_monthly_service_comparison`.
- [51_build_iccm_scope_quality_summary.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/51_build_iccm_scope_quality_summary.sql)
  builds the current-path CHV/month reporting visibility candidate from
  current CHV scope, TFC target responsibility, admin-district context, and the
  checked CHV/TFC monthly comparison surface. It exposes no-source rows and
  missing TFC responsibility without claiming final completeness/readiness.
- [52_check_iccm_scope_quality_summary.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/52_check_iccm_scope_quality_summary.sql)
  checks generated shape, source-total preservation, missing-TFC flags, and
  status invariants for `iccm_scope_quality_summary`.
- [37_check_iccm_legacy_removal_dependencies.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/37_check_iccm_legacy_removal_dependencies.sql)
  checks whether removal-bound ICCM `chv_*` objects have PostgreSQL
  dependencies.
- [38_drop_iccm_removal_bound_objects.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/38_drop_iccm_removal_bound_objects.sql)
  drops removal-bound ICCM `chv_*` objects without `CASCADE`.

Archived pre-upstream-contract scripts and dashboard notes live under
[archive/2026-07-02_pre_upstream_contract_work/](/home/hamza/datarun_analytics/activities/iccm/archive/2026-07-02_pre_upstream_contract_work).
They are historical context only and must not be used as active build, BI, or
source-authority instructions.

## Active First-Layer Naming

This is naming hygiene for the current candidate path, not a durable endpoint:

- `*_scope_input`: generated planned-scope or identity candidate.
- `*_authority_input`: generated target/responsibility relationship candidate.
- `*_admin_district_input`: generated admin-identity candidate.
- `*_observed_participation`: generated source-faithful observed participation
  candidate without joined reference context.
- `*_observed_participation_context`: generated context projection over
  observed participation. It is not the base observed surface.
- `*_service_metric_period`: generated service metric candidate over checked
  observed context at a declared service period grain. It must name accepted
  source value fields and excluded concerns.
- `*_tfc_monthly_support_metric_period`: generated TFC monthly
  support/reconciliation metric candidate. It must not be treated as direct CHV
  service truth.
- `*_chv_tfc_monthly_service_comparison`: generated source-comparison
  candidate between direct CHV monthly service rollups and TFC-reported monthly
  support values. It must not be treated as a single source of truth,
  completeness/readiness, stock ledger/custody, or BI mart.
- `*_scope_quality_summary`: generated reporting visibility and QA candidate
  over current scope, TFC responsibility, and observed source presence. It may
  generate no-source rows, but it must not be treated as final
  completeness/readiness or an official due calendar.
- `*_observed_work_overlay`: generated observed submitted-work overlay.
- `*_removal_dependencies` and `drop_*_removal_bound_objects`: cleanup gates.

Do not name current reference-layer candidates as final facts, marts,
readiness/completeness products, stock ledgers, or BI datasets until a
downstream contract accepts that grain and purpose.

Current reconciliation note:

- `iccm_observed_work_overlay` is checked and useful, but it joins CHV scope,
  TFC authority, and CHV admin-district candidates into the observed overlay.
  Treat those columns as transitional reference/context, not as proof that
  observed extraction owns scope, responsibility, or admin truth.
- `*_scope_input`, `*_authority_input`, and `*_admin_district_input` are
  generated reference candidates. If promoted, they should collapse into
  reviewed reference relationships/bridges rather than becoming one table
  family per activity.
- A future durable ICCM observed surface should not keep `_observed_overlay`
  semantics if it carries reference context. It should split observed
  participation from reference/authority projection, or stay parked.
- `iccm_service_metric_period` is the current direct CHV service metric period
  candidate for awareness and case-register only. It is built through the
  current observed/context path, not through archived `chv_*` tables, pivots,
  or old dashboard surfaces.
- `iccm_tfc_monthly_support_metric_period` is the current TFC-reported monthly
  support metric candidate for reconciliation/QA. It is visible for monitoring
  and comparison work, but it must stay labelled separately from direct CHV
  service values.
- `iccm_chv_tfc_monthly_service_comparison` is the current CHV/month
  source-comparison candidate between the direct CHV service surface and the
  TFC monthly support surface. It preserves both source roles and source
  presence states; it is not reporting completeness/readiness and does not
  generate rows for CHVs with neither source.
- `iccm_scope_quality_summary` is the current CHV/month reporting visibility
  candidate. It crosses current CHV scope, TFC target responsibility, and
  observed-source keys with observed months from the comparison surface so
  management can filter no-source rows and missing TFC responsibility by
  district/TFC. It is not final completeness/readiness.

## Historical Source Stance

Older ICCM work used current system entities from `public` and pivoted outputs
from `pivot` together:

- `public` is the system-table sync and is fresher.
- `pivot` is manually refreshed and should be assumed stale unless a specific
  refresh was just verified.
- New candidate and durable ICCM work should not use pivots as the observed-work
  source. Use metadata + active `public.events` + `public.tall_canonical` under
  the upstream canonical source contract.
- Pivots are not source authority for the second reference-list slice and are
  removal-bound for the new durable path unless a specific future contract
  declares them as candidate inputs.

## Core Anchor Contracts

The ICCM durable layer integrates current Datarun system state with legacy and
external upstream candidate inputs without flattening them into one implied
source.

| anchor | stable contract |
| --- | --- |
| Current Datarun system | `public` is the current running-system state synced by Airbyte. Current cardinality and referential integrity are trusted unless validation shows otherwise. |
| Pivot facts | Manual-refresh outputs. Do not use as source authority for new candidate or durable observed-work surfaces unless explicitly reselected as candidate inputs. |
| CHV | Current platform CHV actor identity is the CHV/team code. The code carries district-prefix context and is the high-confidence bridge to legacy monthly CHV rows. A CHV can have many catchments. |
| Catchment | Catchment is the CHV assignment geography. A catchment belongs to a district through org-unit hierarchy. A catchment can have many CHVs; a CHV can have many catchments. |
| HF | HF is a separate CHV administration/service-area context currently inferred through catchment-to-HF bridge evidence until a more explicit list is brought. It is not the same boundary as TFC. |
| TFC | TFC is a district/coordinator responsibility relationship. Current platform candidate inputs are eligible assignments, target CHV org units, and team/form permissions; durable responsibility and admin district truth must be declared through the upstream reference-layer contract. |
| Legacy monthly ICCM | `iccm.chv_malaria_data` is CHV/month history. It supports CHV/month continuity by code and is the current candidate durable CHV admin-district authority for legacy-overlap CHVs. It is not event, assignment, catchment, HF, or TFC source-row authority. |
| Population | Population is yearly reference data. Use only at compatible geography/year grain; do not let Superset duplicate yearly denominators across monthly rows. |

Stable rule: observed rows stay source-faithful. Inferred relationships are
allowed, but they must be named as inferred context and kept outside the base
observed-row contract.

## Current Objects

Current candidate ICCM objects in `iccm_work`:

- `iccm_chv_scope_input`
- `iccm_tfc_chv_authority_input`
- `iccm_chv_admin_district_input`
- `iccm_observed_participation`
- `iccm_observed_participation_context`
- `iccm_service_metric_period`
- `iccm_tfc_monthly_support_metric_period`
- `iccm_chv_tfc_monthly_service_comparison`
- `iccm_scope_quality_summary`
- `iccm_observed_work_overlay`

Removal-bound and dropped from `datarun_meta`:

- `chv_assignment_roster`
- `chv_submitted_work_fact`
- `chv_service_volume_month_fact`
- `chv_stock_pressure_month_fact`
- `chv_reporting_readiness_month_fact`
- `chv_supervision_visit_fact`
- `chv_monthly_tfc_support_fact`
- `chv_hf_catchment_support_slice`
- `chv_admin_context`

Do not use removal-bound ICCM objects for new reference-layer work. If a
dashboard still depends on one, treat that dependency as a migration gap, not a
reason to promote the old surface.

## Documentation Surface

Keep root ICCM documents focused on stable context and active build/use:

- `README.md`: stable anchor contracts and current entry points.
- `ICCM_DASHBOARD_DATABASE_SURFACE_CONTRACT.md`: active dashboard/database
  boundary for the resumed ICCM current-path work.
- numbered SQL scripts: active candidate builds, checks, focused profiles, and
  cleanup gates.

Changing investigations, anomaly notes, dated task notes, and exploratory
analysis are not source surfaces for new work. If a candidate contract depends
on one, promote the needed rule into the root contract or mark the candidate as
failed.

Current provenance notes include:

- [task16_iccm_removal_bound_cleanup_2026-07-02.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task16_iccm_removal_bound_cleanup_2026-07-02.md)
- [task15_observed_work_overlay_2026-07-02.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task15_observed_work_overlay_2026-07-02.md)
- [task14_chv_admin_district_input_2026-07-02.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task14_chv_admin_district_input_2026-07-02.md)
- [task13_chv_admin_district_candidate_profile_2026-07-02.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task13_chv_admin_district_candidate_profile_2026-07-02.md)
- [task12_unresolved_tfc_chv_target_probe_2026-07-02.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task12_unresolved_tfc_chv_target_probe_2026-07-02.md)
- [task11_iccm_chv_tfc_authority_inputs_2026-07-02.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task11_iccm_chv_tfc_authority_inputs_2026-07-02.md)
- [task10_tfc_chv_reference_slice_profile_2026-07-02.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task10_tfc_chv_reference_slice_profile_2026-07-02.md)
- [INCIDENCE_CONTEXT_NOTE.md](/home/hamza/datarun_analytics/activities/iccm/provenance/INCIDENCE_CONTEXT_NOTE.md)
- [LEGACY_MONTHLY_CONTINUITY_NOTE.md](/home/hamza/datarun_analytics/activities/iccm/provenance/LEGACY_MONTHLY_CONTINUITY_NOTE.md)
- [CHV_CONTEXT.md](/home/hamza/datarun_analytics/activities/iccm/provenance/CHV_CONTEXT.md)
- [WORK_STRATEGY_AND_PLAN.md](/home/hamza/datarun_analytics/activities/iccm/provenance/WORK_STRATEGY_AND_PLAN.md)
- [task22_chv_tfc_monthly_service_comparison_2026-07-06.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task22_chv_tfc_monthly_service_comparison_2026-07-06.md)
- [task23_scope_quality_summary_2026-07-06.md](/home/hamza/datarun_analytics/activities/iccm/provenance/task23_scope_quality_summary_2026-07-06.md)
- dated task notes and replacement-wave notes under
  [provenance/](/home/hamza/datarun_analytics/activities/iccm/provenance).
