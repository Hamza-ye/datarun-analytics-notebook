# LSM Superset Dashboard Work

This directory holds the July 2026 LSM Superset specifications, dataset
definitions and saved-asset registry.

The documents here describe first versions, on the dates they carry. Which dashboards exist today, and how they look,
is known [only in Superset](../../../superset-lab/START_HERE.md#dashboards-superset-owns-them).

Start with:

- [LSM 2026 operational dashboard specification](LSM_2026_OPERATIONAL_DASHBOARD_SPEC.md)
- [LSM 2026 campaign performance dashboard specification](LSM_2026_CAMPAIGN_PERFORMANCE_DASHBOARD_SPEC.md):
  selected three-tab draft management surface over direct datasets 200–202
- [management dashboard design options](LSM_2026_MANAGEMENT_DASHBOARD_DESIGN_OPTIONS.md):
  evaluated paper prototypes and selection evidence
- [MCP work registry](MCP_WORK_REGISTRY.md)
- [direct field-management dataset installer](install_lsm_field_management_datasets.py)
- [target-location map dataset installer](install_lsm_geospatial_datasets.py)
- [unattached target-location map chart creator](create_lsm_geospatial_charts_once.py)
- [target-location map acceptance](../provenance/lsm027_target_location_maps_2026-07-19.md)
- [map refinement replay](refine_lsm_geospatial_maps_once.py)
- [map refinement acceptance](../provenance/lsm028_geospatial_map_refinement_2026-07-19.md)
- [bilingual screening companion creator](create_lsm_geospatial_screening_companions_once.py)
- [bilingual screening companion acceptance](../provenance/lsm029_geospatial_screening_companions_2026-07-20.md)
- [direct dataset metadata validator](validate_lsm_field_management_metadata.py)
- [MCP dataset/query validator](validate_lsm_field_management_datasets.py)
- [scoped dataset metadata automation](apply_lsm_superset_dataset_metadata.py)
- [LSM operational analytics contract](../contracts/LSM_2026_OPERATIONAL_ANALYTICS_CONTRACT.md)
- [local operational metric checkpoint](../provenance/lsm003_operational_metric_build_2026-07-15.md)

Before creating or changing assets, follow the repository
[Superset entry point](../../../superset-lab/START_HERE.md) and
[dataset metadata workflow](../../../superset-lab/DATASET_METADATA_WORKFLOW.md).

Only checked `lsm_work` surfaces and explicitly specified virtual derivations
over those surfaces are valid inputs. Previous campaigns and legacy dashboards
are design evidence only. Exact saved dataset, chart, and dashboard identifiers
belong in the registry, not in the specification or activity README.
