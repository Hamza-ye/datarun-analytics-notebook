"""Apply the accepted LSM management-story completion exactly once.

This bounded Superset metadata migration starts from the checked 29-chart,
seven-tab dashboard. It updates only the charts and tab rows owned by the
accepted management-story completion, creates nine new charts, persists native
query contexts, and recomputes existing native-filter/chart scopes. It does not
replay the dashboard bootstrap, add markdown, alter datasets, or change any
Superset/PostgreSQL setting.

Run only after the repository SQL and dataset-metadata scripts pass. The exact
old chart inventory, tab membership, dataset contract, and absence of the new
chart titles are preconditions. After success those preconditions are false, so
the script cannot overwrite later dashboard polishing.
"""

import json
import os
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


DATABASE_ID = 1
SCHEMA = "lsm_work"
DASHBOARD_ID = 194
DASHBOARD_TITLE = "LSM July 2026 - Daily Operations"
DASHBOARD_SLUG = "lsm-july-2026-daily-operations"
DRY_RUN = os.environ.get("LSM_MANAGEMENT_COMPLETION_DRY_RUN") == "1"

DATASETS = {
    "submission": (185, "lsm_submission_status_workday"),
    "field": (186, "lsm_field_progress_workday"),
    "supervision": (187, "lsm_supervision_progress_workday"),
    "larvicide": (188, "lsm_larvicide_reported_workday"),
    "quality": (190, "lsm_data_quality_issue"),
    "entomology": (191, "lsm_entomology_observation_summary"),
    "risk": (192, "lsm_field_risk_response_workday"),
    "intervention": (193, "lsm_field_intervention_category_workday"),
    "pulse": (194, "lsm_campaign_pulse_workday"),
}

CURRENT_CHARTS = {
    "R02": (611, "Configured And Observed Team-Workdays", 185, "echarts_timeseries_bar"),
    "F04": (617, "Field Workload And Reported Outputs", 186, "mixed_timeseries"),
    "S01": (620, "Supervisor Reporting Coverage", 187, "echarts_timeseries_bar"),
    "S02": (621, "Supervisor And Direct Progress Comparison", 187, "table"),
    "S04": (623, "Team Progress For Management Feedback", 187, "table"),
    "L02": (626, "Larvicide Movement Reporting Context", 188, "table"),
    "E01": (628, "Entomology Visits And Detail Activity", 191, "echarts_timeseries_bar"),
    "E02": (629, "Entomology Positivity Measures", 191, "echarts_timeseries_bar"),
    "E03": (630, "Entomology Observation Summary", 191, "table"),
    "E04": (631, "Collected Adults And Habitat Observations", 191, "echarts_timeseries_bar"),
    "Q01": (632, "Open Data Quality Issues", 190, "echarts_timeseries_bar"),
    "Q02": (633, "Data Quality Drill-Through", 190, "table"),
    "O01": (635, "Campaign Snapshot Target Progress", 194, "big_number"),
    "O02": (636, "Snapshot Targets Reached", 194, "big_number"),
    "O03": (637, "Latest Workday Targets Worked", 194, "big_number"),
    "O04": (638, "Field Team Reporting Coverage", 194, "big_number"),
    "O05": (639, "Teams Covered By Supervisor Reports", 194, "big_number"),
    "O06": (640, "Hours Since Latest Progress Report", 194, "big_number"),
    "O07": (641, "Daily Output And Cumulative Progress", 194, "mixed_timeseries"),
    "T01": (642, "Team Workday Output Heatmap", 194, "heatmap_v2"),
    "FR01": (643, "Breeding Sources Inspected", 192, "echarts_timeseries_bar"),
    "FR02": (644, "Positivity By Breeding Source", 192, "echarts_timeseries_bar"),
    "FR03": (645, "Positive Source Response Coverage", 192, "echarts_timeseries_bar"),
    "FR04": (646, "Positive Sources By Supervisor And Type", 192, "heatmap_v2"),
    "FR05": (647, "Intervention Categories By Workday", 193, "echarts_timeseries_bar"),
    "FR06": (648, "Field-Applied Temphos (mL)", 192, "echarts_timeseries_bar"),
    "FR07": (649, "Field-Applied Growth Regulator (g)", 192, "echarts_timeseries_bar"),
    "L04": (650, "Reported Supply Movements - Grams", 188, "echarts_timeseries_bar"),
    "L05": (651, "Reported Supply Movements - mL", 188, "echarts_timeseries_bar"),
}

CURRENT_TABS = {
    "TAB-lsm-campaign-overview": {635, 636, 637, 638, 639, 640, 641, 611},
    "TAB-lsm-supervisor-progress": {620, 621},
    "TAB-lsm-team-progress": {642, 617, 623},
    "TAB-lsm-field-risk-response": {643, 644, 645, 646, 647, 648, 649},
    "TAB-lsm-entomology-signals": {628, 629, 630, 631},
    "TAB-lsm-supply-movements": {650, 651, 626},
    "TAB-lsm-quality-lineage": {632, 633},
}

