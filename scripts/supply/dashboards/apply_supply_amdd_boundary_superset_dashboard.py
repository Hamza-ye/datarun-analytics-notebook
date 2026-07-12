import json
from datetime import datetime

from superset.app import create_app


DATABASE_ID = 1
DASHBOARD_TITLE = "AMDD/Routine Boundary Investigation"
DASHBOARD_SLUG = "amdd-routine-boundary-investigation"
ISSUE_CHART_KEYS = {"open", "stockout", "near", "gap", "issue_summary", "queue"}


DATASETS = {
    "projection": {
        "schema": "supply_work",
        "table_name": "supply_amdd_routine_boundary_reporting_projection",
        "main_dttm_col": "business_month",
        "description": (
            "Task37 AMDD/routine boundary reporting projection. Calculates "
            "boundary-adjusted reporting quantities and investigation classes "
            "without mutating routine or AMDD source surfaces."
        ),
        "metrics": [
            ("projection_rows", "COUNT(*)", "Projection rows."),
            (
                "stockout_rows",
                "SUM(CASE WHEN stock_risk_status = 'stockout_candidate' THEN 1 ELSE 0 END)",
                "Rows classified as stockout candidates.",
            ),
            (
                "near_stockout_rows",
                "SUM(CASE WHEN stock_risk_status = 'near_stockout_one_period_candidate' THEN 1 ELSE 0 END)",
                "Rows classified as near-stockout candidates by the boundary model.",
            ),
            (
                "routine_negative_gap_rows",
                "SUM(CASE WHEN routine_negative_boundary_status = 'boundary_model_gap_remains_for_routine_negative' THEN 1 ELSE 0 END)",
                "Routine negative rows where the boundary model still leaves a gap.",
            ),
            (
                "routine_negative_covered_rows",
                "SUM(CASE WHEN routine_negative_boundary_status = 'boundary_model_covers_routine_negative' THEN 1 ELSE 0 END)",
                "Routine negative rows covered by the boundary model.",
            ),
            (
                "current_exceeds_boundary_rows",
                "SUM(CASE WHEN boundary_model_status = 'boundary_model_current_exceeds_boundary_available' THEN 1 ELSE 0 END)",
                "Rows where the current routine stocktake exceeds boundary available quantity.",
            ),
            (
                "product_or_uom_review_rows",
                "SUM(CASE WHEN product_or_uom_review_needed_flag THEN 1 ELSE 0 END)",
                "Rows carrying product or UOM review context.",
            ),
            (
                "boundary_available_quantity",
                "SUM(boundary_available_base_unit_quantity)",
                "Boundary available base-unit quantity.",
            ),
            (
                "boundary_adjusted_apparent_consumption_quantity",
                "SUM(boundary_adjusted_apparent_consumption_base_unit_quantity)",
                "Boundary-adjusted apparent consumption quantity.",
            ),
            (
                "unexplained_current_above_boundary_quantity",
                "SUM(unexplained_current_above_boundary_quantity)",
                "Current stock quantity above campaign boundary available quantity.",
            ),
        ],
    },
    "issue": {
        "schema": "supply_work",
        "table_name": "supply_amdd_routine_boundary_issue_queue",
        "main_dttm_col": "business_month",
        "description": (
            "Task37 analytics issue/action queue seed for monitoring, "
            "investigation, and future corrective-action workflows."
        ),
        "metrics": [
            ("issue_rows", "COUNT(*)", "Issue queue rows."),
            (
                "open_analytics_issues",
                "SUM(CASE WHEN issue_workflow_status = 'open_analytics_issue' THEN 1 ELSE 0 END)",
                "Actionable issue rows still open in analytics.",
            ),
            (
                "critical_issue_rows",
                "SUM(CASE WHEN issue_severity = 'critical' THEN 1 ELSE 0 END)",
                "Critical issue rows.",
            ),
            (
                "warning_issue_rows",
                "SUM(CASE WHEN issue_severity = 'warning' THEN 1 ELSE 0 END)",
                "Warning issue rows.",
            ),
            (
                "review_issue_rows",
                "SUM(CASE WHEN issue_severity = 'review' THEN 1 ELSE 0 END)",
                "Reference/product review issue rows.",
            ),
            (
                "context_issue_rows",
                "SUM(CASE WHEN issue_workflow_status = 'context_visible' THEN 1 ELSE 0 END)",
                "Context-only rows retained for interpretation.",
            ),
            (
                "stockout_candidate_issues",
                "SUM(CASE WHEN issue_class = 'stockout_candidate' THEN 1 ELSE 0 END)",
                "Stockout candidate issue rows.",
            ),
            (
                "near_stockout_candidate_issues",
                "SUM(CASE WHEN issue_class = 'near_stockout_one_period_candidate' THEN 1 ELSE 0 END)",
                "Near-stockout candidate issue rows.",
            ),
            (
                "routine_negative_gap_issues",
                "SUM(CASE WHEN issue_class = 'routine_negative_boundary_gap_remaining' THEN 1 ELSE 0 END)",
                "Routine negative rows where the boundary model leaves a gap.",
            ),
            (
                "affected_holders",
                "COUNT(DISTINCT stock_org_unit_uid)",
                "Distinct stock holders in the selected issue rows.",
            ),
            (
                "affected_products",
                "COUNT(DISTINCT product_key)",
                "Distinct products in the selected issue rows.",
            ),
        ],
    },
    "trace": {
        "schema": "supply_work",
        "table_name": "supply_amdd_routine_boundary_source_trace",
        "main_dttm_col": "business_month",
        "description": (
            "Task37 source trace companion. Links reporting projection values "
            "back to routine and AMDD handoff source rows."
        ),
        "metrics": [
            ("trace_rows", "COUNT(*)", "Source trace rows."),
            (
                "traced_reporting_rows",
                "COUNT(DISTINCT reporting_projection_key)",
                "Reporting projection rows with source trace.",
            ),
            (
                "trace_source_keys",
                "COUNT(DISTINCT source_handoff_key)",
                "Distinct handoff source keys represented in trace.",
            ),
            ("trace_quantity", "SUM(source_quantity)", "Source quantity in trace rows."),
        ],
    },
}

