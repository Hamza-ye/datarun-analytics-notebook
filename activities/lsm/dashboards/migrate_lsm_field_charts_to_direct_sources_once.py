"""Move the accepted LSM field charts to the direct checked datasets once.

The migration is deliberately narrow:

* it updates only twelve existing chart datasource/query mappings;
* it replaces only the obsolete field dataset targets in five native filters;
* it preserves chart titles, types, axes, formats, styling and descriptions;
* it does not touch layout, tab order, chart membership, filter orientation,
  filter scope, the manual Raw Data tab, or any Superset setting.

The exact live chart/dashboard fingerprints are preconditions. The script is a
dry run unless LSM_FIELD_CHART_REBASE_APPLY=1 is supplied.
"""

import hashlib
import json
import os
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


DATABASE_ID = 1
SCHEMA = "lsm_work"
DASHBOARD_ID = 194
DASHBOARD_TITLE = "LSM July 2026 - Daily Operations"
DASHBOARD_SLUG = "lsm-july-2026-daily-operations"
APPLY = os.environ.get("LSM_FIELD_CHART_REBASE_APPLY") == "1"

EXPECTED_POSITION_SHA256 = (
    "f44c4713dced9289a81dc31db29ed5e281fe21fa8a323b0a25b0e1bbad870ee1"
)
EXPECTED_METADATA_SHA256 = (
    "3910663d4cd9e637ac7c5436c8bdb56a0e5d5429af7bdabbbf2ee7b78a595aae"
)

EVENT_DATASET = (200, "lsm_field_event_fact")
INTERVENTION_DATASET = (202, "lsm_field_intervention_selection")

