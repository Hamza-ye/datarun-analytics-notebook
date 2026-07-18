"""Validate the bounded LSM field-chart direct-source migration.

Run inside the Superset application container. This check is read-only and
protects the existing presentation plus the manually maintained Raw Data tab.
"""

import hashlib
import json

from superset.app import create_app


DASHBOARD_ID = 194
EXPECTED_POSITION_SHA256 = (
    "f44c4713dced9289a81dc31db29ed5e281fe21fa8a323b0a25b0e1bbad870ee1"
)

CHARTS = {
    617: (
        "Field Workload And Reported Outputs",
        200,
        "mixed_timeseries",
        "workday_date",
        [
            "Breeding-Source Inspections",
            "Reported Breeding Sources",
            "Indoor LSM Inspections",
            "Inspections With Sample Collected",
        ],
        [
            "Inspections With Larval Result",
            "Larval-Positive Inspections",
        ],
    ),
    643: (
        "Breeding Sources Inspected",
        200,
        "echarts_timeseries_bar",
        "breeding_source_type_name",
        ["Breeding-Source Inspections"],
        [],
    ),
    644: (
        "Positivity By Breeding Source",
        200,
        "echarts_timeseries_bar",
        "breeding_source_type_name",
        ["Larval Positivity (%)"],
        [],
    ),
    645: (
        "Positive Sources With Intervention (%)",
        200,
        "echarts_timeseries_bar",
        "breeding_source_type_name",
        ["Positive Sources With Intervention (%)"],
        [],
    ),
    646: (
        "Positive Sources By Supervisor And Type",
        200,
        "heatmap_v2",
        "breeding_source_type_name",
        ["Larval-Positive Inspections"],
        [],
    ),
    647: (
        "Intervention Types By Workday",
        202,
        "echarts_timeseries_bar",
        "workday_date",
        ["Inspections"],
        [],
    ),
    648: (
        "Field-Applied Temphos (mL)",
        200,
        "echarts_timeseries_bar",
        "workday_date",
        ["Temphos Applied (mL)"],
        [],
    ),
    649: (
        "Field-Applied Growth Regulator (g)",
        200,
        "echarts_timeseries_bar",
        "workday_date",
        ["Growth Regulator Applied (g)"],
        [],
    ),
    661: (
        "Larval Positivity Counts By Breeding Source",
        200,
        "echarts_timeseries_bar",
        "breeding_source_type_name",
        [
            "Inspections With Larval Result",
            "Larval-Positive Inspections",
        ],
        [],
    ),
    662: (
        "Intervention Counts By Breeding Source",
        200,
        "echarts_timeseries_bar",
        "breeding_source_type_name",
        [
            "Breeding-Source Inspections",
            "Inspections With Intervention",
            "Larval-Positive Inspections",
            "Positive Inspections With Intervention",
        ],
        [],
    ),
    663: (
        "Product-Applied Inspections By Workday",
        200,
        "echarts_timeseries_bar",
        "workday_date",
        [
            "Temphos-Applied Inspections",
            "Growth-Regulator-Applied Inspections",
        ],
        [],
    ),
    670: (
        "Breeding Sources By Length And Width",
        200,
        "heatmap_v2",
        "width_band_axis_label",
        ["Breeding-Source Inspections"],
        [],
    ),
}

METRIC_LABELS = {
    "breeding_source_inspections": "Breeding-Source Inspections",
    "growth_regulator_applied_inspections": (
        "Growth-Regulator-Applied Inspections"
    ),
    "indoor_lsm_inspections": "Indoor LSM Inspections",
    "intervention_recorded_inspections": "Inspections With Intervention",
    "intervention_type_selections": "Inspections",
    "larval_positive_inspections": "Larval-Positive Inspections",
    "larval_positivity_ratio": "Larval Positivity (%)",
    "larval_result_inspections": "Inspections With Larval Result",
    "positive_inspections_with_intervention": (
        "Positive Inspections With Intervention"
    ),
    "positive_source_intervention_coverage_ratio": (
        "Positive Sources With Intervention (%)"
    ),
    "reported_breeding_sources": "Reported Breeding Sources",
    "sample_collected_inspections": "Inspections With Sample Collected",
    "temphos_applied_inspections": "Temphos-Applied Inspections",
}

