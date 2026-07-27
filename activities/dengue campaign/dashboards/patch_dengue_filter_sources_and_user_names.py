"""Patch only dengue filter sources and requested user-name displays.

The live dashboard is user-managed. This script preserves its layout, CSS,
title, description, ownership, chart membership, and existing filter scopes.
It changes only:

- native-filter primary targets to the assignment-backed filter dataset;
- the existing Team filter into the joined team-user-name filter;
- five detail/map chart field lists to display that same common dimension;
- publication state to unpublished.

The default execution validates the patch and rolls it back. Apply with:

DENGUE_FILTER_PATCH_APPLY=1
DENGUE_FILTER_SCOPE_DATASET_ID=<saved dataset ID>
"""

import json
import os
from copy import deepcopy
from datetime import datetime

from flask import g
from superset.app import create_app


APPLY = os.environ.get("DENGUE_FILTER_PATCH_APPLY") == "1"
FILTER_DATASET_ID = int(os.environ["DENGUE_FILTER_SCOPE_DATASET_ID"])
DASHBOARD_ID = 202
EVENT_DATASET_ID = 207
TARGET_DATASET_ID = 208
EXPECTED_CHART_IDS = set(range(782, 800))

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

DETAIL_CHART_IDS = {785, 787, 788, 791, 793}


def chart_stable_state(chart):
    return (
        chart.slice_name,
        chart.viz_type,
        chart.datasource_id,
        chart.datasource_type,
        chart.datasource_name,
        chart.description,
        tuple(sorted(owner.username for owner in chart.owners)),
    )


def insert_after(items, anchor, value):
    result = [item for item in items if item != value]
    if anchor not in result:
        raise SystemExit(f"Expected chart field {anchor!r} not found")
    result.insert(result.index(anchor) + 1, value)
    return result


