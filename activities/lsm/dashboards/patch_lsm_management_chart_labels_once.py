"""Apply operational display labels to the completed LSM charts once.

Superset 6 displays saved metric identifiers literally in chart series and
aggregate-table headers. This bounded patch aliases the same accepted metric
expressions to management-readable labels and replaces two old entomology
custom labels. It changes no dataset, filter, chart type, layout, unit, grain,
or calculation.

The old E01 labels are the replay guard. After success they are absent, so this
script refuses to overwrite later chart edits.
"""

import json
import os
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


DASHBOARD_ID = 194
DRY_RUN = os.environ.get("LSM_CHART_LABEL_PATCH_DRY_RUN") == "1"

EXPECTED_CHARTS = {
    611: ("Reporting Teams By Form And Workday", 185),
    617: ("Field Workload And Reported Outputs", 186),
    621: ("Supervisor Report And Field Team Progress", 187),
    623: ("Team Progress For Management Feedback", 187),
    628: ("Entomology Visits And Observations", 191),
    635: ("Campaign Locations Reached (%)", 194),
    636: ("Campaign Locations Reached", 194),
    637: ("Latest Workday Locations Reached", 194),
    638: ("Field Team Reporting Coverage", 194),
    639: ("Teams Covered By Supervisor Reports", 194),
    640: ("Hours Since Latest Progress Report", 194),
    641: ("Daily Locations Reached And Campaign Progress", 194),
    642: ("Locations Reached By Team And Workday", 194),
    643: ("Breeding Sources Inspected", 192),
    644: ("Positivity By Breeding Source", 192),
    645: ("Positive Sources With Intervention (%)", 192),
    646: ("Positive Sources By Supervisor And Type", 192),
    647: ("Intervention Types By Workday", 193),
    648: ("Field-Applied Temphos (mL)", 192),
    649: ("Field-Applied Growth Regulator (g)", 192),
    661: ("Larval Positivity Counts By Breeding Source", 192),
    662: ("Intervention Counts By Breeding Source", 192),
    663: ("Product-Applied Inspections By Workday", 192),
    664: ("Campaign Start Locations", 194),
    665: ("Campaign Locations Remaining", 194),
    667: ("Supervisor-Reported Breeding-Source Management", 187),
    668: ("Community Support Reported By Supervisor", 187),
    669: ("Tires Collected By Supervisor", 187),
}

