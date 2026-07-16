"""Persist the exact raw-table query context for LSM quality drill chart 633."""

import json
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


CHART_ID = 633
CHART_TITLE = "Data Quality Drill-Through"
DATASET_ID = 190
EXPECTED_COLUMNS = [
    "issue_family",
    "issue_code",
    "issue_severity",
    "issue_detail",
    "operational_role",
    "template_uid",
    "workday_code",
    "source_date",
    "production_classification",
    "entomology_phase",
    "operational_supervisor_occupant_first_names",
    "submitting_team_occupant_first_names",
    "selected_team_occupant_first_names",
    "target_org_unit_uid",
    "submission_uid",
    "detail_event_id",
    "lineage_type",
    "lineage_key",
    "issue_value_text",
    "issue_value_number",
    "submission_created_date",
]


def query_filter(item):
    result = {"col": item["subject"], "op": item["operator"]}
    if "comparator" in item:
        result["val"] = item["comparator"]
    return result


app = create_app()

with app.app_context():
    from superset import db, security_manager
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    chart = db.session.get(Slice, CHART_ID)
    if admin is None or chart is None:
        raise SystemExit("Required Superset admin/chart boundary not found")
    if (
        chart.slice_name,
        chart.datasource_id,
        chart.datasource_type,
        chart.viz_type,
    ) != (CHART_TITLE, DATASET_ID, "table", "table"):
        raise SystemExit("Quality drill identity changed before finalization")
    if chart.query_context is not None:
        raise SystemExit("Quality drill already has query_context; refusing replay")

    params = json.loads(chart.params or "{}")
    if (
        params.get("query_mode") != "raw"
        or params.get("all_columns") != EXPECTED_COLUMNS
        or params.get("metrics")
        or params.get("groupby")
    ):
        raise SystemExit("Quality drill raw-column contract changed")

    query = {
        "filters": [query_filter(item) for item in params.get("adhoc_filters", [])],
        "extras": {"having": "", "where": ""},
        "applied_time_extras": {},
        "columns": list(EXPECTED_COLUMNS),
        "orderby": [],
        "annotation_layers": [],
        "row_limit": params.get("row_limit", 1000),
        "series_limit": 0,
        "group_others_when_limit_reached": False,
        "order_desc": True,
        "url_params": {},
        "custom_params": {},
        "custom_form_data": {},
        "post_processing": [],
        "time_offsets": [],
    }
    form_data = deepcopy(params)
    form_data.update(
        {
            "slice_id": chart.id,
            "force": False,
            "result_format": "json",
            "result_type": "full",
            "include_time": False,
        }
    )
    chart.query_context = json.dumps(
        {
            "datasource": {"id": DATASET_ID, "type": "table"},
            "force": False,
            "queries": [query],
            "form_data": form_data,
            "result_format": "json",
            "result_type": "full",
        },
        sort_keys=True,
    )
    chart.changed_by_fk = admin.id
    chart.changed_on = datetime.utcnow()
    db.session.commit()
    print(f"finalized|{chart.id}|raw_columns={len(EXPECTED_COLUMNS)}")
