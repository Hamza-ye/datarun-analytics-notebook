import json
from datetime import datetime

from sqlalchemy import text
from superset.app import create_app


VISIBILITY_DASHBOARD_ID = 187
SERVICE_DASHBOARD_ID = 188

VISIBILITY_CHARTS = [507, 508, 509, 524, 510, 511, 512]
SERVICE_CHARTS = [521, 523, 520, 522, 519, 518, 515, 516, 513, 514, 517]


def control_values(search_all=True):
    return {
        "enableEmptyFilter": False,
        "defaultToFirstItem": False,
        "creatable": True,
        "multiSelect": True,
        "searchAllOptions": search_all,
        "inverseSelection": False,
    }


def default_data_mask(column_name, default_value=None):
    if default_value is None:
        return {"extraFormData": {}, "filterState": {}, "ownState": {}}
    return {
        "extraFormData": {
            "filters": [{"col": column_name, "op": "IN", "val": [default_value]}]
        },
        "filterState": {"label": default_value, "value": [default_value]},
        "ownState": {},
    }


def native_select_filter(
    filter_id,
    name,
    targets,
    chart_ids,
    cascade_parent_ids=None,
    default_value=None,
):
    return {
        "id": filter_id,
        "type": "NATIVE_FILTER",
        "name": name,
        "filterType": "filter_select",
        "description": "",
        "targets": [
            {"datasetId": dataset_id, "column": {"name": column_name}}
            for dataset_id, column_name in targets
        ],
        "scope": {"rootPath": ["ROOT_ID"], "excluded": []},
        "controlValues": control_values(),
        "defaultDataMask": default_data_mask(targets[0][1], default_value),
        "cascadeParentIds": cascade_parent_ids or [],
        "sortMetric": None,
        "chartsInScope": chart_ids,
        "tabsInScope": [],
    }


def chart_cross_filter_config(chart_ids):
    return {
        str(chart_id): {
            "id": chart_id,
            "crossFilters": {
                "scope": "global",
                "chartsInScope": [
                    other_chart_id for other_chart_id in chart_ids if other_chart_id != chart_id
                ],
            },
        }
        for chart_id in chart_ids
    }


def metadata(chart_ids, native_filters):
    return {
        "filter_scopes": {},
        "expanded_slices": {},
        "refresh_frequency": 0,
        "timed_refresh_immune_slices": [],
        "color_scheme": None,
        "label_colors": {},
        "shared_label_colors": {},
        "color_scheme_domain": [],
        "cross_filters_enabled": True,
        "native_filter_configuration": native_filters,
        "global_chart_configuration": {
            "scope": {"rootPath": ["ROOT_ID"], "excluded": []},
            "chartsInScope": chart_ids,
        },
        "chart_configuration": chart_cross_filter_config(chart_ids),
    }


def chart_component(chart_id, row_id, column_id, width, height, slices):
    chart = slices[chart_id]
    return {
        "children": [],
        "id": f"CHART-{chart_id}",
        "meta": {
            "chartId": chart_id,
            "height": height,
            "sliceName": chart.slice_name,
            "uuid": str(chart.uuid),
            "width": width,
        },
        "parents": ["ROOT_ID", "GRID_ID", row_id, column_id],
        "type": "CHART",
    }


def column_component(column_id, row_id, child_id, width):
    return {
        "children": [child_id],
        "id": column_id,
        "meta": {"background": "BACKGROUND_TRANSPARENT", "width": width},
        "parents": ["ROOT_ID", "GRID_ID", row_id],
        "type": "COLUMN",
    }


def row_component(row_id, column_ids):
    return {
        "children": column_ids,
        "id": row_id,
        "meta": {"background": "BACKGROUND_TRANSPARENT"},
        "parents": ["ROOT_ID", "GRID_ID"],
        "type": "ROW",
    }


