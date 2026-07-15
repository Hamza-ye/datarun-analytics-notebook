"""Create or update the unpublished July 2026 LSM operations dashboard.

The script uses the checked Superset datasets and preserves every chart type
declared by the dashboard specification. It does not create threshold grades,
inventory balances, causal entomology claims, or a dashboard-wide time filter.
"""

import json
from datetime import datetime

from superset.app import create_app


DATABASE_ID = 1
SCHEMA = "lsm_work"
DASHBOARD_TITLE = "LSM July 2026 - Daily Operations"
DASHBOARD_SLUG = "lsm-july-2026-daily-operations"

DATASET_NAMES = {
    "submission": "lsm_submission_status_workday",
    "field": "lsm_field_progress_workday",
    "supervision": "lsm_supervision_progress_workday",
    "larvicide": "lsm_larvicide_reported_workday",
    "entomology": "lsm_entomology_observation_summary",
    "quality": "lsm_data_quality_issue",
    "intervention": "lsm_field_intervention_workday",
}


def temporal_filter(column):
    return {
        "clause": "WHERE",
        "comparator": "No filter",
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "isExtra": False,
        "isNew": False,
        "operator": "TEMPORAL_RANGE",
        "sqlExpression": None,
        "subject": column,
    }


def simple_metric(column, label=None, aggregate="SUM"):
    return {
        "aggregate": aggregate,
        "column": {"column_name": column},
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "hasCustomLabel": bool(label),
        "label": label or f"{aggregate}({column})",
        "optionName": f"metric_{column}_{aggregate}".lower(),
        "sqlExpression": None,
    }


def base_params(dataset, viz_type):
    return {
        "datasource": f"{dataset.id}__table",
        "viz_type": viz_type,
        "adhoc_filters": [],
        "row_limit": 10000,
    }


def raw_table(dataset, columns, row_limit=1000):
    params = base_params(dataset, "table")
    params.update(
        {
            "all_columns": columns,
            "allow_rearrange_columns": True,
            "include_search": True,
            "order_by_cols": [],
            "query_mode": "raw",
            "row_limit": row_limit,
            "server_pagination": False,
            "show_cell_bars": True,
            "show_totals": False,
            "table_timestamp_format": "smart_date",
        }
    )
    return params


def aggregate_table(dataset, groupby, metrics, row_limit=1000):
    params = base_params(dataset, "table")
    params.update(
        {
            "all_columns": groupby,
            "allow_rearrange_columns": True,
            "groupby": groupby,
            "include_search": True,
            "metrics": metrics,
            "order_desc": True,
            "query_mode": "aggregate",
            "row_limit": row_limit,
            "server_pagination": False,
            "show_cell_bars": True,
            "show_totals": False,
            "table_timestamp_format": "smart_date",
            "timeseries_limit_metric": metrics[0],
        }
    )
    return params


def bar_chart(
    dataset,
    x_axis,
    metrics,
    groupby=None,
    stack=False,
    temporal=False,
    y_axis_format="SMART_NUMBER",
):
    params = base_params(dataset, "echarts_timeseries_bar")
    params.update(
        {
            "emit_filter": True,
            "groupby": groupby or [],
            "metrics": metrics,
            "orientation": "vertical",
            "row_limit": 10000,
            "show_legend": True,
            "stack": "Stack" if stack else None,
            "x_axis": x_axis,
            "y_axis_format": y_axis_format,
        }
    )
    if temporal:
        params.update(
            {
                "granularity_sqla": x_axis,
                "time_grain_sqla": "P1D",
                "adhoc_filters": [temporal_filter(x_axis)],
                "x_axis_time_format": "smart_date",
            }
        )
    return params


def line_chart(dataset, x_axis, metrics, groupby=None, y_axis_format="SMART_NUMBER"):
    params = base_params(dataset, "echarts_timeseries_line")
    params.update(
        {
            "adhoc_filters": [temporal_filter(x_axis)],
            "emit_filter": True,
            "granularity_sqla": x_axis,
            "groupby": groupby or [],
            "metrics": metrics,
            "row_limit": 10000,
            "show_legend": True,
            "time_grain_sqla": "P1D",
            "x_axis": x_axis,
            "x_axis_time_format": "smart_date",
            "y_axis_format": y_axis_format,
        }
    )
    return params


