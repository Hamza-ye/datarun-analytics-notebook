# Superset MCP User And Agent Playbook

Date: 2026-06-29

This playbook describes what a local agent can do through the current Superset
MCP connection and what still needs a different path.

## Bottom Line

Agents on this workstation can use Superset MCP now through:

```text
http://127.0.0.1:5008/mcp
```

Current auth is dev mode:

```text
MCP_AUTH_ENABLED=false
MCP_DEV_USERNAME=admin
MCP_RBAC_ENABLED=true
```

That means MCP operations run as Superset `admin`.

## How Agents Should Start

1. Check `superset-lab/MCP_ENABLEMENT_STATUS.md`.
2. Verify `http://127.0.0.1:5008/mcp` health.
3. Use `tools/list`; expect only the compact front door.
4. Use `search_tools` to find task-specific tools.
5. Use `call_tool` to invoke discovered tools.
6. Prefer preview-first chart workflows before saving anything.

The server uses Superset's official tool-search mode, so the full tool catalog
is not advertised up front.

## Current Live Tool Catalog

Core and discovery:

- `health_check`: verify the MCP service is running
- `get_instance_info`: get Superset instance counts and high-level stats
- `get_schema`: inspect valid fields and filters for Superset API models
- `list_databases`: list database connections visible to the MCP user
- `get_database_info`: get database backend/capability metadata
- `list_datasets`: list datasets with filtering, search, sorting, and pagination
- `get_dataset_info`: get dataset columns, metrics, and schema metadata

Charts:

- `list_charts`: list saved charts with metadata and URLs
- `get_chart_info`: get chart metadata and configuration
- `get_chart_data`: retrieve data behind a chart as JSON, CSV, or Excel
- `get_chart_preview`: get chart preview output or URL
- `get_chart_type_schema`: get chart config schema and examples for a chart type
- `generate_explore_link`: create an Explore URL for interactive visualization
- `generate_chart`: create a chart preview, optionally save it permanently
- `update_chart_preview`: modify a cached chart preview without saving
- `update_chart`: update an existing chart, with preview-first behavior by default

Dashboards:

- `list_dashboards`: list dashboards with metadata and URLs
- `get_dashboard_info`: inspect dashboard metadata, charts, layout, and filter state
- `generate_dashboard`: create a new dashboard from saved chart IDs
- `add_chart_to_existing_dashboard`: add a saved chart to an existing dashboard

SQL and virtual datasets:

- `execute_sql`: run SQL through Superset SQL Lab permissions
- `open_sql_lab_with_context`: generate a SQL Lab URL with a prefilled query
- `save_sql_query`: save a query into SQL Lab saved queries
- `create_virtual_dataset`: save a SQL query as a chartable virtual dataset

## Good Requests To Give An Agent

Discovery:

- "List available databases and identify the one used for ICCM analytics."
- "Find datasets related to ICCM, malaria, stock, or facilities."
- "Show columns and metrics for dataset ID N."
- "List existing dashboards related to ICCM before creating anything new."

SQL:

- "Open SQL Lab with this query prefilled; do not execute it yet."
- "Run this SELECT query with a limit of 100 and summarize the result shape."
- "Save this vetted SQL as a saved query called `ICCM weekly stock summary`."

Virtual datasets:

- "Create a virtual dataset from this SELECT after checking the database ID."
- "Use the returned dataset ID to preview charts, but do not save charts yet."

Charts:

- "Generate a preview line chart for weekly stockout rate by governorate."
- "Use `get_chart_type_schema` before creating the chart."
- "Return the Explore URL so I can review it before saving."
- "Save this preview as a chart only after I approve the URL."
- "Update chart ID N, but preview the change first."

Dashboards:

- "Create a new dashboard from chart IDs 10, 11, and 12."
- "Add chart ID 15 to dashboard ID 4."
- "Inspect dashboard ID 4 and summarize its charts and layout."

## What Agents Can Do Well

- Inventory Superset assets: databases, datasets, charts, dashboards.
- Inspect metadata: columns, metrics, chart configs, dashboard layouts.
- Run analysis queries where Superset SQL Lab permissions allow it.
- Create virtual datasets from reviewed SQL.
- Build chart previews and return Explore links.
- Save charts after review.
- Update existing charts with preview-first behavior.
- Create dashboards from existing saved chart IDs.
- Add charts to existing dashboards.
- Pull chart data for validation and comparison.

