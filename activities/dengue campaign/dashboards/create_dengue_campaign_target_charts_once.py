"""Create three unattached charts over the campaign-wide target dataset.

The charts expose population once per assigned org-unit target and map only
targets with reusable coordinates. No dashboard, layout, filter scope, or
publication state is changed. The default execution validates then rolls back;
apply with DENGUE_CAMPAIGN_TARGET_CHARTS_APPLY=1.
"""

import json
import os
from copy import deepcopy

from flask import g
from sqlalchemy import text
from superset.app import create_app


APPLY = os.environ.get("DENGUE_CAMPAIGN_TARGET_CHARTS_APPLY") == "1"
DATASET_ID = 213
CHART_SPECS = {
    "T01": {
        "title": "السكان المستهدفون بالحماية (القيم المتوفرة)",
        "viz_type": "big_number_total",
        "description": (
            "مجموع قيم السكان المستهدفين المتوفرة، محسوبة مرة واحدة لكل "
            "هدف مكاني في نطاق الحملة."
        ),
    },
    "T02": {
        "title": "أهداف الحملة والسكان المستهدفون",
        "viz_type": "table",
        "description": (
            "قائمة جميع أهداف الحملة الحالية وقيمة السكان المستهدفين "
            "المتوفرة لكل هدف؛ الفراغ يعني عدم وجود قيمة مصدرية."
        ),
    },
    "T03": {
        "title": "خريطة أهداف الحملة ذات الإحداثيات المتوفرة",
        "viz_type": "deck_scatter",
        "description": (
            "تعرض أهداف الحملة التي لها إحداثيات مرجعية قابلة لإعادة "
            "الاستخدام فقط؛ غياب النقطة لا يستبعد الهدف من الحملة."
        ),
    },
}


def sql_filter(expression):
    return {
        "clause": "WHERE",
        "comparator": None,
        "datasourceWarning": False,
        "expressionType": "SQL",
        "filterOptionName": "filter_coordinates_available",
        "fromFormData": True,
        "operator": None,
        "sqlExpression": expression,
        "subject": None,
    }


def base_params(viz_type):
    return {
        "datasource": f"{DATASET_ID}__table",
        "viz_type": viz_type,
        "adhoc_filters": [],
        "row_limit": 10000,
    }


def chart_params(code):
    viz_type = CHART_SPECS[code]["viz_type"]
    params = base_params(viz_type)
    if code == "T01":
        params.update(
            {
                "metric": "known_population_protection_target",
                "header_font_size": 0.34,
                "subheader_font_size": 0.12,
                "y_axis_format": ",d",
            }
        )
    elif code == "T02":
        params.update(
            {
                "all_columns": [
                    "target_org_unit_name",
                    "local_area_name",
                    "district_name",
                    "governorate_name",
                    "planned_population",
                    "longitude",
                    "latitude",
                ],
                "allow_rearrange_columns": True,
                "emit_filter": True,
                "include_search": True,
                "order_by_cols": [],
                "query_mode": "raw",
                "row_limit": 1000,
                "server_pagination": True,
                "server_page_length": 100,
                "show_cell_bars": False,
                "show_totals": False,
                "table_timestamp_format": "smart_date",
            }
        )
    elif code == "T03":
        params["adhoc_filters"] = [
            sql_filter(
                "latitude IS NOT NULL AND longitude IS NOT NULL"
            )
        ]
        params.update(
            {
                "autozoom": True,
                "color_picker": {
                    "a": 1,
                    "b": 135,
                    "g": 122,
                    "r": 0,
                },
                "color_scheme": "supersetColors",
                "color_scheme_type": "categorical_palette",
                "default_breakpoint_color": {
                    "a": 1,
                    "b": 158,
                    "g": 158,
                    "r": 158,
                },
                "dimension": "district_name",
                "emit_filter": False,
                "extra_form_data": {},
                "filter_nulls": True,
                "granularity": None,
                "js_columns": [],
                "legend_format": "SMART_NUMBER",
                "legend_position": "bl",
                "mapbox_style": (
                    "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
                ),
                "max_radius": 18,
                "min_radius": 5,
                "multiplier": 250,
                "point_radius_fixed": {
                    "type": "metric",
                    "value": "campaign_targets",
                },
                "point_unit": "radius_m",
                "row_limit": 20000,
                "spatial": {
                    "type": "latlong",
                    "latCol": "latitude",
                    "lonCol": "longitude",
                },
                "time_grain_sqla": None,
                "time_range": "No filter",
                "tooltip_contents": [
                    "target_org_unit_name",
                    "local_area_name",
                    "district_name",
                    "governorate_name",
                    "planned_population",
                ],
                "viewport": {
                    "bearing": 0,
                    "latitude": 16.7,
                    "longitude": 44.5,
                    "pitch": 0,
                    "zoom": 7,
                },
            }
        )
    else:
        raise SystemExit(f"Unknown target chart {code}")
    return params