def mixed_chart(dataset):
    params = base_params(dataset, "mixed_timeseries")
    params.update(
        {
            "x_axis": "workday_date",
            "time_grain_sqla": "P1D",
            "metrics": [
                "breeding_source_details",
                "reported_breeding_habitats",
                simple_metric(
                    "indoor_lsm_detail_count", "Indoor LSM details"
                ),
                simple_metric(
                    "sample_collected_detail_count", "Samples collected"
                ),
            ],
            "groupby": [],
            "adhoc_filters": [temporal_filter("workday_date")],
            "metrics_b": [
                simple_metric(
                    "larval_presence_answered_detail_count",
                    "Larval presence answered",
                ),
                simple_metric(
                    "larval_positive_detail_count", "Larval positive details"
                ),
            ],
            "groupby_b": [],
            "adhoc_filters_b": [temporal_filter("workday_date")],
            "row_limit": 10000,
            "row_limit_b": 10000,
            "seriesType": "bar",
            "seriesTypeB": "line",
            "yAxisIndexB": 1,
            "show_legend": True,
            "legendType": "scroll",
            "legendOrientation": "top",
            "x_axis_time_format": "smart_date",
            "rich_tooltip": True,
            "showTooltipTotal": True,
            "y_axis_format": "SMART_NUMBER",
            "y_axis_format_secondary": "SMART_NUMBER",
            "y_axis_bounds": [None, None],
            "y_axis_bounds_secondary": [None, None],
            "zoomable": True,
        }
    )
    return params


