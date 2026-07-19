"""Create two unattached LSM target/responsibility drill charts once.

The script creates only the two exact saved charts declared below over virtual
dataset 201. It does not attach them to a dashboard or change any dashboard,
native filter, layout, publication state, dataset, or existing chart. The
default execution is a transactional dry run. Apply exactly once with:

LSM_FIELD_DRILL_CHARTS_CREATE_APPLY=1
"""

import hashlib
import json
import os
from copy import deepcopy
from datetime import datetime

from flask import g
from superset.app import create_app


DATASET_ID = 201
DATASET_NAME = "lsm_village_workday_status"
APPLY = (
    os.environ.get("LSM_FIELD_DRILL_CHARTS_CREATE_APPLY") == "1"
)

CHARTS = {
    "TL01": {
        "title": "Target Location Summary",
        "description": (
            "One row per target location in the selected scope. Distinct "
            "location reach is preserved across multiple assignments; "
            "responsibility and field outputs remain available as measures."
        ),
        "groupby": [
            "governorate_name",
            "district_name",
            "subdistrict_name",
            "target_org_unit_uid",
            "target_org_unit_code",
            "target_org_unit_name",
        ],
        "metrics": [
            "current_assignments",
            "configured_field_teams",
            "campaign_locations_reached",
            "campaign_locations_remaining",
            "assignment_workdays_reported",
            "field_submissions",
            "reported_breeding_sources",
            "breeding_source_inspections",
            "larval_positive_inspections",
            "larval_positivity_ratio",
            "intervention_recorded_inspections",
            "positive_source_intervention_coverage_ratio",
            "reported_temphos_ml",
            "reported_growth_regulator_grams",
        ],
    },
    "AR01": {
        "title": "Assignment Responsibility Summary",
        "description": (
            "One row per field assignment in the selected scope. The "
            "assignment identifies the responsible Team and target location; "
            "reported and unreported Workday counts are descriptive and do "
            "not grade campaign pace."
        ),
        "groupby": [
            "operational_supervisor_person_filter_label",
            "field_team_person_filter_label",
            "assignment_uid",
            "governorate_name",
            "district_name",
            "subdistrict_name",
            "target_org_unit_code",
            "target_org_unit_name",
            "planned_workday_name",
            "target_membership_label",
        ],
        "metrics": [
            "current_assignments",
            "campaign_locations_reached",
            "assignment_workdays_reported",
            "assignment_workdays_not_reported",
            "planned_assignments_reported",
            "field_submissions",
            "reported_breeding_sources",
            "breeding_source_inspections",
            "larval_positive_inspections",
            "larval_positivity_ratio",
            "intervention_recorded_inspections",
            "positive_source_intervention_coverage_ratio",
            "reported_temphos_ml",
            "reported_growth_regulator_grams",
        ],
    },
}


def digest(value):
    if isinstance(value, str):
        encoded = value.encode()
    else:
        encoded = json.dumps(
            value, default=str, sort_keys=True
        ).encode()
    return hashlib.sha256(encoded).hexdigest()


def dashboard_state(dashboards):
    return {
        dashboard.id: digest(
            {
                "title": dashboard.dashboard_title,
                "slug": dashboard.slug,
                "published": dashboard.published,
                "description": dashboard.description,
                "css": dashboard.css,
                "position_json": dashboard.position_json,
                "json_metadata": dashboard.json_metadata,
                "owners": sorted(
                    owner.username for owner in dashboard.owners
                ),
                "chart_ids": sorted(
                    chart.id for chart in dashboard.slices
                ),
            }
        )
        for dashboard in dashboards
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
        "filterOptionName": f"filter_{column}",
        "fromFormData": True,
        "isExtra": False,
        "isNew": False,
        "operator": operator,
        "sqlExpression": None,
        "subject": column,
    }