COLUMN_DESCRIPTIONS = {
    "reporting_projection_key": "Stable analytical key for the Task37 reporting projection row.",
    "issue_scope_key": "Stable analytical key for one issue class on one reporting projection row.",
    "boundary_source_trace_key": "Stable key for one source trace row.",
    "amdd_routine_campaign_boundary_interface_key": "Task36 boundary-interface row key used as Task37 input.",
    "activity_uid": "DataRun activity/campaign UID for the AMDD boundary.",
    "planned_start_date": "Accepted AMDD activity planned start date.",
    "planned_end_date": "Accepted AMDD activity planned end date.",
    "campaign_month": "Month containing the AMDD campaign start date.",
    "target_hf_code": "Routine target health-facility or holder code.",
    "target_hf_name": "Routine target health-facility or holder name.",
    "stock_org_unit_uid": "Org-unit UID used as the stock holder in the routine surface.",
    "stock_org_unit_code": "Org-unit code used as the stock holder in the routine surface.",
    "stock_org_unit_name": "Org-unit name used as the stock holder in the routine surface.",
    "product_key": "Mapped product key used by both routine and AMDD surfaces.",
    "product_family": "Product family grouping from the product/unit bridge.",
    "base_unit_key": "Base unit used for quantity comparison.",
    "previous_business_month": "Previous routine stocktake month in the inferred period window.",
    "business_month": "Current routine stocktake month and dashboard time column.",
    "campaign_period_relation": "Relationship between the routine period window and the AMDD campaign month.",
    "boundary_available_base_unit_quantity": "AMDD campaign-boundary available quantity plus routine top-up receipts in the routine window.",
    "boundary_adjusted_apparent_consumption_base_unit_quantity": "Reporting interpretation: boundary available quantity minus current routine stocktake quantity.",
    "unexplained_current_above_boundary_quantity": "Amount by which current stock exceeds boundary available quantity.",
    "routine_receipt_window_base_unit_quantity": "Routine receipt quantity observed inside the routine period window.",
    "current_snapshot_base_unit_quantity": "Current selected routine stocktake quantity.",
    "previous_snapshot_base_unit_quantity": "Previous selected routine stocktake quantity.",
    "routine_inferred_consumption_base_unit_quantity": "Routine-only inferred/apparent consumption value copied unchanged from the routine surface.",
    "amdd_campaign_boundary_available_quantity": "AMDD campaign-boundary available quantity from the accepted AMDD boundary interface.",
    "amdd_target_receipt_quantity": "AMDD target-holder receipt quantity.",
    "amdd_selected_on_arrival_quantity": "AMDD selected on-arrival/current consumable stocktake quantity.",
    "amdd_damaged_expired_removed_quantity": "Damaged/expired side evidence carried for legacy-stock cleanup context.",
    "amdd_match_status": "Holder/product/base-unit match status between routine and AMDD boundary evidence.",
    "boundary_model_status": "Deterministic boundary reporting model status.",
    "routine_negative_boundary_status": "How the boundary model relates to routine negative inferred values.",
    "stock_risk_status": "Stockout or near-stockout risk class from the boundary reporting model.",
    "reporting_issue_classes": "Array of issue/context classes exposed to BI and investigation workflows.",
    "recommended_investigation_lanes": "Array of suggested review lanes for monitoring staff.",
    "issue_class": "One issue or context class for an issue-queue row.",
    "issue_severity": "Issue severity used for dashboard prioritization.",
    "suggested_investigation_lane": "Suggested investigation lane for monitoring or specialist review.",
    "issue_workflow_status": "Analytics queue status; not a DataRun corrective-action submission.",
    "future_corrective_action_join_grain": "Suggested natural grain for future corrective-action overlays.",
    "source_role": "Role of the traced source row in the reported value.",
    "source_handoff_surface": "Accepted handoff table that provided this trace row.",
    "source_handoff_key": "Key of the accepted handoff source row.",
    "source_origin_surface": "Original observed/projection surface carried by the handoff.",
    "source_origin_key": "Original observed/projection key carried by the handoff.",
    "source_submission_uid": "Source submission UID where available.",
    "source_event_id": "Source event/detail ID where available.",
    "source_business_date": "Source business date where available.",
    "source_quantity": "Quantity carried by the trace row.",
    "source_status": "Status carried by the source handoff row.",
    "source_template_code": "AMDD source template code where available.",
}