def chart_specs(datasets):
    submission = datasets["submission"]
    field = datasets["field"]
    supervision = datasets["supervision"]
    larvicide = datasets["larvicide"]
    entomology = datasets["entomology"]
    quality = datasets["quality"]
    intervention = datasets["intervention"]

    return {
        "R01": (
            "Operational Freshness By Form And Team",
            submission,
            "table",
            raw_table(
                submission,
                [
                    "template_code",
                    "operational_role",
                    "operational_supervisor_team_name",
                    "reporting_team_name",
                    "workday_date",
                    "workday_code",
                    "reporting_status",
                    "production_submission_count",
                    "latest_source_date",
                    "latest_submission_created_date",
                    "latest_start_entry_time",
                    "latest_finished_entry_time",
                    "metric_quality_status",
                ],
            ),
            "R01. Operational freshness uses selected workday/source/submission/start/finish times only; zero rows are not lateness grades.",
        ),
        "R02": (
            "Configured And Observed Team-Workdays",
            submission,
            "echarts_timeseries_bar",
            bar_chart(
                submission,
                "workday_date",
                ["observed_reporting_teams", "not_yet_observed_team_workdays"],
                stack=True,
                temporal=True,
            ),
            "R02. Observed plus not-yet-observed stacked segments reconcile to configured reporting teams without a timeliness grade.",
        ),
        "R03": (
            "Production Submissions By Form And Workday",
            submission,
            "echarts_timeseries_bar",
            bar_chart(
                submission,
                "workday_date",
                ["production_submissions"],
                groupby=["template_code"],
                temporal=True,
            ),
            "R03. Production submissions by selected operational workday and form.",
        ),
        "R04": (
            "Readiness And Reporting Matrix",
            submission,
            "table",
            raw_table(
                submission,
                [
                    "template_code",
                    "operational_role",
                    "operational_supervisor_team_name",
                    "reporting_team_name",
                    "workday_date",
                    "configured_current_team_flag",
                    "configured_assignment_count",
                    "configured_target_count",
                    "go_live_target_count",
                    "live_target_count",
                    "production_submission_count",
                    "reporting_status",
                    "metric_quality_status",
                ],
            ),
            "R04. Zero-safe readiness and reporting matrix; configured, snapshot, and live scope remain distinct.",
        ),
        "F01": (
            "Snapshot And Live Cumulative Progress",
            field,
            "echarts_timeseries_line",
            line_chart(
                field,
                "workday_date",
                ["snapshot_progress_ratio", "live_progress_ratio"],
                y_axis_format=".2%",
            ),
            "F01. Ratio-of-sums cumulative progress; stable snapshot and current live scope are separate series.",
        ),
        "F02": (
            "Daily Targets Worked",
            field,
            "echarts_timeseries_bar",
            bar_chart(
                field,
                "workday_date",
                [
                    "daily_targets_worked",
                    simple_metric(
                        "daily_snapshot_target_count", "Snapshot targets worked"
                    ),
                    simple_metric(
                        "daily_live_target_count", "Live targets worked"
                    ),
                ],
                temporal=True,
            ),
            "F02. Daily distinct targets remain separate from snapshot/live membership context.",
        ),
        "F03": (
            "Field Team Progress Review",
            field,
            "table",
            raw_table(
                field,
                [
                    "operational_supervisor_team_name",
                    "field_team_name",
                    "governorate_name",
                    "district_name",
                    "workday_date",
                    "go_live_target_count",
                    "live_target_count",
                    "daily_distinct_target_count",
                    "cumulative_snapshot_target_count",
                    "cumulative_live_target_count",
                    "cumulative_snapshot_progress_ratio",
                    "production_submission_count",
                    "breeding_source_detail_count",
                    "median_form_entry_seconds",
                    "latest_submission_created_date",
                    "metric_quality_status",
                ],
            ),
            "F03. Direct field evidence for normal team/supervisor feedback; no ranking or threshold grade.",
        ),
        "F04": (
            "Field Workload And Reported Outputs",
            field,
            "mixed_timeseries",
            mixed_chart(field),
            "F04. Native mixed time series: workload bars and larval-answer/positive lines by selected operational date.",
        ),
        "F05": (
            "Intervention Mix",
            intervention,
            "echarts_timeseries_bar",
            bar_chart(
                intervention,
                "workday_date",
                [simple_metric("intervention_detail_count", "Intervention details")],
                groupby=["intervention_code"],
                stack=True,
                temporal=True,
            ),
            "F05. Field intervention details by selected workday and intervention code; empty is valid before field production.",
        ),
        "F06": (
            "Form Entry Duration And Time Issues",
            field,
            "table",
            raw_table(
                field,
                [
                    "field_team_name",
                    "governorate_name",
                    "district_name",
                    "workday_date",
                    "median_form_entry_seconds",
                    "minimum_form_entry_seconds",
                    "maximum_form_entry_seconds",
                    "form_entry_time_issue_count",
                    "latest_source_date",
                    "latest_submission_created_date",
                    "latest_start_entry_time",
                    "latest_finished_entry_time",
                ],
            ),
            "F06. Operational form-entry duration and time diagnostics using business/source/submission/form times only.",
        ),
        "S01": (
            "Supervisor Reporting Coverage",
            supervision,
            "echarts_timeseries_bar",
            bar_chart(
                supervision,
                "workday_date",
                [
                    "expected_managed_teams",
                    "reported_managed_teams",
                    "missing_managed_teams",
                ],
                groupby=["operational_supervisor_team_name"],
                temporal=True,
            ),
            "S01. Expected, reported, and missing managed-team visibility by supervisor/workday; not a performance grade.",
        ),
        "S02": (
            "Supervisor And Direct Progress Comparison",
            supervision,
            "table",
            raw_table(
                supervision,
                [
                    "operational_supervisor_team_name",
                    "field_team_name",
                    "workday_date",
                    "reported_cumulative_covered_villages",
                    "reported_cumulative_remaining_villages",
                    "source_reported_performance_ratio",
                    "derived_reported_covered_ratio",
                    "source_minus_derived_reported_ratio",
                    "direct_go_live_target_count",
                    "direct_cumulative_snapshot_target_count",
                    "direct_cumulative_snapshot_progress_percent",
                    "reported_covered_minus_direct_snapshot_targets",
                    "reconciliation_status",
                    "metric_quality_status",
                ],
            ),
            "S02. Source-reported, derived, and direct-field progress remain separate at supervisor/team/workday grain.",
        ),
        "S03": (
            "Supervisor Report Ratio Difference",
            supervision,
            "table",
            raw_table(
                supervision,
                [
                    "operational_supervisor_team_name",
                    "field_team_name",
                    "workday_date",
                    "source_reported_performance_ratio",
                    "derived_reported_covered_ratio",
                    "source_minus_derived_reported_ratio",
                    "observation_status",
                    "metric_quality_status",
                ],
            ),
            "S03. Accepted table presentation of the signed source-minus-derived ratio; no threshold coloring.",
        ),
        "S04": (
            "Team Progress For Management Feedback",
            supervision,
            "table",
            raw_table(
                supervision,
                [
                    "operational_supervisor_team_name",
                    "field_team_name",
                    "workday_date",
                    "observation_status",
                    "reconciliation_status",
                    "direct_cumulative_snapshot_target_count",
                    "direct_go_live_target_count",
                    "direct_production_submission_count",
                    "direct_breeding_source_detail_count",
                    "latest_report_submission_created_date",
                    "latest_direct_submission_created_date",
                    "metric_quality_status",
                ],
            ),
            "S04. Team progress evidence for ordinary management feedback; missing observation is sorted visibly, not scored.",
        ),
        "S05": (
            "Reported Management Outputs",
            supervision,
            "table",
            raw_table(
                supervision,
                [
                    "operational_supervisor_team_name",
                    "field_team_name",
                    "workday_date",
                    "temporarily_managed_habitats",
                    "permanently_managed_habitats",
                    "habitats_requiring_heavy_equipment",
                    "initiatively_managed_habitats",
                    "local_authorities_managed_habitats",
                    "total_tires_collected",
                    "community_initiative_teams",
                    "community_initiative_team_members",
                    "observation_status",
                ],
            ),
            "S05. Raw supervisor-reported management outputs; interpretation remains pending Day-1 calibration.",
        ),
        "L01": (
            "Larvicide Reported Quantities",
            larvicide,
            "table",
            aggregate_table(
                larvicide,
                [
                    "workday_date",
                    "larvicide_name",
                    "submitted_unit_name",
                    "base_unit_code",
                    "movement_name",
                ],
                ["native_reported_quantity", "normalized_reported_quantity"],
            ),
            "L01. Accepted unit-safe table: native and normalized reported quantities are visibly separate; not an inventory balance.",
        ),
        "L02": (
            "Larvicide Movement Reporting Context",
            larvicide,
            "table",
            raw_table(
                larvicide,
                [
                    "operational_supervisor_team_name",
                    "field_team_name",
                    "workday_date",
                    "larvicide_name",
                    "submitted_unit_name",
                    "base_unit_code",
                    "movement_name",
                    "reported_opening_native_quantity",
                    "reported_delivered_native_quantity",
                    "reported_consumed_native_quantity",
                    "reported_remaining_native_quantity",
                    "reported_returned_native_quantity",
                    "reported_closing_native_quantity",
                    "reported_single_field_normalized_quantity",
                    "observation_status",
                    "metric_quality_status",
                ],
            ),
            "L02. Reported movement context; warehouse opening/closing legitimately omit selected team and are not a custody ledger.",
        ),
        "L03": (
            "Larvicide Reporting Diagnostics",
            larvicide,
            "table",
            aggregate_table(
                larvicide,
                [
                    "larvicide_name",
                    "submitted_unit_name",
                    "base_unit_code",
                    "movement_name",
                ],
                [
                    "larvicide_diagnostic_rows",
                    simple_metric("authority_warning_row_count", "Authority warnings"),
                ],
            ),
            "L03. Accepted diagnostic table; field-applicability warnings are not inventory variance.",
        ),
        "E01": (
            "Entomology Visits And Detail Activity",
            entomology,
            "echarts_timeseries_bar",
            bar_chart(
                entomology,
                "entomology_phase",
                [
                    "entomology_visits",
                    simple_metric("habitat_detail_count", "Habitat details"),
                    simple_metric(
                        "adult_classification_detail_count",
                        "Adult classification details",
                    ),
                ],
                groupby=["entomology_form_role"],
            ),
            "E01. Visits and detail activity retain entomology phase and form.",
        ),
        "E02": (
            "Entomology Positivity Measures",
            entomology,
            "echarts_timeseries_bar",
            bar_chart(
                entomology,
                "entomology_phase",
                [
                    "habitat_positivity_ratio",
                    "entomology_larval_positivity_ratio",
                    "adult_positivity_ratio",
                ],
                groupby=["entomology_form_role"],
                y_axis_format=".2%",
            ),
            "E02. Ratio-of-sums positivity by phase/form; incompatible contexts remain null rather than blended.",
        ),
        "E03": (
            "Entomology Observation Summary",
            entomology,
            "table",
            raw_table(
                entomology,
                [
                    "entomology_phase",
                    "entomology_form_role",
                    "template_code",
                    "surveillance_type_name",
                    "indoor_surveillance_mode_name",
                    "mosquito_collection_method_name",
                    "fixed_station_name",
                    "target_org_unit_name",
                    "governorate_name",
                    "district_name",
                    "operational_supervisor_team_name",
                    "submitting_team_name",
                    "visit_count",
                    "total_detail_count",
                    "habitats_explored_count",
                    "habitats_positive_count",
                    "adult_mosquitoes_collected",
                    "species_observation_detail_count",
                    "latest_source_date",
                    "metric_quality_status",
                ],
            ),
            "E03. Phase/form/surveillance/station/target/team observation summary with no causal-effect label.",
        ),
        "E04": (
            "Collected Adults And Habitat Observations",
            entomology,
            "echarts_timeseries_bar",
            bar_chart(
                entomology,
                "entomology_phase",
                [
                    "adult_mosquitoes_collected",
                    simple_metric("fed_mosquitoes", "Fed mosquitoes"),
                    simple_metric("gravid_mosquitoes", "Gravid mosquitoes"),
                    simple_metric("habitats_explored_count", "Habitats explored"),
                    simple_metric("habitats_positive_count", "Habitats positive"),
                    simple_metric(
                        "reported_breeding_habitat_count",
                        "Reported breeding habitats",
                    ),
                ],
                groupby=["entomology_form_role"],
            ),
            "E04. Collected adults and habitat observations retain phase and compatible form context.",
        ),
        "Q01": (
            "Open Data Quality Issues",
            quality,
            "echarts_timeseries_bar",
            bar_chart(
                quality,
                "issue_family",
                ["open_issue_rows"],
                groupby=["issue_code", "issue_severity"],
            ),
            "Q01. Open issue rows by family/code/severity; warnings are visible and not blended into a score.",
        ),
        "Q02": (
            "Data Quality Drill-Through",
            quality,
            "table",
            raw_table(
                quality,
                [
                    "issue_family",
                    "issue_code",
                    "issue_severity",
                    "issue_detail",
                    "operational_role",
                    "template_uid",
                    "workday_code",
                    "source_date",
                    "production_classification",
                    "entomology_phase",
                    "supervisor_team_uid",
                    "submitting_team_uid",
                    "selected_team_uid",
                    "target_org_unit_uid",
                    "submission_uid",
                    "detail_event_id",
                    "lineage_type",
                    "lineage_key",
                    "issue_value_text",
                    "issue_value_number",
                    "submission_created_date",
                ],
            ),
            "Q02. Stable issue and source lineage drill-through.",
        ),
    }


