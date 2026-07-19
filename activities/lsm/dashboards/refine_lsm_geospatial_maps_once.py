"""Apply the accepted LM02 and LM03 presentation refinement once.

This script updates only draft charts 728 and 729. It refuses attached charts,
unexpected datasets, titles, or map settings, validates the replacement saved
query contexts, and proves every dashboard remains unchanged. The default
execution is a transactional dry run. Apply with:

LSM_GEOSPATIAL_MAP_REFINEMENT_APPLY=1
"""

import hashlib
import json
import os
from copy import deepcopy
from datetime import datetime

from flask import g
from sqlalchemy import text
from superset.app import create_app


APPLY = os.environ.get("LSM_GEOSPATIAL_MAP_REFINEMENT_APPLY") == "1"

DATASET_ID = 205
DATASET_NAME = "lsm_field_observation_location_map"
TILE_URL = "https://tile.openstreetmap.org/{z}/{x}/{y}.png"

LM02_ID = 728
LM02_OLD_TITLE = (
    "LM02 · Submitted Breeding-Source Size Bands By Target Location"
)
LM02_NEW_TITLE = "LM02 · Potential Large-Source Review By Target Location"
LM02_DESCRIPTION = (
    "LM02. Operational screening of submitted breeding-source size bands at "
    "campaign target locations. Color separates multiple large dimensions, "
    "a large footprint, a deep source, and no large dimension. This does not "
    "confirm an exact size or a need for heavy equipment."
)
LM02_OLD_DIMENSION = "breeding_source_length_name"
LM02_NEW_DIMENSION = "large_source_screening_category"

LM03_ID = 729
LM03_TITLE = (
    "LM03 · Breeding-Source-Type Concentration Across Target Locations"
)
LM03_OLD_GRID_SIZE = 20
LM03_NEW_GRID_SIZE = 5000
LM03_OLD_TOOLTIP = ["breeding_source_type_name"]
LM03_NEW_TOOLTIP = []

LM02_TOOLTIP = [
    "target_org_unit_name",
    "workday_name",
    "breeding_source_type_name",
    "breeding_source_length_name",
    "breeding_source_width_name",
    "breeding_source_depth_name",
    "field_team_person_filter_label",
    "operational_supervisor_person_filter_label",
]

CATEGORY_EXPRESSION = (
    "CASE "
    "WHEN ("
    "(CASE WHEN breeding_source_length_sort_order = 3 "
    "THEN 1 ELSE 0 END) + "
    "(CASE WHEN breeding_source_width_sort_order = 3 "
    "THEN 1 ELSE 0 END) + "
    "(CASE WHEN breeding_source_depth_sort_order = 3 "
    "THEN 1 ELSE 0 END)"
    ") >= 2 THEN 'Multiple large dimensions' "
    "WHEN breeding_source_length_sort_order = 3 "
    "OR breeding_source_width_sort_order = 3 "
    "THEN 'Large footprint' "
    "WHEN breeding_source_depth_sort_order = 3 "
    "THEN 'Deep source' "
    "WHEN breeding_source_length_sort_order IS NOT NULL "
    "AND breeding_source_width_sort_order IS NOT NULL "
    "AND breeding_source_depth_sort_order IS NOT NULL "
    "THEN 'No large dimension' "
    "END"
)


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


def query_filter(item):
    result = {
        "col": item["subject"],
        "op": item["operator"],
    }
    if "comparator" in item:
        result["val"] = item["comparator"]
    return result


def chart_query(params):
    columns = [
        params["spatial"]["lonCol"],
        params["spatial"]["latCol"],
        *params.get("tooltip_contents", []),
    ]
    if params["viz_type"] == "deck_scatter":
        columns.append(params["dimension"])
        metrics = [params["point_radius_fixed"]["value"]]
    elif params["viz_type"] == "deck_hex":
        metrics = [params["size"]]
    else:
        raise SystemExit(f"Unexpected map type {params['viz_type']!r}")

    filters = [
        query_filter(item)
        for item in params.get("adhoc_filters", [])
        if item.get("expressionType") == "SIMPLE"
    ]
    filters.extend(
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
        "filters": filters,
        "extras": {"having": "", "where": " AND ".join(sql_filters)},
        "applied_time_extras": {},
        "columns": list(dict.fromkeys(columns)),
        "metrics": metrics,
        "annotation_layers": [],
        "series_limit": 0,
        "group_others_when_limit_reached": False,
        "order_desc": True,
        "orderby": [[metrics[0], False]],
        "url_params": {},
        "custom_params": {},
        "custom_form_data": {},
        "row_limit": params["row_limit"],
        "row_offset": 0,
        "post_processing": [],
        "time_offsets": [],
        "is_timeseries": False,
    }