COLUMN_LABELS = {
    "reporting_projection_key": "Projection Key",
    "issue_scope_key": "Issue Key",
    "boundary_source_trace_key": "Trace Key",
    "activity_uid": "Activity UID",
    "planned_start_date": "Campaign Start",
    "planned_end_date": "Campaign End",
    "campaign_month": "Campaign Month",
    "target_hf_code": "HF Code",
    "target_hf_name": "Health Facility",
    "stock_org_unit_uid": "Stock Holder UID",
    "stock_org_unit_code": "Stock Holder Code",
    "stock_org_unit_name": "Stock Holder",
    "product_key": "Product",
    "product_family": "Product Family",
    "base_unit_key": "Base Unit",
    "previous_business_month": "Previous Month",
    "business_month": "Business Month",
    "campaign_period_relation": "Campaign Relation",
    "boundary_available_base_unit_quantity": "Boundary Available",
    "boundary_adjusted_apparent_consumption_base_unit_quantity": "Boundary Apparent Consumption",
    "unexplained_current_above_boundary_quantity": "Current Above Boundary",
    "routine_receipt_window_base_unit_quantity": "Routine Top-up",
    "current_snapshot_base_unit_quantity": "Current Stocktake",
    "previous_snapshot_base_unit_quantity": "Previous Stocktake",
    "routine_inferred_consumption_base_unit_quantity": "Routine Inferred",
    "amdd_campaign_boundary_available_quantity": "AMDD Boundary Available",
    "amdd_target_receipt_quantity": "AMDD Receipt",
    "amdd_selected_on_arrival_quantity": "AMDD On-arrival Stock",
    "amdd_damaged_expired_removed_quantity": "Damaged/Expired Evidence",
    "amdd_match_status": "AMDD Match",
    "boundary_model_status": "Boundary Status",
    "routine_negative_boundary_status": "Routine Negative Status",
    "stock_risk_status": "Stock Risk",
    "reporting_issue_classes": "Issue Classes",
    "recommended_investigation_lanes": "Investigation Lanes",
    "issue_class": "Issue Class",
    "issue_severity": "Severity",
    "suggested_investigation_lane": "Investigation Lane",
    "issue_workflow_status": "Workflow Status",
    "future_corrective_action_join_grain": "Future Corrective Join Grain",
    "source_role": "Source Role",
    "source_handoff_surface": "Handoff Surface",
    "source_handoff_key": "Handoff Key",
    "source_origin_surface": "Origin Surface",
    "source_origin_key": "Origin Key",
    "source_submission_uid": "Submission UID",
    "source_event_id": "Event ID",
    "source_business_date": "Source Date",
    "source_quantity": "Source Quantity",
    "source_status": "Source Status",
    "source_template_code": "Template Code",
}