CHARTS = {
    617: {
        "title": "Field Workload And Reported Outputs",
        "viz_type": "mixed_timeseries",
        "old_dataset": 186,
        "new_dataset": EVENT_DATASET,
        "params_sha256": "37881acf9af0635b177d378ddc09855e9a61f0ee90a5d7e5e97fcbf6a0544928",
        "query_context_sha256": "4c8a9f10994d019bab7c3b136cb8055bc0484613d221d521bb0223b4745686a8",
    },
    643: {
        "title": "Breeding Sources Inspected",
        "viz_type": "echarts_timeseries_bar",
        "old_dataset": 192,
        "new_dataset": EVENT_DATASET,
        "params_sha256": "fa07696d87f3d092b7b8a21ad4924650b5240c6798fe9066712fe711a077bd7c",
        "query_context_sha256": "ba284d84f65bd0aa295971e09d27e04b3c0a5a8aee384aadc370ca600f4f416d",
    },
    644: {
        "title": "Positivity By Breeding Source",
        "viz_type": "echarts_timeseries_bar",
        "old_dataset": 192,
        "new_dataset": EVENT_DATASET,
        "params_sha256": "b48d830ccd53a7bc0dc7e92c2b42714fa36a8d0efd5fcc80fe935a1e8325be7f",
        "query_context_sha256": "e20a7292e8d45945cbd289ef3392e432bf556867a5a7ef67a4f5a4db17bc4b8c",
    },
    645: {
        "title": "Positive Sources With Intervention (%)",
        "viz_type": "echarts_timeseries_bar",
        "old_dataset": 192,
        "new_dataset": EVENT_DATASET,
        "params_sha256": "5a6ea73de0f4ea8338baa4921c4dc41b8580c0c56e09d2b0fdb8af1e97267af3",
        "query_context_sha256": "f82c8da8039bdfcab37b3f7e4134ba022caaf21895f540bcbaa156a176b7fc9b",
    },
    646: {
        "title": "Positive Sources By Supervisor And Type",
        "viz_type": "heatmap_v2",
        "old_dataset": 192,
        "new_dataset": EVENT_DATASET,
        "params_sha256": "4ab2f61a07408525bbe5eaf71f2f6fb2f356c144a3de2ca45cdd60aa5e389b4c",
        "query_context_sha256": "1d025ebde2b4bbc87ddc79f69299b0c6066f594e017a93d467ec1f8780f8cc5d",
    },
    647: {
        "title": "Intervention Types By Workday",
        "viz_type": "echarts_timeseries_bar",
        "old_dataset": 193,
        "new_dataset": INTERVENTION_DATASET,
        "params_sha256": "c76e04ae30cf2fc96ab49f05db539cc25d9eaee6af54ef52e86202be68e0c8cb",
        "query_context_sha256": "c8a69903822c6768de4e76ae0dd751945a6f7c255e04d1004b8c9f8666036884",
    },
    648: {
        "title": "Field-Applied Temphos (mL)",
        "viz_type": "echarts_timeseries_bar",
        "old_dataset": 192,
        "new_dataset": EVENT_DATASET,
        "params_sha256": "08c3b17883a1829a26f57dc73779778f3710ca117ece12c819deeaf900730ff1",
        "query_context_sha256": "b224eea1eee9014211bfcfa9894da3777b91499a4d095e8ca08b21a10a7e7bec",
    },
    649: {
        "title": "Field-Applied Growth Regulator (g)",
        "viz_type": "echarts_timeseries_bar",
        "old_dataset": 192,
        "new_dataset": EVENT_DATASET,
        "params_sha256": "897509a0cccdc0ecf2b25d710a94188f55c7072c9c5170a72d4dda77762046d7",
        "query_context_sha256": "7c172660b392dd8cf3cd425ede18193c4875fc4e86ae72fb3a4f69bc12c34569",
    },
    661: {
        "title": "Larval Positivity Counts By Breeding Source",
        "viz_type": "echarts_timeseries_bar",
        "old_dataset": 192,
        "new_dataset": EVENT_DATASET,
        "params_sha256": "a1cd8ec4bfb8378132e6854bfeadf97b4dd7f7f731762b600dc9e37dd5cf2056",
        "query_context_sha256": "f5a89325ac21d09e5c59d4c5653eabd73449fa8d20878699e045fd081831f696",
    },
    662: {
        "title": "Intervention Counts By Breeding Source",
        "viz_type": "echarts_timeseries_bar",
        "old_dataset": 192,
        "new_dataset": EVENT_DATASET,
        "params_sha256": "6dd07560a04d0067b452a39fd4f8f2fa2b3dd46296b86bab3a7e6147d822b802",
        "query_context_sha256": "0f2a8d592607564e09044662a8e405aed8152b3d1aaa6dc64aeb4b8dca006765",
    },
    663: {
        "title": "Product-Applied Inspections By Workday",
        "viz_type": "echarts_timeseries_bar",
        "old_dataset": 192,
        "new_dataset": EVENT_DATASET,
        "params_sha256": "b64b73a8331a0acf9fa650dbb4f13371f3e7ed6d559554ef1244e6b85c672ba0",
        "query_context_sha256": "b7571c586f172a6bb53e84d58a0c9170304ab6bac88d43094814da94a4fe723a",
    },
    670: {
        "title": "Breeding Sources By Length And Width",
        "viz_type": "heatmap_v2",
        "old_dataset": 195,
        "new_dataset": EVENT_DATASET,
        "params_sha256": "7aa4b1dcc829876d77f095d54d7748c06bc6b044726ee56c38bd14042b7a82fa",
        "query_context_sha256": "e1c8301177268ab55dc4a9e4c67040ccc6a3020dab8c99a3105a234986af7eee",
    },
}