def header_component(header_id, text):
    return {
        "children": [],
        "id": header_id,
        "meta": {
            "background": "BACKGROUND_TRANSPARENT",
            "headerSize": "MEDIUM_HEADER",
            "text": text,
        },
        "parents": ["ROOT_ID", "GRID_ID"],
        "type": "HEADER",
    }


def divider_component(divider_id):
    return {
        "children": [],
        "id": divider_id,
        "meta": {},
        "parents": ["ROOT_ID", "GRID_ID"],
        "type": "DIVIDER",
    }


def add_chart_row(layout, row_id, row_specs, slices):
    column_ids = []
    for index, spec in enumerate(row_specs, start=1):
        chart_id = spec["chart_id"]
        width = spec["width"]
        height = spec["height"]
        column_id = f"{row_id}-COLUMN-{index}"
        chart_key = f"CHART-{chart_id}"
        layout[chart_key] = chart_component(chart_id, row_id, column_id, width, height, slices)
        layout[column_id] = column_component(column_id, row_id, chart_key, width)
        column_ids.append(column_id)
    layout[row_id] = row_component(row_id, column_ids)
    return row_id


def base_layout(children, dashboard_title):
    return {
        "DASHBOARD_VERSION_KEY": "v2",
        "HEADER_ID": {
            "children": [],
            "id": "HEADER_ID",
            "meta": {"text": dashboard_title},
            "type": "HEADER",
        },
        "ROOT_ID": {"children": ["GRID_ID"], "id": "ROOT_ID", "type": "ROOT"},
        "GRID_ID": {
            "children": children,
            "id": "GRID_ID",
            "parents": ["ROOT_ID"],
            "type": "GRID",
        },
    }


def visibility_layout(slices):
    layout = {}
    children = [
        "ROW-visibility-kpis",
        "HEADER-visibility-priority",
        "ROW-visibility-ranking",
        "DIVIDER-visibility-detail",
        "HEADER-visibility-flow",
        "ROW-visibility-flow",
        "HEADER-visibility-detail",
        "ROW-visibility-chv-detail",
    ]
    layout.update(base_layout(children, "ICCM Reporting Visibility"))
    add_chart_row(
        layout,
        "ROW-visibility-kpis",
        [
            {"chart_id": 507, "width": 3, "height": 22},
            {"chart_id": 509, "width": 3, "height": 22},
            {"chart_id": 508, "width": 3, "height": 22},
            {"chart_id": 524, "width": 3, "height": 22},
        ],
        slices,
    )
    layout["HEADER-visibility-priority"] = header_component(
        "HEADER-visibility-priority", "Management Follow-up Priority"
    )
    add_chart_row(
        layout,
        "ROW-visibility-ranking",
        [
            {"chart_id": 511, "width": 12, "height": 58},
        ],
        slices,
    )
    layout["DIVIDER-visibility-detail"] = divider_component("DIVIDER-visibility-detail")
    layout["HEADER-visibility-flow"] = header_component(
        "HEADER-visibility-flow", "Reporting Flow"
    )
    add_chart_row(
        layout,
        "ROW-visibility-flow",
        [
            {"chart_id": 510, "width": 12, "height": 46},
        ],
        slices,
    )
    layout["HEADER-visibility-detail"] = header_component(
        "HEADER-visibility-detail", "CHV Follow-up Queue"
    )
    add_chart_row(
        layout,
        "ROW-visibility-chv-detail",
        [
            {"chart_id": 512, "width": 12, "height": 68},
        ],
        slices,
    )
    return layout