def base_query(columns, metrics, row_limit, where=""):
    return {
        "filters": [],
        "extras": {"having": "", "where": where},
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
        "row_limit": row_limit,
        "row_offset": 0,
        "post_processing": [],
        "time_offsets": [],
        "is_timeseries": False,
    }


def chart_queries(code, params):
    if code == "T01":
        return [
            base_query(
                [],
                [params["metric"]],
                params["row_limit"],
            )
        ]
    if code == "T02":
        return [
            base_query(
                list(params["all_columns"]),
                [],
                params["server_page_length"],
            )
        ]
    if code == "T03":
        columns = [
            params["spatial"]["lonCol"],
            params["spatial"]["latCol"],
            *params["tooltip_contents"],
            params["dimension"],
        ]
        metric = params["point_radius_fixed"]["value"]
        query = base_query(
            list(dict.fromkeys(columns)),
            [metric],
            params["row_limit"],
            "latitude IS NOT NULL AND longitude IS NOT NULL",
        )
        query["orderby"] = [[metric, False]]
        return [query]
    raise SystemExit(f"Unknown target chart {code}")


def query_context(chart, code, params):
    form_data = deepcopy(params)
    form_data.update(
        {
            "force": False,
            "result_format": "json",
            "result_type": "full",
            "slice_id": chart.id,
        }
    )
    return {
        "datasource": {"id": DATASET_ID, "type": "table"},
        "force": False,
        "queries": chart_queries(code, params),
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.charts.schemas import ChartDataQueryContextSchema
    from superset.commands.chart.data.get_data_command import ChartDataCommand
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    dataset = db.session.get(SqlaTable, DATASET_ID)
    if (
        dataset is None
        or dataset.database_id != 1
        or dataset.schema != "dengue_work"
        or dataset.table_name != "dengue_campaign_target"
    ):
        raise SystemExit("Campaign target dataset boundary changed")
    columns = {column.column_name for column in dataset.columns}
    metrics = {metric.metric_name for metric in dataset.metrics}
    required_columns = {
        "target_org_unit_name",
        "local_area_name",
        "district_name",
        "governorate_name",
        "planned_population",
        "longitude",
        "latitude",
    }
    required_metrics = {
        "campaign_targets",
        "known_population_protection_target",
    }
    if (
        required_columns - columns
        or required_metrics - metrics
        or "planned_houses" in columns
    ):
        raise SystemExit(
            "Campaign target dataset metadata is incomplete or contains "
            "indoor planned houses"
        )

    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Required owner admin does not exist")

    titles = {
        code: f"{code} · {spec['title']}"
        for code, spec in CHART_SPECS.items()
    }
    existing = (
        db.session.query(Slice)
        .filter(Slice.slice_name.in_(titles.values()))
        .order_by(Slice.id)
        .all()
    )
    if existing:
        if (
            len(existing) != len(CHART_SPECS)
            or {chart.slice_name for chart in existing}
            != set(titles.values())
        ):
            raise SystemExit(
                "Partial campaign target chart boundary: "
                f"{[(chart.id, chart.slice_name) for chart in existing]}"
            )
        existing_by_code = {
            chart.slice_name.split(" · ", 1)[0]: chart
            for chart in existing
        }
        with app.test_request_context():
            g.user = admin
            for code, chart in sorted(existing_by_code.items()):
                if (
                    chart.datasource_id != DATASET_ID
                    or chart.datasource_type != "table"
                    or chart.dashboards
                    or not chart.query_context
                ):
                    raise SystemExit(
                        f"Existing chart {chart.id} boundary changed"
                    )
                context = ChartDataQueryContextSchema().load(
                    json.loads(chart.query_context)
                )
                command = ChartDataCommand(context)
                command.validate()
                result = command.run()
                errors = [
                    query.get("error")
                    for query in result.get("queries", [])
                    if query.get("error")
                ]
                if errors:
                    raise SystemExit(
                        f"Chart {code} query failed: {errors}"
                    )
                print(
                    f"query_ok|code={code}|chart={chart.id}|"
                    f"rows={[len(query.get('data') or []) for query in result.get('queries', [])]}"
                )
        db.session.rollback()
        print(
            "already_exists|"
            + "|".join(
                f"{code}={chart.id}"
                for code, chart in sorted(existing_by_code.items())
            )
            + "|attached=false|dashboard_changed=false"
        )
        raise SystemExit(0)

    if not APPLY:
        source_sql = dataset.sql.strip().rstrip(";")
        preflight_sql = text(
            "SELECT "
            "count(*) AS targets, "
            "count(planned_population) AS targets_with_population, "
            "sum(planned_population) AS known_population_target, "
            "count(*) FILTER ("
            "WHERE longitude IS NOT NULL AND latitude IS NOT NULL"
            ") AS targets_with_coordinates "
            f"FROM ({source_sql}) AS campaign_target"
        )
        with dataset.database.get_sqla_engine() as engine:
            with engine.connect() as connection:
                preflight = connection.execute(
                    preflight_sql
                ).mappings().one()
        if dict(preflight) != {
            "targets": 68,
            "targets_with_population": 57,
            "known_population_target": 45922,
            "targets_with_coordinates": 20,
        }:
            raise SystemExit(
                f"Unexpected campaign target preflight: "
                f"{dict(preflight)}"
            )
        db.session.rollback()
        print(
            "dry_run_ok|dataset=213|charts=3|"
            "attached=false|dashboard_changed=false|"
            "saved_rows_created=0"
        )
        raise SystemExit(0)

    before_dashboard_state = {
        dashboard.id: (
            dashboard.position_json,
            dashboard.json_metadata,
            dashboard.published,
            tuple(sorted(chart.id for chart in dashboard.slices)),
            dashboard.changed_on,
        )
        for dashboard in db.session.query(Dashboard).all()
    }

    charts = {}
    for code, spec in CHART_SPECS.items():
        chart = Slice(
            slice_name=titles[code],
            datasource_id=dataset.id,
            datasource_type="table",
            datasource_name=dataset.table_name,
            viz_type=spec["viz_type"],
            params="{}",
            query_context=None,
            description=f"{code}. {spec['description']}",
            created_by_fk=admin.id,
            changed_by_fk=admin.id,
        )
        chart.owners = [admin]
        db.session.add(chart)
        db.session.flush()
        params = chart_params(code)
        params["slice_id"] = chart.id
        chart.params = json.dumps(
            params,
            ensure_ascii=False,
            sort_keys=True,
        )
        chart.query_context = json.dumps(
            query_context(chart, code, params),
            ensure_ascii=False,
            sort_keys=True,
        )
        charts[code] = chart
    db.session.flush()

    after_dashboard_state = {
        dashboard.id: (
            dashboard.position_json,
            dashboard.json_metadata,
            dashboard.published,
            tuple(sorted(chart.id for chart in dashboard.slices)),
            dashboard.changed_on,
        )
        for dashboard in db.session.query(Dashboard).all()
    }
    if after_dashboard_state != before_dashboard_state:
        raise SystemExit(
            "Unattached chart creation changed a dashboard"
        )

    with app.test_request_context():
        g.user = admin
        for code, chart in charts.items():
            context = ChartDataQueryContextSchema().load(
                json.loads(chart.query_context)
            )
            command = ChartDataCommand(context)
            command.validate()
            result = command.run()
            errors = [
                query.get("error")
                for query in result.get("queries", [])
                if query.get("error")
            ]
            if errors:
                raise SystemExit(
                    f"Chart {code} query failed: {errors}"
                )
            print(
                f"query_ok|code={code}|chart={chart.id}|"
                f"rows={[len(query.get('data') or []) for query in result.get('queries', [])]}"
            )

    db.session.commit()
    print(
        "applied|dataset=213|"
        + "|".join(
            f"{code}={chart.id}"
            for code, chart in sorted(charts.items())
        )
        + "|attached=false|dashboard_changed=false"
    )