OLD_FILTER_TARGETS = {
    "Governorate": {
        (186, "governorate_name"),
        (191, "governorate_name"),
        (192, "governorate_name"),
        (193, "governorate_name"),
        (194, "governorate_name"),
        (195, "governorate_name"),
    },
    "District": {
        (186, "district_name"),
        (191, "district_name"),
        (192, "district_name"),
        (193, "district_name"),
        (194, "district_name"),
        (195, "district_name"),
    },
    "Operational Supervisor": {
        (185, "operational_supervisor_person_filter_label"),
    },
    "Team": {
        (185, "field_team_person_filter_label"),
        (186, "field_team_person_filter_label"),
        (187, "field_team_person_filter_label"),
        (188, "field_team_person_filter_label"),
        (192, "field_team_person_filter_label"),
        (193, "field_team_person_filter_label"),
        (194, "field_team_person_filter_label"),
        (195, "field_team_person_filter_label"),
    },
    "Workday": {
        (185, "workday_date"),
        (186, "workday_date"),
        (187, "workday_date"),
        (188, "workday_date"),
        (190, "workday_date"),
        (192, "workday_date"),
        (193, "workday_date"),
        (194, "workday_date"),
        (195, "workday_date"),
    },
}

NEW_FILTER_TARGETS = {
    "Governorate": {
        (191, "governorate_name"),
        (194, "governorate_name"),
        (200, "governorate_name"),
        (202, "governorate_name"),
    },
    "District": {
        (191, "district_name"),
        (194, "district_name"),
        (200, "district_name"),
        (202, "district_name"),
    },
    "Operational Supervisor": {
        (185, "operational_supervisor_person_filter_label"),
        (200, "operational_supervisor_person_filter_label"),
        (202, "operational_supervisor_person_filter_label"),
    },
    "Team": {
        (185, "field_team_person_filter_label"),
        (187, "field_team_person_filter_label"),
        (188, "field_team_person_filter_label"),
        (194, "field_team_person_filter_label"),
        (200, "field_team_person_filter_label"),
        (202, "field_team_person_filter_label"),
    },
    "Workday": {
        (185, "workday_date"),
        (187, "workday_date"),
        (188, "workday_date"),
        (190, "workday_date"),
        (194, "workday_date"),
        (200, "workday_date"),
        (202, "workday_date"),
    },
}

EVENT_FILTERS = (
    ("production_classification", "production", "=="),
    ("event_role", "breeding_source_inspection", "=="),
)
SIZE_TYPE_EXCLUSIONS = [
    "Household_water_storage_containers",
    "tires",
]


def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()


def simple_filter(column, comparator, operator):
    return {
        "clause": "WHERE",
        "comparator": comparator,
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "filterOptionName": f"filter_{column}_{operator.lower()}",
        "fromFormData": True,
        "isExtra": False,
        "isNew": False,
        "operator": operator,
        "sqlExpression": None,
        "subject": column,
    }


def sql_metric(expression, label):
    return {
        "aggregate": None,
        "column": None,
        "datasourceWarning": False,
        "expressionType": "SQL",
        "hasCustomLabel": True,
        "label": label,
        "optionName": f"metric_{label.lower().replace(' ', '_')}",
        "sqlExpression": expression,
    }


def event_filters(existing, include_size_exclusion=False):
    filters = [
        deepcopy(item)
        for item in existing
        if item.get("operator") == "TEMPORAL_RANGE"
    ]
    filters.extend(
        simple_filter(column, comparator, operator)
        for column, comparator, operator in EVENT_FILTERS
    )
    if include_size_exclusion:
        filters.append(
            simple_filter(
                "breeding_source_type_code",
                SIZE_TYPE_EXCLUSIONS,
                "NOT IN",
            )
        )
    return filters