def service_layout(slices):
    layout = {}
    children = [
        "ROW-service-kpis",
        "HEADER-service-compare",
        "ROW-service-compare-trends",
        "DIVIDER-service-volume",
        "HEADER-service-volume",
        "ROW-service-volume-cases",
        "ROW-service-volume-support",
        "DIVIDER-service-compare",
        "HEADER-service-compare-detail",
        "ROW-service-compare-detail",
    ]
    layout.update(base_layout(children, "ICCM Service And TFC Reconciliation"))
    add_chart_row(
        layout,
        "ROW-service-kpis",
        [
            {"chart_id": 521, "width": 3, "height": 22},
            {"chart_id": 523, "width": 3, "height": 22},
            {"chart_id": 520, "width": 3, "height": 22},
            {"chart_id": 522, "width": 3, "height": 22},
        ],
        slices,
    )
    layout["HEADER-service-compare"] = header_component(
        "HEADER-service-compare", "Source Reconciliation"
    )
    add_chart_row(
        layout,
        "ROW-service-compare-trends",
        [
            {"chart_id": 519, "width": 7, "height": 46},
            {"chart_id": 518, "width": 5, "height": 46},
        ],
        slices,
    )
    layout["DIVIDER-service-volume"] = divider_component("DIVIDER-service-volume")
    layout["HEADER-service-volume"] = header_component(
        "HEADER-service-volume", "Service Volumes"
    )
    add_chart_row(
        layout,
        "ROW-service-volume-cases",
        [
            {"chart_id": 515, "width": 6, "height": 46},
            {"chart_id": 516, "width": 6, "height": 46},
        ],
        slices,
    )
    add_chart_row(
        layout,
        "ROW-service-volume-support",
        [
            {"chart_id": 513, "width": 6, "height": 42},
            {"chart_id": 514, "width": 6, "height": 42},
        ],
        slices,
    )
    layout["DIVIDER-service-compare"] = divider_component("DIVIDER-service-compare")
    layout["HEADER-service-compare-detail"] = header_component(
        "HEADER-service-compare-detail", "CHV-month Difference Queue"
    )
    add_chart_row(
        layout,
        "ROW-service-compare-detail",
        [
            {"chart_id": 517, "width": 12, "height": 70},
        ],
        slices,
    )
    return layout


ICCM_CSS = """
.dashboard-component-chart-holder {
  border: 1px solid #d8dee8;
  border-radius: 6px;
  box-shadow: 0 1px 2px rgba(18, 31, 53, 0.06);
}

.dashboard-component-header {
  color: #26313f;
  font-weight: 700;
  margin-top: 10px;
}

.dashboard-component-divider {
  margin: 10px 0;
}
""".strip()


def simple_metric(column_name, label, aggregate="SUM"):
    option_name = (
        "metric_"
        + column_name.lower().replace(" ", "_").replace("-", "_")
        + "_"
        + aggregate.lower()
    )
    return {
        "aggregate": aggregate,
        "column": {"column_name": column_name},
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "hasCustomLabel": True,
        "label": label,
        "optionName": option_name,
        "sqlExpression": None,
    }


def center_metric_columns(metrics):
    column_config = {}
    for metric in metrics:
        key = metric if isinstance(metric, str) else metric["label"]
        column_config[key] = {"horizontalAlign": "center"}
    return column_config


def update_chart(chart, title, viz_type=None, params=None, remove_keys=None):
    chart.slice_name = title
    if viz_type is not None:
        chart.viz_type = viz_type
    chart.query_context = None
    chart.changed_on = datetime.utcnow()
    existing_params = json.loads(chart.params or "{}")
    for key in remove_keys or []:
        existing_params.pop(key, None)
    if params:
        existing_params.update(params)
    if viz_type is not None:
        existing_params["viz_type"] = viz_type
    chart.params = json.dumps(existing_params, sort_keys=True)


