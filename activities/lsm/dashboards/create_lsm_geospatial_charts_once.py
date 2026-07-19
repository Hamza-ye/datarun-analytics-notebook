"""Create three unattached LSM target-location map charts once.

The script creates only the exact saved charts declared below. It does not
attach them to a dashboard or change any dashboard, native filter, layout,
publication state, dataset, or existing chart. The default execution is a
transactional dry run. Apply exactly once with:

LSM_GEOSPATIAL_CHARTS_CREATE_APPLY=1
"""

import hashlib
import json
import os
from copy import deepcopy
from datetime import datetime

from flask import g
from superset.app import create_app


APPLY = os.environ.get("LSM_GEOSPATIAL_CHARTS_CREATE_APPLY") == "1"

SCHEMA = "lsm_work"
FIELD_DATASET = "lsm_field_observation_location_map"
INTERVENTION_DATASET = "lsm_intervention_location_map"
TILE_URL = (
    "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
)
VIEWPORT = {
    "bearing": 0,
    "latitude": 15.7,
    "longitude": 44.2,
    "pitch": 0,
    "zoom": 5,
}


CHARTS = {
    "LM01": {
        "title": "Intervention Types By Target Location",
        "dataset": INTERVENTION_DATASET,
        "viz_type": "deck_scatter",
        "description": (
            "Distribution of selected field intervention types at campaign "
            "target locations. Coordinates identify the target location, not "
            "the individual breeding source or intervention."
        ),
        "dimension": "intervention_type_display_name",
        "radius_metric": "mapped_intervention_selections",
        "tooltip": [
            "target_org_unit_name",
            "workday_name",
            "breeding_source_type_name",
            "field_team_person_filter_label",
            "operational_supervisor_person_filter_label",
            "intervention_type_display_name",
        ],
        "adhoc_filters": [],
        "color_scheme": "googleCategory10c",
    },
    "LM02": {
        "title": "Potential Large-Source Review By Target Location",
        "dataset": FIELD_DATASET,
        "viz_type": "deck_scatter",
        "description": (
            "Operational screening of submitted breeding-source size bands "
            "at campaign target locations. Color separates multiple large "
            "dimensions, a large footprint, a deep source, and no large "
            "dimension. This does not confirm an exact size or a need for "
            "heavy equipment."
        ),
        "dimension": "large_source_screening_category",
        "radius_metric": "mapped_size_applicable_inspections",
        "tooltip": [
            "target_org_unit_name",
            "workday_name",
            "breeding_source_type_name",
            "breeding_source_length_name",
            "breeding_source_width_name",
            "breeding_source_depth_name",
            "field_team_person_filter_label",
            "operational_supervisor_person_filter_label",
        ],
        "adhoc_filters": [
            {
                "clause": "WHERE",
                "expressionType": "SQL",
                "sqlExpression": (
                    "breeding_source_length_sort_order IS NOT NULL "
                    "AND breeding_source_width_sort_order IS NOT NULL "
                    "AND breeding_source_depth_sort_order IS NOT NULL"
                ),
                "isExtra": False,
                "isNew": False,
            }
        ],
        "color_scheme": "bnbColors",
    },
    "LM03": {
        "title": "Breeding-Source-Type Concentration Across Target Locations",
        "dataset": FIELD_DATASET,
        "viz_type": "deck_hex",
        "description": (
            "Flat spatial concentration of production breeding-source "
            "inspections reported at campaign target locations. Filter by "
            "Breeding Source Type to compare one submitted type at a time. "
            "Coordinates are target locations, not source-level GPS."
        ),
        "size_metric": "mapped_breeding_source_inspections",
        "tooltip": [],
        "adhoc_filters": [],
        "color_scheme": "bnbColors",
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


def common_params(dataset_id, viz_type, tooltip, adhoc_filters):
    return {
        "adhoc_filters": adhoc_filters,
        "autozoom": True,
        "datasource": f"{dataset_id}__table",
        "emit_filter": False,
        "extra_form_data": {},
        "filter_nulls": True,
        "granularity": None,
        "js_columns": [],
        "mapbox_style": TILE_URL,
        "row_limit": 20000,
        "spatial": {
            "type": "latlong",
            "latCol": "latitude",
            "lonCol": "longitude",
        },
        "time_grain_sqla": None,
        "time_range": "No filter",
        "tooltip_contents": tooltip,
        "viewport": VIEWPORT,
        "viz_type": viz_type,
    }


def chart_params(spec, dataset_id):
    params = common_params(
        dataset_id,
        spec["viz_type"],
        spec["tooltip"],
        deepcopy(spec["adhoc_filters"]),
    )
    params.update(
        {
            "color_picker": {"a": 1, "b": 135, "g": 122, "r": 0},
            "color_scheme": spec["color_scheme"],
            "color_scheme_type": "categorical_palette",
            "default_breakpoint_color": {
                "a": 1,
                "b": 158,
                "g": 158,
                "r": 158,
            },
        }
    )
    if spec["viz_type"] == "deck_scatter":
        params.update(
            {
                "dimension": spec["dimension"],
                "legend_format": "SMART_NUMBER",
                "legend_position": "bl",
                "max_radius": 24,
                "min_radius": 4,
                "multiplier": 250,
                "point_radius_fixed": {
                    "type": "metric",
                    "value": spec["radius_metric"],
                },
                "point_unit": "radius_m",
            }
        )
    elif spec["viz_type"] == "deck_hex":
        params.update(
            {
                "extruded": False,
                "grid_size": 5000,
                "js_agg_function": "sum",
                "size": spec["size_metric"],
            }
        )
    else:
        raise RuntimeError(f"unsupported map type {spec['viz_type']}")
    return params


def query_filter(item):
    result = {
        "col": item["subject"],
        "op": item["operator"],
    }
    if "comparator" in item:
        result["val"] = item["comparator"]
    return result


def base_query(params, columns, metrics):
    simple_filters = [
        query_filter(item)
        for item in params.get("adhoc_filters", [])
        if item.get("expressionType") == "SIMPLE"
    ]
    simple_filters.extend(
        [
            {"col": "longitude", "op": "IS NOT NULL"},
            {"col": "latitude", "op": "IS NOT NULL"},
        ]
    )
    sql_filters = [
        item["sqlExpression"]
        for item in params.get("adhoc_filters", [])
        if item.get("expressionType") == "SQL"
        and item.get("sqlExpression")
    ]
    return {
        "filters": simple_filters,
        "extras": {"having": "", "where": " AND ".join(sql_filters)},
        "applied_time_extras": {},
        "columns": list(dict.fromkeys(columns)),
        "metrics": metrics,
        "annotation_layers": [],
        "series_limit": 0,
        "group_others_when_limit_reached": False,
        "order_desc": True,
        "orderby": (
            [[metrics[0], False]] if metrics else []
        ),
        "url_params": {},
        "custom_params": {},
        "custom_form_data": {},
        "row_limit": params["row_limit"],
        "row_offset": 0,
        "post_processing": [],
        "time_offsets": [],
        "is_timeseries": False,
    }


def chart_query(params):
    spatial = params["spatial"]
    columns = [spatial["lonCol"], spatial["latCol"]]
    columns.extend(params.get("tooltip_contents", []))
    if params["viz_type"] == "deck_scatter":
        columns.append(params["dimension"])
        metrics = [params["point_radius_fixed"]["value"]]
    else:
        metrics = [params["size"]]
    return base_query(params, columns, metrics)


def query_context(chart_id, dataset_id, params):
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
        "datasource": {"id": dataset_id, "type": "table"},
        "force": False,
        "queries": [chart_query(params)],
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


def validate_context(schema, command_class, raw_context, code):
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
    queries = result.get("queries", [])
    row_counts = [
        len(query.get("data") or []) for query in queries
    ]
    return row_counts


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

    datasets = {}
    for dataset_name in (FIELD_DATASET, INTERVENTION_DATASET):
        matches = (
            db.session.query(SqlaTable)
            .filter(
                SqlaTable.schema == SCHEMA,
                SqlaTable.table_name == dataset_name,
            )
            .order_by(SqlaTable.id)
            .all()
        )
        if len(matches) != 1:
            raise SystemExit(
                f"Expected one {dataset_name} dataset, "
                f"found {[item.id for item in matches]}"
            )
        dataset = matches[0]
        if not dataset.sql or not dataset.is_sqllab_view:
            raise SystemExit(
                f"Dataset {dataset.id} is not the accepted virtual dataset"
            )
        datasets[dataset_name] = dataset

    for code, spec in CHARTS.items():
        dataset = datasets[spec["dataset"]]
        column_names = {
            column.column_name for column in dataset.columns
        }
        metric_names = {
            metric.metric_name for metric in dataset.metrics
        }
        required_columns = {
            "longitude",
            "latitude",
            *spec["tooltip"],
        }
        required_metrics = set()
        if spec["viz_type"] == "deck_scatter":
            required_columns.add(spec["dimension"])
            required_metrics.add(spec["radius_metric"])
        else:
            required_metrics.add(spec["size_metric"])
        if (
            required_columns - column_names
            or required_metrics - metric_names
        ):
            raise SystemExit(
                f"{code} dataset metadata incomplete: "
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
                "Partial geospatial-chart boundary exists: "
                f"{[(chart.id, chart.slice_name) for chart in existing]}"
            )
        with app.test_request_context():
            g.user = admin
            for code, spec in CHARTS.items():
                chart = by_title[f"{code} · {spec['title']}"]
                dataset = datasets[spec["dataset"]]
                if (
                    chart.datasource_id != dataset.id
                    or chart.datasource_type != "table"
                    or chart.viz_type != spec["viz_type"]
                    or chart.dashboards
                ):
                    raise SystemExit(
                        f"Existing chart {chart.id} boundary changed"
                    )
                params = json.loads(chart.params or "{}")
                context = json.loads(chart.query_context or "{}")
                if (
                    params.get("mapbox_style") != TILE_URL
                    or context.get("form_data", {}).get("mapbox_style")
                    != TILE_URL
                    or params.get("emit_filter") is not False
                ):
                    raise SystemExit(
                        f"Existing chart {chart.id} map behavior changed"
                    )
                expected_params = chart_params(spec, dataset.id)
                checked_keys = (
                    ("dimension", "grid_size", "tooltip_contents")
                    if code in {"LM02", "LM03"}
                    else ("dimension", "tooltip_contents")
                )
                if any(
                    params.get(key) != expected_params.get(key)
                    for key in checked_keys
                ):
                    raise SystemExit(
                        f"Existing chart {chart.id} accepted presentation "
                        "changed"
                    )
                rows = validate_context(
                    ChartDataQueryContextSchema,
                    ChartDataCommand,
                    context,
                    code,
                )
                print(
                    f"chart_ok|code={code}|id={chart.id}|"
                    f"rows={rows}|attached=false"
                )
        db.session.rollback()
        print("already_created|dashboards_unchanged=true")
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
                dataset = datasets[spec["dataset"]]
                params = chart_params(spec, dataset.id)
                rows = validate_context(
                    ChartDataQueryContextSchema,
                    ChartDataCommand,
                    query_context(0, dataset.id, params),
                    code,
                )
                print(
                    f"chart_query_ok|code={code}|rows={rows}|"
                    "attached=false"
                )
        db.session.rollback()
        print("dry_run_ok|charts=3|dashboards_unchanged=true")
        raise SystemExit(0)

    with app.test_request_context():
        g.user = admin
        for code, spec in CHARTS.items():
            dataset = datasets[spec["dataset"]]
            params = chart_params(spec, dataset.id)
            chart = Slice(
                slice_name=f"{code} · {spec['title']}",
                datasource_id=dataset.id,
                datasource_type="table",
                datasource_name=dataset.table_name,
                viz_type=spec["viz_type"],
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
                query_context(chart.id, dataset.id, params),
                ensure_ascii=False,
                sort_keys=True,
            )
            chart.changed_on = datetime.utcnow()
            created[code] = chart
            print(
                f"chart_prepared|code={code}|id={chart.id}|"
                f"type={spec['viz_type']}|attached=false"
            )

    db.session.flush()
    after = dashboard_state(dashboards)
    if after != before:
        raise SystemExit("A dashboard changed during chart creation")

    db.session.commit()
    with app.test_request_context():
        g.user = admin
        for code, chart in created.items():
            rows = validate_context(
                ChartDataQueryContextSchema,
                ChartDataCommand,
                json.loads(chart.query_context),
                code,
            )
            print(
                f"chart_query_ok|code={code}|id={chart.id}|rows={rows}"
            )
    print(
        "created|"
        + "|".join(
            f"{code}={created[code].id}"
            for code in sorted(created)
        )
        + "|dashboards_unchanged=true"
    )