EXPECTED_FILTER_TARGETS = {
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

PRESERVED_CHART_SCOPE = {
    617,
    621,
    623,
    626,
    628,
    629,
    630,
    631,
    632,
    633,
    635,
    636,
    637,
    638,
    639,
    640,
    641,
    642,
    643,
    644,
    645,
    646,
    647,
    648,
    649,
    650,
    651,
    661,
    662,
    663,
    664,
    665,
    666,
    667,
    668,
    669,
    670,
    673,
}
PRESERVED_TAB_SCOPE = {
    "TAB-IfyW7-eM8kpFiGC_N098H",
    "TAB-lsm-campaign-overview",
    "TAB-lsm-entomology-signals",
    "TAB-lsm-field-risk-response",
    "TAB-lsm-quality-lineage",
    "TAB-lsm-supervisor-progress",
    "TAB-lsm-supply-movements",
    "TAB-lsm-team-progress",
}

FORBIDDEN_OLD_COLUMNS = {
    "breeding_source_detail_count",
    "growth_regulator_applied_detail_count",
    "indoor_lsm_detail_count",
    "inspected_detail_count",
    "intervention_detail_count",
    "intervention_recorded_detail_count",
    "larval_positive_detail_count",
    "larval_presence_answered_detail_count",
    "positive_with_intervention_detail_count",
    "reported_breeding_habitat_count",
    "sample_collected_detail_count",
    "temphos_applied_detail_count",
}


def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()


def metric_label(metric):
    if isinstance(metric, str):
        return METRIC_LABELS.get(metric, metric)
    return metric["label"]


def filter_triplets(params):
    return {
        (
            item.get("subject"),
            item.get("operator"),
            json.dumps(item.get("comparator"), sort_keys=True),
        )
        for item in params.get("adhoc_filters", [])
    }


app = create_app()

with app.app_context():
    from superset.extensions import db
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    dashboard = db.session.get(Dashboard, DASHBOARD_ID)
    if dashboard is None:
        raise SystemExit("LSM dashboard not found")
    if digest(dashboard.position_json or "") != EXPECTED_POSITION_SHA256:
        raise SystemExit("dashboard layout changed during field rebase")

    position = json.loads(dashboard.position_json or "{}")
    raw_tab = position.get("TAB-IfyW7-eM8kpFiGC_N098H", {})
    if raw_tab.get("meta", {}).get("text") != "Raw Data":
        raise SystemExit("manual Raw Data tab was not preserved")
    raw_chart = db.session.get(Slice, 673)
    if (
        raw_chart is None
        or raw_chart.slice_name != "مصادر التوالد الكبيرة"
        or raw_chart.datasource_id != 196
        or raw_chart.viz_type != "table"
    ):
        raise SystemExit("manual Arabic large-source table was not preserved")

    for chart_id, (
        title,
        dataset_id,
        viz_type,
        x_axis,
        expected_metrics,
        _,
    ) in CHARTS.items():
        chart = db.session.get(Slice, chart_id)
        if chart is None:
            raise SystemExit(f"chart {chart_id} not found")
        observed = (
            chart.slice_name,
            chart.datasource_id,
            chart.datasource_type,
            chart.viz_type,
        )
        if observed != (title, dataset_id, "table", viz_type):
            raise SystemExit(
                f"chart {chart_id} boundary changed: {observed!r}"
            )
        params = json.loads(chart.params or "{}")
        context = json.loads(chart.query_context or "{}")
        if params.get("datasource") != f"{dataset_id}__table":
            raise SystemExit(f"chart {chart_id} params datasource mismatch")
        if context.get("datasource") != {
            "id": dataset_id,
            "type": "table",
        }:
            raise SystemExit(f"chart {chart_id} query datasource mismatch")
        if params.get("x_axis") != x_axis:
            raise SystemExit(f"chart {chart_id} x-axis changed")

        actual_metrics = [
            metric_label(metric)
            for metric in (
                [params["metric"]]
                if viz_type == "heatmap_v2"
                else params.get("metrics", [])
            )
        ]
        if actual_metrics != expected_metrics:
            raise SystemExit(
                f"chart {chart_id} metrics changed: {actual_metrics}"
            )

        if chart_id == 617:
            if (
                params.get("seriesType") != "bar"
                or params.get("seriesTypeB") != "line"
                or [
                    metric_label(metric)
                    for metric in params.get("metrics_b", [])
                ]
                != CHARTS[617][5]
                or len(context.get("queries", [])) != 2
            ):
                raise SystemExit("F04 mixed-axis presentation changed")
        elif len(context.get("queries", [])) != 1:
            raise SystemExit(f"chart {chart_id} query count changed")

        if chart_id != 647:
            fixed = filter_triplets(params)
            for required in (
                (
                    "production_classification",
                    "==",
                    '"production"',
                ),
                (
                    "event_role",
                    "==",
                    '"breeding_source_inspection"',
                ),
            ):
                if required not in fixed:
                    raise SystemExit(
                        f"chart {chart_id} omits exact event filter"
                    )
        if chart_id == 670:
            size_filter = (
                "breeding_source_type_code",
                "NOT IN",
                json.dumps(
                    [
                        "Household_water_storage_containers",
                        "tires",
                    ],
                    sort_keys=True,
                ),
            )
            if size_filter not in filter_triplets(params):
                raise SystemExit("FR11 size-applicability filter changed")
            if (
                params.get("groupby") != "length_band_axis_label"
                or params.get("metric") != "breeding_source_inspections"
            ):
                raise SystemExit("FR11 native heatmap changed")
        if chart_id == 646 and (
            params.get("groupby")
            != "operational_supervisor_person_filter_label"
            or params.get("metric") != "Larval-Positive Inspections"
        ):
            raise SystemExit("FR04 native heatmap changed")
        if chart_id == 647 and (
            params.get("groupby")
            != ["intervention_type_display_name"]
            or params.get("stack") is not None
        ):
            raise SystemExit("FR05 intervention presentation changed")

        serialized = json.dumps(
            {"params": params, "query_context": context}
        )
        leaked = sorted(
            column
            for column in FORBIDDEN_OLD_COLUMNS
            if column in serialized
        )
        if leaked:
            raise SystemExit(
                f"chart {chart_id} retains old columns: {leaked}"
            )

    metadata = json.loads(dashboard.json_metadata or "{}")
    if metadata.get("filter_bar_orientation") != "HORIZONTAL":
        raise SystemExit("horizontal native-filter orientation changed")
    filters = metadata.get("native_filter_configuration", [])
    by_name = {item.get("name"): item for item in filters}
    if set(by_name) != set(EXPECTED_FILTER_TARGETS):
        raise SystemExit("native filter inventory changed")
    for name, expected_targets in EXPECTED_FILTER_TARGETS.items():
        native_filter = by_name[name]
        targets = {
            (
                int(target["datasetId"]),
                target["column"]["name"],
            )
            for target in native_filter.get("targets", [])
        }
        if targets != expected_targets:
            raise SystemExit(f"native filter targets changed: {name}")
        if set(native_filter.get("chartsInScope", [])) != (
            PRESERVED_CHART_SCOPE
        ):
            raise SystemExit(f"native filter chart scope changed: {name}")
        if set(native_filter.get("tabsInScope", [])) != PRESERVED_TAB_SCOPE:
            raise SystemExit(f"native filter tab scope changed: {name}")

    db.session.rollback()
    print(
        "PASS|dashboard=194|charts=12|datasets=200,202|"
        "layout=preserved|raw_data=preserved|filters=5"
    )
