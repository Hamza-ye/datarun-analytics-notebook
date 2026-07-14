# Superset MCP Durable Patterns

This note records stable workflow findings from ICCM Superset MCP work. Keep it
focused on repeatable mechanics and avoid asset IDs, preview URLs, row counts,
or other values that become stale.

## General Flow

- Use repository ICCM briefs and `iccm_work` surfaces as the source of
  truth. Do not infer target design from legacy Superset assets unless the user
  asks for migration.
- Use preview-first chart creation. Preview-only charts do not need registry
  entries; saved datasets, charts, and dashboards do.
- Before creating a virtual dataset, search/list existing datasets by name to
  avoid duplicate Superset assets.
- After creating a dataset, use dataset metadata to verify the main time column
  and column types before building charts from it.

## Virtual Dataset Pattern

- Prefer one reusable virtual dataset per dashboard slice or decision surface,
  not one dataset per chart.
- Use virtual datasets for Superset-specific shaping, labels, ratios, and
  dashboard rollups when the logic is not a durable fact source.
- Precompute ratio/rate columns in the virtual dataset when chart tooling would
  otherwise require complex ad hoc metric expressions.
- If the same virtual SQL becomes a shared requirement across dashboards, consider
  proposing a durable `iccm_work` table or view instead.
- Name ICCM Superset datasets with the `iccm_...` prefix.
- `create_virtual_dataset` accepts `database_id`, `dataset_name`, and `sql` in
  the request object. The Wave 6 ICCM monthly datasets were created as simple
  direct selects from the durable `iccm_work` tables.

## Time Column Pattern

- Do not rely on Superset auto-selected time columns for ICCM virtual datasets.
  Verify the dataset metadata after creation.
- For observed service dashboards, use `period_start_date` from
  `chv_service_volume_month_fact` or `chv_stock_pressure_month_fact`.
- For submitted-work drilldowns and support visit facts, use the form-derived
  business date fields exposed by the `iccm_work` surface.
- Entry, event, and server timestamps are lineage, latency, and QA fields
  unless a dashboard brief explicitly asks for those operational timings.

## MCP Tool Pattern

- The compact MCP front door exposes `search_tools` and `call_tool`.
- Call `search_tools` directly; it is a synthetic search tool and should not be
  proxied through `call_tool`.
- Discovered tools can be called directly through MCP `tools/call` using the
  discovered tool name. For the current Superset server, dataset tools use an
  `arguments.request` object.
- Some discovered tools take arguments directly, while others use a `request`
  object. Use the tool's parameter hint or validation response instead of
  guessing.
- When manually calling the HTTP MCP endpoint, include both:
  - `Content-Type: application/json`
  - `Accept: application/json, text/event-stream`
- `list_databases`, `list_datasets`, and `get_dataset_info` currently use
  one-based pages where paging applies.
- `get_dataset_info` takes `identifier`, not `dataset_id`.

## Chart Config Pattern

- Before using `generate_chart` or `update_chart`, call
  `get_chart_type_schema` for the chart type and follow that schema exactly.
- Keep only schema-declared chart fields inside `config`. Do not put ad hoc
  fields such as chart title or save flags inside `config` unless the schema
  for that chart type includes them.
- Use structured filters from the chart schema:
  `{"column": "...", "op": "=", "value": "..."}`.
- Do not use legacy or guessed filter shapes such as `col`/`val` or raw
  `adhoc_filters` when the schema asks for structured filters.
- Big Number charts use a single `metric` object, not `metrics`:
  `{"name": "metric_column", "aggregate": "SUM"}`.
- Table charts use `columns`; XY charts use `x` and `y`. Fetch the current
  schema before adding less common options.

## Churn Controls

- Freeze the dashboard decision, source table, period, and grain before saving
  multiple charts.
- Save a small draft chart set first, then create the draft dashboard. Expand
  only after review confirms the composition.
- Register saved assets immediately in
  [MCP_WORK_REGISTRY.md](/home/hamza/datarun_analytics/activities/iccm/dashboards/MCP_WORK_REGISTRY.md).
- Re-read broad source docs only when changing source semantics, time logic, or
  durable `iccm_work` requirements.
