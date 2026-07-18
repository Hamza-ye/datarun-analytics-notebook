"""Profile the live LSM target-progress boundary before Step 19E.

Run inside the Superset application container. The script is read-only and
prints compact chart and dashboard fingerprints needed for a guarded migration.
"""

import hashlib
import json

from superset.app import create_app


DASHBOARD_ID = 194
CHARTS = {
    635: "Campaign Locations Reached (%)",
    636: "Campaign Locations Reached",
    637: "Latest Workday Locations Reached",
    638: "Field Team Reporting Coverage",
    641: "Daily Locations Reached And Campaign Progress",
    642: "Locations Reached By Team And Workday",
    664: "Campaign Start Locations",
    665: "Campaign Locations Remaining",
    677: "Target Reporting Status By Workday",
    678: "Planned And Actual Workdays",
    679: "Target Reporting And Field Results",
}

PARAM_KEYS = {
    "adhoc_filters",
    "adhoc_filters_b",
    "emit_filter",
    "groupby",
    "groupby_b",
    "heatmap_metric",
    "legendOrientation",
    "metric",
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
    return {
        "datasource": context.get("datasource"),
        "force": context.get("force"),
        "queries": [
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
            for query in context.get("queries", [])
        ],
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
        print(
            json.dumps(
                {
                    "chart_id": chart.id,
                    "title": chart.slice_name,
                    "dataset_id": chart.datasource_id,
                    "viz_type": chart.viz_type,
                    "params": {
                        key: params.get(key)
                        for key in sorted(PARAM_KEYS)
                        if key in params
                    },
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
                "layout_chart_ids": sorted(
                    int(component.get("meta", {}).get("chartId"))
                    for component in position.values()
                    if isinstance(component, dict)
                    and component.get("type") == "CHART"
                ),
                "tab_order": next(
                    (
                        component.get("children", [])
                        for component in position.values()
                        if isinstance(component, dict)
                        and component.get("type") == "TABS"
                    ),
                    [],
                ),
                "native_filters": [
                    {
                        "id": item.get("id"),
                        "name": item.get("name"),
                        "cascadeParentIds": sorted(
                            item.get("cascadeParentIds", [])
                        ),
                        "targets": sorted(
                            (
                                int(target["datasetId"]),
                                target["column"]["name"],
                            )
                            for target in item.get("targets", [])
                        ),
                        "chartsInScope": sorted(
                            item.get("chartsInScope", [])
                        ),
                        "tabsInScope": sorted(
                            item.get("tabsInScope", [])
                        ),
                    }
                    for item in metadata.get(
                        "native_filter_configuration", []
                    )
                ],
                "filter_bar_orientation": metadata.get(
                    "filter_bar_orientation"
                ),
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