TARGET_ROWS = {
    "TAB-lsm-campaign-overview": [
        (("O08", "O02", "O09", "O01"), 22),
        (("O03", "O04", "O05", "O06"), 22),
        (("O10",), 18),
        (("O07",), 48),
        (("R02",), 44),
    ],
    "TAB-lsm-supervisor-progress": [
        (("S01",), 46),
        (("S06", "S07"), 48),
        (("S08",), 42),
        (("S02",), 62),
    ],
    "TAB-lsm-team-progress": [
        (("T01",), 64),
        (("F04",), 48),
        (("S04",), 64),
    ],
    "TAB-lsm-field-risk-response": [
        (("FR01", "FR04"), 52),
        (("FR02", "FR08"), 52),
        (("FR03", "FR09"), 52),
        (("FR05",), 48),
        (("FR10",), 46),
        (("FR06", "FR07"), 46),
    ],
}

TARGET_TAB_TITLES = {
    "TAB-lsm-field-risk-response": "Breeding Sources And Field Interventions",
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


def base_params(dataset, viz_type, *, fixed_filters=None, temporal=False):
    filters = [simple_filter(*item) for item in (fixed_filters or [])]
    if temporal:
        filters.insert(0, temporal_filter("workday_date"))
    return {
        "datasource": f"{dataset.id}__table",
        "viz_type": viz_type,
        "adhoc_filters": filters,
        "row_limit": 10000,
    }


def big_number(dataset, metric, subtitle, number_format="SMART_NUMBER"):
    params = base_params(
        dataset,
        "big_number",
        fixed_filters=[("campaign_observed_workday_flag", True)],
        temporal=True,
    )
    params.update(
        {
            "metric": metric,
            "subtitle": subtitle,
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


def mixed_chart(dataset, metrics, metrics_b, *, secondary_format="SMART_NUMBER"):
    params = base_params(dataset, "mixed_timeseries", temporal=True)
    params.update(
        {
            "emit_filter": True,
            "x_axis": "workday_date",
            "granularity_sqla": "workday_date",
            "time_grain_sqla": "P1D",
            "metrics": metrics,
            "groupby": [],
            "metrics_b": metrics_b,
            "groupby_b": [],
            "adhoc_filters_b": deepcopy(params["adhoc_filters"]),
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
            "y_axis_format_secondary": secondary_format,
            "y_axis_bounds": [None, None],
            "y_axis_bounds_secondary": [None, None],
            "zoomable": False,
        }
    )
    return params


def bar_chart(
    dataset,
    x_axis,
    metrics,
    *,
    groupby=None,
    temporal=False,
    horizontal=False,
    number_format="SMART_NUMBER",
):
    params = base_params(dataset, "echarts_timeseries_bar", temporal=temporal)
    params.update(
        {
            "emit_filter": True,
            "x_axis": x_axis,
            "groupby": groupby or [],
            "metrics": metrics,
            "orientation": "horizontal" if horizontal else "vertical",
            "show_legend": len(metrics) > 1 or bool(groupby),
            "stack": None,
            "truncate_metric": True,
            "y_axis_format": number_format,
        }
    )
    if temporal:
        params.update(
            {
                "granularity_sqla": x_axis,
                "time_grain_sqla": "P1D",
                "x_axis_time_format": "smart_date",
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


def aggregate_table(
    dataset,
    groupby,
    metrics,
    *,
    sort_metric=None,
    temporal=True,
    emit_filter=True,
):
    params = base_params(dataset, "table", temporal=temporal)
    params.update(
        {
            "allow_rearrange_columns": True,
            "emit_filter": emit_filter,
            "groupby": groupby,
            "include_search": True,
            "metrics": metrics,
            "order_desc": True,
            "query_mode": "aggregate",
            "row_limit": 500,
            "server_pagination": False,
            "show_cell_bars": False,
            "show_totals": False,
            "table_timestamp_format": "%Y-%m-%d %H:%M:%S",
        }
    )
    if sort_metric is not None:
        params["timeseries_limit_metric"] = sort_metric
    return params


def chart_specs(datasets):
    pulse = datasets["pulse"]
    submission = datasets["submission"]
    field = datasets["field"]
    supervision = datasets["supervision"]
    risk = datasets["risk"]
    intervention = datasets["intervention"]

    supervisor_covered_ratio = sql_metric(
        "SUM(reported_cumulative_covered_villages)::numeric / "
        "NULLIF(SUM(reported_cumulative_covered_villages) + "
        "SUM(reported_cumulative_remaining_villages), 0)",
        "Supervisor-Reported Locations Covered (%)",
    )
    latest_supervisor = sql_metric(
        "TO_CHAR(MAX(latest_report_submission_created_date), "
        "'YYYY-MM-DD HH24:MI:SS')",
        "Latest Supervisor Report",
    )
    latest_field = sql_metric(
        "TO_CHAR(MAX(latest_direct_submission_created_date), "
        "'YYYY-MM-DD HH24:MI:SS')",
        "Latest Field Team Report",
    )

    return {
        "O01": (
            "Campaign Locations Reached (%)",
            pulse,
            "big_number",
            big_number(
                pulse,
                "campaign_locations_reached_ratio",
                "Reached / Campaign Start Locations",
                ".1%",
            ),
            "Latest observed-workday campaign-start location progress; a ratio of sums.",
        ),
        "O02": (
            "Campaign Locations Reached",
            pulse,
            "big_number",
            big_number(
                pulse,
                "campaign_locations_reached",
                "Distinct campaign-start locations reached",
            ),
            "Cumulative distinct campaign-start locations with accepted field work.",
        ),
        "O03": (
            "Latest Workday Locations Reached",
            pulse,
            "big_number",
            big_number(
                pulse,
                "daily_locations_reached",
                "Distinct locations reached during the workday",
            ),
            "Distinct locations reached during the latest observed or selected workday.",
        ),
        "O04": (
            "Field Team Reporting Coverage",
            pulse,
            "big_number",
            big_number(
                pulse,
                "field_reporting_coverage_ratio",
                "Reporting field teams / configured field teams",
                ".1%",
            ),
            "Field-team reporting visibility, not a performance grade.",
        ),
        "O05": (
            "Teams Covered By Supervisor Reports",
            pulse,
            "big_number",
            big_number(
                pulse,
                "supervision_reporting_coverage_ratio",
                "Teams with a supervisor report / configured teams",
                ".1%",
            ),
            "Supervisor-report coverage of field teams, not a performance grade.",
        ),
        "O06": (
            "Hours Since Latest Progress Report",
            pulse,
            "big_number",
            big_number(
                pulse,
                "hours_since_latest_progress_report",
                "Field-team or supervisor report creation time",
                ".1f",
            ),
            "Elapsed hours since the latest field-team or supervisor report in scope.",
        ),
        "O07": (
            "Daily Locations Reached And Campaign Progress",
            pulse,
            "mixed_timeseries",
            mixed_chart(
                pulse,
                ["daily_locations_reached"],
                ["campaign_locations_reached_ratio"],
                secondary_format=".2%",
            ),
            "Daily distinct locations and cumulative campaign progress on separate axes.",
        ),
        "O08": (
            "Campaign Start Locations",
            pulse,
            "big_number",
            big_number(
                pulse,
                "campaign_start_locations",
                "Stable Campaign Start Target List",
            ),
            "Stable campaign-start location denominator at the latest observed or selected workday.",
        ),
        "O09": (
            "Campaign Locations Remaining",
            pulse,
            "big_number",
            big_number(
                pulse,
                "campaign_locations_remaining",
                "Start locations not yet reached",
            ),
            "Campaign-start locations not yet reached; not a pace grade.",
        ),
        "O10": (
            "Latest Operational Report Time",
            pulse,
            "table",
            aggregate_table(
                pulse,
                [],
                [
                    sql_metric(
                        "TO_CHAR(MAX(latest_field_submission_created_date), "
                        "'YYYY-MM-DD HH24:MI:SS')",
                        "Latest Field Team Report",
                    ),
                    sql_metric(
                        "TO_CHAR(MAX(latest_supervision_submission_created_date), "
                        "'YYYY-MM-DD HH24:MI:SS')",
                        "Latest Supervisor Report",
                    ),
                    sql_metric(
                        "TO_CHAR(MAX(latest_progress_reporting_time), "
                        "'YYYY-MM-DD HH24:MI:SS')",
                        "Latest Operational Report",
                    ),
                ],
                emit_filter=False,
            ),
            "Exact field-team, supervisor, and latest operational report creation times.",
        ),
        "R02": (
            "Reporting Teams By Form And Workday",
            submission,
            "echarts_timeseries_bar",
            bar_chart(
                submission,
                "workday_date",
                ["configured_reporting_teams", "observed_reporting_teams"],
                groupby=["reporting_form_name"],
                temporal=True,
            ),
            "Configured and reporting teams by operational form and workday; visibility, not a performance grade.",
        ),
        "F04": (
            "Field Workload And Reported Outputs",
            field,
            "mixed_timeseries",
            mixed_chart(
                field,
                [
                    "breeding_source_inspections",
                    "reported_breeding_habitats",
                    simple_metric(
                        "indoor_lsm_detail_count", "Indoor LSM Inspections"
                    ),
                    simple_metric(
                        "sample_collected_detail_count",
                        "Inspections With Sample Collected",
                    ),
                ],
                [
                    simple_metric(
                        "larval_presence_answered_detail_count",
                        "Inspections With Larval Result",
                    ),
                    simple_metric(
                        "larval_positive_detail_count",
                        "Larval-Positive Inspections",
                    ),
                ],
            ),
            "Field-team workload and reported outputs by selected workday.",
        ),
        "S02": (
            "Supervisor Report And Field Team Progress",
            supervision,
            "table",
            aggregate_table(
                supervision,
                ["operational_supervisor_person_filter_label", "workday_date"],
                [
                    "expected_managed_teams",
                    "reported_managed_teams",
                    "missing_managed_teams",
                    supervisor_covered_ratio,
                    "field_team_campaign_locations_reached_ratio",
                    "field_team_campaign_start_locations",
                    "field_team_campaign_locations_reached",
                    "field_team_campaign_locations_remaining",
                    simple_metric(
                        "direct_production_submission_count",
                        "Field Team Reports",
                    ),
                    latest_supervisor,
                    latest_field,
                ],
                sort_metric="field_team_campaign_locations_reached_ratio",
            ),
            "Supervisor-report and field-team progress remain separate at supervisor/workday grain.",
        ),
        "S04": (
            "Team Progress For Management Feedback",
            supervision,
            "table",
            aggregate_table(
                supervision,
                [
                    "operational_supervisor_person_filter_label",
                    "field_team_person_filter_label",
                    "workday_date",
                    "observation_status",
                    "reconciliation_status",
                    "metric_quality_status",
                ],
                [
                    "field_team_campaign_start_locations",
                    "field_team_campaign_locations_reached",
                    "field_team_campaign_locations_remaining",
                    "field_team_campaign_locations_reached_ratio",
                    simple_metric(
                        "direct_production_submission_count",
                        "Field Team Reports",
                    ),
                    simple_metric(
                        "direct_breeding_source_detail_count",
                        "Breeding-Source Inspections",
                    ),
                    latest_field,
                    latest_supervisor,
                ],
                sort_metric="field_team_campaign_locations_reached_ratio",
            ),
            "Actionable team/workday progress, reporting, and reconciliation drill without a pace grade.",
        ),
        "S06": (
            "Supervisor-Reported Breeding-Source Management",
            supervision,
            "echarts_timeseries_bar",
            bar_chart(
                supervision,
                "operational_supervisor_person_filter_label",
                [
                    "temporarily_managed_sources",
                    "permanently_managed_sources",
                    "initiative_managed_sources",
                    "local_authority_managed_sources",
                ],
                horizontal=True,
            ),
            "Per-workday source-management outputs from supervisor reports; separate from field inspection intervention types.",
        ),
        "S07": (
            "Community Support Reported By Supervisor",
            supervision,
            "echarts_timeseries_bar",
            bar_chart(
                supervision,
                "operational_supervisor_person_filter_label",
                [
                    "field_teams_reporting_community_support",
                    "supporting_community_teams",
                    "community_participants",
                ],
                horizontal=True,
            ),
            "Field teams, supporting community teams, and participants reported by supervisors.",
        ),
        "S08": (
            "Tires Collected By Supervisor",
            supervision,
            "echarts_timeseries_bar",
            bar_chart(
                supervision,
                "operational_supervisor_person_filter_label",
                ["tires_collected"],
                horizontal=True,
            ),
            "Per-workday tires collected as reported by supervisors.",
        ),
        "T01": (
            "Locations Reached By Team And Workday",
            pulse,
            "heatmap_v2",
            heatmap(
                pulse,
                "workday_date",
                "field_team_person_filter_label",
                "daily_locations_reached",
            ),
            "Distinct daily locations reached by field team and operational workday.",
        ),
        "FR01": (
            "Breeding Sources Inspected",
            risk,
            "echarts_timeseries_bar",
            bar_chart(
                risk,
                "breeding_source_type_name",
                ["breeding_source_inspections"],
                horizontal=True,
            ),
            "Breeding-source inspection records by resolved source type.",
        ),
        "FR02": (
            "Positivity By Breeding Source",
            risk,
            "echarts_timeseries_bar",
            bar_chart(
                risk,
                "breeding_source_type_name",
                ["larval_positivity_ratio"],
                horizontal=True,
                number_format=".2%",
            ),
            "Ratio of larval-positive inspections to inspections with a recorded larval result.",
        ),
        "FR03": (
            "Positive Sources With Intervention (%)",
            risk,
            "echarts_timeseries_bar",
            bar_chart(
                risk,
                "breeding_source_type_name",
                ["positive_source_intervention_coverage_ratio"],
                horizontal=True,
                number_format=".2%",
            ),
            "Larval-positive inspections with an intervention divided by larval-positive inspections.",
        ),
        "FR04": (
            "Positive Sources By Supervisor And Type",
            risk,
            "heatmap_v2",
            heatmap(
                risk,
                "breeding_source_type_name",
                "operational_supervisor_person_filter_label",
                "larval_positive_inspections",
            ),
            "Larval-positive inspections by supervisor and breeding-source type.",
        ),
        "FR05": (
            "Intervention Types By Workday",
            intervention,
            "echarts_timeseries_bar",
            bar_chart(
                intervention,
                "workday_date",
                ["intervention_type_inspections"],
                groupby=["intervention_type_display_name"],
                temporal=True,
            ),
            "Non-stacked inspection counts by selected intervention type; one inspection may report multiple types.",
        ),
        "FR06": (
            "Field-Applied Temphos (mL)",
            risk,
            "echarts_timeseries_bar",
            bar_chart(
                risk,
                "workday_date",
                ["reported_temphos_ml"],
                temporal=True,
                number_format=",.2f",
            ),
            "Field-applied Temphos quantity in millilitres by workday.",
        ),
        "FR07": (
            "Field-Applied Growth Regulator (g)",
            risk,
            "echarts_timeseries_bar",
            bar_chart(
                risk,
                "workday_date",
                ["reported_growth_regulator_grams"],
                temporal=True,
                number_format=",.2f",
            ),
            "Field-applied growth-regulator quantity in grams by workday.",
        ),
        "FR08": (
            "Larval Positivity Counts By Breeding Source",
            risk,
            "echarts_timeseries_bar",
            bar_chart(
                risk,
                "breeding_source_type_name",
                ["larval_result_inspections", "larval_positive_inspections"],
                horizontal=True,
            ),
            "The answered-result denominator and larval-positive numerator beside the positivity ratio.",
        ),
        "FR09": (
            "Intervention Counts By Breeding Source",
            risk,
            "echarts_timeseries_bar",
            bar_chart(
                risk,
                "breeding_source_type_name",
                [
                    "breeding_source_inspections",
                    "intervention_recorded_inspections",
                    "larval_positive_inspections",
                    "positive_inspections_with_intervention",
                ],
                horizontal=True,
            ),
            "Inspection and intervention numerators and denominators by breeding-source type.",
        ),
        "FR10": (
            "Product-Applied Inspections By Workday",
            risk,
            "echarts_timeseries_bar",
            bar_chart(
                risk,
                "workday_date",
                [
                    "temphos_applied_inspections",
                    "growth_regulator_applied_inspections",
                ],
                temporal=True,
            ),
            "Comparable counts of inspections with Temphos or growth-regulator application; quantities remain separate.",
        ),
        "E01": (
            "Entomology Visits And Observations",
            datasets["entomology"],
            "echarts_timeseries_bar",
            None,
            "Entomology visits, habitat observations, and adult-mosquito observations in compatible context.",
        ),
    }


def metric_label(metric):
    return metric if isinstance(metric, str) else metric["label"]


def query_filter(item):
    result = {"col": item["subject"], "op": item["operator"]}
    if "comparator" in item:
        result["val"] = item["comparator"]
    return result


def query_filters(params, key="adhoc_filters"):
    return [query_filter(item) for item in params.get(key, [])]


def axis_column(name, time_grain=None):
    result = {
        "columnType": "BASE_AXIS",
        "sqlExpression": name,
        "label": name,
        "expressionType": "SQL",
        "isColumnReference": True,
    }
    if time_grain:
        result["timeGrain"] = time_grain
    return result


def base_query(filters, columns, metrics, row_limit=None):
    query = {
        "filters": filters,
        "extras": {"having": "", "where": ""},
        "applied_time_extras": {},
        "columns": columns,
        "metrics": metrics,
        "annotation_layers": [],
        "series_limit": 0,
        "group_others_when_limit_reached": False,
        "order_desc": True,
        "url_params": {},
        "custom_params": {},
        "custom_form_data": {},
    }
    if row_limit is not None:
        query["row_limit"] = row_limit
    return query


def pivot_steps(index, columns, metrics):
    return [
        {
            "operation": "pivot",
            "options": {
                "index": index,
                "columns": columns,
                "aggregates": {
                    metric_label(metric): {"operator": "mean"}
                    for metric in metrics
                },
                "drop_missing_columns": True,
            },
        },
        {"operation": "flatten"},
    ]


def timeseries_query(
    params,
    metrics_key="metrics",
    groupby_key="groupby",
    filters_key="adhoc_filters",
):
    x_axis = params["x_axis"]
    time_grain = params.get("time_grain_sqla")
    metrics = params[metrics_key]
    groupby = params.get(groupby_key) or []
    query = base_query(
        query_filters(params, filters_key),
        [axis_column(x_axis, time_grain), *groupby],
        metrics,
        params.get("row_limit", 10000),
    )
    if time_grain:
        query["extras"]["time_grain_sqla"] = time_grain
    query["series_columns"] = groupby
    query["time_offsets"] = []
    query["post_processing"] = pivot_steps([x_axis], groupby, metrics)
    query["orderby"] = [[metric_label(metrics[0]), False]]
    return query


def big_number_query(params):
    x_axis = params["x_axis"]
    metric = params["metric"]
    time_grain = params["time_grain_sqla"]
    query = base_query(
        query_filters(params),
        [axis_column(x_axis, time_grain)],
        [metric],
    )
    query["extras"]["time_grain_sqla"] = time_grain
    query["post_processing"] = pivot_steps([x_axis], [], [metric])
    return query


def heatmap_query(params):
    query = base_query(
        query_filters(params),
        [axis_column(params["x_axis"]), params["groupby"]],
        [params["metric"]],
        params.get("row_limit", 10000),
    )
    query["orderby"] = [[params["groupby"], False]]
    query["post_processing"] = [
        {"operation": "rank", "options": {"metric": params["metric"]}}
    ]
    return query


def table_query(params):
    metrics = params.get("metrics") or []
    query = base_query(
        query_filters(params),
        list(params.get("groupby") or []),
        metrics,
        params.get("row_limit", 500),
    )
    sort_metric = params.get("timeseries_limit_metric")
    if sort_metric is not None:
        query["orderby"] = [[metric_label(sort_metric), False]]
    query["post_processing"] = []
    query["time_offsets"] = []
    return query


def chart_queries(params):
    viz_type = params["viz_type"]
    if viz_type == "big_number":
        return [big_number_query(params)]
    if viz_type == "mixed_timeseries":
        return [
            timeseries_query(params),
            timeseries_query(
                params,
                metrics_key="metrics_b",
                groupby_key="groupby_b",
                filters_key="adhoc_filters_b",
            ),
        ]
    if viz_type == "heatmap_v2":
        return [heatmap_query(params)]
    if viz_type == "echarts_timeseries_bar":
        return [timeseries_query(params)]
    if viz_type == "table":
        return [table_query(params)]
    raise SystemExit(f"Unsupported chart type {viz_type}")


def query_context(chart, params):
    form_data = deepcopy(params)
    form_data.update(
        {
            "slice_id": chart.id,
            "force": False,
            "result_format": "json",
            "result_type": "full",
        }
    )
    return {
        "datasource": {"id": chart.datasource_id, "type": "table"},
        "force": False,
        "queries": chart_queries(params),
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


def descendants(layout, component_id):
    found = []
    pending = list(layout[component_id].get("children", []))
    while pending:
        child_id = pending.pop()
        found.append(child_id)
        child = layout.get(child_id, {})
        pending.extend(child.get("children", []))
    return found


def chart_ids_under(layout, tab_id):
    return {
        int(layout[component_id]["meta"]["chartId"])
        for component_id in descendants(layout, tab_id)
        if layout.get(component_id, {}).get("type") == "CHART"
    }


def rebuild_tab(layout, tab_id, rows, charts):
    old_descendants = descendants(layout, tab_id)
    old_chart_meta = {
        int(layout[component_id]["meta"]["chartId"]): deepcopy(
            layout[component_id]["meta"]
        )
        for component_id in old_descendants
        if layout.get(component_id, {}).get("type") == "CHART"
    }
    for component_id in old_descendants:
        layout.pop(component_id, None)

    tab = layout[tab_id]
    tab_path = [*tab.get("parents", []), tab_id]
    row_ids = []
    for row_index, (codes, height) in enumerate(rows, start=1):
        row_id = f"ROW-lsm-completion-{tab_id[8:]}-{row_index}"
        width = 12 // len(codes)
        column_ids = []
        for column_index, code in enumerate(codes, start=1):
            chart = charts[code]
            column_id = f"{row_id}-COLUMN-{column_index}"
            chart_component_id = f"CHART-{chart.id}"
            meta = old_chart_meta.get(chart.id, {})
            meta.update(
                {
                    "chartId": chart.id,
                    "height": height,
                    "sliceName": chart.slice_name,
                    "uuid": str(chart.uuid),
                    "width": width,
                }
            )
            layout[chart_component_id] = {
                "children": [],
                "id": chart_component_id,
                "meta": meta,
                "parents": [*tab_path, row_id, column_id],
                "type": "CHART",
            }
            layout[column_id] = {
                "children": [chart_component_id],
                "id": column_id,
                "meta": {
                    "background": "BACKGROUND_TRANSPARENT",
                    "width": width,
                },
                "parents": [*tab_path, row_id],
                "type": "COLUMN",
            }
            column_ids.append(column_id)
        layout[row_id] = {
            "children": column_ids,
            "id": row_id,
            "meta": {"background": "BACKGROUND_TRANSPARENT"},
            "parents": tab_path,
            "type": "ROW",
        }
        row_ids.append(row_id)
    tab["children"] = row_ids
    if tab_id in TARGET_TAB_TITLES:
        tab.setdefault("meta", {})["text"] = TARGET_TAB_TITLES[tab_id]


def update_remaining_chart_titles(layout, charts):
    by_id = {chart.id: chart for chart in charts.values()}
    for component in layout.values():
        if not isinstance(component, dict) or component.get("type") != "CHART":
            continue
        chart_id = int(component.get("meta", {}).get("chartId", -1))
        chart = by_id.get(chart_id)
        if chart is not None:
            component["meta"]["sliceName"] = chart.slice_name


def chart_tab_map(layout):
    result = {}
    for tab_id in CURRENT_TABS:
        for chart_id in chart_ids_under(layout, tab_id):
            result[chart_id] = tab_id
    return result


def update_dashboard_metadata(metadata, charts, layout):
    result = deepcopy(metadata)
    existing_configuration = result.get("chart_configuration", {})
    result["chart_configuration"] = {}
    for chart in charts.values():
        config = deepcopy(existing_configuration.get(str(chart.id), {}))
        config["id"] = chart.id
        config["crossFilters"] = {"scope": "global"}
        result["chart_configuration"][str(chart.id)] = config

    tab_by_chart = chart_tab_map(layout)
    filters = deepcopy(result.get("native_filter_configuration", []))
    for native_filter in filters:
        dataset_ids = {
            int(target["datasetId"])
            for target in native_filter.get("targets", [])
        }
        in_scope = sorted(
            chart.id
            for chart in charts.values()
            if chart.datasource_id in dataset_ids
        )
        native_filter["chartsInScope"] = in_scope
        native_filter["tabsInScope"] = sorted(
            {tab_by_chart[chart_id] for chart_id in in_scope}
        )
    result["native_filter_configuration"] = filters
    return result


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


def require_dataset_fields(datasets):
    required = {
        "submission": (
            {"reporting_form_name"},
            {"configured_reporting_teams", "observed_reporting_teams"},
        ),
        "field": (
            set(),
            {
                "breeding_source_inspections",
                "reported_breeding_habitats",
            },
        ),
        "supervision": (
            set(),
            {
                "expected_managed_teams",
                "reported_managed_teams",
                "missing_managed_teams",
                "field_team_campaign_locations_reached_ratio",
                "field_team_campaign_start_locations",
                "field_team_campaign_locations_reached",
                "field_team_campaign_locations_remaining",
                "temporarily_managed_sources",
                "permanently_managed_sources",
                "initiative_managed_sources",
                "local_authority_managed_sources",
                "field_teams_reporting_community_support",
                "supporting_community_teams",
                "community_participants",
                "tires_collected",
            },
        ),
        "risk": (
            {"intervention_recorded_detail_count", "positive_with_intervention_detail_count"},
            {
                "breeding_source_inspections",
                "larval_result_inspections",
                "larval_positive_inspections",
                "intervention_recorded_inspections",
                "positive_inspections_with_intervention",
                "positive_source_intervention_coverage_ratio",
                "temphos_applied_inspections",
                "growth_regulator_applied_inspections",
                "reported_temphos_ml",
                "reported_growth_regulator_grams",
            },
        ),
        "intervention": (
            {"intervention_type_display_name"},
            {"intervention_type_inspections"},
        ),
        "pulse": (
            set(),
            {
                "campaign_start_locations",
                "campaign_locations_reached",
                "campaign_locations_remaining",
                "campaign_locations_reached_ratio",
                "daily_locations_reached",
                "field_reporting_coverage_ratio",
                "supervision_reporting_coverage_ratio",
                "hours_since_latest_progress_report",
            },
        ),
    }
    for dataset_key, (column_names, metric_names) in required.items():
        dataset = datasets[dataset_key]
        observed_columns = {column.column_name for column in dataset.columns}
        observed_metrics = {metric.metric_name for metric in dataset.metrics}
        missing_columns = sorted(column_names - observed_columns)
        missing_metrics = sorted(metric_names - observed_metrics)
        if missing_columns or missing_metrics:
            raise SystemExit(
                f"Dataset {dataset.id} metadata incomplete: "
                f"columns={missing_columns}|metrics={missing_metrics}"
            )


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
    chart.query_context = json.dumps(
        query_context(chart, params), sort_keys=True
    )
    chart.changed_on = datetime.utcnow()
    return chart


app = create_app()

with app.app_context():
    from superset import db, security_manager
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if admin is None or dashboard is None:
        raise SystemExit("Required Superset admin/dashboard boundary not found")
    if (
        dashboard.dashboard_title != DASHBOARD_TITLE
        or dashboard.slug != DASHBOARD_SLUG
    ):
        raise SystemExit("Dashboard identity changed before migration")
    if {chart.id for chart in dashboard.slices} != {
        spec[0] for spec in CURRENT_CHARTS.values()
    }:
        raise SystemExit("Dashboard chart inventory changed; refusing replay")

    datasets = {
        key: load_dataset(db, dataset_id, dataset_name)
        for key, (dataset_id, dataset_name) in DATASETS.items()
    }
    require_dataset_fields(datasets)
    specs = chart_specs(datasets)

    existing_charts = {}
    for code, (chart_id, title, dataset_id, viz_type) in CURRENT_CHARTS.items():
        chart = db.session.get(Slice, chart_id)
        if chart is None:
            raise SystemExit(f"Chart {chart_id} does not exist")
        observed = (
            chart.slice_name,
            chart.datasource_id,
            chart.datasource_type,
            chart.viz_type,
        )
        expected = (title, dataset_id, "table", viz_type)
        if observed != expected:
            raise SystemExit(
                f"Chart {chart_id} boundary changed: {observed!r} != {expected!r}"
            )
        existing_charts[code] = chart

    new_codes = set(specs) - set(existing_charts)
    new_titles = [specs[code][0] for code in new_codes]
    existing_new_titles = (
        db.session.query(Slice.id, Slice.slice_name)
        .filter(Slice.slice_name.in_(new_titles))
        .order_by(Slice.id)
        .all()
    )
    if existing_new_titles:
        raise SystemExit(
            "Completion chart titles already exist; refusing replay: "
            f"{existing_new_titles}"
        )

    layout = json.loads(dashboard.position_json or "{}")
    for tab_id, expected_chart_ids in CURRENT_TABS.items():
        if tab_id not in layout:
            raise SystemExit(f"Dashboard tab {tab_id} is missing")
        observed_chart_ids = chart_ids_under(layout, tab_id)
        if observed_chart_ids != expected_chart_ids:
            raise SystemExit(
                f"Tab {tab_id} changed: {sorted(observed_chart_ids)}"
            )

    for code, chart in existing_charts.items():
        spec = specs.get(code)
        if spec is None:
            continue
        title, dataset, viz_type, params, description = spec
        if dataset.id != chart.datasource_id or viz_type != chart.viz_type:
            raise SystemExit(f"Target boundary changed for chart {chart.id}")
        chart.slice_name = title
        chart.description = f"{code}. {description}"
        if params is not None:
            params["slice_id"] = chart.id
            chart.params = json.dumps(params, sort_keys=True)
            chart.query_context = json.dumps(
                query_context(chart, params), sort_keys=True
            )
        chart.changed_by_fk = admin.id
        chart.changed_on = datetime.utcnow()

    created = {
        code: create_chart(db, admin, code, specs[code])
        for code in sorted(new_codes)
    }
    charts = {**existing_charts, **created}

    for tab_id, rows in TARGET_ROWS.items():
        rebuild_tab(layout, tab_id, rows, charts)
    update_remaining_chart_titles(layout, charts)

    all_chart_ids = {chart.id for chart in charts.values()}
    positioned_chart_ids = set(chart_tab_map(layout))
    if positioned_chart_ids != all_chart_ids:
        raise SystemExit(
            "Target layout chart mismatch: "
            f"missing={sorted(all_chart_ids - positioned_chart_ids)}|"
            f"extra={sorted(positioned_chart_ids - all_chart_ids)}"
        )

    old_metadata = json.loads(dashboard.json_metadata or "{}")
    dashboard.position_json = json.dumps(layout, sort_keys=True)
    dashboard.json_metadata = json.dumps(
        update_dashboard_metadata(old_metadata, charts, layout),
        sort_keys=True,
    )
    dashboard.slices = list(charts.values())
    dashboard.changed_by_fk = admin.id
    dashboard.changed_on = datetime.utcnow()

    if DRY_RUN:
        db.session.rollback()
        print(
            f"dry_run_ok|dashboard={dashboard.id}|charts={len(charts)}|"
            f"would_create={len(created)}|tabs={len(CURRENT_TABS)}"
        )
        raise SystemExit(0)

    db.session.commit()

    for code, chart in created.items():
        print(f"created|{code}|{chart.id}|{chart.slice_name}|{chart.viz_type}")
    print(
        f"migrated|dashboard={dashboard.id}|charts={len(charts)}|"
        f"created={len(created)}|tabs={len(CURRENT_TABS)}"
    )