METRIC_LABELS = {
    "projection_rows": "Projection Rows",
    "stockout_rows": "Stockout Rows",
    "near_stockout_rows": "Near-stockout Rows",
    "routine_negative_gap_rows": "Routine Negative Gap Rows",
    "routine_negative_covered_rows": "Routine Negative Covered Rows",
    "current_exceeds_boundary_rows": "Current Exceeds Boundary Rows",
    "product_or_uom_review_rows": "Product/UOM Review Rows",
    "boundary_available_quantity": "Boundary Available Quantity",
    "boundary_adjusted_apparent_consumption_quantity": "Boundary Apparent Consumption",
    "unexplained_current_above_boundary_quantity": "Current Above Boundary Quantity",
    "issue_rows": "Issue Rows",
    "open_analytics_issues": "Open Analytics Issues",
    "critical_issue_rows": "Critical Issues",
    "warning_issue_rows": "Warning Issues",
    "review_issue_rows": "Review Issues",
    "context_issue_rows": "Context Rows",
    "stockout_candidate_issues": "Stockout Candidates",
    "near_stockout_candidate_issues": "Near-stockout Candidates",
    "routine_negative_gap_issues": "Routine Negative Gaps",
    "affected_holders": "Affected Holders",
    "affected_products": "Affected Products",
    "trace_rows": "Trace Rows",
    "traced_reporting_rows": "Traced Reporting Rows",
    "trace_source_keys": "Trace Source Keys",
    "trace_quantity": "Trace Quantity",
}


def metric(name, expression, description, table_id):
    from superset.connectors.sqla.models import SqlMetric

    return SqlMetric(
        metric_name=name,
        verbose_name=METRIC_LABELS.get(name, name.replace("_", " ").title()),
        table_id=table_id,
        expression=expression,
        description=description,
        d3format="",
    )


def temporal_filter(column_name):
    return {
        "clause": "WHERE",
        "comparator": "No filter",
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "isExtra": False,
        "isNew": False,
        "operator": "TEMPORAL_RANGE",
        "sqlExpression": None,
        "subject": column_name,
    }


def simple_metric(column_name, label, aggregate="SUM"):
    option_name = f"metric_{column_name}_{aggregate}".lower()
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


def base_params(dataset, viz_type):
    return {
        "datasource": f"{dataset.id}__table",
        "viz_type": viz_type,
        "adhoc_filters": [temporal_filter(dataset.main_dttm_col)],
    }


