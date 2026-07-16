"""Create the accepted LSM management-story charts exactly once.

This is a bounded migration, not a dashboard desired-state replayer. It:

* requires the known pre-migration dashboard and dataset boundary;
* refuses to run if any new chart title already exists;
* changes only the existing supervisor principal table (chart 621);
* creates the accepted management charts without attaching or laying them out;
* commits all chart changes in one transaction.

The separate layout migration must run only after every created chart has been
queried and reconciled. Re-running this script after success is intentionally
an error so later UI edits cannot be overwritten.
"""

import json
from datetime import datetime

from superset.app import create_app


DATABASE_ID = 1
SCHEMA = "lsm_work"
DASHBOARD_ID = 194
DASHBOARD_TITLE = "LSM July 2026 - Daily Operations"
DASHBOARD_SLUG = "lsm-july-2026-daily-operations"

DATASETS = {
    "submission": (185, "lsm_submission_status_workday"),
    "field": (186, "lsm_field_progress_workday"),
    "supervision": (187, "lsm_supervision_progress_workday"),
    "larvicide": (188, "lsm_larvicide_reported_workday"),
    "legacy_intervention": (189, "lsm_field_intervention_workday"),
    "quality": (190, "lsm_data_quality_issue"),
    "entomology": (191, "lsm_entomology_observation_summary"),
    "risk": (192, "lsm_field_risk_response_workday"),
    "intervention": (193, "lsm_field_intervention_category_workday"),
    "pulse": (194, "lsm_campaign_pulse_workday"),
}

EXPECTED_DASHBOARD_CHART_IDS = set(range(610, 634))
SUPERVISOR_TABLE_ID = 621
SUPERVISOR_TABLE_TITLE = "Supervisor And Direct Progress Comparison"
EXPECTED_SUPERVISOR_TABLE_COLUMNS = [
    "operational_supervisor_occupant_first_names",
    "field_team_occupant_first_names",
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
]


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


