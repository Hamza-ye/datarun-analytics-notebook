"""Read-only structural validation of the dengue management dashboard."""

import json
import os

from superset.app import create_app


DASHBOARD_ID = 202
DASHBOARD_TITLE = "غرفة عمليات مكافحة الضنك - الجوف 2026"
DASHBOARD_SLUG = "dengue-aljawf-2026-operations"
EXPECT_PUBLISHED = (
    os.environ.get("DENGUE_MANAGEMENT_DASHBOARD_EXPECT_PUBLISHED") == "1"
)

EXPECTED_CHARTS = {
    "E01": (782, 207, "echarts_timeseries_bar"),
    "E02": (783, 207, "echarts_timeseries_bar"),
    "E03": (784, 207, "echarts_timeseries_bar"),
    "E04": (785, 207, "table"),
    "I01": (786, 208, "echarts_timeseries_bar"),
    "I02": (787, 208, "table"),
    "I03": (788, 208, "deck_scatter"),
    "L01": (789, 207, "echarts_timeseries_bar"),
    "L02": (790, 207, "echarts_timeseries_bar"),
    "L03": (791, 207, "table"),
    "O01": (792, 207, "echarts_timeseries_bar"),
    "O02": (793, 207, "table"),
    "S01": (794, 208, "big_number_total"),
    "S02": (795, 208, "big_number_total"),
    "S03": (796, 208, "big_number_total"),
    "S04": (797, 207, "big_number_total"),
    "S05": (798, 207, "big_number_total"),
    "S06": (799, 207, "big_number_total"),
}

EXPECTED_TABS = {
    "TAB-dengue-summary": "ملخص الحملة",
    "TAB-dengue-indoor": "الرش الضبابي الداخلي",
    "TAB-dengue-outdoor": "الرش الضبابي الخارجي",
    "TAB-dengue-larval": "مكافحة اليرقات",
    "TAB-dengue-entomology": "الترصد الحشري",
}

EXPECTED_FILTERS = {
    "NATIVE_FILTER-dengue-operation-date",
    "NATIVE_FILTER-dengue-cycle",
    "NATIVE_FILTER-dengue-lane",
    "NATIVE_FILTER-dengue-team",
    "NATIVE_FILTER-dengue-governorate",
    "NATIVE_FILTER-dengue-district",
    "NATIVE_FILTER-dengue-local-area",
    "NATIVE_FILTER-dengue-target",
    "NATIVE_FILTER-dengue-event-role",
}

