"""Execute saved queries for charts backed by LSM field datasets 200–202.

Run inside the Superset application container. The validator is read-only and
executes one chart at a time so it does not simulate a whole-dashboard load.
It includes charts created manually in Superset and unattached saved charts.
No saved query text or result rows are printed.
"""

import json
import time

from flask import g
from superset.app import create_app


DATASET_IDS = (200, 201, 202)


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.charts.schemas import ChartDataQueryContextSchema
    from superset.commands.chart.data.get_data_command import ChartDataCommand
    from superset.extensions import db
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Superset admin user not found")

    charts = (
        db.session.query(Slice)
        .filter(
            Slice.datasource_type == "table",
            Slice.datasource_id.in_(DATASET_IDS),
        )
        .order_by(Slice.id)
        .all()
    )
    if not charts:
        raise SystemExit("No LSM field-management charts found")

    with app.test_request_context():
        g.user = admin
        for chart in charts:
            if not chart.query_context:
                raise SystemExit(
                    f"Chart {chart.id} has no saved query context"
                )
            started = time.monotonic()
            context = ChartDataQueryContextSchema().load(
                json.loads(chart.query_context)
            )
            command = ChartDataCommand(context)
            command.validate()
            result = command.run()
            queries = result.get("queries", [])
            errors = [
                query.get("error")
                for query in queries
                if query.get("error")
            ]
            if errors:
                raise SystemExit(
                    f"Chart {chart.id} failed: {errors}"
                )
            elapsed_ms = round(
                (time.monotonic() - started) * 1000
            )
            print(
                f"query_ok|chart={chart.id}|"
                f"dataset={chart.datasource_id}|"
                f"viz={chart.viz_type}|queries={len(queries)}|"
                f"elapsed_ms={elapsed_ms}"
            )

    db.session.rollback()
    print(
        f"PASS|charts={len(charts)}|mode=sequential_read_only"
    )