def get_admin():
    from superset import security_manager

    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise RuntimeError("Superset admin user not found")
    return admin


def load_datasets(db):
    from superset.connectors.sqla.models import SqlaTable

    datasets = {}
    for key, name in DATASET_NAMES.items():
        matches = (
            db.session.query(SqlaTable)
            .filter(
                SqlaTable.database_id == DATABASE_ID,
                SqlaTable.schema == SCHEMA,
                SqlaTable.table_name == name,
            )
            .order_by(SqlaTable.id)
            .all()
        )
        if len(matches) != 1:
            raise RuntimeError(
                f"expected one Superset dataset for {SCHEMA}.{name}, "
                f"found {[item.id for item in matches]}"
            )
        datasets[key] = matches[0]
    return datasets


def upsert_chart(db, code, spec, admin):
    from superset.models.slice import Slice

    title, dataset, viz_type, params, description = spec
    admin_id = admin.id
    matches = (
        db.session.query(Slice)
        .filter(Slice.slice_name == title)
        .order_by(Slice.id)
        .all()
    )
    if len(matches) > 1:
        raise RuntimeError(f"duplicate charts for {title}: {[item.id for item in matches]}")
    if matches:
        chart = matches[0]
    else:
        chart = Slice(
            slice_name=title,
            datasource_id=dataset.id,
            datasource_type="table",
            datasource_name=dataset.table_name,
            viz_type=viz_type,
            created_by_fk=admin_id,
            changed_by_fk=admin_id,
        )
        db.session.add(chart)
        db.session.flush()

    params["slice_id"] = chart.id
    serialized_params = json.dumps(params, sort_keys=True)
    params_changed = chart.params != serialized_params
    chart.slice_name = title
    chart.datasource_id = dataset.id
    chart.datasource_type = "table"
    chart.datasource_name = dataset.table_name
    chart.viz_type = viz_type
    chart.params = serialized_params
    if params_changed:
        chart.query_context = None
    chart.description = f"{code}. {description}"
    chart.changed_by_fk = admin_id
    chart.changed_on = datetime.utcnow()
    chart.owners = [admin]
    return chart