def chart_metrics(chart_id):
    if chart_id == 617:
        return {
            "metrics": [
                "breeding_source_inspections",
                "reported_breeding_sources",
                "indoor_lsm_inspections",
                "sample_collected_inspections",
            ],
            "metrics_b": [
                "larval_result_inspections",
                "larval_positive_inspections",
            ],
        }
    return {
        643: {"metrics": ["breeding_source_inspections"]},
        644: {"metrics": ["larval_positivity_ratio"]},
        645: {
            "metrics": ["positive_source_intervention_coverage_ratio"]
        },
        646: {"metric": "Larval-Positive Inspections"},
        647: {"metrics": ["intervention_type_selections"]},
        648: {
            "metrics": [
                sql_metric("SUM(temphos_ml)", "Temphos Applied (mL)")
            ]
        },
        649: {
            "metrics": [
                sql_metric(
                    "SUM(growth_regulator_grams)",
                    "Growth Regulator Applied (g)",
                )
            ]
        },
        661: {
            "metrics": [
                "larval_result_inspections",
                "larval_positive_inspections",
            ]
        },
        662: {
            "metrics": [
                "breeding_source_inspections",
                "intervention_recorded_inspections",
                "larval_positive_inspections",
                "positive_inspections_with_intervention",
            ]
        },
        663: {
            "metrics": [
                "temphos_applied_inspections",
                "growth_regulator_applied_inspections",
            ]
        },
        670: {"metric": "breeding_source_inspections"},
    }[chart_id]


def metric_label(metric):
    return metric if isinstance(metric, str) else metric["label"]


def query_filter(item):
    result = {"col": item["subject"], "op": item["operator"]}
    if "comparator" in item:
        result["val"] = item["comparator"]
    return result


def query_filters(params, key="adhoc_filters"):
    return [query_filter(item) for item in params.get(key, [])]


def axis_column(name, time_grain=None):
    result = {
        "columnType": "BASE_AXIS",
        "expressionType": "SQL",
        "isColumnReference": True,
        "label": name,
        "sqlExpression": name,
    }
    if time_grain:
        result["timeGrain"] = time_grain
    return result


def base_query(filters, columns, metrics, row_limit):
    return {
        "filters": filters,
        "extras": {"having": "", "where": ""},
        "applied_time_extras": {},
        "columns": columns,
        "metrics": metrics,
        "annotation_layers": [],
        "series_limit": 0,
        "group_others_when_limit_reached": False,
        "order_desc": True,
        "url_params": {},
        "custom_params": {},
        "custom_form_data": {},
        "row_limit": row_limit,
    }


def pivot_steps(index, columns, metrics):
    return [
        {
            "operation": "pivot",
            "options": {
                "aggregates": {
                    metric_label(metric): {"operator": "mean"}
                    for metric in metrics
                },
                "columns": columns,
                "drop_missing_columns": True,
                "index": index,
            },
        },
        {"operation": "flatten"},
    ]


def timeseries_query(
    params,
    metrics_key="metrics",
    groupby_key="groupby",
    filters_key="adhoc_filters",
):
    x_axis = params["x_axis"]
    time_grain = params.get("time_grain_sqla")
    metrics = params[metrics_key]
    groupby = params.get(groupby_key) or []
    query = base_query(
        query_filters(params, filters_key),
        [axis_column(x_axis, time_grain), *groupby],
        metrics,
        params.get("row_limit", 10000),
    )
    if time_grain:
        query["extras"]["time_grain_sqla"] = time_grain
    query["orderby"] = [[metric_label(metrics[0]), False]]
    query["post_processing"] = pivot_steps([x_axis], groupby, metrics)
    query["series_columns"] = groupby
    query["time_offsets"] = []
    return query


def heatmap_query(params):
    query = base_query(
        query_filters(params),
        [axis_column(params["x_axis"]), params["groupby"]],
        [params["metric"]],
        params.get("row_limit", 10000),
    )
    query["orderby"] = [[params["groupby"], False]]
    query["post_processing"] = [
        {"operation": "rank", "options": {"metric": params["metric"]}}
    ]
    return query


def chart_queries(params):
    if params["viz_type"] == "mixed_timeseries":
        return [
            timeseries_query(params),
            timeseries_query(
                params,
                metrics_key="metrics_b",
                groupby_key="groupby_b",
                filters_key="adhoc_filters_b",
            ),
        ]
    if params["viz_type"] == "heatmap_v2":
        return [heatmap_query(params)]
    if params["viz_type"] == "echarts_timeseries_bar":
        return [timeseries_query(params)]
    raise SystemExit(f"Unsupported chart type {params['viz_type']}")