EXPECTED_FILTER_TARGETS = {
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


def fail(message):
    raise SystemExit(message)


app = create_app()

with app.app_context():
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db
    from superset.models.dashboard import Dashboard

    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if dashboard is None:
        fail(f"Dashboard {DASHBOARD_ID} not found")
    if (
        dashboard.dashboard_title != DASHBOARD_TITLE
        or dashboard.slug != DASHBOARD_SLUG
    ):
        fail(
            "Dashboard identity changed: "
            f"{dashboard.dashboard_title!r}|{dashboard.slug!r}"
        )
    if bool(dashboard.published) != EXPECT_PUBLISHED:
        fail(
            f"Dashboard published={dashboard.published}, "
            f"expected={EXPECT_PUBLISHED}"
        )
    if sorted(owner.username for owner in dashboard.owners) != ["admin"]:
        fail(
            "Dashboard owners changed: "
            f"{sorted(owner.username for owner in dashboard.owners)}"
        )

    datasets = {
        dataset_id: db.session.get(SqlaTable, dataset_id)
        for dataset_id in (207, 208, 211)
    }
    expected_dataset_names = {
        207: "dengue_campaign_event",
        208: "dengue_indoor_target_cycle",
        211: "dengue_campaign_filter_scope",
    }
    for dataset_id, dataset in datasets.items():
        if dataset is None:
            fail(f"Dataset {dataset_id} not found")
        if (
            dataset.database_id != 1
            or dataset.schema != "dengue_work"
            or dataset.table_name != expected_dataset_names[dataset_id]
            or not dataset.sql
        ):
            fail(
                f"Dataset {dataset_id} boundary changed: "
                f"{dataset.database_id}|{dataset.schema}|"
                f"{dataset.table_name}|virtual={bool(dataset.sql)}"
            )

    charts_by_id = {chart.id: chart for chart in dashboard.slices}
    expected_ids = {
        chart_id for chart_id, _dataset_id, _viz_type
        in EXPECTED_CHARTS.values()
    }
    if set(charts_by_id) != expected_ids:
        fail(
            f"Dashboard chart IDs changed: "
            f"{sorted(charts_by_id)} != {sorted(expected_ids)}"
        )

    for code, (chart_id, dataset_id, viz_type) in EXPECTED_CHARTS.items():
        chart = charts_by_id[chart_id]
        if not chart.slice_name.startswith(f"{code} · "):
            fail(f"Chart {chart_id} code/title changed: {chart.slice_name!r}")
        if (
            chart.datasource_id != dataset_id
            or chart.datasource_type != "table"
            or chart.viz_type != viz_type
        ):
            fail(
                f"Chart {chart_id} boundary changed: "
                f"{chart.datasource_id}|{chart.datasource_type}|"
                f"{chart.viz_type}"
            )
        if sorted(owner.username for owner in chart.owners) != ["admin"]:
            fail(
                f"Chart {chart_id} owners changed: "
                f"{sorted(owner.username for owner in chart.owners)}"
            )
        params = json.loads(chart.params)
        if (
            params.get("datasource") != f"{dataset_id}__table"
            or params.get("viz_type") != viz_type
            or params.get("slice_id") != chart_id
        ):
            fail(f"Chart {chart_id} params no longer bind to its slice")
        query_context = json.loads(chart.query_context or "{}")
        if (
            query_context.get("datasource")
            != {"id": dataset_id, "type": "table"}
            or not query_context.get("queries")
            or query_context.get("form_data", {}).get("slice_id")
            != chart_id
        ):
            fail(
                f"Chart {chart_id} query context is missing or misbound"
            )
        unsafe_text = " ".join(
            [
                chart.slice_name or "",
                chart.description or "",
                chart.params or "",
            ]
        ).lower()
        if any(
            word in unsafe_text
            for word in (
                "traffic light",
                "audit status",
                "quality flag",
                "house index",
                "female mosquito",
            )
        ):
            fail(f"Chart {chart_id} contains an unsupported display")

    layout = json.loads(dashboard.position_json)
    tabs = {
        item_id: item["meta"].get("text")
        for item_id, item in layout.items()
        if isinstance(item, dict) and item.get("type") == "TAB"
    }
    if tabs != EXPECTED_TABS:
        fail(f"Dashboard tabs changed: {tabs!r}")
    layout_chart_ids = {
        item["meta"]["chartId"]
        for item in layout.values()
        if isinstance(item, dict) and item.get("type") == "CHART"
    }
    if layout_chart_ids != expected_ids:
        fail(
            f"Layout chart IDs changed: "
            f"{sorted(layout_chart_ids)} != {sorted(expected_ids)}"
        )

    metadata = json.loads(dashboard.json_metadata)
    filters = metadata.get("native_filter_configuration", [])
    filter_ids = {item.get("id") for item in filters}
    if filter_ids != EXPECTED_FILTERS:
        fail(f"Native filters changed: {sorted(filter_ids)}")
    for item in filters:
        expected_target = {
            "datasetId": 211,
            "column": {
                "name": EXPECTED_FILTER_TARGETS[item["id"]],
            },
        }
        if item.get("targets") != [expected_target]:
            fail(
                f"Filter {item.get('id')} source changed: "
                f"{item.get('targets')!r}"
            )
        chart_scope = set(item.get("chartsInScope", []))
        if not chart_scope or not chart_scope <= expected_ids:
            fail(
                f"Filter {item.get('id')} has invalid chart scope: "
                f"{sorted(chart_scope)}"
            )
        for target in item.get("targets", []):
            dataset_id = target.get("datasetId")
            column_name = target.get("column", {}).get("name")
            dataset = datasets.get(dataset_id)
            if dataset is None:
                fail(
                    f"Filter {item.get('id')} targets unknown "
                    f"dataset {dataset_id}"
                )
            dataset_columns = {
                column.column_name for column in dataset.columns
            }
            if column_name not in dataset_columns:
                fail(
                    f"Filter {item.get('id')} targets missing "
                    f"column {dataset_id}.{column_name}"
                )

    chart_configuration = metadata.get("chart_configuration", {})
    if set(map(int, chart_configuration)) != expected_ids:
        fail("Cross-filter chart configuration is incomplete")

    db.session.rollback()
    print(
        f"dashboard={dashboard.id}|charts={len(charts_by_id)}|"
        f"tabs={len(tabs)}|filters={len(filters)}|"
        f"published={dashboard.published}"
    )
    print("PASS|mode=read_only_structure")