def synchronize_context(chart, params):
    context = json.loads(chart.query_context or "{}")
    if not context.get("queries") or not context.get("form_data"):
        raise SystemExit(f"Chart {chart.id} lacks a saved query context")

    form_data = deepcopy(params)
    form_data.update(
        {
            "force": False,
            "result_format": "json",
            "result_type": "full",
            "slice_id": chart.id,
        }
    )
    context["form_data"] = form_data

    if chart.id == 787:
        for query in context["queries"]:
            query["columns"] = list(params["groupby"])
    elif chart.id in {785, 791, 793}:
        context["queries"][0]["columns"] = list(params["all_columns"])
    elif chart.id == 788:
        spatial = params["spatial"]
        columns = [spatial["lonCol"], spatial["latCol"]]
        columns.extend(params.get("tooltip_contents", []))
        columns.append(params["dimension"])
        context["queries"][0]["columns"] = list(dict.fromkeys(columns))
    else:
        raise SystemExit(f"Unsupported detail chart {chart.id}")
    return context


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.charts.schemas import ChartDataQueryContextSchema
    from superset.commands.chart.data.get_data_command import ChartDataCommand
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db
    from superset.models.dashboard import Dashboard

    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if dashboard is None:
        raise SystemExit(f"Dashboard {DASHBOARD_ID} not found")
    charts = {chart.id: chart for chart in dashboard.slices}
    if set(charts) != EXPECTED_CHART_IDS:
        raise SystemExit(
            f"Dashboard chart membership changed: {sorted(charts)}"
        )

    datasets = {
        dataset_id: db.session.get(SqlaTable, dataset_id)
        for dataset_id in (
            EVENT_DATASET_ID,
            TARGET_DATASET_ID,
            FILTER_DATASET_ID,
        )
    }
    if any(dataset is None for dataset in datasets.values()):
        raise SystemExit("A required dengue dataset is missing")
    filter_dataset = datasets[FILTER_DATASET_ID]
    if (
        filter_dataset.database_id != 1
        or filter_dataset.schema != "dengue_work"
        or filter_dataset.table_name != "dengue_campaign_filter_scope"
    ):
        raise SystemExit("Filter dataset boundary changed")

    for dataset_id in (EVENT_DATASET_ID, TARGET_DATASET_ID):
        column_names = {
            column.column_name
            for column in datasets[dataset_id].columns
        }
        if "team_user_first_names" not in column_names:
            raise SystemExit(
                f"Dataset {dataset_id} lacks team_user_first_names"
            )

    filter_columns = {
        column.column_name for column in filter_dataset.columns
    }
    missing_filter_columns = sorted(
        set(FILTER_COLUMNS.values()) - filter_columns
    )
    if missing_filter_columns:
        raise SystemExit(
            f"Filter dataset lacks columns: {missing_filter_columns}"
        )

    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Required owner admin does not exist")

    before_dashboard = {
        "title": dashboard.dashboard_title,
        "slug": dashboard.slug,
        "description": dashboard.description,
        "css": dashboard.css,
        "position_json": dashboard.position_json,
        "owners": tuple(
            sorted(owner.username for owner in dashboard.owners)
        ),
        "chart_ids": tuple(sorted(charts)),
    }
    before_stable_charts = {
        chart_id: chart_stable_state(chart)
        for chart_id, chart in charts.items()
    }
    before_full_unpatched_charts = {
        chart_id: (
            chart.params,
            chart.query_context,
            chart.changed_on,
        )
        for chart_id, chart in charts.items()
        if chart_id not in DETAIL_CHART_IDS
    }

    metadata = json.loads(dashboard.json_metadata or "{}")
    filters = metadata.get("native_filter_configuration", [])
    filters_by_id = {item.get("id"): item for item in filters}
    if set(filters_by_id) != set(FILTER_COLUMNS):
        raise SystemExit(
            f"Native-filter boundary changed: {sorted(filters_by_id)}"
        )

    for filter_id, column_name in FILTER_COLUMNS.items():
        native_filter = filters_by_id[filter_id]
        native_filter["targets"] = [
            {
                "datasetId": FILTER_DATASET_ID,
                "column": {"name": column_name},
            }
        ]
    filters_by_id["NATIVE_FILTER-dengue-team"]["name"] = (
        "أسماء مستخدمي الفريق"
    )

    for chart_id in sorted(DETAIL_CHART_IDS):
        chart = charts[chart_id]
        params = json.loads(chart.params)
        if chart_id == 787:
            params["groupby"] = insert_after(
                params["groupby"],
                "team_name",
                "team_user_first_names",
            )
            params["all_columns"] = list(params["groupby"])
        elif chart_id in {785, 791, 793}:
            params["all_columns"] = insert_after(
                params["all_columns"],
                "team_name",
                "team_user_first_names",
            )
        elif chart_id == 788:
            params["dimension"] = "team_user_first_names"
            params["tooltip_contents"] = insert_after(
                params["tooltip_contents"],
                "team_name",
                "team_user_first_names",
            )
        chart.params = json.dumps(
            params,
            ensure_ascii=False,
            sort_keys=True,
        )
        chart.query_context = json.dumps(
            synchronize_context(chart, params),
            ensure_ascii=False,
            sort_keys=True,
        )
        chart.changed_by_fk = admin.id
        chart.changed_on = datetime.utcnow()

    dashboard.json_metadata = json.dumps(
        metadata,
        ensure_ascii=False,
        sort_keys=True,
    )
    dashboard.published = False
    dashboard.changed_by_fk = admin.id
    dashboard.changed_on = datetime.utcnow()
    db.session.flush()

    after_dashboard = {
        "title": dashboard.dashboard_title,
        "slug": dashboard.slug,
        "description": dashboard.description,
        "css": dashboard.css,
        "position_json": dashboard.position_json,
        "owners": tuple(
            sorted(owner.username for owner in dashboard.owners)
        ),
        "chart_ids": tuple(sorted(chart.id for chart in dashboard.slices)),
    }
    if after_dashboard != before_dashboard:
        raise SystemExit("Bounded patch changed user-managed dashboard state")
    for chart_id, chart in charts.items():
        if chart_stable_state(chart) != before_stable_charts[chart_id]:
            raise SystemExit(
                f"Bounded patch changed chart {chart_id} stable state"
            )
    after_full_unpatched_charts = {
        chart_id: (
            chart.params,
            chart.query_context,
            chart.changed_on,
        )
        for chart_id, chart in charts.items()
        if chart_id not in DETAIL_CHART_IDS
    }
    if after_full_unpatched_charts != before_full_unpatched_charts:
        raise SystemExit("Bounded patch changed an unrelated chart")

    with app.test_request_context():
        g.user = admin
        for chart_id in sorted(DETAIL_CHART_IDS):
            context = ChartDataQueryContextSchema().load(
                json.loads(charts[chart_id].query_context)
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
                    f"Chart {chart_id} query failed: {errors}"
                )
            print(
                f"query_ok|chart={chart_id}|rows="
                f"{[len(query.get('data') or []) for query in result.get('queries', [])]}"
            )

    if not APPLY:
        db.session.rollback()
        print(
            f"dry_run_ok|dashboard={DASHBOARD_ID}|"
            f"filter_dataset={FILTER_DATASET_ID}|"
            "layout_changed=false|unrelated_charts_changed=false|"
            "published_would_be=false"
        )
        raise SystemExit(0)

    db.session.commit()
    print(
        f"applied|dashboard={DASHBOARD_ID}|"
        f"filter_dataset={FILTER_DATASET_ID}|"
        "filters=9|detail_charts=5|layout_changed=false|"
        "unrelated_charts_changed=false|published=false"
    )