def query_context(chart, params):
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
        "queries": chart_queries(params),
        "form_data": form_data,
        "result_format": "json",
        "result_type": "full",
    }


def chart_params(chart_id, old_params, dataset_id):
    result = deepcopy(old_params)
    result["datasource"] = f"{dataset_id}__table"
    result.update(chart_metrics(chart_id))
    if chart_id != 647:
        result["adhoc_filters"] = event_filters(
            result.get("adhoc_filters", []),
            include_size_exclusion=chart_id == 670,
        )
    if chart_id == 617:
        result["adhoc_filters_b"] = event_filters(
            result.get("adhoc_filters_b", [])
        )
    return result


def require_only_allowed_param_changes(chart_id, old_params, new_params):
    allowed = {"adhoc_filters", "datasource", "metric", "metrics"}
    if chart_id == 617:
        allowed.update({"adhoc_filters_b", "metrics_b"})
    old_preserved = {
        key: value for key, value in old_params.items() if key not in allowed
    }
    new_preserved = {
        key: value for key, value in new_params.items() if key not in allowed
    }
    if old_preserved != new_preserved:
        raise SystemExit(
            f"Chart {chart_id} presentation fields changed unexpectedly"
        )


def load_dataset(db, dataset_id, expected_name):
    from superset.connectors.sqla.models import SqlaTable

    dataset = db.session.get(SqlaTable, dataset_id)
    if dataset is None:
        raise SystemExit(f"Dataset {dataset_id} does not exist")
    observed = (
        dataset.database_id,
        dataset.schema,
        dataset.table_name,
        bool(dataset.sql and dataset.sql.strip()),
    )
    expected = (DATABASE_ID, SCHEMA, expected_name, False)
    if observed != expected:
        raise SystemExit(
            f"Dataset {dataset_id} boundary changed: {observed!r}"
        )
    return dataset


def target_pairs(native_filter):
    return {
        (
            int(target["datasetId"]),
            target["column"]["name"],
        )
        for target in native_filter.get("targets", [])
    }