def chart_params(spec):
    return {
        "adhoc_filters": [
            temporal_filter("workday_date"),
            simple_filter(
                "campaign_observed_workday_flag", True
            ),
        ],
        "allow_rearrange_columns": True,
        "all_columns": [],
        "datasource": f"{DATASET_ID}__table",
        "emit_filter": True,
        "groupby": spec["groupby"],
        "include_search": True,
        "metrics": spec["metrics"],
        "order_by_cols": [],
        "order_desc": True,
        "query_mode": "aggregate",
        "row_limit": 12000,
        "server_pagination": True,
        "server_page_length": 100,
        "show_cell_bars": False,
        "show_totals": False,
        "table_timestamp_format": "%Y-%m-%d %H:%M:%S",
        "viz_type": "table",
    }


def query_filter(item):
    result = {
        "col": item["subject"],
        "op": item["operator"],
    }
    if "comparator" in item:
        result["val"] = item["comparator"]
    return result


def base_query(params, row_limit):
    return {
        "filters": [
            query_filter(item)
            for item in params.get("adhoc_filters", [])
        ],
        "extras": {"having": "", "where": ""},
        "applied_time_extras": {},
        "columns": list(params["groupby"]),
        "metrics": list(params["metrics"]),
        "annotation_layers": [],
        "series_limit": 0,
        "group_others_when_limit_reached": False,
        "order_desc": True,
        "url_params": {},
        "custom_params": {},
        "custom_form_data": {},
        "row_limit": row_limit,
        "row_offset": 0,
        "post_processing": [],
        "time_offsets": [],
    }


