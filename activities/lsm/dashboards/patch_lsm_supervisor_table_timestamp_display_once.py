"""Format two supervisor-table MAX timestamps without changing time semantics.

Superset executes the accepted aggregate table query, but the current MCP data
adapter cannot JSON-serialize aggregate timestamp objects. The browser table
needs readable timestamp cells, not a temporal axis, so this bounded patch
formats only the two displayed MAX values to second precision. The underlying
dataset columns remain native datetimes for filtering and other charts.
"""

import json
from datetime import datetime

from superset.app import create_app


CHART_ID = 621
CHART_TITLE = "Supervisor And Direct Progress Comparison"
DATASET_ID = 187

REPLACEMENTS = {
    "Latest Supervisor Report": (
        "latest_report_submission_created_date",
        "TO_CHAR(MAX(latest_report_submission_created_date), "
        "'YYYY-MM-DD HH24:MI:SS')",
    ),
    "Latest Direct Field Report": (
        "latest_direct_submission_created_date",
        "TO_CHAR(MAX(latest_direct_submission_created_date), "
        "'YYYY-MM-DD HH24:MI:SS')",
    ),
}


def replace_timestamp_metrics(metrics):
    output = []
    seen = set()
    for metric in metrics:
        if not isinstance(metric, dict) or metric.get("label") not in REPLACEMENTS:
            output.append(metric)
            continue
        label = metric["label"]
        column_name, expression = REPLACEMENTS[label]
        if (
            metric.get("expressionType") != "SIMPLE"
            or metric.get("aggregate") != "MAX"
            or (metric.get("column") or {}).get("column_name") != column_name
        ):
            raise SystemExit(f"Timestamp metric {label!r} changed before patch")
        output.append(
            {
                "aggregate": None,
                "column": None,
                "datasourceWarning": False,
                "expressionType": "SQL",
                "hasCustomLabel": True,
                "label": label,
                "optionName": f"metric_{column_name}_display",
                "sqlExpression": expression,
            }
        )
        seen.add(label)
    if seen != set(REPLACEMENTS):
        raise SystemExit(f"Expected timestamp metrics not found: {sorted(seen)}")
    return output


app = create_app()

with app.app_context():
    from superset import db, security_manager
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    chart = db.session.get(Slice, CHART_ID)
    if admin is None or chart is None:
        raise SystemExit("Required Superset admin/chart boundary not found")
    if (
        chart.slice_name,
        chart.datasource_id,
        chart.datasource_type,
        chart.viz_type,
    ) != (CHART_TITLE, DATASET_ID, "table", "table"):
        raise SystemExit("Supervisor table identity changed before patch")

    params = json.loads(chart.params or "{}")
    context = json.loads(chart.query_context or "{}")
    if len(context.get("queries", [])) != 1:
        raise SystemExit("Supervisor table query context changed before patch")

    params["metrics"] = replace_timestamp_metrics(params.get("metrics", []))
    context["queries"][0]["metrics"] = replace_timestamp_metrics(
        context["queries"][0].get("metrics", [])
    )
    context["form_data"]["metrics"] = list(params["metrics"])

    chart.params = json.dumps(params, sort_keys=True)
    chart.query_context = json.dumps(context, sort_keys=True)
    chart.changed_by_fk = admin.id
    chart.changed_on = datetime.utcnow()
    db.session.commit()
    print(f"patched|{chart.id}|timestamp_display=second_precision")