def big_number_params(dataset, metric_name):
    params = base_params(dataset, "big_number_total")
    params.update(
        {
            "metric": metric_name,
            "header_font_size": 0.35,
            "subheader_font_size": 0.12,
            "y_axis_format": "SMART_NUMBER",
        }
    )
    return params


def table_params(dataset, groupby, metrics, row_limit=500, order_metric=None):
    params = base_params(dataset, "table")
    params.update(
        {
            "all_columns": groupby,
            "allow_rearrange_columns": False,
            "groupby": groupby,
            "include_search": False,
            "metrics": metrics,
            "order_desc": True,
            "query_mode": "aggregate",
            "row_limit": row_limit,
            "server_pagination": False,
            "show_cell_bars": True,
            "show_totals": True,
            "table_timestamp_format": "smart_date",
            "timeseries_limit_metric": order_metric or metrics[0],
        }
    )
    return params


def trend_params(dataset, metrics):
    params = base_params(dataset, "echarts_timeseries_bar")
    params.update(
        {
            "granularity_sqla": dataset.main_dttm_col,
            "metrics": metrics,
            "row_limit": 10000,
            "show_legend": True,
            "time_grain_sqla": "P1M",
            "x_axis": dataset.main_dttm_col,
            "y_axis_format": "SMART_NUMBER",
        }
    )
    return params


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
        layout[chart_key] = chart_component(
            chart_id, row_id, column_id, width, height, slices
        )
        layout[column_id] = column_component(column_id, row_id, chart_key, width)
        column_ids.append(column_id)
    layout[row_id] = row_component(row_id, column_ids)
    return row_id


def dashboard_layout(chart_ids, slices):
    layout = {
        "DASHBOARD_VERSION_KEY": "v2",
        "HEADER_ID": {
            "children": [],
            "id": "HEADER_ID",
            "meta": {"text": DASHBOARD_TITLE},
            "type": "HEADER",
        },
        "ROOT_ID": {"children": ["GRID_ID"], "id": "ROOT_ID", "type": "ROOT"},
        "GRID_ID": {
            "children": [
                "ROW-kpis",
                "HEADER-action",
                "ROW-action",
                "HEADER-trend",
                "ROW-trend",
                "HEADER-queue",
                "ROW-queue",
                "DIVIDER-trace",
                "HEADER-trace",
                "ROW-trace",
            ],
            "id": "GRID_ID",
            "parents": ["ROOT_ID"],
            "type": "GRID",
        },
    }
    add_chart_row(
        layout,
        "ROW-kpis",
        [
            {"chart_id": chart_ids["open"], "width": 3, "height": 22},
            {"chart_id": chart_ids["stockout"], "width": 3, "height": 22},
            {"chart_id": chart_ids["near"], "width": 3, "height": 22},
            {"chart_id": chart_ids["gap"], "width": 3, "height": 22},
        ],
        slices,
    )
    layout["HEADER-action"] = header_component(
        "HEADER-action", "Issue Classes And Investigation Lanes"
    )
    add_chart_row(
        layout,
        "ROW-action",
        [
            {"chart_id": chart_ids["issue_summary"], "width": 12, "height": 48},
        ],
        slices,
    )
    layout["HEADER-trend"] = header_component("HEADER-trend", "Boundary Status By Month")
    add_chart_row(
        layout,
        "ROW-trend",
        [
            {"chart_id": chart_ids["trend"], "width": 12, "height": 44},
        ],
        slices,
    )
    layout["HEADER-queue"] = header_component("HEADER-queue", "HF/Product Investigation Queue")
    add_chart_row(
        layout,
        "ROW-queue",
        [
            {"chart_id": chart_ids["queue"], "width": 12, "height": 74},
        ],
        slices,
    )
    layout["DIVIDER-trace"] = divider_component("DIVIDER-trace")
    layout["HEADER-trace"] = header_component("HEADER-trace", "Source Trace Coverage")
    add_chart_row(
        layout,
        "ROW-trace",
        [
            {"chart_id": chart_ids["trace"], "width": 12, "height": 46},
        ],
        slices,
    )
    return layout


