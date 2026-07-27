"""Validate the assignment-backed filters and joined team-user dimension.

This validator is read-only. It does not assert dashboard layout or filter
scope choices because dashboard 202 is user-managed after initial creation.
"""

import json

from sqlalchemy import text
from superset.app import create_app


DASHBOARD_ID = 202
FILTER_DATASET_ID = 211
DATASETS = {
    207: (
        "dengue_campaign_event",
        183,
        10,
        {"team_user_first_names", "operation_lane_label"},
    ),
    208: (
        "dengue_indoor_target_cycle",
        33,
        8,
        {"team_user_first_names"},
    ),
    211: (
        "dengue_campaign_filter_scope",
        28,
        0,
        {"team_user_first_names", "operation_lane_label"},
    ),
    213: (
        "dengue_campaign_target",
        17,
        2,
        {"target_org_unit_uid", "planned_population"},
    ),
}
FILTER_COLUMNS = {
    "NATIVE_FILTER-dengue-operation-date": "operation_date",
    "NATIVE_FILTER-dengue-cycle": "fogging_cycle",
    "NATIVE_FILTER-dengue-lane": "operation_lane_label",
    "NATIVE_FILTER-dengue-team": "team_user_first_names",
    "NATIVE_FILTER-dengue-governorate": "governorate_name",
    "NATIVE_FILTER-dengue-district": "district_name",
    "NATIVE_FILTER-dengue-local-area": "local_area_name",
    "NATIVE_FILTER-dengue-target": "target_org_unit_name",
    "NATIVE_FILTER-dengue-event-role": "event_role",
}
USER_DISPLAY_COLUMNS = {
    785: "all_columns",
    787: "groupby",
    791: "all_columns",
    793: "all_columns",
}


def fail(message):
    raise SystemExit(message)


def virtual_sql(dataset):
    if not dataset.sql:
        fail(f"Dataset {dataset.id} is not virtual")
    return dataset.sql.strip().rstrip(";")


app = create_app()

