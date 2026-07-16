"""Patch only the live LSM common-filter boundary.

This migration discovers the current dashboard and datasets, refreshes column
metadata only for the two dashboard views that gained columns, and changes
only the Workday, Operational Supervisor, and Team native-filter targets and
scopes. It preserves chart definitions, dashboard layout, presentation,
ownership, publication state, and every unrelated dashboard metadata key.
"""

import json
import os
from datetime import datetime

from superset.app import create_app


DASHBOARD_SLUG = "lsm-july-2026-daily-operations"
SCHEMA = "lsm_work"

DATASET_NAMES = {
    "submission": "lsm_submission_status_workday",
    "field": "lsm_field_progress_workday",
    "supervision": "lsm_supervision_progress_workday",
    "larvicide": "lsm_larvicide_reported_workday",
    "intervention": "lsm_field_intervention_workday",
    "quality": "lsm_data_quality_issue",
    "entomology": "lsm_entomology_observation_summary",
}

EXPECTED_DATASET_IDS = {
    "submission": 185,
    "field": 186,
    "supervision": 187,
    "larvicide": 188,
    "intervention": 189,
    "quality": 190,
    "entomology": 191,
}

FILTER_TARGETS = {
    "NATIVE_FILTER-LSM-workday": [
        ("submission", "workday_date"),
        ("field", "workday_date"),
        ("supervision", "workday_date"),
        ("larvicide", "workday_date"),
        ("intervention", "workday_date"),
        ("quality", "workday_date"),
    ],
    "NATIVE_FILTER-LSM-supervisor": [
        ("submission", "operational_supervisor_person_filter_label"),
        ("field", "operational_supervisor_person_filter_label"),
        ("supervision", "operational_supervisor_person_filter_label"),
        ("larvicide", "operational_supervisor_person_filter_label"),
        ("intervention", "operational_supervisor_person_filter_label"),
        ("quality", "operational_supervisor_person_filter_label"),
        ("entomology", "operational_supervisor_person_filter_label"),
    ],
    "NATIVE_FILTER-LSM-team": [
        ("submission", "field_team_person_filter_label"),
        ("field", "field_team_person_filter_label"),
        ("supervision", "field_team_person_filter_label"),
        ("larvicide", "field_team_person_filter_label"),
        ("intervention", "field_team_person_filter_label"),
    ],
}

NEW_COLUMN_METADATA = {
    "submission": {
        "field_team_uid": (
            "Field Team UID",
            "Stable field-team UID on field-work rows; null for supervisor-submitted forms.",
            False,
        ),
        "field_team_code": (
            "Field Team Code",
            "Field-team code on field-work rows; null for supervisor-submitted forms.",
            False,
        ),
        "field_team_name": (
            "Field Team Name",
            "Field-team name on field-work rows; null for supervisor-submitted forms.",
            False,
        ),
        "field_team_occupant_first_names": (
            "Field Team Occupant First Names",
            "Ordered current occupant first names for the field team on field-work rows.",
            False,
        ),
        "field_team_occupant_logins": (
            "Field Team Occupant Logins",
            "Ordered current occupant logins for the field team; retained for identification.",
            False,
        ),
        "field_team_occupant_user_uids": (
            "Field Team Occupant User UIDs",
            "Ordered stable app-user UIDs for current field-team occupants.",
            False,
        ),
        "field_team_person_filter_label": (
            "Field Team Person Filter Label",
            "Readable field-team filter label with occupant first names and team-code disambiguation.",
            False,
        ),
    },
    "quality": {
        "workday_date": (
            "Workday Date",
            "Operational date derived from activity start plus selected workday order; not a technical sync timestamp.",
            True,
        )
    },
}


def require_database_id():
    raw_value = os.environ.get("LSM_SUPERSET_DATABASE_ID")
    if not raw_value:
        raise SystemExit("LSM_SUPERSET_DATABASE_ID is required")
    return int(raw_value)


def chart_tab_map(position_json):
    layout = json.loads(position_json or "{}")
    result = {}
    for component in layout.values():
        if not isinstance(component, dict) or component.get("type") != "CHART":
            continue
        chart_id = component.get("meta", {}).get("chartId")
        tab_ids = [
            parent
            for parent in component.get("parents", [])
            if isinstance(parent, str) and parent.startswith("TAB-")
        ]
        if chart_id is None or len(tab_ids) != 1:
            raise SystemExit("Every dashboard chart must belong to exactly one live tab")
        result[int(chart_id)] = tab_ids[0]
    return result


