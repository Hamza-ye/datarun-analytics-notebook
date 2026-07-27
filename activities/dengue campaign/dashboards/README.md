# Dengue Campaign BI

This folder owns the Superset-facing specification, query contracts, and saved
asset registry for the Al Jawf dengue campaign.

- [Management dashboard specification](DENGUE_MANAGEMENT_DASHBOARD_SPEC.md)
- [Atomic event dataset SQL](dengue_campaign_event.sql)
- [Indoor target-cycle dataset SQL](dengue_indoor_target_cycle.sql)
- [Dataset metadata installer](apply_dengue_superset_dataset_metadata.py)
- [Dataset metadata validator](validate_dengue_superset_dataset_metadata.py)
- [Saved Superset asset registry](MCP_WORK_REGISTRY.md)

The database grain and metric boundary are owned by the parent
[operational analytics contract](../DENGUE_OPERATIONAL_ANALYTICS_CONTRACT.md).
The management HTML remains presentation intent, not metric authority.
