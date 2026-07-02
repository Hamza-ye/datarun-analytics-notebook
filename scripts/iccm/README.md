# ICCM / CHV Work Area

Date started: 2026-06-29

This folder is the working place for ICCM/CHV source understanding, ETL context,
and future canonical-surface work.

This folder contains older pre-upstream-contract work. Treat ICCM notes and
surfaces as evidence and context, not as authority for durable platform source
precedence, role semantics, or reusable reference-layer strategy.

The upstream contracts in [../upstream/](/home/hamza/datarun_analytics/scripts/upstream)
are the current authority for future ICCM and cross-domain work. Future durable
ICCM surfaces should follow the metadata + `public.tall_canonical` +
`public.events` platform source contract unless a documented exception is
approved.

It is intentionally not copied from the surveillance model. The CHV model starts
from the ICCM workflow:

- CHV-submitted work is the canonical grain source.
- Supervision visits are supporting work where the CHV is the target.
- District/monthly TFC reports are supporting summary/reconciliation work.
- Reporting/readiness analytics use an active-current-CHV/month denominator
  surface, with TFC reports kept as support evidence beside direct CHV
  submissions.
- Legacy `iccm` tables are pre-2026 history and enrichment context, not the
  current source of operational identity.

## Start Here

- [SURFACE_GUIDE.md](/home/hamza/datarun_analytics/scripts/iccm/SURFACE_GUIDE.md)
  is the user-facing analytics guide for Superset and other BI tools.
- [LINEAGE_AND_RELATIONAL_MODEL.md](/home/hamza/datarun_analytics/scripts/iccm/LINEAGE_AND_RELATIONAL_MODEL.md)
  documents the current table lineage, grains, relationship cardinality, and
  final-column derivations.
- [dashboards/README.md](/home/hamza/datarun_analytics/scripts/iccm/dashboards/README.md)
  defines the dashboard decision contracts and the first operational Superset
  build order.
- [01_profile_iccm_context.sql](/home/hamza/datarun_analytics/scripts/iccm/01_profile_iccm_context.sql)
  is a read-only profiling script to refresh the key counts and consistency
  checks before implementation work.
- [26_profile_iccm_tfc_chv_reference_slice.sql](/home/hamza/datarun_analytics/scripts/iccm/26_profile_iccm_tfc_chv_reference_slice.sql)
  is the read-only second-slice profile for the upstream reference-list
  strategy: CHV identity, CHV catchment scope, TFC target scope, bridge quality,
  and observed participation.
- [../upstream/ICCM_TFC_CHV_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/scripts/upstream/ICCM_TFC_CHV_SOURCE_AUTHORITY_WORKSHEET.md)
  is the current source-authority worksheet for the ICCM/TFC/CHV second slice.
- [31_profile_iccm_unresolved_tfc_chv_targets.sql](/home/hamza/datarun_analytics/scripts/iccm/31_profile_iccm_unresolved_tfc_chv_targets.sql)
  profiles unresolved TFC target CHV org units before any manual bridge or
  exception decision.
- [32_profile_iccm_chv_admin_district_candidate.sql](/home/hamza/datarun_analytics/scripts/iccm/32_profile_iccm_chv_admin_district_candidate.sql)
  validates legacy/code-prefix CHV admin district as the candidate durable
  authority before a registry build.
- [33_build_iccm_chv_admin_district_input.sql](/home/hamza/datarun_analytics/scripts/iccm/33_build_iccm_chv_admin_district_input.sql)
  builds the generated MVP CHV admin-district input from legacy/code-prefix
  policy without treating assignment or TFC target district as admin truth.
- [35_build_iccm_observed_work_overlay.sql](/home/hamza/datarun_analytics/scripts/iccm/35_build_iccm_observed_work_overlay.sql)
  builds the generated MVP observed-work overlay from active events and
  `tall_canonical`, with direct CHV work joined only through current CHV actor
  identity.

## Historical Source Stance

Older ICCM work used current system entities from `public` and pivoted facts
from `pivot` together:

- `public` is the system-table sync and is fresher.
- `pivot` is manually refreshed and should be assumed stale unless a specific
  refresh was just verified.
- New MVP and durable ICCM work should not use pivots as the observed-work
  source. Use metadata + active `public.events` + `public.tall_canonical` under
  the upstream canonical source contract.
- Pivots may explain old `iccm_work` behavior or historical dashboards, but
  they are not source authority for the second reference-list slice.

That stance is now evidence of prior work, not the default durable extraction
strategy for new surfaces.

## Core Anchor Contracts

The ICCM durable layer integrates current Datarun system state with legacy and
external upstream evidence without flattening them into one implied source.