def query_context(chart_id, params):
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
        "queries": [chart_query(params)],
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


def validate_context(schema, command_class, raw_context, code):
    loaded = schema().load(raw_context)
    command = command_class(loaded)
    command.validate()
    result = command.run()
    errors = [
        query.get("error")
        for query in result.get("queries", [])
        if query.get("error")
    ]
    if errors:
        raise SystemExit(f"{code} saved query failed: {errors}")
    return [
        len(query.get("data") or [])
        for query in result.get("queries", [])
    ]


def accepted_state(lm02, lm03):
    lm02_params = json.loads(lm02.params or "{}")
    lm03_params = json.loads(lm03.params or "{}")
    old = (
        lm02.slice_name == LM02_OLD_TITLE
        and lm02_params.get("dimension") == LM02_OLD_DIMENSION
        and lm03_params.get("grid_size") == LM03_OLD_GRID_SIZE
        and lm03_params.get("tooltip_contents") == LM03_OLD_TOOLTIP
    )
    new = (
        lm02.slice_name == LM02_NEW_TITLE
        and lm02_params.get("dimension") == LM02_NEW_DIMENSION
        and lm03_params.get("grid_size") == LM03_NEW_GRID_SIZE
        and lm03_params.get("tooltip_contents") == LM03_NEW_TOOLTIP
    )
    if not old and not new:
        raise SystemExit("LM02/LM03 are neither the accepted old nor new state")
    return "old" if old else "new"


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
    dataset = db.session.get(SqlaTable, DATASET_ID)
    lm02 = db.session.get(Slice, LM02_ID)
    lm03 = db.session.get(Slice, LM03_ID)
    if admin is None or dataset is None or lm02 is None or lm03 is None:
        raise SystemExit("Required Superset boundary is missing")
    if (
        dataset.table_name != DATASET_NAME
        or not dataset.sql
        or not dataset.is_sqllab_view
    ):
        raise SystemExit("Dataset 205 boundary changed")
    calculated = {
        column.column_name: column for column in dataset.columns
    }.get(LM02_NEW_DIMENSION)
    if (
        calculated is None
        or calculated.expression != CATEGORY_EXPRESSION
        or not calculated.groupby
        or not calculated.filterable
    ):
        raise SystemExit("Accepted size-screening metadata is not installed")

    if (
        lm02.datasource_id != DATASET_ID
        or lm02.datasource_type != "table"
        or lm02.viz_type != "deck_scatter"
        or lm02.dashboards
        or lm03.datasource_id != DATASET_ID
        or lm03.datasource_type != "table"
        or lm03.viz_type != "deck_hex"
        or lm03.slice_name != LM03_TITLE
        or lm03.dashboards
    ):
        raise SystemExit("LM02/LM03 draft chart boundary changed")

    current_state = accepted_state(lm02, lm03)
    lm02_params = json.loads(lm02.params or "{}")
    lm03_params = json.loads(lm03.params or "{}")
    for chart, params in ((lm02, lm02_params), (lm03, lm03_params)):
        context = json.loads(chart.query_context or "{}")
        if (
            params.get("mapbox_style") != TILE_URL
            or params.get("emit_filter") is not False
            or context.get("form_data", {}).get("mapbox_style") != TILE_URL
        ):
            raise SystemExit(f"Chart {chart.id} map behavior changed")
    if lm02_params.get("tooltip_contents") != LM02_TOOLTIP:
        raise SystemExit("LM02 exact size tooltip changed")

    dashboards = db.session.query(Dashboard).order_by(
        Dashboard.id
    ).all()
    before = dashboard_state(dashboards)

    lm02.slice_name = LM02_NEW_TITLE
    lm02.description = LM02_DESCRIPTION
    lm02_params["dimension"] = LM02_NEW_DIMENSION
    lm02_params["slice_id"] = LM02_ID
    lm02.params = json.dumps(
        lm02_params, ensure_ascii=False, sort_keys=True
    )
    lm02.query_context = json.dumps(
        query_context(LM02_ID, lm02_params),
        ensure_ascii=False,
        sort_keys=True,
    )
    lm02.changed_by_fk = admin.id
    lm02.changed_on = datetime.utcnow()

    lm03_params["grid_size"] = LM03_NEW_GRID_SIZE
    lm03_params["tooltip_contents"] = LM03_NEW_TOOLTIP
    lm03_params["slice_id"] = LM03_ID
    lm03.params = json.dumps(
        lm03_params, ensure_ascii=False, sort_keys=True
    )
    lm03.query_context = json.dumps(
        query_context(LM03_ID, lm03_params),
        ensure_ascii=False,
        sort_keys=True,
    )
    lm03.changed_by_fk = admin.id
    lm03.changed_on = datetime.utcnow()

    db.session.flush()
    if dashboard_state(dashboards) != before:
        raise SystemExit("A dashboard changed during map refinement")

    size_sql = dataset.sql
    category_sql = text(
        "SELECT category, count(DISTINCT field_event_key) AS inspections "
        "FROM ("
        f"SELECT field_event_key, {CATEGORY_EXPRESSION} AS category "
        f"FROM ({size_sql}) AS mapped"
        ") AS screened "
        "WHERE category IS NOT NULL "
        "GROUP BY category ORDER BY category"
    )
    complete_sql = text(
        "SELECT count(DISTINCT field_event_key) "
        f"FROM ({size_sql}) AS mapped "
        "WHERE breeding_source_length_sort_order IS NOT NULL "
        "AND breeding_source_width_sort_order IS NOT NULL "
        "AND breeding_source_depth_sort_order IS NOT NULL"
    )
    with dataset.database.get_sqla_engine() as engine:
        with engine.connect() as connection:
            category_counts = {
                row.category: row.inspections
                for row in connection.execute(category_sql)
            }
            complete_count = connection.execute(
                complete_sql
            ).scalar_one()
    expected_categories = {
        "Multiple large dimensions",
        "Large footprint",
        "Deep source",
        "No large dimension",
    }
    if (
        set(category_counts) != expected_categories
        or sum(category_counts.values()) != complete_count
    ):
        raise SystemExit(
            "Size-screening category conservation failed: "
            f"categories={category_counts}|complete={complete_count}"
        )

    proposed_contexts = {
        "LM02": json.loads(lm02.query_context),
        "LM03": json.loads(lm03.query_context),
    }
    with app.test_request_context():
        g.user = admin
        query_rows = {
            code: validate_context(
                ChartDataQueryContextSchema,
                ChartDataCommand,
                context,
                code,
            )
            for code, context in proposed_contexts.items()
        }

    if current_state == "new":
        db.session.rollback()
        print(
            "already_refined|"
            f"categories={json.dumps(category_counts, sort_keys=True)}|"
            f"complete={complete_count}|"
            f"query_rows={json.dumps(query_rows, sort_keys=True)}|"
            "attached=false|dashboards_unchanged=true"
        )
        raise SystemExit(0)

    if not APPLY:
        db.session.rollback()
        print(
            "dry_run_ok|"
            f"state={current_state}|categories="
            f"{json.dumps(category_counts, sort_keys=True)}|"
            f"complete={complete_count}|"
            f"query_rows={json.dumps(query_rows, sort_keys=True)}|"
            "attached=false|dashboards_unchanged=true"
        )
        raise SystemExit(0)

    db.session.commit()
    print(
        "refined|charts=728,729|"
        f"categories={json.dumps(category_counts, sort_keys=True)}|"
        f"complete={complete_count}|"
        f"query_rows={json.dumps(query_rows, sort_keys=True)}|"
        "attached=false|dashboards_unchanged=true"
    )