def native_filter(filter_id, name, targets, chart_ids, default=None):
    def default_mask(column_name, value):
        if value is None:
            return {"extraFormData": {}, "filterState": {}, "ownState": {}}
        return {
            "extraFormData": {
                "filters": [{"col": column_name, "op": "IN", "val": [value]}]
            },
            "filterState": {"label": value, "value": [value]},
            "ownState": {},
        }

    return {
        "id": filter_id,
        "type": "NATIVE_FILTER",
        "name": name,
        "filterType": "filter_select",
        "description": f"Dashboard filter for {name.lower()}.",
        "targets": [
            {"datasetId": dataset_id, "column": {"name": column_name}}
            for dataset_id, column_name in targets
        ],
        "scope": {"rootPath": ["ROOT_ID"], "excluded": []},
        "controlValues": {
            "enableEmptyFilter": False,
            "defaultToFirstItem": False,
            "creatable": True,
            "multiSelect": True,
            "searchAllOptions": True,
            "inverseSelection": False,
        },
        "defaultDataMask": default_mask(targets[0][1], default),
        "cascadeParentIds": [],
        "sortMetric": None,
        "chartsInScope": chart_ids,
        "tabsInScope": [],
    }


def dashboard_metadata(chart_ids, datasets):
    all_ids = list(chart_ids.values())
    issue_chart_ids = [
        chart_id for key, chart_id in chart_ids.items() if key in ISSUE_CHART_KEYS
    ]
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
        "native_filter_configuration": [
            native_filter(
                "NATIVE_FILTER-business-month",
                "Business Month",
                [
                    (datasets["projection"].id, "business_month"),
                    (datasets["issue"].id, "business_month"),
                    (datasets["trace"].id, "business_month"),
                ],
                all_ids,
            ),
            native_filter(
                "NATIVE_FILTER-product",
                "Product",
                [
                    (datasets["projection"].id, "product_key"),
                    (datasets["issue"].id, "product_key"),
                    (datasets["trace"].id, "product_key"),
                ],
                all_ids,
            ),
            native_filter(
                "NATIVE_FILTER-severity",
                "Issue Severity",
                [(datasets["issue"].id, "issue_severity")],
                issue_chart_ids,
            ),
        ],
        "global_chart_configuration": {
            "scope": {"rootPath": ["ROOT_ID"], "excluded": []},
            "chartsInScope": all_ids,
        },
        "chart_configuration": {
            str(chart_id): {
                "id": chart_id,
                "crossFilters": {
                    "scope": "global",
                    "chartsInScope": [
                        other_id for other_id in all_ids if other_id != chart_id
                    ],
                },
            }
            for chart_id in all_ids
        },
    }


