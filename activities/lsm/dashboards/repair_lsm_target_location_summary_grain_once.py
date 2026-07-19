"""Remove assignment membership from the target-level drill grain once.

Chart 720 was created with ``target_membership_label`` in its grouping. That
status belongs to an assignment membership, so reassigned locations appeared
more than once. This bounded repair removes only that grouping from chart 720
and its saved query context. It does not attach the chart or change a
dashboard. The default execution is a dry run. Apply with:

LSM_TARGET_LOCATION_SUMMARY_REPAIR_APPLY=1
"""

import hashlib
import json
import os
from datetime import datetime

from flask import g
from superset.app import create_app


CHART_ID = 720
CHART_TITLE = "TL01 · Target Location Summary"
DATASET_ID = 201
REMOVED_GROUPING = "target_membership_label"
EXPECTED_PARAMS_SHA256 = (
    "1f5d1dc11e630875ccf57fa2621ebf3afa8339fdd63e16d8a01499d4aca1c8a9"
)
EXPECTED_QUERY_SHA256 = (
    "695619a0cb54ec0f16c3067e231f291b29b4d445ae12117671fcf5211e522fe9"
)
APPLY = (
    os.environ.get(
        "LSM_TARGET_LOCATION_SUMMARY_REPAIR_APPLY"
    )
    == "1"
)


def digest(value):
    return hashlib.sha256((value or "").encode()).hexdigest()


def dashboard_state(dashboards):
    return {
        dashboard.id: (
            dashboard.dashboard_title,
            dashboard.slug,
            dashboard.published,
            dashboard.position_json,
            dashboard.json_metadata,
            dashboard.css,
            tuple(sorted(chart.id for chart in dashboard.slices)),
        )
        for dashboard in dashboards
    }


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.charts.schemas import ChartDataQueryContextSchema
    from superset.commands.chart.data.get_data_command import ChartDataCommand
    from superset.extensions import db
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    chart = db.session.get(Slice, CHART_ID)
    if admin is None or chart is None:
        raise SystemExit("Required Superset boundary is missing")
    if (
        chart.slice_name != CHART_TITLE
        or chart.datasource_id != DATASET_ID
        or chart.datasource_type != "table"
        or chart.viz_type != "table"
        or chart.dashboards
    ):
        raise SystemExit("Target-location chart boundary changed")
    if digest(chart.params) != EXPECTED_PARAMS_SHA256:
        raise SystemExit("Target-location chart params changed")
    if digest(chart.query_context) != EXPECTED_QUERY_SHA256:
        raise SystemExit("Target-location query context changed")

    dashboards = db.session.query(Dashboard).order_by(
        Dashboard.id
    ).all()
    before = dashboard_state(dashboards)

    params = json.loads(chart.params)
    context = json.loads(chart.query_context)
    if params.get("groupby", []).count(REMOVED_GROUPING) != 1:
        raise SystemExit("Expected target-membership grouping is missing")
    params["groupby"] = [
        column
        for column in params["groupby"]
        if column != REMOVED_GROUPING
    ]
    form_data = context.get("form_data", {})
    form_data["groupby"] = [
        column
        for column in form_data.get("groupby", [])
        if column != REMOVED_GROUPING
    ]
    for query in context.get("queries", []):
        query["columns"] = [
            column
            for column in query.get("columns", [])
            if column != REMOVED_GROUPING
        ]

    chart.params = json.dumps(
        params, ensure_ascii=False, sort_keys=True
    )
    chart.query_context = json.dumps(
        context, ensure_ascii=False, sort_keys=True
    )
    chart.description = (
        "TL01. One row per target location in the selected scope. "
        "Distinct location reach is preserved across multiple assignments; "
        "responsibility and field outputs remain available as measures."
    )
    chart.changed_by_fk = admin.id
    chart.changed_on = datetime.utcnow()
    db.session.flush()

    if dashboard_state(dashboards) != before:
        raise SystemExit("A dashboard changed during chart repair")
    if not APPLY:
        db.session.rollback()
        print(
            "dry_run_ok|chart=720|grain=target_location|"
            "dashboards_unchanged=true"
        )
        raise SystemExit(0)

    db.session.commit()
    with app.test_request_context():
        g.user = admin
        loaded = ChartDataQueryContextSchema().load(context)
        command = ChartDataCommand(loaded)
        command.validate()
        result = command.run()
        errors = [
            query.get("error")
            for query in result.get("queries", [])
            if query.get("error")
        ]
        if errors:
            raise SystemExit(f"Repaired chart query failed: {errors}")
    print(
        "repaired|chart=720|grain=target_location|queries=2|"
        "attached=false|dashboards_unchanged=true"
    )
