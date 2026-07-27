# Dengue Campaign BI

This folder owns the Superset-facing specification, query contracts, and saved
asset registry for the Al Jawf dengue campaign.

- [Management dashboard specification](DENGUE_MANAGEMENT_DASHBOARD_SPEC.md)
- [Atomic event dataset SQL](dengue_campaign_event.sql)
- [Indoor target-cycle dataset SQL](dengue_indoor_target_cycle.sql)
- [Assignment-backed filter-domain SQL](dengue_campaign_filter_scope.sql)
- [Dataset metadata installer](apply_dengue_superset_dataset_metadata.py)
- [Dataset metadata validator](validate_dengue_superset_dataset_metadata.py)
- [One-time dashboard creator](create_dengue_management_dashboard_once.py)
- [Chart query-context installer](apply_dengue_chart_query_context.py)
- [Initial dashboard snapshot validator](validate_dengue_management_dashboard.py)
- [Filter and team-user surface validator](validate_dengue_filter_and_user_surface.py)
- [Saved Superset asset registry](MCP_WORK_REGISTRY.md)

The database grain and metric boundary are owned by the parent
[operational analytics contract](../DENGUE_OPERATIONAL_ANALYTICS_CONTRACT.md).
The management HTML remains presentation intent, not metric authority.

The dashboard build scripts are installation tools, not campaign refresh
steps. Daily operation uses only the parent activity's single analytics
refresh door; Superset reads the refreshed relations without rebuilding its
datasets or charts.

Dashboard `202` is user-managed after its initial creation. Automation must
not replay its layout, chart configuration, CSS, titles, or filter scopes.
Later automated work should create unattached charts or apply only a
specifically requested, fingerprint-checked patch. A chart may also be left
unattached for the user to configure or place manually.

Dashboard `202` is intentionally unpublished. There is no tracked publication
script; publication is a separate management/user decision.