def query_context(chart_id, params):
    initial = base_query(
        params, params["server_page_length"]
    )
    rowcount = base_query(params, params["row_limit"])
    rowcount["is_rowcount"] = True
    form_data = deepcopy(params)
    form_data.update(
        {
            "force": False,
            "result_format": "json",
            "result_type": "full",
            "slice_id": chart_id,
        }
    )
    return {
        "datasource": {"id": DATASET_ID, "type": "table"},
        "force": False,
        "queries": [initial, rowcount],
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


def validate_context(
    schema, command_class, raw_context, code
):
    context = schema().load(raw_context)
    command = command_class(context)
    command.validate()
    result = command.run()
    errors = [
        query.get("error")
        for query in result.get("queries", [])
        if query.get("error")
    ]
    if errors:
        raise SystemExit(f"Chart {code} query failed: {errors}")


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.charts.schemas import ChartDataQueryContextSchema
    from superset.commands.chart.data.get_data_command import ChartDataCommand
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Superset admin user not found")
    adel = security_manager.find_user(username="adel")
    owners = [admin] + ([adel] if adel is not None else [])

    dataset = db.session.get(SqlaTable, DATASET_ID)
    expected_boundary = (
        DATASET_NAME,
        "lsm_work",
        "SELECT * FROM lsm_work.lsm_village_workday_status",
        True,
    )
    observed_boundary = (
        dataset.table_name if dataset else None,
        dataset.schema if dataset else None,
        dataset.sql if dataset else None,
        dataset.is_sqllab_view if dataset else None,
    )
    if observed_boundary != expected_boundary:
        raise SystemExit(
            f"Dataset boundary changed: {observed_boundary!r}"
        )

    column_names = {
        column.column_name for column in dataset.columns
    }
    metric_names = {
        metric.metric_name for metric in dataset.metrics
    }
    required_columns = {
        column
        for spec in CHARTS.values()
        for column in spec["groupby"]
    }
    required_metrics = {
        metric
        for spec in CHARTS.values()
        for metric in spec["metrics"]
    }
    if (
        required_columns - column_names
        or required_metrics - metric_names
    ):
        raise SystemExit(
            "Dataset metadata is incomplete: "
            f"columns={sorted(required_columns - column_names)}|"
            f"metrics={sorted(required_metrics - metric_names)}"
        )

    titles = {
        f"{code} · {spec['title']}"
        for code, spec in CHARTS.items()
    }
    existing = (
        db.session.query(Slice)
        .filter(Slice.slice_name.in_(titles))
        .order_by(Slice.id)
        .all()
    )
    if existing:
        by_title = {
            chart.slice_name: chart for chart in existing
        }
        if set(by_title) != titles:
            raise SystemExit(
                "Partial drill-chart boundary exists: "
                f"{[(chart.id, chart.slice_name) for chart in existing]}"
            )
        with app.test_request_context():
            g.user = admin
            for code, spec in CHARTS.items():
                chart = by_title[f"{code} · {spec['title']}"]
                if (
                    chart.datasource_id != DATASET_ID
                    or chart.datasource_type != "table"
                    or chart.viz_type != "table"
                    or chart.dashboards
                ):
                    raise SystemExit(
                        f"Existing chart {chart.id} boundary changed"
                    )
                params = json.loads(chart.params or "{}")
                if (
                    params.get("groupby") != spec["groupby"]
                    or params.get("metrics") != spec["metrics"]
                ):
                    raise SystemExit(
                        f"Existing chart {chart.id} meaning changed"
                    )
                validate_context(
                    ChartDataQueryContextSchema,
                    ChartDataCommand,
                    json.loads(chart.query_context),
                    code,
                )
                print(
                    f"chart_ok|code={code}|id={chart.id}|"
                    "attached=false|queries=2"
                )
        existing_ids = {
            code: by_title[f"{code} · {spec['title']}"].id
            for code, spec in CHARTS.items()
        }
        db.session.rollback()
        print(
            "already_created|"
            + "|".join(
                f"{code}={existing_ids[code]}"
                for code in sorted(CHARTS)
            )
            + "|dashboards_unchanged=true"
        )
        raise SystemExit(0)

    dashboards = db.session.query(Dashboard).order_by(
        Dashboard.id
    ).all()
    before = dashboard_state(dashboards)
    created = {}

    if not APPLY:
        with app.test_request_context():
            g.user = admin
            for code, spec in CHARTS.items():
                params = chart_params(spec)
                validate_context(
                    ChartDataQueryContextSchema,
                    ChartDataCommand,
                    query_context(0, params),
                    code,
                )
                print(
                    f"chart_query_ok|code={code}|"
                    "attached=false|queries=2"
                )
        db.session.rollback()
        print(
            "dry_run_ok|charts=2|dashboards_unchanged=true"
        )
        raise SystemExit(0)

    with app.test_request_context():
        g.user = admin
        for code, spec in CHARTS.items():
            params = chart_params(spec)
            chart = Slice(
                slice_name=f"{code} · {spec['title']}",
                datasource_id=DATASET_ID,
                datasource_type="table",
                datasource_name=DATASET_NAME,
                viz_type="table",
                params="{}",
                description=f"{code}. {spec['description']}",
                created_by_fk=admin.id,
                changed_by_fk=admin.id,
            )
            chart.owners = owners
            db.session.add(chart)
            db.session.flush()
            params["slice_id"] = chart.id
            chart.params = json.dumps(
                params, ensure_ascii=False, sort_keys=True
            )
            chart.query_context = json.dumps(
                query_context(chart.id, params),
                ensure_ascii=False,
                sort_keys=True,
            )
            chart.changed_on = datetime.utcnow()
            created[code] = chart
            print(
                f"chart_prepared|code={code}|id={chart.id}|"
                f"rows=one_{'target' if code == 'TL01' else 'assignment'}|"
                "attached=false"
            )

    db.session.flush()
    after = dashboard_state(dashboards)
    if after != before:
        raise SystemExit("A dashboard changed during chart creation")

    db.session.commit()
    with app.test_request_context():
        g.user = admin
        for code, chart in created.items():
            validate_context(
                ChartDataQueryContextSchema,
                ChartDataCommand,
                json.loads(chart.query_context),
                code,
            )
            print(
                f"chart_query_ok|code={code}|id={chart.id}|"
                "queries=2"
            )
    print(
        "created|"
        + "|".join(
            f"{code}={created[code].id}"
            for code in sorted(created)
        )
        + "|dashboards_unchanged=true"
    )