SUPPLY_CSS = """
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


def get_admin_id(db):
    from superset import security_manager

    admin = security_manager.find_user(username="admin")
    return admin.id if admin else None


def upsert_dataset(db, spec, admin_id):
    from superset.connectors.sqla.models import SqlaTable

    dataset = (
        db.session.query(SqlaTable)
        .filter(
            SqlaTable.database_id == DATABASE_ID,
            SqlaTable.schema == spec["schema"],
            SqlaTable.table_name == spec["table_name"],
        )
        .order_by(SqlaTable.id)
        .first()
    )
    if dataset is None:
        dataset = SqlaTable(
            database_id=DATABASE_ID,
            schema=spec["schema"],
            table_name=spec["table_name"],
            created_by_fk=admin_id,
            changed_by_fk=admin_id,
        )
        db.session.add(dataset)
        db.session.flush()
    dataset.description = spec["description"]
    dataset.main_dttm_col = spec["main_dttm_col"]
    dataset.is_sqllab_view = False
    dataset.changed_by_fk = admin_id
    dataset.changed_on = datetime.utcnow()
    dataset.fetch_metadata()

    for column in dataset.columns:
        if column.column_name in {
            "business_month",
            "previous_business_month",
            "planned_start_date",
            "planned_end_date",
            "campaign_month",
            "source_business_date",
        }:
            column.is_dttm = True
        column.description = COLUMN_DESCRIPTIONS.get(
            column.column_name,
            column.description
            or column.column_name.replace("_", " ").capitalize(),
        )
        if hasattr(column, "verbose_name"):
            column.verbose_name = COLUMN_LABELS.get(column.column_name)

    existing = {m.metric_name: m for m in dataset.metrics}
    keep_names = set()
    for name, expression, description in spec["metrics"]:
        keep_names.add(name)
        m = existing.get(name)
        if m is None:
            m = metric(name, expression, description, dataset.id)
            db.session.add(m)
        m.expression = expression
        if hasattr(m, "verbose_name"):
            m.verbose_name = METRIC_LABELS.get(
                name, name.replace("_", " ").title()
            )
        m.description = description
        m.metric_type = "EXPRESSION"
        m.d3format = ""
    db.session.flush()
    return dataset


def upsert_chart(db, title, dataset, viz_type, params, admin_id, description=""):
    from superset.models.slice import Slice

    chart = (
        db.session.query(Slice)
        .filter(Slice.slice_name == title)
        .order_by(Slice.id)
        .first()
    )
    if chart is None:
        chart = Slice(
            slice_name=title,
            viz_type=viz_type,
            datasource_id=dataset.id,
            datasource_type="table",
            datasource_name=dataset.table_name,
            created_by_fk=admin_id,
            changed_by_fk=admin_id,
        )
        db.session.add(chart)
        db.session.flush()
    chart.slice_name = title
    chart.viz_type = viz_type
    chart.datasource_id = dataset.id
    chart.datasource_type = "table"
    chart.datasource_name = dataset.table_name
    chart.params = json.dumps(params, sort_keys=True)
    chart.query_context = None
    chart.description = description
    chart.changed_by_fk = admin_id
    chart.changed_on = datetime.utcnow()
    return chart


def upsert_dashboard(db, chart_ids, slices, datasets, admin_id):
    from superset.models.dashboard import Dashboard

    dashboard = (
        db.session.query(Dashboard)
        .filter(Dashboard.dashboard_title == DASHBOARD_TITLE)
        .order_by(Dashboard.id)
        .first()
    )
    if dashboard is None:
        dashboard = (
            db.session.query(Dashboard)
            .filter(Dashboard.slug == DASHBOARD_SLUG)
            .order_by(Dashboard.id)
            .first()
        )
    if dashboard is None:
        dashboard = Dashboard(
            dashboard_title=DASHBOARD_TITLE,
            slug=DASHBOARD_SLUG,
            published=True,
            created_by_fk=admin_id,
            changed_by_fk=admin_id,
        )
        db.session.add(dashboard)
        db.session.flush()
    dashboard.dashboard_title = DASHBOARD_TITLE
    dashboard.slug = DASHBOARD_SLUG
    dashboard.published = True
    dashboard.description = (
        "AMDD/routine boundary investigative dashboard over Task37 reporting "
        "projection, source trace, and issue queue."
    )
    dashboard.css = SUPPLY_CSS
    dashboard.position_json = json.dumps(dashboard_layout(chart_ids, slices))
    dashboard.json_metadata = json.dumps(dashboard_metadata(chart_ids, datasets))
    dashboard.slices = [slices[chart_id] for chart_id in chart_ids.values()]
    dashboard.changed_by_fk = admin_id
    dashboard.changed_on = datetime.utcnow()
    return dashboard


app = create_app()

with app.app_context():
    from superset import db

    admin_id = get_admin_id(db)
    datasets = {
        key: upsert_dataset(db, spec, admin_id) for key, spec in DATASETS.items()
    }

    issue = datasets["issue"]
    projection = datasets["projection"]
    trace = datasets["trace"]

    chart_specs = {
        "open": (
            "AMDD Boundary - Open Analytics Issues",
            issue,
            "big_number_total",
            big_number_params(issue, "open_analytics_issues"),
        ),
        "stockout": (
            "AMDD Boundary - Stockout Candidates",
            issue,
            "big_number_total",
            big_number_params(issue, "stockout_candidate_issues"),
        ),
        "near": (
            "AMDD Boundary - Near Stockout Candidates",
            issue,
            "big_number_total",
            big_number_params(issue, "near_stockout_candidate_issues"),
        ),
        "gap": (
            "AMDD Boundary - Routine Negative Gaps",
            issue,
            "big_number_total",
            big_number_params(issue, "routine_negative_gap_issues"),
        ),
        "issue_summary": (
            "AMDD Boundary - Issue Class Summary",
            issue,
            "table",
            table_params(
                issue,
                [
                    "issue_severity",
                    "issue_workflow_status",
                    "issue_class",
                    "suggested_investigation_lane",
                ],
                [
                    "issue_rows",
                    "affected_holders",
                    "affected_products",
                    "open_analytics_issues",
                    "context_issue_rows",
                ],
                row_limit=200,
                order_metric="issue_rows",
            ),
        ),
        "trend": (
            "AMDD Boundary - Monthly Risk And Review",
            projection,
            "echarts_timeseries_bar",
            trend_params(
                projection,
                [
                    "stockout_rows",
                    "near_stockout_rows",
                    "routine_negative_gap_rows",
                    "current_exceeds_boundary_rows",
                    "product_or_uom_review_rows",
                ],
            ),
        ),
        "queue": (
            "AMDD Boundary - HF Product Investigation Queue",
            issue,
            "table",
            table_params(
                issue,
                [
                    "business_month",
                    "stock_org_unit_name",
                    "target_hf_code",
                    "product_key",
                    "issue_severity",
                    "issue_class",
                    "suggested_investigation_lane",
                    "issue_workflow_status",
                ],
                [
                    "issue_rows",
                    simple_metric(
                        "current_snapshot_base_unit_quantity", "Current stock"
                    ),
                    simple_metric(
                        "boundary_available_base_unit_quantity",
                        "Boundary available",
                    ),
                    simple_metric(
                        "unexplained_current_above_boundary_quantity",
                        "Current above boundary",
                    ),
                    simple_metric(
                        "routine_inferred_consumption_base_unit_quantity",
                        "Routine inferred",
                    ),
                ],
                row_limit=500,
                order_metric="issue_rows",
            ),
        ),
        "trace": (
            "AMDD Boundary - Source Trace Coverage",
            trace,
            "table",
            table_params(
                trace,
                ["source_role", "source_handoff_surface", "source_status"],
                ["trace_rows", "traced_reporting_rows", "trace_source_keys", "trace_quantity"],
                row_limit=200,
                order_metric="trace_rows",
            ),
        ),
    }

    slices = {}
    chart_ids = {}
    for key, (title, dataset, viz_type, params) in chart_specs.items():
        chart = upsert_chart(db, title, dataset, viz_type, params, admin_id)
        slices[chart.id] = chart
        chart_ids[key] = chart.id

    dashboard = upsert_dashboard(db, chart_ids, slices, datasets, admin_id)
    db.session.commit()

    print("SUPPLY_AMDD_BOUNDARY_DASHBOARD")
    print(f"dashboard_id={dashboard.id}")
    print(f"dashboard_slug={dashboard.slug}")
    print(f"dashboard_url=/superset/dashboard/{dashboard.id}/")
    for key, dataset in datasets.items():
        print(f"dataset_{key}_id={dataset.id}|table={dataset.table_name}")
    for key, chart_id in chart_ids.items():
        print(f"chart_{key}_id={chart_id}")
