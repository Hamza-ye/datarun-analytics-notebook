"""Remove one incompatible timestamp metric from the target results table.

The physical target dataset retains the exact latest report timestamp. The
dashboard already presents operational report time separately, while the
aggregate table's timestamp metric triggers Superset JSON serialization
failure. This one-time repair changes only chart 679's metric list,
description, and saved query context. It is a dry run unless
``LSM_TARGET_TABLE_REPAIR_APPLY=1`` is set.
"""

import hashlib
import json
import os
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


CHART_ID = 679
CHART_TITLE = "Target Reporting And Field Results"
DATASET_ID = 201
DATASET_NAME = "lsm_village_workday_status"
DASHBOARD_ID = 194
EXPECTED_PARAMS_SHA256 = (
    "bab658f0346a5afb567e9acddc3b1ce8161fa62ac5c0310b9a10184079dc89f6"
)
EXPECTED_QUERY_SHA256 = (
    "8895e7fbf1456c9f923091e59ee3907d2de869f7b9440c53a8ee89ef0f8890f1"
)
EXPECTED_POSITION_SHA256 = (
    "25c590e58aa7c19d42d27ab739a28eda9fb8c748624fbf3fa153d42b55bde1a0"
)
EXPECTED_METADATA_SHA256 = (
    "5fab6749dc1a04de8f03b16cb15f9713edde741cc0ba1bcb05a295e707230f5b"
)
APPLY = os.environ.get("LSM_TARGET_TABLE_REPAIR_APPLY") == "1"


def digest(value):
    return hashlib.sha256((value or "").encode()).hexdigest()


def query_filter(item):
    result = {"col": item["subject"], "op": item["operator"]}
    if "comparator" in item:
        result["val"] = item["comparator"]
    return result


def query_context(chart, params):
    query = {
        "filters": [
            query_filter(item)
            for item in params.get("adhoc_filters", [])
        ],
        "extras": {"having": "", "where": ""},
        "applied_time_extras": {},
        "columns": list(params.get("groupby") or []),
        "metrics": list(params.get("metrics") or []),
        "annotation_layers": [],
        "series_limit": 0,
        "group_others_when_limit_reached": False,
        "order_desc": True,
        "url_params": {},
        "custom_params": {},
        "custom_form_data": {},
        "row_limit": params.get("row_limit", 500),
        "post_processing": [],
        "time_offsets": [],
    }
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
        "datasource": {"id": chart.datasource_id, "type": "table"},
        "force": False,
        "queries": [query],
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.extensions import db
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    chart = db.session.get(Slice, CHART_ID)
    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if admin is None or chart is None or dashboard is None:
        raise SystemExit("Required Superset boundary is missing")
    observed = (
        chart.slice_name,
        chart.datasource_id,
        chart.datasource_type,
        chart.datasource_name,
        chart.viz_type,
    )
    expected = (
        CHART_TITLE,
        DATASET_ID,
        "table",
        DATASET_NAME,
        "table",
    )
    if observed != expected:
        raise SystemExit(f"Target table boundary changed: {observed!r}")
    if digest(chart.params) != EXPECTED_PARAMS_SHA256:
        raise SystemExit("Target table params changed")
    if digest(chart.query_context) != EXPECTED_QUERY_SHA256:
        raise SystemExit("Target table query context changed")
    if digest(dashboard.position_json) != EXPECTED_POSITION_SHA256:
        raise SystemExit("Dashboard layout changed")
    if digest(dashboard.json_metadata) != EXPECTED_METADATA_SHA256:
        raise SystemExit("Dashboard metadata changed")

    params = json.loads(chart.params)
    if params.get("metrics", [])[-1:] != [
        "latest_field_submission_time"
    ]:
        raise SystemExit("Expected timestamp metric is not last")
    params["metrics"] = params["metrics"][:-1]
    chart.params = json.dumps(params, sort_keys=True)
    chart.query_context = json.dumps(
        query_context(chart, params),
        sort_keys=True,
    )
    chart.description = (
        "TP04. Target/workday drill and export with zero-report status, "
        "planned and actual Workdays, and field results."
    )
    chart.changed_by_fk = admin.id
    chart.changed_on = datetime.utcnow()

    if not APPLY:
        db.session.rollback()
        print(
            "dry_run_ok|chart=679|timestamp_metric=removed|"
            "dataset_timestamp=retained|dashboard=unchanged"
        )
        raise SystemExit(0)

    db.session.commit()
    print(
        "repaired|chart=679|timestamp_metric=removed|"
        "dataset_timestamp=retained|dashboard=unchanged"
    )