def chart_component(chart, row_id, column_id, width=6, height=44):
    return {
        "children": [],
        "id": f"CHART-{chart.id}",
        "meta": {
            "chartId": chart.id,
            "height": height,
            "sliceName": chart.slice_name,
            "uuid": str(chart.uuid),
            "width": width,
        },
        "parents": ["ROOT_ID", "GRID_ID", row_id, column_id],
        "type": "CHART",
    }


def row_component(row_id, child_ids):
    return {
        "children": child_ids,
        "id": row_id,
        "meta": {"background": "BACKGROUND_TRANSPARENT"},
        "parents": ["ROOT_ID", "GRID_ID"],
        "type": "ROW",
    }


def column_component(column_id, row_id, child_id, width):
    return {
        "children": [child_id],
        "id": column_id,
        "meta": {"background": "BACKGROUND_TRANSPARENT", "width": width},
        "parents": ["ROOT_ID", "GRID_ID", row_id],
        "type": "COLUMN",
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


def markdown_component(component_id, row_id, text, height=18):
    return {
        "children": [],
        "id": component_id,
        "meta": {"code": text, "height": height, "width": 12},
        "parents": ["ROOT_ID", "GRID_ID", row_id],
        "type": "MARKDOWN",
    }


def add_chart_row(layout, row_id, codes, charts, height=44):
    width = 12 if len(codes) == 1 else 6 if len(codes) == 2 else 4
    children = []
    for index, code in enumerate(codes, start=1):
        chart = charts[code]
        column_id = f"{row_id}-COLUMN-{index}"
        chart_id = f"CHART-{chart.id}"
        layout[chart_id] = chart_component(
            chart, row_id, column_id, width=width, height=height
        )
        layout[column_id] = column_component(
            column_id, row_id, chart_id, width
        )
        children.append(column_id)
    layout[row_id] = row_component(row_id, children)


BANNER = """
<div style="border-left: 5px solid #1f77b4; padding: 10px 16px;">
<strong>Zero means no observed production row for the selected scope/workday.</strong>
It is not a lateness or performance grade. Snapshot scope is the stable headline
denominator; live scope is shown separately. Larvicide quantities are reported
movements, not an inventory balance.
</div>
""".strip()

SOURCE_DATE_PLACEHOLDER = """
### Source Date Filter — Manual Placeholder

Add a native time-range filter in Superset edit mode and scope it only to
observed charts. Map the intended source-date column per chart/dataset:
field `latest_source_date`; supervision `latest_report_source_date`;
larvicide `latest_source_date`; entomology `latest_source_date`; quality
`source_date`. Do **not** apply it to readiness zero-state charts and do not use
`workday_date`, submission creation, Airbyte, event, or tall timestamps as a
substitute.
""".strip()

Q02_SAVE_PLACEHOLDER = """
### Q02 Data Quality Drill-Through — One Manual Save

Chart `633` already contains the required raw issue and stable-lineage columns.
Superset MCP cannot persist the `query_context` for this raw-record table.
Open `/explore/?slice_id=633`, choose **Save**, then **Overwrite**. Do not replace
it with an aggregated table; this step only persists the existing presentation
for automated chart-data retrieval.
""".strip()


SECTIONS = [
    ("Freshness And Readiness", [("R01", "R02"), ("R04",)]),
    ("Daily Observed Operations", [("R03", "F02"), ("L02", "E01")]),
    ("Field Progress And Pace", [("F01", "F04"), ("F05", "F06")]),
    (
        "Supervision And Direct-Field Reconciliation",
        [("S01", "S02"), ("S03", "S05")],
    ),
    ("Larvicide Reporting — reported quantities, not inventory balance", [("L01", "L03")]),
    ("Entomology", [("E02", "E03"), ("E04",)]),
    ("Team And Supervisor Progress For Feedback", [("F03", "S04")]),
    ("Data Quality And Lineage", [("Q01", "Q02")]),
]


def dashboard_layout(charts):
    children = [
        "ROW-banner",
        "ROW-source-date-placeholder",
        "ROW-q02-save-placeholder",
    ]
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
            "children": children,
            "id": "GRID_ID",
            "parents": ["ROOT_ID"],
            "type": "GRID",
        },
        "MARKDOWN-banner": markdown_component(
            "MARKDOWN-banner", "ROW-banner", BANNER, 12
        ),
        "ROW-banner": row_component("ROW-banner", ["MARKDOWN-banner"]),
        "MARKDOWN-source-date-placeholder": markdown_component(
            "MARKDOWN-source-date-placeholder",
            "ROW-source-date-placeholder",
            SOURCE_DATE_PLACEHOLDER,
            20,
        ),
        "ROW-source-date-placeholder": row_component(
            "ROW-source-date-placeholder", ["MARKDOWN-source-date-placeholder"]
        ),
        "MARKDOWN-q02-save-placeholder": markdown_component(
            "MARKDOWN-q02-save-placeholder",
            "ROW-q02-save-placeholder",
            Q02_SAVE_PLACEHOLDER,
            16,
        ),
        "ROW-q02-save-placeholder": row_component(
            "ROW-q02-save-placeholder", ["MARKDOWN-q02-save-placeholder"]
        ),
    }

    row_number = 0
    for section_number, (section_title, rows) in enumerate(SECTIONS, start=1):
        header_id = f"HEADER-section-{section_number}"
        layout[header_id] = header_component(header_id, section_title)
        children.append(header_id)
        for codes in rows:
            row_number += 1
            row_id = f"ROW-charts-{row_number}"
            add_chart_row(layout, row_id, list(codes), charts)
            children.append(row_id)
    return layout


