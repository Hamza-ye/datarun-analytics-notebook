# Superset Dataset Metadata Workflow

Date: 2026-07-01

This note documents the working pattern used to create an ICCM virtual dataset
with dataset description, column descriptions, and reusable metrics.

## When To Use

Use this pattern when a durable database surface already exists and should be
exposed as a Superset dataset for analytics users.

The current MCP catalog can create virtual datasets and inspect metadata, but it
does not expose direct tools for editing dataset columns or metrics. For column
descriptions and metrics, use a scoped Superset app-context ORM script.

## MCP Call Shape

The local MCP endpoint is:

```text
http://127.0.0.1:5008/mcp
```

The front-door tool is `call_tool`. Tool-specific arguments are wrapped under a
`request` key:

```json
{
  "name": "call_tool",
  "arguments": {
    "name": "list_datasets",
    "arguments": {
      "request": {
        "search": "iccm_chv_",
        "page_size": 100
      }
    }
  }
}
```

For dataset details, use `identifier`:

```json
{
  "name": "call_tool",
  "arguments": {
    "name": "get_dataset_info",
    "arguments": {
      "request": {
        "identifier": 155
      }
    }
  }
}
```

## Create The Virtual Dataset

Use `create_virtual_dataset` through MCP:

```json
{
  "name": "call_tool",
  "arguments": {
    "name": "create_virtual_dataset",
    "arguments": {
      "request": {
        "database_id": 1,
        "schema": "iccm_work",
        "dataset_name": "iccm_chv_reporting_readiness_month",
        "sql": "SELECT * FROM iccm_work.chv_reporting_readiness_month_fact",
        "description": "Monthly CHV reporting/readiness surface..."
      }
    }
  }
}
```

Current `datarun_meta` database ID is `1`.

## Add Columns And Metrics

Run a Superset app-context script inside the Superset deployment. Keep it
strictly scoped to the created dataset ID and expected dataset name.

Command pattern from this repo:

```sh
ssh -o BatchMode=yes nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < /tmp/your_dataset_metadata_script.py
```

Script pattern:

```python
from superset.app import create_app

app = create_app()

with app.app_context():
    from superset import db
    from superset.connectors.sqla.models import SqlaTable, SqlMetric, TableColumn

    DATASET_ID = 155
    dataset = db.session.get(SqlaTable, DATASET_ID)
    if dataset is None:
        raise SystemExit(f"Dataset {DATASET_ID} not found")
    if dataset.table_name != "iccm_chv_reporting_readiness_month":
        raise SystemExit(f"Unexpected dataset: {dataset.table_name}")

    metadata_result = dataset.fetch_metadata()
    dataset.description = "..."
    dataset.main_dttm_col = "period_start_date"

    for column in dataset.columns:
        column.description = column_descriptions[column.column_name]
        if column.column_name == "period_start_date":
            column.is_dttm = True

    existing = {metric.metric_name: metric for metric in dataset.metrics}
    metric = existing.get("active_current_chvs")
    if metric is None:
        metric = SqlMetric(metric_name="active_current_chvs", table_id=dataset.id)
        db.session.add(metric)
    metric.expression = "COUNT(DISTINCT chv_team_uid)"
    metric.description = "Active-current CHVs in the selected period."
    metric.d3format = ""

    db.session.commit()
```

Do not set `SqlMetric.is_certified`; in Superset 6.1 it is read-only in this
environment.

D3 format values must be real D3 format strings. For count metrics, leave
`d3format` blank. For percentages/rates stored as ratios, use a format such as
`.2%`.

When the underlying virtual dataset SQL changes column names, call
`dataset.fetch_metadata()` before applying column descriptions. Remove metrics
that reference stale physical column names rather than leaving both naming
contracts in the dataset.

## Validate

Validate through both the ORM script output and MCP:

- ORM output should report `missing_col_desc=0`.
- MCP `get_dataset_info` should show the expected dataset ID, table name,
  `main_dttm_col`, column count, metric count, descriptions, and metric
  expressions.
- MCP `list_datasets` should show the new dataset in the expected search set.

For traceability, add the saved dataset to the relevant registry, for ICCM:

```text
activities/iccm/dashboards/MCP_WORK_REGISTRY.md
```