def replace_filter_targets(metadata):
    result = deepcopy(metadata)
    filters = result.get("native_filter_configuration", [])
    by_name = {item.get("name"): item for item in filters}
    if set(by_name) != set(OLD_FILTER_TARGETS):
        raise SystemExit("Native filter inventory changed before migration")

    for name, expected_targets in OLD_FILTER_TARGETS.items():
        native_filter = by_name[name]
        if target_pairs(native_filter) != expected_targets:
            raise SystemExit(
                f"Native filter targets changed before migration: {name}"
            )
        old_scope = (
            deepcopy(native_filter.get("chartsInScope", [])),
            deepcopy(native_filter.get("tabsInScope", [])),
            deepcopy(native_filter.get("cascadeParentIds", [])),
            deepcopy(native_filter.get("defaultDataMask", {})),
        )
        prototype = deepcopy(native_filter["targets"][0])
        native_filter["targets"] = []
        for dataset_id, column_name in sorted(NEW_FILTER_TARGETS[name]):
            target = deepcopy(prototype)
            target["datasetId"] = dataset_id
            target.setdefault("column", {})["name"] = column_name
            native_filter["targets"].append(target)
        new_scope = (
            native_filter.get("chartsInScope", []),
            native_filter.get("tabsInScope", []),
            native_filter.get("cascadeParentIds", []),
            native_filter.get("defaultDataMask", {}),
        )
        if old_scope != new_scope:
            raise SystemExit(f"Native filter scope changed: {name}")
    return result


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.extensions import db
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    admin = security_manager.find_user(username="admin")
    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if admin is None or dashboard is None:
        raise SystemExit("Required Superset admin/dashboard boundary not found")
    if (
        dashboard.dashboard_title != DASHBOARD_TITLE
        or dashboard.slug != DASHBOARD_SLUG
    ):
        raise SystemExit("Dashboard identity changed before migration")
    if digest(dashboard.position_json or "") != EXPECTED_POSITION_SHA256:
        raise SystemExit("Dashboard layout changed; refusing migration")
    if digest(dashboard.json_metadata or "") != EXPECTED_METADATA_SHA256:
        raise SystemExit("Dashboard metadata changed; refusing migration")

    datasets = {
        dataset_id: load_dataset(db, dataset_id, name)
        for dataset_id, name in {EVENT_DATASET, INTERVENTION_DATASET}
    }
    required_metrics = {
        200: {
            "Larval-Positive Inspections",
            "breeding_source_inspections",
            "growth_regulator_applied_inspections",
            "indoor_lsm_inspections",
            "intervention_recorded_inspections",
            "larval_positive_inspections",
            "larval_positivity_ratio",
            "larval_result_inspections",
            "positive_inspections_with_intervention",
            "positive_source_intervention_coverage_ratio",
            "reported_breeding_sources",
            "sample_collected_inspections",
            "temphos_applied_inspections",
        },
        202: {"intervention_type_selections"},
    }
    for dataset_id, metric_names in required_metrics.items():
        observed = {
            metric.metric_name for metric in datasets[dataset_id].metrics
        }
        if not metric_names.issubset(observed):
            raise SystemExit(
                f"Dataset {dataset_id} is missing chart metrics: "
                f"{sorted(metric_names - observed)}"
            )

    for chart_id, spec in CHARTS.items():
        chart = db.session.get(Slice, chart_id)
        if chart is None:
            raise SystemExit(f"Chart {chart_id} does not exist")
        observed = (
            chart.slice_name,
            chart.datasource_id,
            chart.datasource_type,
            chart.viz_type,
        )
        expected = (
            spec["title"],
            spec["old_dataset"],
            "table",
            spec["viz_type"],
        )
        if observed != expected:
            raise SystemExit(
                f"Chart {chart_id} boundary changed: {observed!r}"
            )
        if digest(chart.params or "") != spec["params_sha256"]:
            raise SystemExit(f"Chart {chart_id} params changed")
        if (
            digest(chart.query_context or "")
            != spec["query_context_sha256"]
        ):
            raise SystemExit(f"Chart {chart_id} query context changed")

        dataset_id, dataset_name = spec["new_dataset"]
        old_params = json.loads(chart.params or "{}")
        new_params = chart_params(chart_id, old_params, dataset_id)
        require_only_allowed_param_changes(
            chart_id,
            old_params,
            new_params,
        )

        chart.datasource_id = dataset_id
        chart.datasource_name = dataset_name
        chart.params = json.dumps(new_params, sort_keys=True)
        chart.query_context = json.dumps(
            query_context(chart, new_params),
            sort_keys=True,
        )
        chart.changed_by_fk = admin.id
        chart.changed_on = datetime.utcnow()

    old_metadata = json.loads(dashboard.json_metadata or "{}")
    dashboard.json_metadata = json.dumps(
        replace_filter_targets(old_metadata),
        sort_keys=True,
    )
    dashboard.changed_by_fk = admin.id
    dashboard.changed_on = datetime.utcnow()

    if dashboard.position_json is None or (
        digest(dashboard.position_json) != EXPECTED_POSITION_SHA256
    ):
        raise SystemExit("Dashboard layout changed during migration")

    if not APPLY:
        db.session.rollback()
        print(
            "dry_run_ok|dashboard=194|charts=12|"
            "datasets=200,202|layout=preserved|"
            "filter_orientation_and_scope=preserved"
        )
        raise SystemExit(0)

    db.session.commit()
    print(
        "migrated|dashboard=194|charts=12|"
        "datasets=200,202|layout=preserved|"
        "filter_orientation_and_scope=preserved"
    )