METRICS = {
    185: {
        "configured_reporting_teams": (
            "COUNT(DISTINCT CASE WHEN configured_current_team_flag THEN reporting_team_uid END)",
            "Configured Reporting Teams",
        ),
        "observed_reporting_teams": (
            "COUNT(DISTINCT CASE WHEN reporting_status = 'observed' THEN reporting_team_uid END)",
            "Reporting Teams",
        ),
    },
    186: {
        "breeding_source_inspections": (
            "SUM(breeding_source_detail_count)",
            "Breeding-Source Inspections",
        ),
        "reported_breeding_habitats": (
            "SUM(reported_breeding_habitat_count)",
            "Reported Breeding Sources",
        ),
    },
    187: {
        "expected_managed_teams": (
            "COUNT(DISTINCT CASE WHEN current_managed_team_flag THEN field_team_uid END)",
            "Expected Field Teams",
        ),
        "reported_managed_teams": (
            "COUNT(DISTINCT CASE WHEN current_managed_team_flag AND observation_status = 'observed' THEN field_team_uid END)",
            "Teams With Supervisor Report",
        ),
        "missing_managed_teams": (
            "GREATEST(COUNT(DISTINCT CASE WHEN current_managed_team_flag THEN field_team_uid END) - COUNT(DISTINCT CASE WHEN current_managed_team_flag AND observation_status = 'observed' THEN field_team_uid END), 0)",
            "Teams Missing Supervisor Report",
        ),
        "field_team_campaign_locations_reached_ratio": (
            "SUM(direct_cumulative_snapshot_target_count)::numeric / NULLIF(SUM(direct_go_live_target_count), 0)",
            "Campaign Locations Reached (%)",
        ),
        "field_team_campaign_start_locations": (
            "SUM(direct_go_live_target_count)",
            "Campaign Start Locations",
        ),
        "field_team_campaign_locations_reached": (
            "SUM(direct_cumulative_snapshot_target_count)",
            "Campaign Locations Reached",
        ),
        "field_team_campaign_locations_remaining": (
            "GREATEST(SUM(direct_go_live_target_count) - SUM(direct_cumulative_snapshot_target_count), 0)",
            "Campaign Locations Remaining",
        ),
        "temporarily_managed_sources": (
            "SUM(temporarily_managed_habitats)",
            "Temporary Management (Drainage)",
        ),
        "permanently_managed_sources": (
            "SUM(permanently_managed_habitats)",
            "Permanent Management (Filling/Removal)",
        ),
        "initiative_managed_sources": (
            "SUM(initiatively_managed_habitats)",
            "Managed Through Community Initiatives",
        ),
        "local_authority_managed_sources": (
            "SUM(local_authorities_managed_habitats)",
            "Managed Through Local Authorities",
        ),
        "field_teams_reporting_community_support": (
            "COUNT(DISTINCT CASE WHEN COALESCE(community_initiative_teams, 0) > 0 OR COALESCE(community_initiative_team_members, 0) > 0 THEN field_team_uid END)",
            "Field Teams Reporting Community Support",
        ),
        "supporting_community_teams": (
            "SUM(community_initiative_teams)",
            "Supporting Community Teams",
        ),
        "community_participants": (
            "SUM(community_initiative_team_members)",
            "Community Participants",
        ),
        "tires_collected": (
            "SUM(total_tires_collected)",
            "Tires Collected",
        ),
    },
    192: {
        "breeding_source_inspections": (
            "SUM(inspected_detail_count)",
            "Breeding-Source Inspections",
        ),
        "larval_result_inspections": (
            "SUM(larval_presence_answered_detail_count)",
            "Inspections With Larval Result",
        ),
        "larval_positive_inspections": (
            "SUM(larval_positive_detail_count)",
            "Larval-Positive Inspections",
        ),
        "larval_positivity_ratio": (
            "SUM(larval_positive_detail_count)::numeric / NULLIF(SUM(larval_presence_answered_detail_count), 0)",
            "Larval Positivity (%)",
        ),
        "intervention_recorded_inspections": (
            "SUM(intervention_recorded_detail_count)",
            "Inspections With Intervention",
        ),
        "positive_inspections_with_intervention": (
            "SUM(positive_with_intervention_detail_count)",
            "Positive Inspections With Intervention",
        ),
        "positive_source_intervention_coverage_ratio": (
            "SUM(positive_with_intervention_detail_count)::numeric / NULLIF(SUM(larval_positive_detail_count), 0)",
            "Positive Sources With Intervention (%)",
        ),
        "temphos_applied_inspections": (
            "SUM(temphos_applied_detail_count)",
            "Temphos-Applied Inspections",
        ),
        "growth_regulator_applied_inspections": (
            "SUM(growth_regulator_applied_detail_count)",
            "Growth-Regulator-Applied Inspections",
        ),
        "reported_temphos_ml": (
            "SUM(reported_temphos_ml)",
            "Temphos Applied (mL)",
        ),
        "reported_growth_regulator_grams": (
            "SUM(reported_growth_regulator_grams)",
            "Growth Regulator Applied (g)",
        ),
    },
    193: {
        "intervention_type_inspections": (
            "SUM(intervention_detail_count)",
            "Inspections",
        ),
    },
    194: {
        "campaign_locations_reached_ratio": (
            "SUM(cumulative_snapshot_target_count)::numeric / NULLIF(SUM(go_live_target_count), 0)",
            "Campaign Locations Reached (%)",
        ),
        "campaign_start_locations": (
            "SUM(go_live_target_count)",
            "Campaign Start Locations",
        ),
        "campaign_locations_reached": (
            "SUM(cumulative_snapshot_target_count)",
            "Campaign Locations Reached",
        ),
        "campaign_locations_remaining": (
            "GREATEST(SUM(go_live_target_count) - SUM(cumulative_snapshot_target_count), 0)",
            "Campaign Locations Remaining",
        ),
        "daily_locations_reached": (
            "SUM(daily_distinct_target_count)",
            "Daily Locations Reached",
        ),
        "field_reporting_coverage_ratio": (
            "COUNT(DISTINCT CASE WHEN field_reporting_team_flag THEN field_team_uid END)::numeric / NULLIF(COUNT(DISTINCT CASE WHEN configured_current_team_flag THEN field_team_uid END), 0)",
            "Field Team Reporting Coverage (%)",
        ),
        "supervision_reporting_coverage_ratio": (
            "COUNT(DISTINCT CASE WHEN supervisor_reported_team_flag THEN field_team_uid END)::numeric / NULLIF(COUNT(DISTINCT CASE WHEN configured_current_team_flag THEN field_team_uid END), 0)",
            "Supervisor Report Coverage (%)",
        ),
        "hours_since_latest_progress_report": (
            "EXTRACT(EPOCH FROM (CURRENT_TIMESTAMP::timestamp - MAX(latest_progress_reporting_time))) / 3600.0",
            "Hours Since Latest Progress Report",
        ),
    },
}

