"""Profile the live LSM field-output/risk chart boundary before Step 19D.

Run inside the Superset application container. The script is read-only and
prints only compact chart/filter configuration needed for a fingerprint-
guarded migration.
"""

import hashlib
import json

from superset.app import create_app


DASHBOARD_ID = 194
CHARTS = {
    617: "Field Workload And Reported Outputs",
    643: "Breeding Sources Inspected",
    644: "Positivity By Breeding Source",
    645: "Positive Sources With Intervention (%)",
    646: "Positive Sources By Supervisor And Type",
    647: "Intervention Types By Workday",
    648: "Field-Applied Temphos (mL)",
    649: "Field-Applied Growth Regulator (g)",
    661: "Larval Positivity Counts By Breeding Source",
    662: "Intervention Counts By Breeding Source",
    663: "Product-Applied Inspections By Workday",
    670: "Breeding Sources By Length And Width",
}

PARAM_KEYS = {
    "adhoc_filters",
    "adhoc_filters_b",
    "emit_filter",
    "groupby",
    "groupby_b",
    "heatmap_metric",
    "legendOrientation",
    "metrics",
    "metrics_b",
    "normalize_across",
    "orientation",
    "row_limit",
    "series",
    "series_limit",
    "show_legend",
    "slice_id",
    "stack",
    "time_grain_sqla",
    "time_grain_sqla_b",
    "truncate_metric",
    "x_axis",
    "x_axis_format",
    "x_axis_label",
    "x_axis_label_b",
    "y_axis",
    "y_axis_b",
    "y_axis_bounds",
    "y_axis_bounds_b",
    "y_axis_format",
    "y_axis_format_b",
    "y_axis_label",
    "y_axis_label_b",
}


def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()


def compact_query_context(raw_value):
    if not raw_value:
        return None
    context = json.loads(raw_value)
    compact_queries = []
    for query in context.get("queries", []):
        compact_queries.append(
            {
                key: query.get(key)
                for key in (
                    "columns",
                    "filters",
                    "metrics",
                    "orderby",
                    "post_processing",
                    "row_limit",
                    "series_columns",
                )
                if key in query
            }
        )
    return {
        "datasource": context.get("datasource"),
        "force": context.get("force"),
        "queries": compact_queries,
        "result_format": context.get("result_format"),
        "result_type": context.get("result_type"),
    }


app = create_app()

with app.app_context():
    from superset.extensions import db
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if dashboard is None:
        raise SystemExit(f"Dashboard {DASHBOARD_ID} not found")

    for chart_id, expected_title in CHARTS.items():
        chart = db.session.get(Slice, chart_id)
        if chart is None or chart.slice_name != expected_title:
            raise SystemExit(
                f"Chart {chart_id} boundary changed: "
                f"{None if chart is None else chart.slice_name!r}"
            )
        params = json.loads(chart.params or "{}")
        compact_params = {
            key: params.get(key)
            for key in sorted(PARAM_KEYS)
            if key in params
        }
        print(
            json.dumps(
                {
                    "chart_id": chart.id,
                    "title": chart.slice_name,
                    "dataset_id": chart.datasource_id,
                    "viz_type": chart.viz_type,
                    "params": compact_params,
                    "params_sha256": digest(chart.params or ""),
                    "query_context": compact_query_context(
                        chart.query_context
                    ),
                    "query_context_sha256": digest(
                        chart.query_context or ""
                    ),
                },
                ensure_ascii=False,
                sort_keys=True,
            )
        )

    metadata = json.loads(dashboard.json_metadata or "{}")
    position = json.loads(dashboard.position_json or "{}")
    filter_state = {}
    for native_filter in metadata.get(
        "native_filter_configuration", []
    ):
        filter_state[native_filter.get("name")] = {
            "cascadeParentIds": sorted(
                native_filter.get("cascadeParentIds", [])
            ),
            "targets": sorted(
                (
                    int(target["datasetId"]),
                    target["column"]["name"],
                )
                for target in native_filter.get("targets", [])
            ),
            "chartsInScope": sorted(
                native_filter.get("chartsInScope", [])
            ),
            "tabsInScope": sorted(
                native_filter.get("tabsInScope", [])
            ),
        }
    print(
        json.dumps(
            {
                "dashboard_id": dashboard.id,
                "dashboard_identity": {
                    "title": dashboard.dashboard_title,
                    "slug": dashboard.slug,
                    "published": dashboard.published,
                    "owners": sorted(
                        owner.username for owner in dashboard.owners
                    ),
                },
                "dashboard_charts": sorted(
                    (
                        chart.id,
                        chart.slice_name,
                        chart.datasource_id,
                        chart.viz_type,
                    )
                    for chart in dashboard.slices
                ),
                "dashboard_tabs": [
                    (
                        component_id,
                        component.get("meta", {}).get("text"),
                    )
                    for component_id, component in position.items()
                    if isinstance(component, dict)
                    and component.get("type") == "TAB"
                ],
                "dashboard_tab_order": next(
                    (
                        component.get("children", [])
                        for component in position.values()
                        if isinstance(component, dict)
                        and component.get("type") == "TABS"
                    ),
                    [],
                ),
                "layout_chart_ids": sorted(
                    int(component.get("meta", {}).get("chartId"))
                    for component in position.values()
                    if isinstance(component, dict)
                    and component.get("type") == "CHART"
                ),
                "filter_state": filter_state,
                "json_metadata_sha256": digest(
                    dashboard.json_metadata or ""
                ),
                "position_json_sha256": digest(
                    dashboard.position_json or ""
                ),
            },
            ensure_ascii=False,
            sort_keys=True,
        )
    )
    db.session.rollback()