def native_filter(filter_id, name, targets, charts):
    dataset_ids = {dataset_id for dataset_id, _ in targets}
    in_scope = sorted(
        chart.id for chart in charts.values() if chart.datasource_id in dataset_ids
    )
    return {
        "id": f"NATIVE_FILTER-LSM-{filter_id}",
        "type": "NATIVE_FILTER",
        "name": name,
        "filterType": "filter_select",
        "description": f"LSM operational filter: {name}.",
        "targets": [
            {"datasetId": dataset_id, "column": {"name": column_name}}
            for dataset_id, column_name in targets
        ],
        "scope": {"rootPath": ["ROOT_ID"], "excluded": []},
        "controlValues": {
            "enableEmptyFilter": False,
            "defaultToFirstItem": False,
            "creatable": False,
            "multiSelect": True,
            "searchAllOptions": True,
            "inverseSelection": False,
        },
        "defaultDataMask": {"extraFormData": {}, "filterState": {}, "ownState": {}},
        "cascadeParentIds": [],
        "sortMetric": None,
        "chartsInScope": in_scope,
        "tabsInScope": [],
    }


def dashboard_metadata(charts, datasets):
    ds = {key: value.id for key, value in datasets.items()}
    filters = [
        native_filter(
            "workday",
            "Workday",
            [
                (ds["submission"], "workday_code"),
                (ds["field"], "workday_code"),
                (ds["supervision"], "workday_code"),
                (ds["larvicide"], "workday_code"),
                (ds["intervention"], "workday_code"),
                (ds["quality"], "workday_code"),
            ],
            charts,
        ),
        native_filter(
            "governorate",
            "Governorate",
            [
                (ds["field"], "governorate_uid"),
                (ds["intervention"], "governorate_uid"),
                (ds["entomology"], "governorate_uid"),
            ],
            charts,
        ),
        native_filter(
            "district",
            "District",
            [
                (ds["field"], "district_uid"),
                (ds["intervention"], "district_uid"),
                (ds["entomology"], "district_uid"),
            ],
            charts,
        ),
        native_filter(
            "supervisor",
            "Operational Supervisor",
            [
                (ds["submission"], "operational_supervisor_team_uid"),
                (ds["field"], "operational_supervisor_team_uid"),
                (ds["supervision"], "operational_supervisor_team_uid"),
                (ds["larvicide"], "operational_supervisor_team_uid"),
                (ds["intervention"], "operational_supervisor_team_uid"),
                (ds["entomology"], "operational_supervisor_team_uid"),
                (ds["quality"], "supervisor_team_uid"),
            ],
            charts,
        ),
        native_filter(
            "reporting-team",
            "Reporting Team",
            [(ds["submission"], "reporting_team_uid")],
            charts,
        ),
        native_filter(
            "field-team",
            "Field Team",
            [
                (ds["field"], "field_team_uid"),
                (ds["supervision"], "field_team_uid"),
                (ds["larvicide"], "field_team_uid"),
                (ds["intervention"], "field_team_uid"),
            ],
            charts,
        ),
        native_filter(
            "entomology-team",
            "Entomology Submitting Team",
            [(ds["entomology"], "submitting_team_uid")],
            charts,
        ),
        native_filter(
            "template",
            "Template / Form",
            [
                (ds["submission"], "template_uid"),
                (ds["entomology"], "template_uid"),
                (ds["quality"], "template_uid"),
            ],
            charts,
        ),
        native_filter(
            "entomology-phase",
            "Entomology Phase",
            [
                (ds["entomology"], "entomology_phase"),
                (ds["quality"], "entomology_phase"),
            ],
            charts,
        ),
        native_filter(
            "target",
            "Entomology Target",
            [(ds["entomology"], "target_org_unit_uid")],
            charts,
        ),
        native_filter(
            "station",
            "Fixed Station",
            [(ds["entomology"], "fixed_station_name")],
            charts,
        ),
        native_filter(
            "product",
            "Larvicide Product",
            [(ds["larvicide"], "larvicide_option_uid")],
            charts,
        ),
        native_filter(
            "native-unit",
            "Larvicide Native Unit",
            [(ds["larvicide"], "submitted_unit_option_uid")],
            charts,
        ),
        native_filter(
            "movement",
            "Larvicide Movement",
            [(ds["larvicide"], "movement_option_uid")],
            charts,
        ),
        native_filter(
            "metric-quality",
            "Metric Quality",
            [
                (ds["submission"], "metric_quality_status"),
                (ds["field"], "metric_quality_status"),
                (ds["supervision"], "metric_quality_status"),
                (ds["larvicide"], "metric_quality_status"),
                (ds["intervention"], "metric_quality_status"),
                (ds["entomology"], "metric_quality_status"),
            ],
            charts,
        ),
        native_filter(
            "issue-severity",
            "Issue Severity",
            [(ds["quality"], "issue_severity")],
            charts,
        ),
        native_filter(
            "issue-family",
            "Issue Family",
            [(ds["quality"], "issue_family")],
            charts,
        ),
        native_filter(
            "issue-code",
            "Issue Code",
            [(ds["quality"], "issue_code")],
            charts,
        ),
    ]
    return {
        "chart_configuration": {
            str(chart.id): {"id": chart.id, "crossFilters": {"scope": "global"}}
            for chart in charts.values()
            if chart.viz_type.startswith("echarts_") or chart.viz_type == "mixed_timeseries"
        },
        "cross_filters_enabled": True,
        "default_filters": "{}",
        "expanded_slices": {},
        "native_filter_configuration": filters,
        "refresh_frequency": 0,
        "timed_refresh_immune_slices": [],
    }