## What Agents Should Not Assume The current official tool Can Do

The current official tool surface does not expose direct tools for:

- Creating or editing database connections.
- Managing users, roles, permissions, or Superset security.
- Deleting charts, dashboards, datasets, or saved queries.
- Creating physical database tables or migrations.
- Running ETL jobs outside Superset.
- Creating full dashboard-native filter configurations as a first-class operation.
- Pixel-perfect dashboard layout editing beyond the exposed dashboard tools.
- Managing the Proxmox Nginx or Let's Encrypt configuration.
- Supplying OpenAI API keys to Superset. Superset MCP itself does not need an OpenAI key.

For those tasks, use the Superset UI, Superset REST API, database migrations, or Kubernetes/host operations outside MCP, or user provided method.

## Risk Rules

- Treat `execute_sql` as potentially impactful. Prefer `SELECT` queries unless
  the user explicitly approves DDL or DML and the target database allows it.
- Prefer preview-first chart creation. `generate_chart` does not save by default.
- Do not save or update dashboards/charts without naming what will change.
- Keep result sets small with limits, filters, and pagination.
- Keep this workflow on the local tunnel while dev auth maps all requests to
  `admin`.
- document what has been done so it can be reverted, if needed through the sessions.

## Durable MCP Work Marking

Saved Superset assets created or changed through MCP must be easy to find later.
Do not rely on old dashboards, charts, or ad hoc assets as the source of truth
for new work unless the user explicitly asks for migration. For ICCM/CHV work,
the source of truth is the repository documentation under `scripts/iccm/`.

Use a work package key for every saved asset. For the current ICCM/CHV dashboard
package, use:

```text
ICCM_CHV_2026
```

Apply this marking pattern:

- Put a searchable title prefix on saved dashboards, charts, and virtual
  datasets:
  - dashboards: `ICCM CHV | 01 Executive Overview`
  - charts: `ICCM CHV | Executive | KPI - Tested Cases`
  - virtual datasets: `ICCM CHV | Completeness Monthly Summary`
- Use stable slugs for dashboards when the tool supports slugs:
  - `iccm-chv-executive-overview-v1`
  - `iccm-chv-reporting-completeness-v1`
  - `iccm-chv-service-delivery-v1`
  - `iccm-chv-stock-support-data-quality-v1`
- Add an MCP work stamp to the asset description, certification details, or SQL
  comment where the tool exposes a writable field:

```text
MCP_WORK_PACKAGE: ICCM_CHV_2026
SOURCE_REPO: /home/hamza/datarun_analytics
SOURCE_DOCS: scripts/iccm/SURFACE_GUIDE.md; scripts/iccm/dashboards/
SOURCE_TABLES: iccm_work.<table_or_view>
STATUS: draft|review|approved|published|deprecated
CREATED_OR_UPDATED_BY: Superset MCP
CREATED_OR_UPDATED_DATE: YYYY-MM-DD
```

For virtual datasets, put the same stamp in a leading SQL block comment before
the `SELECT`.

For ICCM/CHV assets, also update:

```text
scripts/iccm/dashboards/MCP_WORK_REGISTRY.md
```

Record each saved asset with asset type, Superset ID/UUID if returned, title,
source table or SQL dataset, source proposal document, status, and created or
updated date. Preview-only charts do not need registry entries. Once a preview
is approved and saved, stamp it and register it.

Use status consistently:

- `draft`: saved for construction and internal iteration.
- `review`: ready for user/program review, not yet final.
- `approved`: content and metrics approved, but not necessarily published.
- `published`: intended for routine use.
- `deprecated`: retained only for traceability or rollback.

## Minimal Client Config

Local agents that support URL MCP servers can use:

```json
{
  "mcpServers": {
    "superset": {
      "type": "url",
      "url": "http://127.0.0.1:5008/mcp"
    }
  }
}
```

## Official References

- Superset latest release checked: https://github.com/apache/superset/releases/tag/6.1.0
- MCP deployment and auth docs: https://github.com/apache/superset/blob/master/docs/admin_docs/configuration/mcp-server.mdx
- Superset 6.1.0 AI user docs: https://github.com/apache/superset/blob/master/docs/user_docs_versioned_docs/version-6.1.0/using-superset/using-ai-with-superset.mdx