| anchor | stable contract |
| --- | --- |
| Current Datarun system | `public` is the current running-system state synced by Airbyte. Current cardinality and referential integrity are trusted unless validation shows otherwise. |
| Pivot facts | Historical/manual-refresh evidence for older `iccm_work` behavior and dashboard reconciliation. Do not use as source authority for new MVP or durable observed-work surfaces. |
| CHV | Current platform CHV actor identity is the CHV/team code. The code carries district-prefix evidence and is the high-confidence bridge to legacy monthly CHV rows. A CHV can have many catchments. |
| Catchment | Catchment is the CHV assignment geography. A catchment belongs to a district through org-unit hierarchy. A catchment can have many CHVs; a CHV can have many catchments. |
| HF | HF is a separate CHV administration/service-area context currently inferred through catchment-to-HF bridge evidence until a more explicit list is brought. It is not the same boundary as TFC. |
| TFC | TFC is a district/coordinator responsibility relationship. Current platform evidence comes from eligible assignments, target CHV org units, and team/form permissions; durable responsibility and admin district truth must be declared through the upstream reference-layer contract. |
| Legacy monthly ICCM | `iccm.chv_malaria_data` is CHV/month history. It supports CHV/month continuity by code and is the current candidate durable CHV admin-district authority for legacy-overlap CHVs. It is not event, assignment, catchment, HF, or TFC source-row authority. |
| Population | Population is yearly reference data. Use only at compatible geography/year grain; do not let Superset duplicate yearly denominators across monthly rows. |

Stable rule: facts stay source-faithful. Inferred relationships are allowed,
but they must be named as inferred context and kept outside the base source
fact contract.

## Current Objects

Built ICCM objects in `iccm_work`:

- `iccm_chv_scope_input`
- `iccm_tfc_chv_authority_input`
- `iccm_chv_admin_district_input`
- `iccm_observed_work_overlay`
- `chv_assignment_roster`
- `chv_submitted_work_fact`
- `chv_service_volume_month_fact`
- `chv_stock_pressure_month_fact`
- `chv_reporting_readiness_month_fact`
- `chv_supervision_visit_fact`
- `chv_monthly_tfc_support_fact`
- `chv_hf_catchment_support_slice`
- `chv_admin_context`

Current dashboard work starts from `chv_service_volume_month_fact` for monthly
case/awareness service volume and `chv_stock_pressure_month_fact` for stock pressure and latest known RDT/ACT position. Use `chv_submitted_work_fact` for
source drilldown and new surface design. Use
`chv_reporting_readiness_month_fact` for active-current-CHV denominators,
direct-submission rates, current user linkage, no-reporting-evidence CHVs, and
TFC admin/support evidence beside direct CHV reporting. Use `chv_admin_context`
when a view needs one-row-per-CHV
administration filters for inferred administering HF or TFC/coordinator
context.

Use `chv_hf_catchment_support_slice` only for catchment-HF relationship
attribution after CHV metrics are already at CHV/catchment grain. It can expand
one CHV/catchment row to multiple HF rows if the bridge has multiple serving
HFs.

CHV name display text is available as `chv_app_user_first_names` on submitted
work, monthly service, monthly stock-pressure, reporting/readiness, and
admin-context surfaces. TFC name display text is available as
`tfc_app_user_first_names` on `chv_admin_context` and the
reporting/readiness surface.

## Documentation Surface

Keep root ICCM documents focused on stable context and active build/use:

- `README.md`: stable anchor contracts and current entry points.
- `SURFACE_GUIDE.md`: BI/Superset usage rules and safe joins.
- `LINEAGE_AND_RELATIONAL_MODEL.md`: table lineage, grains, and join contracts.
- numbered SQL scripts: active builds, checks, and focused profiles.

Keep changing investigations, anomaly notes, dated task notes, and exploratory
analysis as provenance. They can explain why a contract was chosen, but they
should not be required as the root context for a new agent run.

Current provenance notes include:

- [task15_observed_work_overlay_2026-07-02.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/task15_observed_work_overlay_2026-07-02.md)
- [task14_chv_admin_district_input_2026-07-02.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/task14_chv_admin_district_input_2026-07-02.md)
- [task13_chv_admin_district_candidate_profile_2026-07-02.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/task13_chv_admin_district_candidate_profile_2026-07-02.md)
- [task12_unresolved_tfc_chv_target_probe_2026-07-02.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/task12_unresolved_tfc_chv_target_probe_2026-07-02.md)
- [task11_iccm_chv_tfc_authority_inputs_2026-07-02.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/task11_iccm_chv_tfc_authority_inputs_2026-07-02.md)
- [task10_tfc_chv_reference_slice_profile_2026-07-02.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/task10_tfc_chv_reference_slice_profile_2026-07-02.md)
- [INCIDENCE_CONTEXT_NOTE.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/INCIDENCE_CONTEXT_NOTE.md)
- [LEGACY_MONTHLY_CONTINUITY_NOTE.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/LEGACY_MONTHLY_CONTINUITY_NOTE.md)
- [CHV_CONTEXT.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/CHV_CONTEXT.md)
- [WORK_STRATEGY_AND_PLAN.md](/home/hamza/datarun_analytics/scripts/iccm/provenance/WORK_STRATEGY_AND_PLAN.md)
- dated task notes and replacement-wave notes under
  [provenance/](/home/hamza/datarun_analytics/scripts/iccm/provenance).