CSS = """
.dashboard-markdown h3 { margin-top: 0; }
.dashboard-header { font-weight: 600; }
""".strip()


def upsert_dashboard(db, charts, datasets, admin):
    from superset.models.dashboard import Dashboard

    admin_id = admin.id

    matches = (
        db.session.query(Dashboard)
        .filter(
            (Dashboard.slug == DASHBOARD_SLUG)
            | (Dashboard.dashboard_title == DASHBOARD_TITLE)
        )
        .order_by(Dashboard.id)
        .all()
    )
    if len(matches) > 1:
        raise RuntimeError(
            f"duplicate LSM dashboards: {[item.id for item in matches]}"
        )
    if matches:
        dashboard = matches[0]
    else:
        dashboard = Dashboard(
            dashboard_title=DASHBOARD_TITLE,
            slug=DASHBOARD_SLUG,
            published=False,
            created_by_fk=admin_id,
            changed_by_fk=admin_id,
        )
        db.session.add(dashboard)
        db.session.flush()

    dashboard.dashboard_title = DASHBOARD_TITLE
    dashboard.slug = DASHBOARD_SLUG
    dashboard.published = False
    dashboard.description = (
        "Unpublished July 2026 LSM operations dashboard for management and "
        "M&E readiness, field progress, supervision, reported larvicide "
        "movements, entomology, feedback evidence, and data quality."
    )
    dashboard.css = CSS
    dashboard.position_json = json.dumps(dashboard_layout(charts))
    dashboard.json_metadata = json.dumps(dashboard_metadata(charts, datasets))
    dashboard.slices = [charts[code] for code in sorted(charts)]
    dashboard.changed_by_fk = admin_id
    dashboard.changed_on = datetime.utcnow()
    dashboard.owners = [admin]
    db.session.flush()
    return dashboard


def main():
    app = create_app()
    with app.app_context():
        from superset.extensions import db

        admin = get_admin()
        datasets = load_datasets(db)
        specs = chart_specs(datasets)
        charts = {
            code: upsert_chart(db, code, spec, admin)
            for code, spec in specs.items()
        }
        dashboard = upsert_dashboard(db, charts, datasets, admin)
        db.session.commit()

        print(
            f"dashboard_id={dashboard.id}|slug={dashboard.slug}|"
            f"charts={len(charts)}|published={dashboard.published}"
        )
        for code in sorted(charts):
            chart = charts[code]
            print(
                f"chart={code}|id={chart.id}|viz_type={chart.viz_type}|"
                f"dataset_id={chart.datasource_id}|title={chart.slice_name}"
            )


if __name__ == "__main__":
    main()