database_id = require_database_id()
app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db
    from superset.models.dashboard import Dashboard

    dashboard = (
        db.session.query(Dashboard)
        .filter(Dashboard.slug == DASHBOARD_SLUG)
        .one_or_none()
    )
    if dashboard is None:
        raise SystemExit(f"Dashboard {DASHBOARD_SLUG!r} not found")
    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Superset admin user not found")

    datasets = {}
    for key, table_name in DATASET_NAMES.items():
        dataset = (
            db.session.query(SqlaTable)
            .filter(
                SqlaTable.database_id == database_id,
                SqlaTable.schema == SCHEMA,
                SqlaTable.table_name == table_name,
            )
            .one_or_none()
        )
        if dataset is None:
            raise SystemExit(f"Dataset {SCHEMA}.{table_name} not found")
        if dataset.id != EXPECTED_DATASET_IDS[key]:
            raise SystemExit(
                f"Dataset {table_name} is ID {dataset.id}, "
                f"expected {EXPECTED_DATASET_IDS[key]}"
            )
        datasets[key] = dataset

    # Discover only the newly added columns; existing metadata and metrics stay
    # attached to their current dataset objects.
    for key, metadata_by_column in NEW_COLUMN_METADATA.items():
        dataset = datasets[key]
        dataset.fetch_metadata()
        columns = {column.column_name: column for column in dataset.columns}
        missing = sorted(set(metadata_by_column) - set(columns))
        if missing:
            raise SystemExit(f"Dataset {dataset.id} is missing new columns: {missing}")
        for column_name, (label, description, is_dttm) in metadata_by_column.items():
            column = columns[column_name]
            column.description = description
            if hasattr(column, "verbose_name"):
                column.verbose_name = label
            column.is_dttm = is_dttm

    before_position_json = dashboard.position_json
    before_chart_state = {
        chart.id: (
            chart.params,
            chart.query_context,
            chart.slice_name,
            chart.viz_type,
            chart.datasource_id,
        )
        for chart in dashboard.slices
    }
    tab_by_chart = chart_tab_map(dashboard.position_json)

    metadata = json.loads(dashboard.json_metadata or "{}")
    filters = metadata.get("native_filter_configuration", [])
    filters_by_id = {item.get("id"): item for item in filters}
    if len(filters_by_id) != len(filters):
        raise SystemExit("Dashboard has duplicate or missing native-filter IDs")

    for filter_id, target_specs in FILTER_TARGETS.items():
        native_filter = filters_by_id.get(filter_id)
        if native_filter is None:
            raise SystemExit(f"Native filter {filter_id} not found")

        targets = [
            {
                "datasetId": datasets[dataset_key].id,
                "column": {"name": column_name},
            }
            for dataset_key, column_name in target_specs
        ]
        target_dataset_ids = {target["datasetId"] for target in targets}
        chart_ids = sorted(
            chart.id
            for chart in dashboard.slices
            if chart.datasource_id in target_dataset_ids
        )
        missing_layout_charts = sorted(set(chart_ids) - set(tab_by_chart))
        if missing_layout_charts:
            raise SystemExit(
                f"Scoped charts missing from live tab layout: {missing_layout_charts}"
            )

        native_filter["targets"] = targets
        native_filter["chartsInScope"] = chart_ids
        native_filter["tabsInScope"] = sorted(
            {tab_by_chart[chart_id] for chart_id in chart_ids}
        )

    filters_by_id["NATIVE_FILTER-LSM-workday"]["cascadeParentIds"] = []
    filters_by_id["NATIVE_FILTER-LSM-supervisor"]["cascadeParentIds"] = []
    filters_by_id["NATIVE_FILTER-LSM-team"]["cascadeParentIds"] = [
        "NATIVE_FILTER-LSM-supervisor"
    ]

    dashboard.json_metadata = json.dumps(metadata)
    dashboard.changed_by_fk = admin.id
    dashboard.changed_on = datetime.utcnow()
    db.session.flush()

    if dashboard.position_json != before_position_json:
        raise SystemExit("Targeted patch changed dashboard layout")
    after_chart_state = {
        chart.id: (
            chart.params,
            chart.query_context,
            chart.slice_name,
            chart.viz_type,
            chart.datasource_id,
        )
        for chart in dashboard.slices
    }
    if after_chart_state != before_chart_state:
        raise SystemExit("Targeted patch changed one or more charts")

    db.session.commit()
    print(
        f"dashboard_id={dashboard.id}|datasets_refreshed=185,190|"
        "filters_patched=workday,supervisor,team|"
        "layout_changed=false|charts_changed=false"
    )