def polish_charts(slices):
    visibility_ranking_metrics = [
        "current_scope_chvs",
        "no_source_chv_months",
        "missing_tfc_responsibility_chvs",
        "app_activity_attention_chvs",
        "app_user_never_seen_chvs",
        "app_user_inactive_30d_chvs",
        "source_difference_chv_months",
        "direct_source_chv_months",
        "tfc_source_chv_months",
    ]
    visibility_followup_metrics = [
        "no_source_chv_months",
        "source_difference_chv_months",
        "app_activity_attention_chvs",
        "direct_cases_visible",
        "tfc_probable_cases_visible",
    ]
    comparison_queue_metrics = [
        simple_metric("direct_case_row_count", "Direct cases"),
        simple_metric("tfc_reported_probable_cases", "TFC probable"),
        simple_metric("delta_case_rows_vs_tfc_probable_cases", "Case delta"),
        simple_metric("direct_case_positive_count", "Direct positives"),
        simple_metric("tfc_reported_confirmed_positive_cases", "TFC positives"),
        "abs_positive_delta",
        simple_metric("direct_case_managed_treatment_count", "Direct treated"),
        simple_metric("tfc_reported_treated_cases", "TFC treated"),
        "abs_treated_delta",
    ]

    title_updates = {
        507: "Current Scope CHVs",
        508: "Missing TFC Responsibility",
        509: "No-source CHV Months",
        524: "App Users Never Seen",
        510: "Reporting Visibility Trend",
        513: "Direct Awareness Reach",
        514: "TFC Supplies And Stockouts",
        515: "Direct Cases And Positivity",
        516: "TFC Cases And Positivity",
        518: "Source Presence",
        519: "Reconciliation Difference Trend",
        520: "Rows With Difference",
        521: "Direct Positive Cases",
        522: "Difference Rate",
        523: "TFC Positive Cases",
    }
    for chart_id, title in title_updates.items():
        update_chart(slices[chart_id], title)

    update_chart(
        slices[511],
        "District/TFC Attention Ranking",
        "table",
        {
            "all_columns": [
                "visibility_governorate_name",
                "visibility_district_name",
                "visibility_tfc_team_name",
            ],
            "allow_rearrange_columns": False,
            "column_config": center_metric_columns(visibility_ranking_metrics),
            "conditional_formatting": [],
            "groupby": [
                "visibility_governorate_name",
                "visibility_district_name",
                "visibility_tfc_team_name",
            ],
            "include_search": False,
            "metrics": visibility_ranking_metrics,
            "order_desc": True,
            "query_mode": "aggregate",
            "row_limit": 1000,
            "server_pagination": False,
            "show_cell_bars": True,
            "show_totals": True,
            "table_timestamp_format": "smart_date",
            "timeseries_limit_metric": "no_source_chv_months",
        },
        ["orderby", "order_by_cols"],
    )
    update_chart(
        slices[512],
        "CHV Follow-up Queue",
        "table",
        {
            "all_columns": [
                "period_start_date",
                "visibility_governorate_name",
                "visibility_district_name",
                "visibility_tfc_team_name",
                "visibility_chv_code_norm",
                "visibility_chv_name",
                "scope_visibility_status",
                "reporting_visibility_status",
                "app_activity_visibility_status",
                "management_attention_status",
                "latest_any_source_month",
                "latest_direct_source_month",
                "latest_tfc_source_month",
                "latest_user_seen_at",
                "days_since_latest_user_seen",
                "missing_tfc_responsibility",
            ],
            "allow_rearrange_columns": False,
            "column_config": center_metric_columns(visibility_followup_metrics),
            "conditional_formatting": [],
            "groupby": [
                "period_start_date",
                "visibility_governorate_name",
                "visibility_district_name",
                "visibility_tfc_team_name",
                "visibility_chv_code_norm",
                "visibility_chv_name",
                "scope_visibility_status",
                "reporting_visibility_status",
                "app_activity_visibility_status",
                "management_attention_status",
                "latest_any_source_month",
                "latest_direct_source_month",
                "latest_tfc_source_month",
                "latest_user_seen_at",
                "days_since_latest_user_seen",
                "missing_tfc_responsibility",
            ],
            "include_search": False,
            "metrics": visibility_followup_metrics,
            "order_desc": True,
            "query_mode": "aggregate",
            "row_limit": 500,
            "server_page_length": 15,
            "server_pagination": False,
            "show_cell_bars": True,
            "show_totals": True,
            "table_timestamp_format": "smart_date",
            "timeseries_limit_metric": "no_source_chv_months",
        },
        ["orderby", "order_by_cols"],
    )
    update_chart(
        slices[517],
        "CHV-month Difference Queue",
        "table",
        {
            "all_columns": [
                "period_start_date",
                "comparison_governorate_name",
                "comparison_district_name",
                "comparison_tfc_team_name",
                "comparison_chv_code_norm",
                "comparison_chv_name",
                "source_presence_status",
            ],
            "allow_rearrange_columns": False,
            "column_config": center_metric_columns(comparison_queue_metrics),
            "conditional_formatting": [],
            "groupby": [
                "period_start_date",
                "comparison_governorate_name",
                "comparison_district_name",
                "comparison_tfc_team_name",
                "comparison_chv_code_norm",
                "comparison_chv_name",
                "source_presence_status",
            ],
            "include_search": False,
            "metrics": comparison_queue_metrics,
            "order_desc": True,
            "query_mode": "aggregate",
            "row_limit": 500,
            "server_page_length": 15,
            "server_pagination": False,
            "show_cell_bars": True,
            "show_totals": True,
            "table_timestamp_format": "smart_date",
            "timeseries_limit_metric": "abs_positive_delta",
        },
        ["orderby", "order_by_cols"],
    )