def simple_filter(column, comparator, operator="=="):
    return {
        "clause": "WHERE",
        "comparator": comparator,
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "filterOptionName": f"filter_{column}_{str(comparator).lower()}",
        "fromFormData": True,
        "isExtra": False,
        "isNew": False,
        "operator": operator,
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


def sql_metric(expression, label):
    return {
        "aggregate": None,
        "column": None,
        "datasourceWarning": False,
        "expressionType": "SQL",
        "hasCustomLabel": True,
        "label": label,
        "optionName": f"metric_{label.lower().replace(' ', '_')}",
        "sqlExpression": expression,
    }


def base_params(dataset, viz_type, fixed_filters=None, temporal=False):
    filters = [simple_filter(*item) for item in (fixed_filters or [])]
    if temporal:
        filters.insert(0, temporal_filter("workday_date"))
    return {
        "datasource": f"{dataset.id}__table",
        "viz_type": viz_type,
        "adhoc_filters": filters,
        "row_limit": 10000,
    }


def big_number(dataset, metric, subheader, number_format="SMART_NUMBER"):
    params = base_params(
        dataset,
        "big_number",
        fixed_filters=[("campaign_observed_workday_flag", True)],
        temporal=True,
    )
    params.update(
        {
            "metric": metric,
            "subtitle": subheader,
            "y_axis_format": number_format,
            "x_axis": "workday_date",
            "aggregation": "LAST_VALUE",
            "show_trend_line": True,
            "start_y_axis_at_zero": True,
            "time_grain_sqla": "P1D",
            "header_font_size": 0.34,
            "subtitle_font_size": 0.12,
            "show_metric_name": False,
            "show_timestamp": False,
            "show_x_axis": False,
            "show_y_axis": False,
        }
    )
    return params


def mixed_progress(dataset):
    params = base_params(
        dataset,
        "mixed_timeseries",
        fixed_filters=[("campaign_observed_workday_flag", True)],
        temporal=True,
    )
    params.update(
        {
            "emit_filter": True,
            "x_axis": "workday_date",
            "granularity_sqla": "workday_date",
            "time_grain_sqla": "P1D",
            "metrics": ["daily_targets_worked"],
            "groupby": [],
            "metrics_b": ["snapshot_progress_ratio"],
            "groupby_b": [],
            "adhoc_filters_b": list(params["adhoc_filters"]),
            "row_limit_b": 10000,
            "seriesType": "bar",
            "seriesTypeB": "line",
            "yAxisIndexB": 1,
            "show_legend": True,
            "legendType": "scroll",
            "legendOrientation": "top",
            "x_axis_time_format": "smart_date",
            "rich_tooltip": True,
            "showTooltipTotal": False,
            "y_axis_format": "SMART_NUMBER",
            "y_axis_format_secondary": ".2%",
            "y_axis_bounds": [None, None],
            "y_axis_bounds_secondary": [0, 1],
            "zoomable": False,
        }
    )
    return params


def categorical_bar(
    dataset,
    x_axis,
    metric,
    *,
    groupby=None,
    number_format="SMART_NUMBER",
    fixed_filters=None,
    horizontal=True,
):
    params = base_params(
        dataset,
        "echarts_timeseries_bar",
        fixed_filters=fixed_filters,
    )
    params.update(
        {
            "emit_filter": True,
            "x_axis": x_axis,
            "groupby": groupby or [],
            "metrics": [metric],
            "orientation": "horizontal" if horizontal else "vertical",
            "show_legend": bool(groupby),
            "stack": None,
            "truncate_metric": True,
            "y_axis_format": number_format,
        }
    )
    return params


def temporal_bar(
    dataset,
    metric,
    *,
    groupby=None,
    number_format="SMART_NUMBER",
    fixed_filters=None,
):
    params = base_params(
        dataset,
        "echarts_timeseries_bar",
        fixed_filters=fixed_filters,
        temporal=True,
    )
    params.update(
        {
            "emit_filter": True,
            "x_axis": "workday_date",
            "granularity_sqla": "workday_date",
            "time_grain_sqla": "P1D",
            "groupby": groupby or [],
            "metrics": [metric],
            "orientation": "vertical",
            "show_legend": bool(groupby),
            "stack": None,
            "x_axis_time_format": "smart_date",
            "y_axis_format": number_format,
        }
    )
    return params


def heatmap(dataset, x_axis, y_axis, metric):
    params = base_params(dataset, "heatmap_v2")
    params.update(
        {
            "emit_filter": True,
            "x_axis": x_axis,
            "groupby": y_axis,
            "metric": metric,
            "normalize_across": "heatmap",
            "linear_color_scheme": "superset_seq_1",
            "legend_type": "continuous",
            "show_legend": True,
            "show_percentage": False,
            "show_values": True,
            "sort_x_axis": "alpha_asc",
            "sort_y_axis": "alpha_asc",
            "xscale_interval": -1,
            "yscale_interval": -1,
            "bottom_margin": "auto",
            "left_margin": "auto",
            "value_bounds": [None, None],
        }
    )
    return params


def aggregate_table(dataset, groupby, metrics, sort_metric):
    params = base_params(dataset, "table", temporal=True)
    params.update(
        {
            "allow_rearrange_columns": True,
            "emit_filter": True,
            "groupby": groupby,
            "include_search": True,
            "metrics": metrics,
            "order_desc": True,
            "query_mode": "aggregate",
            "row_limit": 500,
            "server_pagination": False,
            "show_cell_bars": False,
            "show_totals": False,
            "table_timestamp_format": "smart_date",
            "timeseries_limit_metric": sort_metric,
        }
    )
    return params


def chart_specs(datasets):
    pulse = datasets["pulse"]
    risk = datasets["risk"]
    intervention = datasets["intervention"]
    larvicide = datasets["larvicide"]

    return {
        "O01": (
            "Campaign Snapshot Target Progress",
            pulse,
            "big_number",
            big_number(
                pulse,
                "snapshot_progress_ratio",
                "Latest reported workday - stable go-live scope",
                ".1%",
            ),
            "Latest observed-workday ratio-of-sums cumulative progress against the stable campaign snapshot.",
        ),
        "O02": (
            "Snapshot Targets Reached",
            pulse,
            "big_number",
            big_number(
                pulse,
                "cumulative_snapshot_targets",
                "Cumulative distinct snapshot targets",
            ),
            "Latest observed-workday cumulative distinct go-live snapshot targets reached.",
        ),
        "O03": (
            "Latest Workday Targets Worked",
            pulse,
            "big_number",
            big_number(
                pulse,
                "daily_targets_worked",
                "Distinct targets during the displayed workday",
            ),
            "Distinct targets worked during the latest observed or selected operational workday.",
        ),
        "O04": (
            "Field Team Reporting Coverage",
            pulse,
            "big_number",
            big_number(
                pulse,
                "field_reporting_coverage_ratio",
                "Field teams reporting / configured field teams",
                ".1%",
            ),
            "Direct field reporting coverage; a visibility ratio, not a performance grade.",
        ),
        "O05": (
            "Teams Covered By Supervisor Reports",
            pulse,
            "big_number",
            big_number(
                pulse,
                "supervision_reporting_coverage_ratio",
                "Field teams covered by a supervisor report / configured teams",
                ".1%",
            ),
            "Supervisor-report coverage of managed field teams; a visibility ratio, not a grade.",
        ),
        "O06": (
            "Hours Since Latest Progress Report",
            pulse,
            "big_number",
            big_number(
                pulse,
                "hours_since_latest_progress_report",
                "Direct field or supervisor submission creation time",
                ".1f",
            ),
            "Elapsed hours since the latest direct-field or supervision submission in scope.",
        ),
        "O07": (
            "Daily Output And Cumulative Progress",
            pulse,
            "mixed_timeseries",
            mixed_progress(pulse),
            "Daily distinct targets as bars and cumulative snapshot progress as a line; values remain on separate axes.",
        ),
        "T01": (
            "Team Workday Output Heatmap",
            pulse,
            "heatmap_v2",
            heatmap(
                pulse,
                "workday_date",
                "field_team_person_filter_label",
                "daily_targets_worked",
            ),
            "Native heatmap of distinct daily targets by field team and operational workday.",
        ),
        "FR01": (
            "Breeding Sources Inspected",
            risk,
            "echarts_timeseries_bar",
            categorical_bar(
                risk,
                "breeding_source_type_name",
                "inspected_details",
            ),
            "Observed breeding-source detail events by resolved source type.",
        ),
        "FR02": (
            "Positivity By Breeding Source",
            risk,
            "echarts_timeseries_bar",
            categorical_bar(
                risk,
                "breeding_source_type_name",
                "larval_positivity_ratio",
                number_format=".2%",
            ),
            "Ratio-of-sums larval-positive details over answered presence details by source type.",
        ),
        "FR03": (
            "Positive Source Response Coverage",
            risk,
            "echarts_timeseries_bar",
            categorical_bar(
                risk,
                "breeding_source_type_name",
                "positive_response_coverage_ratio",
                number_format=".2%",
            ),
            "Ratio-of-sums positive details with a reported response over larval-positive details.",
        ),
        "FR04": (
            "Positive Sources By Supervisor And Type",
            risk,
            "heatmap_v2",
            heatmap(
                risk,
                "breeding_source_type_name",
                "operational_supervisor_person_filter_label",
                "larval_positive_details",
            ),
            "Native heatmap of larval-positive details by operational supervisor and breeding-source type.",
        ),
        "FR05": (
            "Intervention Categories By Workday",
            intervention,
            "echarts_timeseries_bar",
            temporal_bar(
                intervention,
                "intervention_details",
                groupby=["intervention_category_name"],
            ),
            "Non-stacked distinct-detail category counts; one detail may report multiple categories.",
        ),
        "FR06": (
            "Field-Applied Temphos (mL)",
            risk,
            "echarts_timeseries_bar",
            temporal_bar(risk, "reported_temphos_ml", number_format=",.2f"),
            "Reported field-applied Temphos quantity in millilitres by operational workday.",
        ),
        "FR07": (
            "Field-Applied Growth Regulator (g)",
            risk,
            "echarts_timeseries_bar",
            temporal_bar(
                risk,
                "reported_growth_regulator_grams",
                number_format=",.2f",
            ),
            "Reported field-applied growth-regulator quantity in grams by operational workday.",
        ),
        "L04": (
            "Reported Supply Movements - Grams",
            larvicide,
            "echarts_timeseries_bar",
            temporal_bar(
                larvicide,
                "normalized_reported_quantity",
                groupby=["larvicide_name", "movement_name"],
                number_format=",.2f",
                fixed_filters=[("base_unit_code", "gram")],
            ),
            "Reported opening, closing, and flow quantities normalized to grams; not an inventory balance.",
        ),
        "L05": (
            "Reported Supply Movements - mL",
            larvicide,
            "echarts_timeseries_bar",
            temporal_bar(
                larvicide,
                "normalized_reported_quantity",
                groupby=["larvicide_name", "movement_name"],
                number_format=",.2f",
                fixed_filters=[("base_unit_code", "ml")],
            ),
            "Reported opening, closing, and flow quantities normalized to millilitres; not an inventory balance.",
        ),
    }


def load_dataset(db, dataset_id, expected_name):
    from superset.connectors.sqla.models import SqlaTable

    dataset = db.session.get(SqlaTable, dataset_id)
    if dataset is None:
        raise SystemExit(f"Dataset {dataset_id} does not exist")
    observed = (dataset.database_id, dataset.schema, dataset.table_name)
    expected = (DATABASE_ID, SCHEMA, expected_name)
    if observed != expected:
        raise SystemExit(
            f"Dataset {dataset_id} boundary changed: {observed!r} != {expected!r}"
        )
    return dataset


def create_chart(db, admin, code, spec):
    from superset.models.slice import Slice

    title, dataset, viz_type, params, description = spec
    chart = Slice(
        slice_name=title,
        datasource_id=dataset.id,
        datasource_type="table",
        datasource_name=dataset.table_name,
        viz_type=viz_type,
        params="{}",
        description=f"{code}. {description}",
        created_by_fk=admin.id,
        changed_by_fk=admin.id,
    )
    chart.owners = [admin]
    db.session.add(chart)
    db.session.flush()
    params["slice_id"] = chart.id
    chart.params = json.dumps(params, sort_keys=True)
    chart.changed_on = datetime.utcnow()
    return chart


def supervisor_table_params(dataset):
    covered_ratio = sql_metric(
        "SUM(reported_cumulative_covered_villages)::numeric / "
        "NULLIF(SUM(reported_cumulative_covered_villages) + "
        "SUM(reported_cumulative_remaining_villages), 0)",
        "Supervisor Reported Covered Ratio",
    )
    return aggregate_table(
        dataset,
        ["operational_supervisor_person_filter_label", "workday_date"],
        [
            "expected_managed_teams",
            "reported_managed_teams",
            "missing_managed_teams",
            covered_ratio,
            "direct_snapshot_progress_ratio",
            simple_metric(
                "direct_cumulative_snapshot_target_count",
                "Direct Snapshot Targets Reached",
            ),
            simple_metric(
                "direct_go_live_target_count", "Direct Snapshot Target Scope"
            ),
            simple_metric(
                "direct_production_submission_count",
                "Direct Field Submissions",
            ),
            sql_metric(
                "TO_CHAR(MAX(latest_report_submission_created_date), "
                "'YYYY-MM-DD HH24:MI:SS')",
                "Latest Supervisor Report",
            ),
            sql_metric(
                "TO_CHAR(MAX(latest_direct_submission_created_date), "
                "'YYYY-MM-DD HH24:MI:SS')",
                "Latest Direct Field Report",
            ),
        ],
        "direct_snapshot_progress_ratio",
    )


app = create_app()

with app.app_context():
    from superset import db, security_manager
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Superset admin user not found")

    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if dashboard is None:
        raise SystemExit(f"Dashboard {DASHBOARD_ID} does not exist")
    if (
        dashboard.dashboard_title != DASHBOARD_TITLE
        or dashboard.slug != DASHBOARD_SLUG
    ):
        raise SystemExit(
            f"Dashboard boundary changed: {dashboard.dashboard_title!r}|"
            f"{dashboard.slug!r}"
        )
    observed_dashboard_chart_ids = {chart.id for chart in dashboard.slices}
    if observed_dashboard_chart_ids != EXPECTED_DASHBOARD_CHART_IDS:
        raise SystemExit(
            "Dashboard chart inventory changed before chart migration: "
            f"{sorted(observed_dashboard_chart_ids)}"
        )

    datasets = {
        key: load_dataset(db, dataset_id, dataset_name)
        for key, (dataset_id, dataset_name) in DATASETS.items()
    }
    specs = chart_specs(datasets)

    titles = [spec[0] for spec in specs.values()]
    existing_new_titles = (
        db.session.query(Slice.id, Slice.slice_name)
        .filter(Slice.slice_name.in_(titles))
        .order_by(Slice.id)
        .all()
    )
    if existing_new_titles:
        raise SystemExit(
            "Management-story chart titles already exist; refusing replay: "
            f"{existing_new_titles}"
        )

    supervisor_table = db.session.get(Slice, SUPERVISOR_TABLE_ID)
    if supervisor_table is None:
        raise SystemExit(f"Chart {SUPERVISOR_TABLE_ID} does not exist")
    if (
        supervisor_table.slice_name != SUPERVISOR_TABLE_TITLE
        or supervisor_table.datasource_id != datasets["supervision"].id
        or supervisor_table.viz_type != "table"
    ):
        raise SystemExit("Supervisor principal table identity changed")
    supervisor_old_params = json.loads(supervisor_table.params or "{}")
    if (
        supervisor_old_params.get("query_mode") != "raw"
        or supervisor_old_params.get("all_columns")
        != EXPECTED_SUPERVISOR_TABLE_COLUMNS
    ):
        raise SystemExit(
            "Supervisor principal table configuration changed; refusing overwrite"
        )

    created = {
        code: create_chart(db, admin, code, spec)
        for code, spec in specs.items()
    }

    new_supervisor_params = supervisor_table_params(datasets["supervision"])
    new_supervisor_params["slice_id"] = supervisor_table.id
    supervisor_table.params = json.dumps(new_supervisor_params, sort_keys=True)
    supervisor_table.query_context = None
    supervisor_table.description = (
        "S02. Full-width supervisor/workday management drill. Reporting coverage, "
        "source-reported progress, and direct-field progress remain separate."
    )
    supervisor_table.changed_by_fk = admin.id
    supervisor_table.changed_on = datetime.utcnow()
    supervisor_table.owners = [admin]

    db.session.commit()

    print(f"updated|{supervisor_table.id}|{supervisor_table.slice_name}")
    for code, chart in created.items():
        print(f"created|{code}|{chart.id}|{chart.slice_name}|{chart.viz_type}")
