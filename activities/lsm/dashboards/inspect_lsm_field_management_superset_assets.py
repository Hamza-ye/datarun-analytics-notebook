"""Inspect the three LSM field-management datasets and their saved consumers.

Run inside the Superset application container. This script is read-only. It
prints compact dataset/chart metadata and stable fingerprints for every
dashboard containing a chart backed by datasets 200, 201, or 202.
"""

import hashlib
import json

from superset.app import create_app


DATASET_IDS = (200, 201, 202)
CHANGED_COLUMN_NAMES = {
    "canonical_values_json",
    "event_value_count",
    "daily_reached_location_count",
    "cumulative_reached_location_count",
}
CHART_CONFIG_KEYS = (
    "metric",
    "metrics",
    "metrics_b",
    "groupby",
    "groupby_b",
    "x_axis",
    "entity",
    "all_columns",
    "order_by_cols",
)


def digest(value):
    return hashlib.sha256(
        (value or "").encode("utf-8")
    ).hexdigest()


app = create_app()

with app.app_context():
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db
    from superset.models.slice import Slice

    datasets = {
        dataset_id: db.session.get(SqlaTable, dataset_id)
        for dataset_id in DATASET_IDS
    }
    missing = [
        dataset_id
        for dataset_id, dataset in datasets.items()
        if dataset is None
    ]
    if missing:
        raise SystemExit(f"Missing datasets: {missing}")

    for dataset_id, dataset in datasets.items():
        print(
            "DATASET|"
            + json.dumps(
                {
                    "id": dataset_id,
                    "name": dataset.table_name,
                    "schema": dataset.schema,
                    "virtual": bool(
                        dataset.sql and dataset.sql.strip()
                    ),
                    "sql": dataset.sql,
                    "columns": len(dataset.columns),
                    "metrics": len(dataset.metrics),
                    "owners": sorted(
                        owner.username for owner in dataset.owners
                    ),
                },
                ensure_ascii=False,
                sort_keys=True,
            )
        )

    metric_names_by_dataset = {
        dataset_id: {
            metric.metric_name for metric in dataset.metrics
        }
        for dataset_id, dataset in datasets.items()
    }
    charts = (
        db.session.query(Slice)
        .filter(
            Slice.datasource_type == "table",
            Slice.datasource_id.in_(DATASET_IDS),
        )
        .order_by(Slice.id)
        .all()
    )
    dashboard_by_id = {}
    for chart in charts:
        params = chart.params or ""
        parsed_params = json.loads(params or "{}")
        fixed_filters = [
            {
                "subject": item.get("subject"),
                "operator": item.get("operator"),
                "comparator": item.get("comparator"),
            }
            for item in parsed_params.get("adhoc_filters", [])
            if item.get("operator") != "TEMPORAL_RANGE"
        ]
        stale_columns = sorted(
            column_name
            for column_name in CHANGED_COLUMN_NAMES
            if column_name in params
        )
        saved_context = chart.query_context or ""
        metric_references = sorted(
            metric_name
            for metric_name in metric_names_by_dataset[
                chart.datasource_id
            ]
            if metric_name in params or metric_name in saved_context
        )
        chart_dashboards = sorted(
            dashboard.id for dashboard in chart.dashboards
        )
        for dashboard in chart.dashboards:
            dashboard_by_id[dashboard.id] = dashboard
        print(
            "CHART|"
            + json.dumps(
                {
                    "id": chart.id,
                    "title": chart.slice_name,
                    "dataset_id": chart.datasource_id,
                    "viz_type": chart.viz_type,
                    "dashboards": chart_dashboards,
                    "stale_columns": stale_columns,
                    "metric_references": metric_references,
                    "chart_config": {
                        key: parsed_params[key]
                        for key in CHART_CONFIG_KEYS
                        if key in parsed_params
                    },
                    "fixed_filters": fixed_filters,
                    "params_sha256": digest(params),
                    "query_context_sha256": digest(
                        chart.query_context
                    ),
                },
                ensure_ascii=False,
                sort_keys=True,
            )
        )

    for dashboard_id in sorted(dashboard_by_id):
        dashboard = dashboard_by_id[dashboard_id]
        chart_ids = sorted(chart.id for chart in dashboard.slices)
        fingerprint_payload = json.dumps(
            {
                "id": dashboard.id,
                "title": dashboard.dashboard_title,
                "slug": dashboard.slug,
                "published": dashboard.published,
                "position_json": dashboard.position_json,
                "json_metadata": dashboard.json_metadata,
                "css": dashboard.css,
                "chart_ids": chart_ids,
                "owners": sorted(
                    owner.username for owner in dashboard.owners
                ),
            },
            ensure_ascii=False,
            sort_keys=True,
        )
        print(
            "DASHBOARD|"
            + json.dumps(
                {
                    "id": dashboard.id,
                    "title": dashboard.dashboard_title,
                    "fingerprint": digest(fingerprint_payload),
                    "charts": chart_ids,
                },
                ensure_ascii=False,
                sort_keys=True,
            )
        )

    db.session.rollback()
    print(
        f"PASS|datasets={len(datasets)}|charts={len(charts)}|"
        f"dashboards={len(dashboard_by_id)}|mode=read_only"
    )