with app.app_context():
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db
    from superset.models.dashboard import Dashboard

    datasets = {
        dataset_id: db.session.get(SqlaTable, dataset_id)
        for dataset_id in DATASETS
    }
    for (
        dataset_id,
        (name, column_count, metric_count, required_columns),
    ) in DATASETS.items():
        dataset = datasets[dataset_id]
        if dataset is None:
            fail(f"Dataset {dataset_id} not found")
        if (
            dataset.database_id != 1
            or dataset.schema != "dengue_work"
            or dataset.table_name != name
        ):
            fail(
                f"Dataset {dataset_id} boundary changed: "
                f"{dataset.database_id}|{dataset.schema}|"
                f"{dataset.table_name}"
            )
        if (
            len(dataset.columns) != column_count
            or len(dataset.metrics) != metric_count
        ):
            fail(
                f"Dataset {dataset_id} shape changed: "
                f"columns={len(dataset.columns)}|"
                f"metrics={len(dataset.metrics)}"
            )
        columns = {
            column.column_name: column for column in dataset.columns
        }
        missing_required_columns = sorted(
            required_columns - set(columns)
        )
        if missing_required_columns:
            fail(
                f"Dataset {dataset_id} lacks required columns: "
                f"{missing_required_columns}"
            )
        for column_name in required_columns:
            column = columns[column_name]
            if (
                not column.description
                or (
                    hasattr(column, "verbose_name")
                    and not column.verbose_name
                )
            ):
                fail(
                    f"Dataset {dataset_id} metadata is incomplete for "
                    f"{column_name}"
                )
        if (
            dataset_id == 213
            and "planned_houses" in columns
        ):
            fail(
                "Campaign-wide target dataset contains indoor planned houses"
            )

    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if dashboard is None:
        fail(f"Dashboard {DASHBOARD_ID} not found")
    if dashboard.published:
        fail(f"Dashboard {DASHBOARD_ID} is published")

    metadata = json.loads(dashboard.json_metadata or "{}")
    filters = {
        item.get("id"): item
        for item in metadata.get("native_filter_configuration", [])
    }
    missing_filters = sorted(set(FILTER_COLUMNS) - set(filters))
    if missing_filters:
        fail(f"Required native filters are missing: {missing_filters}")

    dashboard_chart_ids = {chart.id for chart in dashboard.slices}
    for filter_id, column_name in FILTER_COLUMNS.items():
        item = filters[filter_id]
        expected_target = {
            "datasetId": FILTER_DATASET_ID,
            "column": {"name": column_name},
        }
        if item.get("targets") != [expected_target]:
            fail(
                f"Filter {filter_id} does not use "
                f"{FILTER_DATASET_ID}.{column_name}"
            )
        chart_scope = set(item.get("chartsInScope", []))
        if not chart_scope or not chart_scope <= dashboard_chart_ids:
            fail(f"Filter {filter_id} has an invalid chart scope")

    charts = {chart.id: chart for chart in dashboard.slices}
    for chart_id, field in USER_DISPLAY_COLUMNS.items():
        params = json.loads(charts[chart_id].params)
        if "team_user_first_names" not in params.get(field, []):
            fail(
                f"Chart {chart_id} does not display "
                "team_user_first_names"
            )
    map_params = json.loads(charts[788].params)
    if (
        map_params.get("dimension") != "team_user_first_names"
        or "team_user_first_names"
        not in map_params.get("tooltip_contents", [])
    ):
        fail("Chart 788 does not expose team_user_first_names")

    filter_dataset = datasets[FILTER_DATASET_ID]
    filter_sql = virtual_sql(filter_dataset)
    target_sql = virtual_sql(datasets[208])
    event_sql = virtual_sql(datasets[207])
    campaign_target_sql = virtual_sql(datasets[213])
    domain_query = text(
        "SELECT "
        "count(*) AS row_count, "
        "count(DISTINCT target_org_unit_uid) AS targets, "
        "count(DISTINCT team_uid) AS teams, "
        "count(DISTINCT team_user_first_names) AS user_labels, "
        "count(DISTINCT operation_lane) AS lanes, "
        "count(DISTINCT operation_lane_label) AS lane_labels, "
        "count(DISTINCT operation_date) AS dates, "
        "count(DISTINCT fogging_cycle) AS cycles, "
        "count(DISTINCT event_role) AS roles, "
        "count(*) FILTER ("
        "WHERE team_user_first_names IS NULL"
        ") AS missing_user_labels, "
        "count(*) FILTER ("
        "WHERE operation_lane_label IS NULL"
        ") AS missing_lane_labels "
        f"FROM ({filter_sql}) AS filter_domain"
    )
    target_query = text(
        "SELECT "
        "count(*) AS row_count, "
        "count(DISTINCT team_user_first_names) AS user_labels, "
        "count(*) FILTER ("
        "WHERE team_user_first_names IS NULL"
        ") AS missing_user_labels "
        f"FROM ({target_sql}) AS target_cycle"
    )
    event_query = text(
        "SELECT "
        "count(*) AS row_count, "
        "count(*) FILTER ("
        "WHERE team_uid IS NOT NULL "
        "AND team_user_first_names IS NULL"
        ") AS assigned_rows_missing_user_labels, "
        "count(*) FILTER ("
        "WHERE template_uid IS NOT NULL "
        "AND operation_lane_label IS NULL"
        ") AS rows_missing_lane_labels "
        f"FROM ({event_sql}) AS event_fact"
    )
    cross_source_query = text(
        "SELECT count(*) "
        "FROM ("
        "SELECT DISTINCT team_user_first_names "
        f"FROM ({target_sql}) AS target_cycle "
        "WHERE team_user_first_names IS NOT NULL "
        "EXCEPT "
        "SELECT DISTINCT team_user_first_names "
        f"FROM ({filter_sql}) AS filter_domain "
        "WHERE team_user_first_names IS NOT NULL"
        ") AS missing_names"
    )
    campaign_target_query = text(
        "SELECT "
        "count(*) AS targets, "
        "count(planned_population) AS targets_with_population, "
        "sum(planned_population) AS known_population_target, "
        "count(*) FILTER ("
        "WHERE longitude IS NOT NULL AND latitude IS NOT NULL"
        ") AS targets_with_coordinates, "
        "count(*) FILTER ("
        "WHERE longitude IS NULL OR latitude IS NULL"
        ") AS targets_without_coordinates "
        f"FROM ({campaign_target_sql}) AS campaign_target"
    )
    lane_label_query = text(
        "SELECT array_agg(operation_lane_label ORDER BY operation_lane_label) "
        "FROM ("
        "SELECT DISTINCT operation_lane_label "
        f"FROM ({filter_sql}) AS filter_domain "
        "WHERE operation_lane_label IS NOT NULL"
        ") AS labels"
    )
    with filter_dataset.database.get_sqla_engine() as engine:
        with engine.connect() as connection:
            domain = connection.execute(domain_query).mappings().one()
            target = connection.execute(target_query).mappings().one()
            event = connection.execute(event_query).mappings().one()
            target_names_missing_from_filter = connection.execute(
                cross_source_query
            ).scalar_one()
            campaign_target = connection.execute(
                campaign_target_query
            ).mappings().one()
            lane_labels = connection.execute(
                lane_label_query
            ).scalar_one()

    if (
        domain["row_count"] == 0
        or domain["targets"] == 0
        or domain["teams"] == 0
        or domain["lanes"] != 5
        or domain["lane_labels"] != 5
        or domain["dates"] != 9
        or domain["cycles"] != 3
        or domain["roles"] != 7
        or domain["missing_user_labels"] != 0
        or domain["missing_lane_labels"] != 0
    ):
        fail(f"Unexpected filter domain: {dict(domain)}")
    if (
        target["row_count"] == 0
        or target["missing_user_labels"] != 0
        or target_names_missing_from_filter != 0
    ):
        fail(
            "Target-cycle user-name domain is incompatible with filters: "
            f"target={dict(target)}|"
            f"missing_names={target_names_missing_from_filter}"
        )
    if (
        event["assigned_rows_missing_user_labels"] != 0
        or event["rows_missing_lane_labels"] != 0
    ):
        fail(f"Event common-dimension join is incomplete: {dict(event)}")
    if dict(campaign_target) != {
        "targets": 68,
        "targets_with_population": 57,
        "known_population_target": 45922,
        "targets_with_coordinates": 20,
        "targets_without_coordinates": 48,
    }:
        fail(
            f"Unexpected campaign target surface: "
            f"{dict(campaign_target)}"
        )

    db.session.rollback()
    print(
        "filter_domain|"
        + "|".join(
            f"{key}={value}" for key, value in domain.items()
        )
    )
    print(
        "analytical_rows|"
        f"target_cycle={target['row_count']}|"
        f"event={event['row_count']}|"
        "cross_source_missing_names=0"
    )
    print(
        "campaign_target|"
        + "|".join(
            f"{key}={value}"
            for key, value in campaign_target.items()
        )
        + "|planned_houses=absent"
    )
    print(
        "operation_lane_labels|"
        + " || ".join(lane_labels)
    )
    print(
        "PASS|dashboard=202|published=false|"
        "filters=9|user_display_charts=5|"
        "campaign_target_dataset=213|mode=read_only"
    )
