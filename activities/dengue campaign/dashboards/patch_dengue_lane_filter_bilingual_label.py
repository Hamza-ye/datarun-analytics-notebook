"""Point only the existing lane filter at the bilingual source label.

Dashboard 202 is user-managed. This patch preserves every chart, layout,
scope, cascade setting, title, CSS rule, and publication state. The default
execution rolls back; apply with DENGUE_LANE_FILTER_LABEL_APPLY=1.
"""

import json
import os
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


APPLY = os.environ.get("DENGUE_LANE_FILTER_LABEL_APPLY") == "1"
DASHBOARD_ID = 202
FILTER_DATASET_ID = 211
FILTER_ID = "NATIVE_FILTER-dengue-lane"
OLD_TARGET = {
    "datasetId": FILTER_DATASET_ID,
    "column": {"name": "operation_lane"},
}
NEW_TARGET = {
    "datasetId": FILTER_DATASET_ID,
    "column": {"name": "operation_lane_label"},
}


def dashboard_stable_state(dashboard):
    return {
        "title": dashboard.dashboard_title,
        "slug": dashboard.slug,
        "description": dashboard.description,
        "css": dashboard.css,
        "position_json": dashboard.position_json,
        "owners": tuple(
            sorted(owner.username for owner in dashboard.owners)
        ),
        "chart_ids": tuple(
            sorted(chart.id for chart in dashboard.slices)
        ),
    }


def chart_state(chart):
    return (
        chart.slice_name,
        chart.viz_type,
        chart.datasource_id,
        chart.datasource_type,
        chart.params,
        chart.query_context,
        chart.changed_on,
        tuple(sorted(owner.username for owner in chart.owners)),
    )


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db
    from superset.models.dashboard import Dashboard

    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if dashboard is None:
        raise SystemExit(f"Dashboard {DASHBOARD_ID} not found")
    if dashboard.published:
        raise SystemExit("Dashboard 202 is published")

    filter_dataset = db.session.get(SqlaTable, FILTER_DATASET_ID)
    if (
        filter_dataset is None
        or filter_dataset.database_id != 1
        or filter_dataset.schema != "dengue_work"
        or filter_dataset.table_name != "dengue_campaign_filter_scope"
    ):
        raise SystemExit("Filter dataset boundary changed")
    if "operation_lane_label" not in {
        column.column_name for column in filter_dataset.columns
    }:
        raise SystemExit(
            "Filter dataset lacks operation_lane_label"
        )

    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Required owner admin does not exist")

    before_dashboard = dashboard_stable_state(dashboard)
    before_charts = {
        chart.id: chart_state(chart)
        for chart in dashboard.slices
    }
    metadata = json.loads(dashboard.json_metadata or "{}")
    before_metadata = deepcopy(metadata)
    filters = metadata.get("native_filter_configuration", [])
    matches = [
        item for item in filters if item.get("id") == FILTER_ID
    ]
    if len(matches) != 1:
        raise SystemExit(
            f"Expected one {FILTER_ID}: found {len(matches)}"
        )
    lane_filter = matches[0]
    targets = lane_filter.get("targets")
    if targets not in ([OLD_TARGET], [NEW_TARGET]):
        raise SystemExit(
            f"Lane filter source was edited: {targets!r}"
        )
    already_current = targets == [NEW_TARGET]
    lane_filter["targets"] = [NEW_TARGET]

    expected_metadata = deepcopy(before_metadata)
    for item in expected_metadata.get(
        "native_filter_configuration",
        [],
    ):
        if item.get("id") == FILTER_ID:
            item["targets"] = [NEW_TARGET]
    if metadata != expected_metadata:
        raise SystemExit(
            "Bounded patch changed more than the lane-filter target"
        )

    dashboard.json_metadata = json.dumps(
        metadata,
        ensure_ascii=False,
        sort_keys=True,
    )
    dashboard.changed_by_fk = admin.id
    dashboard.changed_on = datetime.utcnow()
    db.session.flush()

    if dashboard_stable_state(dashboard) != before_dashboard:
        raise SystemExit(
            "Bounded patch changed user-managed dashboard state"
        )
    after_charts = {
        chart.id: chart_state(chart)
        for chart in dashboard.slices
    }
    if after_charts != before_charts:
        raise SystemExit("Bounded patch changed a chart")
    if dashboard.published:
        raise SystemExit("Bounded patch published dashboard 202")

    if not APPLY:
        db.session.rollback()
        print(
            f"dry_run_ok|dashboard={DASHBOARD_ID}|"
            f"already_current={str(already_current).lower()}|"
            "changed=lane_filter_target_only|published=false"
        )
        raise SystemExit(0)

    db.session.commit()
    print(
        f"applied|dashboard={DASHBOARD_ID}|"
        f"already_current={str(already_current).lower()}|"
        "changed=lane_filter_target_only|published=false"
    )