EXACT_LABELS = {
    "Habitat details": "Habitat Observations",
    "Adult classification details": "Adult Mosquito Observations",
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


def transform_metric(value, mapping):
    if isinstance(value, str) and value in mapping:
        expression, label = mapping[value]
        return sql_metric(expression, label)
    return value


def transform_form_data(form_data, mapping):
    result = deepcopy(form_data)
    if "metric" in result:
        result["metric"] = transform_metric(result["metric"], mapping)
    for key in ("metrics", "metrics_b"):
        if key in result:
            result[key] = [
                transform_metric(metric, mapping) for metric in result[key]
            ]
    if "timeseries_limit_metric" in result:
        result["timeseries_limit_metric"] = transform_metric(
            result["timeseries_limit_metric"], mapping
        )
    return result


def transform_query(query, mapping):
    result = deepcopy(query)
    result["metrics"] = [
        transform_metric(metric, mapping) for metric in result.get("metrics", [])
    ]
    for order_item in result.get("orderby", []):
        if order_item and isinstance(order_item[0], str) and order_item[0] in mapping:
            order_item[0] = mapping[order_item[0]][1]
    for operation in result.get("post_processing", []):
        options = operation.get("options", {})
        if operation.get("operation") == "pivot":
            aggregates = options.get("aggregates", {})
            options["aggregates"] = {
                mapping.get(name, (None, name))[1]: value
                for name, value in aggregates.items()
            }
        elif operation.get("operation") == "rank":
            options["metric"] = transform_metric(
                options.get("metric"), mapping
            )
    return result


def replace_exact_labels(value):
    if isinstance(value, str):
        return EXACT_LABELS.get(value, value)
    if isinstance(value, list):
        return [replace_exact_labels(item) for item in value]
    if isinstance(value, dict):
        return {
            EXACT_LABELS.get(key, key): replace_exact_labels(item)
            for key, item in value.items()
        }
    return value


app = create_app()

with app.app_context():
    from superset import db, security_manager
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if admin is None or dashboard is None:
        raise SystemExit("Required Superset boundary is missing")
    if len(dashboard.slices) != 38:
        raise SystemExit("Dashboard chart inventory changed before label patch")

    e01 = db.session.get(Slice, 628)
    if e01 is None or not all(
        label in json.dumps(json.loads(e01.params or "{}"))
        for label in EXACT_LABELS
    ):
        raise SystemExit("Old E01 label boundary is absent; refusing replay")

    charts = []
    for chart_id, (title, dataset_id) in EXPECTED_CHARTS.items():
        chart = db.session.get(Slice, chart_id)
        if chart is None or (
            chart.slice_name,
            chart.datasource_id,
            chart.datasource_type,
        ) != (title, dataset_id, "table"):
            raise SystemExit(f"Chart boundary changed: {chart_id}")
        mapping = METRICS.get(dataset_id, {})
        params = transform_form_data(json.loads(chart.params), mapping)
        params = replace_exact_labels(params)
        chart.params = json.dumps(params, sort_keys=True)
        if chart.query_context is not None:
            context = json.loads(chart.query_context)
            context["queries"] = [
                transform_query(query, mapping)
                for query in context.get("queries", [])
            ]
            context["form_data"] = transform_form_data(
                context.get("form_data", {}), mapping
            )
            context = replace_exact_labels(context)
            chart.query_context = json.dumps(context, sort_keys=True)
        chart.changed_by_fk = admin.id
        chart.changed_on = datetime.utcnow()
        charts.append(chart)

    if DRY_RUN:
        db.session.rollback()
        print(f"dry_run_ok|charts={len(charts)}")
        raise SystemExit(0)

    db.session.commit()
    print(f"patched|charts={len(charts)}|values_unchanged=true")