def latest_completed_period(db, dataset_id=167):
    from superset.connectors.sqla.models import SqlaTable

    dataset = db.session.get(SqlaTable, dataset_id)
    if dataset is None:
        return None
    query = text(
        """
        SELECT max(period_start_date)::date::text
        FROM iccm_work.iccm_scope_quality_summary
        WHERE period_start_date < date_trunc('month', current_date)
        """
    )
    with dataset.database.get_sqla_engine() as engine:
        with engine.connect() as conn:
            return conn.execute(query).scalar()


def set_dashboard_slices(dashboard, chart_ids, slices):
    dashboard.slices = [slices[chart_id] for chart_id in chart_ids]


app = create_app()

with app.app_context():
    from superset import db
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    needed_chart_ids = set(VISIBILITY_CHARTS + SERVICE_CHARTS)
    slices = {
        chart_id: db.session.get(Slice, chart_id)
        for chart_id in sorted(needed_chart_ids)
    }
    missing = [chart_id for chart_id, chart in slices.items() if chart is None]
    if missing:
        raise SystemExit(f"Missing charts: {missing}")

    visibility_dashboard = db.session.get(Dashboard, VISIBILITY_DASHBOARD_ID)
    service_dashboard = db.session.get(Dashboard, SERVICE_DASHBOARD_ID)
    if visibility_dashboard is None:
        raise SystemExit(f"Missing dashboard {VISIBILITY_DASHBOARD_ID}")
    if service_dashboard is None:
        raise SystemExit(f"Missing dashboard {SERVICE_DASHBOARD_ID}")

    latest_completed = latest_completed_period(db)
    polish_charts(slices)

    visibility_filters = [
        native_select_filter(
            "NATIVE_FILTER-iccm-visibility-period",
            "Period",
            [(167, "period_start_date")],
            VISIBILITY_CHARTS,
            default_value=latest_completed,
        ),
        native_select_filter(
            "NATIVE_FILTER-iccm-visibility-governorate",
            "Governorate",
            [(167, "visibility_governorate_name")],
            VISIBILITY_CHARTS,
        ),
        native_select_filter(
            "NATIVE_FILTER-iccm-visibility-district",
            "District",
            [(167, "visibility_district_name")],
            VISIBILITY_CHARTS,
            ["NATIVE_FILTER-iccm-visibility-governorate"],
        ),
        native_select_filter(
            "NATIVE_FILTER-iccm-visibility-tfc",
            "TFC",
            [(167, "visibility_tfc_team_name")],
            VISIBILITY_CHARTS,
            [
                "NATIVE_FILTER-iccm-visibility-governorate",
                "NATIVE_FILTER-iccm-visibility-district",
            ],
        ),
        native_select_filter(
            "NATIVE_FILTER-iccm-visibility-attention",
            "Attention",
            [(167, "management_attention_status")],
            VISIBILITY_CHARTS,
        ),
        native_select_filter(
            "NATIVE_FILTER-iccm-visibility-reporting-status",
            "Reporting Status",
            [(167, "reporting_visibility_status")],
            VISIBILITY_CHARTS,
        ),
        native_select_filter(
            "NATIVE_FILTER-iccm-visibility-app-activity",
            "App Activity",
            [(167, "app_activity_visibility_status")],
            VISIBILITY_CHARTS,
        ),
    ]

    service_filters = [
        native_select_filter(
            "NATIVE_FILTER-iccm-service-period",
            "Period",
            [
                (169, "period_start_date"),
                (170, "period_start_date"),
                (168, "period_start_date"),
            ],
            SERVICE_CHARTS,
            default_value=latest_completed,
        ),
        native_select_filter(
            "NATIVE_FILTER-iccm-service-governorate",
            "Governorate",
            [
                (169, "assignment_governorate_name"),
                (170, "target_governorate_name"),
                (168, "comparison_governorate_name"),
            ],
            SERVICE_CHARTS,
        ),
        native_select_filter(
            "NATIVE_FILTER-iccm-service-district",
            "District",
            [
                (169, "observed_assignment_district_name"),
                (170, "target_chv_admin_district_name"),
                (168, "comparison_district_name"),
            ],
            SERVICE_CHARTS,
            ["NATIVE_FILTER-iccm-service-governorate"],
        ),
        native_select_filter(
            "NATIVE_FILTER-iccm-service-tfc",
            "TFC",
            [
                (169, "tfc_team_name"),
                (170, "tfc_team_name"),
                (168, "comparison_tfc_team_name"),
            ],
            SERVICE_CHARTS,
            [
                "NATIVE_FILTER-iccm-service-governorate",
                "NATIVE_FILTER-iccm-service-district",
            ],
        ),
        native_select_filter(
            "NATIVE_FILTER-iccm-service-chv",
            "CHV Code",
            [
                (169, "observed_chv_code_norm"),
                (170, "target_chv_code_norm"),
                (168, "comparison_chv_code_norm"),
            ],
            SERVICE_CHARTS,
            [
                "NATIVE_FILTER-iccm-service-governorate",
                "NATIVE_FILTER-iccm-service-district",
                "NATIVE_FILTER-iccm-service-tfc",
            ],
        ),
        native_select_filter(
            "NATIVE_FILTER-iccm-service-source-presence",
            "Source Presence",
            [(168, "source_presence_status")],
            [517, 518, 519],
        ),
    ]

    visibility_dashboard.position_json = json.dumps(visibility_layout(slices))
    visibility_dashboard.json_metadata = json.dumps(
        metadata(VISIBILITY_CHARTS, visibility_filters)
    )
    visibility_dashboard.css = ICCM_CSS

    service_dashboard.position_json = json.dumps(service_layout(slices))
    service_dashboard.json_metadata = json.dumps(
        metadata(SERVICE_CHARTS, service_filters)
    )
    service_dashboard.css = ICCM_CSS
    set_dashboard_slices(visibility_dashboard, VISIBILITY_CHARTS, slices)
    set_dashboard_slices(service_dashboard, SERVICE_CHARTS, slices)
    visibility_dashboard.changed_on = datetime.utcnow()
    service_dashboard.changed_on = datetime.utcnow()

    db.session.commit()
    print(
        f"{VISIBILITY_DASHBOARD_ID}|{visibility_dashboard.dashboard_title}|"
        f"charts={len(VISIBILITY_CHARTS)}|filters={len(visibility_filters)}|"
        f"default_period={latest_completed}|position_len={len(visibility_dashboard.position_json)}"
    )
    print(
        f"{SERVICE_DASHBOARD_ID}|{service_dashboard.dashboard_title}|"
        f"charts={len(SERVICE_CHARTS)}|filters={len(service_filters)}|"
        f"default_period={latest_completed}|position_len={len(service_dashboard.position_json)}"
    )
