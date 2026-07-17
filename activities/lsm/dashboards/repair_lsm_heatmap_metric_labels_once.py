"""Restore native LSM heatmaps with readable saved-metric aliases once.

Superset's native heatmap rejects ad-hoc metric dictionaries during rank post-
processing. The dataset therefore owns a presentation alias with the identical
checked expression, and the heatmap references that saved metric by name. This
patch changes no calculation, dimension, chart type, filter, or layout.
"""

import json
import os
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


DRY_RUN = os.environ.get("LSM_HEATMAP_LABEL_REPAIR_DRY_RUN") == "1"

EXPECTED = {
    642: (
        "Locations Reached By Team And Workday",
        194,
        "Daily Locations Reached",
    ),
    646: (
        "Positive Sources By Supervisor And Type",
        192,
        "Larval-Positive Inspections",
    ),
}


app = create_app()

with app.app_context():
    from superset import db, security_manager
    from superset.connectors.sqla.models import SqlaTable
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Superset admin user is missing")

    charts = []
    for chart_id, (title, dataset_id, metric_name) in EXPECTED.items():
        dataset = db.session.get(SqlaTable, dataset_id)
        chart = db.session.get(Slice, chart_id)
        if dataset is None or chart is None:
            raise SystemExit(f"Required heatmap boundary is missing: {chart_id}")
        if (
            chart.slice_name,
            chart.datasource_id,
            chart.viz_type,
        ) != (title, dataset_id, "heatmap_v2"):
            raise SystemExit(f"Heatmap boundary changed: {chart_id}")
        if metric_name not in {metric.metric_name for metric in dataset.metrics}:
            raise SystemExit(
                f"Readable saved metric is missing: {dataset_id}|{metric_name}"
            )

        params = json.loads(chart.params or "{}")
        old_metric = params.get("metric")
        if not isinstance(old_metric, dict) or old_metric.get("label") != metric_name:
            raise SystemExit(
                f"Ad-hoc heatmap metric replay guard is absent: {chart_id}"
            )
        params["metric"] = metric_name

        context = json.loads(chart.query_context or "{}")
        queries = context.get("queries", [])
        if len(queries) != 1:
            raise SystemExit(f"Heatmap query context changed: {chart_id}")
        query = deepcopy(queries[0])
        query["metrics"] = [metric_name]
        for operation in query.get("post_processing", []):
            if operation.get("operation") == "rank":
                operation.setdefault("options", {})["metric"] = metric_name
        context["queries"] = [query]
        context.setdefault("form_data", {})["metric"] = metric_name

        chart.params = json.dumps(params, sort_keys=True)
        chart.query_context = json.dumps(context, sort_keys=True)
        chart.changed_by_fk = admin.id
        chart.changed_on = datetime.utcnow()
        charts.append(chart)

    if DRY_RUN:
        db.session.rollback()
        print(f"dry_run_ok|heatmaps={len(charts)}")
        raise SystemExit(0)

    db.session.commit()
    print(f"repaired|heatmaps={len(charts)}|values_unchanged=true")
