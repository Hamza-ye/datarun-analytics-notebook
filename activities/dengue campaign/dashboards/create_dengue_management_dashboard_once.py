"""Create the initial Al Jawf dengue management dashboard once.

The script creates one unpublished dashboard and eighteen charts over the two
accepted dengue virtual datasets. It creates no database object, aggregate
dataset, audit surface, threshold, or inferred plan.

Execution is a transactional dry run unless explicitly enabled:

DENGUE_MANAGEMENT_DASHBOARD_CREATE_APPLY=1
"""

import json
import os
from copy import deepcopy
from datetime import datetime

from superset.app import create_app


DATABASE_ID = 1
SCHEMA = "dengue_work"
DASHBOARD_TITLE = "غرفة عمليات مكافحة الضنك - الجوف 2026"
DASHBOARD_SLUG = "dengue-aljawf-2026-operations"
APPLY = os.environ.get("DENGUE_MANAGEMENT_DASHBOARD_CREATE_APPLY") == "1"

DATASETS = {
    "event": (207, "dengue_campaign_event"),
    "target_cycle": (208, "dengue_indoor_target_cycle"),
}

TAB_SPECS = [
    (
        "summary",
        "ملخص الحملة",
        [
            (("S01", "S02", "S03"), 22),
            (("S04", "S05", "S06"), 22),
        ],
    ),
    (
        "indoor",
        "الرش الضبابي الداخلي",
        [
            (("I01",), 44),
            (("I02",), 64),
            (("I03",), 58),
        ],
    ),
    (
        "outdoor",
        "الرش الضبابي الخارجي",
        [
            (("O01",), 44),
            (("O02",), 70),
        ],
    ),
    (
        "larval",
        "مكافحة اليرقات",
        [
            (("L01", "L02"), 46),
            (("L03",), 70),
        ],
    ),
    (
        "entomology",
        "الترصد الحشري",
        [
            (("E01",), 44),
            (("E02", "E03"), 46),
            (("E04",), 76),
        ],
    ),
]

TAB_ID_BY_CODE = {
    code: f"TAB-dengue-{tab_key}"
    for tab_key, _title, rows in TAB_SPECS
    for codes, _height in rows
    for code in codes
}


def temporal_filter(column):
    return {
        "clause": "WHERE",
        "comparator": "No filter",
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "isExtra": False,
        "isNew": False,
        "operator": "TEMPORAL_RANGE",
        "sqlExpression": None,
        "subject": column,
    }


def simple_filter(column, comparator, operator="=="):
    return {
        "clause": "WHERE",
        "comparator": comparator,
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "filterOptionName": (
            f"filter_{column}_{str(comparator).lower().replace(' ', '_')}"
        ),
        "fromFormData": True,
        "isExtra": False,
        "isNew": False,
        "operator": operator,
        "sqlExpression": None,
        "subject": column,
    }


def sql_filter(expression):
    return {
        "clause": "WHERE",
        "comparator": None,
        "datasourceWarning": False,
        "expressionType": "SQL",
        "filterOptionName": "filter_sql_dengue_campaign",
        "fromFormData": True,
        "isExtra": False,
        "isNew": False,
        "operator": None,
        "sqlExpression": expression,
        "subject": None,
    }


def simple_metric(column, label, aggregate="SUM"):
    return {
        "aggregate": aggregate,
        "column": {"column_name": column},
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "hasCustomLabel": True,
        "label": label,
        "optionName": f"metric_{column}_{aggregate}".lower(),
        "sqlExpression": None,
    }


def base_params(dataset, viz_type, *, fixed_filters=None, temporal=False):
    filters = []
    if dataset.id == DATASETS["event"][0]:
        filters.append(sql_filter("campaign_day BETWEEN 1 AND 9"))
    filters.extend(
        simple_filter(column, comparator, operator)
        for column, comparator, operator in (fixed_filters or [])
    )
    if temporal:
        filters.insert(0, temporal_filter(dataset.main_dttm_col))
    return {
        "datasource": f"{dataset.id}__table",
        "viz_type": viz_type,
        "adhoc_filters": filters,
        "row_limit": 10000,
    }


def big_number(dataset, metric, number_format="SMART_NUMBER"):
    params = base_params(dataset, "big_number_total")
    params.update(
        {
            "metric": metric,
            "header_font_size": 0.34,
            "subheader_font_size": 0.12,
            "y_axis_format": number_format,
        }
    )
    return params


def categorical_bar(
    dataset,
    x_axis,
    metrics,
    *,
    groupby=None,
    fixed_filters=None,
    horizontal=False,
    number_format="SMART_NUMBER",
):
    params = base_params(
        dataset,
        "echarts_timeseries_bar",
        fixed_filters=fixed_filters,
    )
    params.update(
        {
            "emit_filter": True,
            "groupby": groupby or [],
            "metrics": metrics,
            "orientation": "horizontal" if horizontal else "vertical",
            "order_desc": False,
            "rich_tooltip": True,
            "row_limit": 10000,
            "show_legend": len(metrics) > 1 or bool(groupby),
            "stack": None,
            "truncate_metric": True,
            "x_axis": x_axis,
            "y_axis_format": number_format,
            "zoomable": False,
        }
    )
    return params


def aggregate_table(
    dataset,
    groupby,
    metrics,
    *,
    fixed_filters=None,
    row_limit=1000,
):
    params = base_params(dataset, "table", fixed_filters=fixed_filters)
    params.update(
        {
            "all_columns": groupby,
            "allow_rearrange_columns": True,
            "emit_filter": True,
            "groupby": groupby,
            "include_search": True,
            "metrics": metrics,
            "order_desc": True,
            "query_mode": "aggregate",
            "row_limit": row_limit,
            "server_pagination": True,
            "server_page_length": 100,
            "show_cell_bars": False,
            "show_totals": False,
            "table_timestamp_format": "smart_date",
            "timeseries_limit_metric": metrics[0],
        }
    )
    return params


def raw_table(dataset, columns, *, fixed_filters=None, row_limit=2000):
    params = base_params(dataset, "table", fixed_filters=fixed_filters)
    params.update(
        {
            "all_columns": columns,
            "allow_rearrange_columns": True,
            "emit_filter": True,
            "include_search": True,
            "order_by_cols": [],
            "query_mode": "raw",
            "row_limit": row_limit,
            "server_pagination": True,
            "server_page_length": 100,
            "show_cell_bars": False,
            "show_totals": False,
            "table_timestamp_format": "smart_date",
        }
    )
    return params


def target_map(dataset):
    params = base_params(dataset, "deck_scatter")
    params["adhoc_filters"].append(
        sql_filter("latitude IS NOT NULL AND longitude IS NOT NULL")
    )
    params.update(
        {
            "autozoom": True,
            "color_picker": {"a": 1, "b": 135, "g": 122, "r": 0},
            "color_scheme": "supersetColors",
            "color_scheme_type": "categorical_palette",
            "default_breakpoint_color": {
                "a": 1,
                "b": 158,
                "g": 158,
                "r": 158,
            },
            "dimension": "team_name",
            "emit_filter": False,
            "extra_form_data": {},
            "filter_nulls": True,
            "granularity": None,
            "js_columns": [],
            "legend_format": "SMART_NUMBER",
            "legend_position": "bl",
            "mapbox_style": "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
            "max_radius": 24,
            "min_radius": 4,
            "multiplier": 250,
            "point_radius_fixed": {
                "type": "metric",
                "value": "unique_planned_houses",
            },
            "point_unit": "radius_m",
            "row_limit": 20000,
            "spatial": {
                "type": "latlong",
                "latCol": "latitude",
                "lonCol": "longitude",
            },
            "time_grain_sqla": None,
            "time_range": "No filter",
            "tooltip_contents": [
                "target_org_unit_name",
                "team_name",
                "district_name",
                "fogging_cycle",
                "planned_houses",
                "observed_houses_sprayed",
            ],
            "viewport": {
                "bearing": 0,
                "latitude": 15.7,
                "longitude": 44.2,
                "pitch": 0,
                "zoom": 7,
            },
        }
    )
    return params


def chart_specs(datasets):
    event = datasets["event"]
    target = datasets["target_cycle"]
    return {
        "S01": (
            "يوم الحملة الحالي",
            target,
            "big_number_total",
            big_number(target, "current_campaign_day"),
            "رقم اليوم الحالي مشتق من تاريخ بدء النشاط، ويظهر فقط ضمن الأيام 1–9.",
        ),
        "S02": (
            "الفرق النشطة في الحملة",
            target,
            "big_number_total",
            big_number(target, "active_campaign_teams"),
            "عدد فرق النشاط الحالية، وليس عدد الفرق التي أرسلت بيانات.",
        ),
        "S03": (
            "تغطية زيارات الرش الداخلي",
            target,
            "big_number_total",
            big_number(target, "indoor_house_coverage", ".1%"),
            "المنازل المرشوشة المبلغ عنها مقسومة على زيارات المنازل المخططة للدورات المختارة.",
        ),
        "S04": (
            "مساحة الرش الخارجي المبلغ عنها (م²)",
            event,
            "big_number_total",
            big_number(event, "total_outdoor_reported_area_m2", ",.2f"),
            "مجموع الطول × العرض في تفاصيل مساحات الرش الخارجي.",
        ),
        "S05": (
            "مصادر التوالد المبلغ عنها",
            event,
            "big_number_total",
            big_number(event, "total_larval_habitats_reported"),
            "مجموع العدد المرسل لمصادر التوالد في تفاصيل مكافحة اليرقات.",
        ),
        "S06": (
            "المباني المفحوصة داخلياً",
            event,
            "big_number_total",
            big_number(event, "indoor_buildings_inspected"),
            "عدد استمارات الترصد الحشري الداخلي الجذرية.",
        ),
        "I01": (
            "المخطط والمنفذ حسب دورة الرش",
            target,
            "echarts_timeseries_bar",
            categorical_bar(
                target,
                "fogging_cycle",
                ["planned_house_visits", "observed_house_visits"],
            ),
            "زيارات المنازل المخططة والمنفذة لكل دورة؛ خطة المنازل تتكرر مستقلة في الدورات الثلاث.",
        ),
        "I02": (
            "الرش الداخلي حسب الفريق والهدف والدورة",
            target,
            "table",
            aggregate_table(
                target,
                [
                    "team_name",
                    "governorate_name",
                    "district_name",
                    "local_area_name",
                    "target_org_unit_name",
                    "fogging_cycle",
                ],
                [
                    "planned_house_visits",
                    "observed_house_visits",
                    "indoor_house_coverage",
                    "reported_indoor_submissions",
                    simple_metric(
                        "observed_fogger_units_used",
                        "أجهزة الرش المستخدمة",
                    ),
                    simple_metric(
                        "observed_diesel_liters",
                        "الديزل المستخدم (لتر)",
                    ),
                    simple_metric(
                        "observed_petrol_liters",
                        "البنزين المستخدم (لتر)",
                    ),
                ],
            ),
            "التفصيل المخطط والمنفذ واستخدام أجهزة ووقود الرش عند الهدف والدورة.",
        ),
        "I03": (
            "خريطة أهداف خطة الرش الداخلي",
            target,
            "deck_scatter",
            target_map(target),
            "مواقع أهداف الخطة التي تتوفر لها إحداثيات؛ النقطة موقع الهدف وليست موقع كل منزل.",
        ),
        "O01": (
            "مساحة الرش الخارجي حسب الدورة والمديرية",
            event,
            "echarts_timeseries_bar",
            categorical_bar(
                event,
                "fogging_cycle",
                ["total_outdoor_reported_area_m2"],
                groupby=["district_name"],
                fixed_filters=[("event_role", "fogged_area", "==")],
                number_format=",.2f",
            ),
            "المساحة المبلغ عنها حسب الدورة والمديرية، دون نسبة إنجاز لعدم وجود خطة مساحة.",
        ),
        "O02": (
            "تفاصيل مساحات الرش الخارجي",
            event,
            "table",
            raw_table(
                event,
                [
                    "operation_date",
                    "campaign_day",
                    "fogging_cycle",
                    "team_name",
                    "governorate_name",
                    "district_name",
                    "local_area_name",
                    "target_org_unit_name",
                    "outdoor_open_area_type_label_ar",
                    "outdoor_sprayed_length_m",
                    "outdoor_sprayed_width_m",
                    "outdoor_reported_area_m2",
                    "outdoor_spray_workers",
                    "outdoor_sprayers",
                    "outdoor_sprayer_type_label_ar",
                    "outdoor_ew_cold_pesticide_ml",
                    "outdoor_thermal_ec_pesticide_quantity",
                    "outdoor_diesel_ml",
                    "outdoor_petrol_ml",
                    "outdoor_comments",
                ],
                fixed_filters=[("event_role", "fogged_area", "==")],
            ),
            "صفوف مساحات الرش الخارجي كما أرسلت، مع إبقاء كمية Thermal EC بلا وحدة مخترعة.",
        ),
        "L01": (
            "مصادر التوالد حسب نوع المصدر",
            event,
            "echarts_timeseries_bar",
            categorical_bar(
                event,
                "larval_habitat_type_label_ar",
                ["total_larval_habitats_reported"],
                fixed_filters=[("event_role", "larval_habitat", "==")],
                horizontal=True,
            ),
            "مجموع العدد المرسل لمصادر التوالد حسب نوع المصدر.",
        ),
        "L02": (
            "مصادر التوالد حسب نوع المكافحة",
            event,
            "echarts_timeseries_bar",
            categorical_bar(
                event,
                "larval_control_type_label_ar",
                ["total_larval_habitats_reported"],
                fixed_filters=[("event_role", "larval_habitat", "==")],
                horizontal=True,
            ),
            "مجموع العدد المرسل لمصادر التوالد حسب اختيار نوع المكافحة.",
        ),
        "L03": (
            "تفاصيل مكافحة اليرقات",
            event,
            "table",
            raw_table(
                event,
                [
                    "operation_date",
                    "campaign_day",
                    "team_name",
                    "governorate_name",
                    "district_name",
                    "local_area_name",
                    "target_org_unit_name",
                    "larval_habitat_type_label_ar",
                    "larval_other_habitat",
                    "larval_habitat_count",
                    "larval_stage_present",
                    "larval_mosquito_species_label_ar",
                    "larval_control_type_label_ar",
                    "larval_source_reduction_type_label_ar",
                    "larval_temphos_ml",
                    "larval_limitor_grams",
                    "larval_community_participants",
                    "larval_length_m",
                    "larval_width_m",
                    "larval_depth_m",
                    "larval_location_description",
                ],
                fixed_filters=[("event_role", "larval_habitat", "==")],
            ),
            "صفوف تفاصيل مكافحة اليرقات كما أرسلت؛ لا دورة ولا نسبة إكمال مصطنعة.",
        ),
        "E01": (
            "المصادر الداخلية المستكشفة والإيجابية حسب المديرية",
            event,
            "echarts_timeseries_bar",
            categorical_bar(
                event,
                "district_name",
                [
                    "total_indoor_habitats_explored",
                    "total_indoor_habitats_positive_any_mosquito",
                ],
                fixed_filters=[("event_role", "indoor_habitat", "==")],
                horizontal=True,
            ),
            "الأعداد المرسلة للمصادر المستكشفة والإيجابية لأي يرقات بعوض؛ ليست مؤشر المنازل WHO.",
        ),
        "E02": (
            "البعوض البالغ المجموع حسب النوع المرسل",
            event,
            "echarts_timeseries_bar",
            categorical_bar(
                event,
                "adult_mosquito_species_label_ar",
                ["total_adult_mosquitoes_collected"],
                fixed_filters=[("event_role", "adult_classification", "==")],
                horizontal=True,
            ),
            "عدد البعوض البالغ المجموع حسب نوع التصنيف المرسل؛ النموذج لا يسجل الجنس.",
        ),
        "E03": (
            "المصادر الخارجية المبلغ عنها حسب النوع",
            event,
            "echarts_timeseries_bar",
            categorical_bar(
                event,
                "outdoor_habitat_type_label_ar",
                ["total_outdoor_habitats_reported"],
                fixed_filters=[("event_role", "outdoor_habitat", "==")],
                horizontal=True,
            ),
            "مجموع عدد المصادر الخارجية المرسل حسب نوع المصدر.",
        ),
        "E04": (
            "تفاصيل الترصد الحشري الداخلي والخارجي",
            event,
            "table",
            raw_table(
                event,
                [
                    "operation_date",
                    "campaign_day",
                    "operation_lane",
                    "event_role",
                    "team_name",
                    "governorate_name",
                    "district_name",
                    "local_area_name",
                    "target_org_unit_name",
                    "location_name",
                    "building_number",
                    "building_type_label_ar",
                    "rooms_number",
                    "people_slept",
                    "indoor_habitat_type_label_ar",
                    "indoor_habitats_explored",
                    "indoor_habitats_positive_any_mosquito",
                    "adult_mosquito_species_label_ar",
                    "adult_mosquitoes_collected",
                    "adult_fed_mosquitoes",
                    "adult_gravid_mosquitoes",
                    "outdoor_habitat_type_label_ar",
                    "outdoor_habitat_count",
                    "outdoor_larval_stage_present",
                    "outdoor_l4_density_per_dip",
                    "outdoor_pupa_density_per_dip",
                    "outdoor_sample_sent_to_reference_lab",
                ],
                fixed_filters=[
                    (
                        "operation_lane",
                        ["indoor_entomology", "outdoor_entomology"],
                        "IN",
                    )
                ],
            ),
            "تفاصيل الترصد في صفوف الجذر والتكرارات؛ دور الحدث يوضح معنى كل صف.",
        ),
    }


ROOT_GRID_PARENTS = ["ROOT_ID", "GRID_ID"]
TABS_COMPONENT_ID = "TABS-dengue-management"


def chart_component(chart, row_id, column_id, parent_path, width, height):
    return {
        "children": [],
        "id": f"CHART-{chart.id}",
        "meta": {
            "chartId": chart.id,
            "height": height,
            "sliceName": chart.slice_name,
            "uuid": str(chart.uuid),
            "width": width,
        },
        "parents": [*parent_path, row_id, column_id],
        "type": "CHART",
    }


def row_component(row_id, child_ids, parent_path):
    return {
        "children": child_ids,
        "id": row_id,
        "meta": {"background": "BACKGROUND_TRANSPARENT"},
        "parents": parent_path,
        "type": "ROW",
    }


def column_component(column_id, row_id, chart_id, width, parent_path):
    return {
        "children": [chart_id],
        "id": column_id,
        "meta": {
            "background": "BACKGROUND_TRANSPARENT",
            "width": width,
        },
        "parents": [*parent_path, row_id],
        "type": "COLUMN",
    }


def tab_component(tab_id, text, child_ids):
    return {
        "children": child_ids,
        "id": tab_id,
        "meta": {
            "defaultText": "Tab title",
            "placeholder": "Tab title",
            "text": text,
        },
        "parents": ["ROOT_ID", "GRID_ID", TABS_COMPONENT_ID],
        "type": "TAB",
    }


SUMMARY_NOTE = """
<div dir="rtl" style="text-align: right;">
<p><strong>لوحة تشغيلية من المصدر الفعلي.</strong>
يبدأ يوم الحملة من تاريخ بدء النشاط الحالي وتشتق الدورات 1–3 كل ثلاثة أيام.
تظهر خطة المنازل فقط في الرش الداخلي، بينما تعرض بقية المسارات أرقاماً مرسلة
دون نسب إكمال أو حدود لونية مصطنعة. تبقى جداول التفاصيل فارغة حتى وصول بيانات
إنتاجية؛ الاستمارات التجريبية الست مستبعدة من المصدر.</p>
</div>
""".strip()


def dashboard_layout(charts):
    tab_ids = [f"TAB-dengue-{key}" for key, _title, _rows in TAB_SPECS]
    layout = {
        "DASHBOARD_VERSION_KEY": "v2",
        "HEADER_ID": {
            "children": [],
            "id": "HEADER_ID",
            "meta": {"text": DASHBOARD_TITLE},
            "type": "HEADER",
        },
        "ROOT_ID": {
            "children": ["GRID_ID"],
            "id": "ROOT_ID",
            "type": "ROOT",
        },
        "GRID_ID": {
            "children": [TABS_COMPONENT_ID],
            "id": "GRID_ID",
            "parents": ["ROOT_ID"],
            "type": "GRID",
        },
        TABS_COMPONENT_ID: {
            "children": tab_ids,
            "id": TABS_COMPONENT_ID,
            "meta": {},
            "parents": ROOT_GRID_PARENTS,
            "type": "TABS",
        },
    }

    row_number = 0
    for tab_key, tab_title, rows in TAB_SPECS:
        tab_id = f"TAB-dengue-{tab_key}"
        parent_path = [*ROOT_GRID_PARENTS, TABS_COMPONENT_ID, tab_id]
        tab_children = []
        if tab_key == "summary":
            row_number += 1
            row_id = f"ROW-dengue-{row_number:02d}"
            markdown_id = "MARKDOWN-dengue-source-note"
            layout[markdown_id] = {
                "children": [],
                "id": markdown_id,
                "meta": {
                    "code": SUMMARY_NOTE,
                    "height": 15,
                    "width": 12,
                },
                "parents": [*parent_path, row_id],
                "type": "MARKDOWN",
            }
            layout[row_id] = row_component(
                row_id,
                [markdown_id],
                parent_path,
            )
            tab_children.append(row_id)

        for codes, height in rows:
            row_number += 1
            row_id = f"ROW-dengue-{row_number:02d}"
            width = 12 // len(codes)
            column_ids = []
            for index, code in enumerate(codes, start=1):
                column_id = f"{row_id}-COLUMN-{index}"
                chart_id = f"CHART-{charts[code].id}"
                layout[chart_id] = chart_component(
                    charts[code],
                    row_id,
                    column_id,
                    parent_path,
                    width,
                    height,
                )
                layout[column_id] = column_component(
                    column_id,
                    row_id,
                    chart_id,
                    width,
                    parent_path,
                )
                column_ids.append(column_id)
            layout[row_id] = row_component(
                row_id,
                column_ids,
                parent_path,
            )
            tab_children.append(row_id)
        layout[tab_id] = tab_component(tab_id, tab_title, tab_children)
    return layout


def native_filter(
    filter_key,
    name,
    targets,
    charts,
    chart_codes,
    parents=None,
):
    selected = [charts[code] for code in chart_codes]
    return {
        "id": f"NATIVE_FILTER-dengue-{filter_key}",
        "type": "NATIVE_FILTER",
        "name": name,
        "filterType": "filter_select",
        "description": f"مرشح حملة الضنك: {name}.",
        "targets": [
            {
                "datasetId": dataset.id,
                "column": {"name": column_name},
            }
            for dataset, column_name in targets
        ],
        "scope": {"rootPath": ["ROOT_ID"], "excluded": []},
        "controlValues": {
            "enableEmptyFilter": False,
            "defaultToFirstItem": False,
            "creatable": False,
            "multiSelect": True,
            "searchAllOptions": True,
            "inverseSelection": False,
        },
        "defaultDataMask": {
            "extraFormData": {},
            "filterState": {},
            "ownState": {},
        },
        "cascadeParentIds": parents or [],
        "sortMetric": None,
        "chartsInScope": sorted(chart.id for chart in selected),
        "tabsInScope": sorted({TAB_ID_BY_CODE[code] for code in chart_codes}),
    }


def dashboard_metadata(charts, datasets):
    all_codes = set(charts)
    event_codes = {
        code for code, chart in charts.items()
        if chart.datasource_id == datasets["event"].id
    }
    fogging_codes = {"S03", "S04", "I01", "I02", "I03", "O01", "O02"}
    filters = [
        native_filter(
            "operation-date",
            "تاريخ التنفيذ",
            [(datasets["event"], "operation_date")],
            charts,
            event_codes,
        ),
        native_filter(
            "cycle",
            "دورة الرش",
            [
                (datasets["event"], "fogging_cycle"),
                (datasets["target_cycle"], "fogging_cycle"),
            ],
            charts,
            fogging_codes,
        ),
        native_filter(
            "lane",
            "مسار العمل",
            [(datasets["event"], "operation_lane")],
            charts,
            event_codes,
        ),
        native_filter(
            "team",
            "الفريق",
            [
                (datasets["event"], "team_name"),
                (datasets["target_cycle"], "team_name"),
            ],
            charts,
            all_codes,
        ),
        native_filter(
            "governorate",
            "المحافظة",
            [
                (datasets["event"], "governorate_name"),
                (datasets["target_cycle"], "governorate_name"),
            ],
            charts,
            all_codes,
        ),
        native_filter(
            "district",
            "المديرية",
            [
                (datasets["event"], "district_name"),
                (datasets["target_cycle"], "district_name"),
            ],
            charts,
            all_codes,
            ["NATIVE_FILTER-dengue-governorate"],
        ),
        native_filter(
            "local-area",
            "العزلة",
            [
                (datasets["event"], "local_area_name"),
                (datasets["target_cycle"], "local_area_name"),
            ],
            charts,
            all_codes,
            ["NATIVE_FILTER-dengue-district"],
        ),
        native_filter(
            "target",
            "الهدف",
            [
                (datasets["event"], "target_org_unit_name"),
                (datasets["target_cycle"], "target_org_unit_name"),
            ],
            charts,
            all_codes,
            ["NATIVE_FILTER-dengue-local-area"],
        ),
        native_filter(
            "event-role",
            "دور الحدث",
            [(datasets["event"], "event_role")],
            charts,
            event_codes,
        ),
    ]
    chart_ids = sorted(chart.id for chart in charts.values())
    return {
        "chart_configuration": {
            str(chart.id): {
                "id": chart.id,
                "crossFilters": {
                    "scope": "global",
                    "chartsInScope": [
                        other_id
                        for other_id in chart_ids
                        if other_id != chart.id
                    ],
                },
            }
            for chart in charts.values()
        },
        "color_scheme": "supersetColors",
        "cross_filters_enabled": True,
        "default_filters": "{}",
        "expanded_slices": {},
        "filter_bar_orientation": "HORIZONTAL",
        "global_chart_configuration": {
            "scope": {"rootPath": ["ROOT_ID"], "excluded": []},
            "chartsInScope": chart_ids,
        },
        "label_colors": {},
        "native_filter_configuration": filters,
        "refresh_frequency": 0,
        "shared_label_colors": {},
        "timed_refresh_immune_slices": [],
    }


DASHBOARD_CSS = """
.dashboard-component-chart-holder {
  border: 1px solid #d7e0e8;
  border-radius: 8px;
  box-shadow: 0 1px 3px rgba(22, 48, 62, 0.08);
}

.dashboard-component-tabs {
  direction: rtl;
}

.dashboard-markdown {
  background: #f3f8f8;
  border-right: 5px solid #087f8c;
  border-radius: 8px;
  padding: 4px 12px;
}
""".strip()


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
    expected = (DATABASE_ID, SCHEMA, expected_name, True)
    if observed != expected:
        raise SystemExit(
            f"Dataset {dataset_id} boundary changed: {observed!r} != {expected!r}"
        )
    return dataset


def require_dataset_fields(datasets):
    required = {
        "event": (
            {
                "adult_fed_mosquitoes",
                "adult_gravid_mosquitoes",
                "adult_mosquito_species_label_ar",
                "adult_mosquitoes_collected",
                "building_number",
                "building_type_label_ar",
                "campaign_day",
                "district_name",
                "event_role",
                "fogging_cycle",
                "governorate_name",
                "indoor_habitat_type_label_ar",
                "indoor_habitats_explored",
                "indoor_habitats_positive_any_mosquito",
                "larval_control_type_label_ar",
                "larval_habitat_count",
                "larval_habitat_type_label_ar",
                "local_area_name",
                "operation_date",
                "operation_lane",
                "outdoor_habitat_count",
                "outdoor_habitat_type_label_ar",
                "outdoor_reported_area_m2",
                "target_org_unit_name",
                "team_name",
            },
            {
                "indoor_buildings_inspected",
                "total_adult_mosquitoes_collected",
                "total_indoor_habitats_explored",
                "total_indoor_habitats_positive_any_mosquito",
                "total_larval_habitats_reported",
                "total_outdoor_habitats_reported",
                "total_outdoor_reported_area_m2",
            },
        ),
        "target_cycle": (
            {
                "district_name",
                "fogging_cycle",
                "governorate_name",
                "latitude",
                "local_area_name",
                "longitude",
                "observed_diesel_liters",
                "observed_fogger_units_used",
                "observed_houses_sprayed",
                "observed_petrol_liters",
                "planned_houses",
                "target_org_unit_name",
                "team_name",
            },
            {
                "active_campaign_teams",
                "current_campaign_day",
                "indoor_house_coverage",
                "observed_house_visits",
                "planned_house_visits",
                "reported_indoor_submissions",
                "unique_planned_houses",
            },
        ),
    }
    for key, (columns, metrics) in required.items():
        dataset = datasets[key]
        observed_columns = {
            column.column_name for column in dataset.columns
        }
        observed_metrics = {
            metric.metric_name for metric in dataset.metrics
        }
        missing_columns = sorted(columns - observed_columns)
        missing_metrics = sorted(metrics - observed_metrics)
        if missing_columns or missing_metrics:
            raise SystemExit(
                f"Dataset {dataset.id} metadata incomplete: "
                f"columns={missing_columns}|metrics={missing_metrics}"
            )


def create_chart(db, owners, code, spec):
    from superset.models.slice import Slice

    admin = next(owner for owner in owners if owner.username == "admin")
    display_title, dataset, viz_type, params, description = spec
    stored_title = f"{code} · {display_title}"
    chart = Slice(
        slice_name=stored_title,
        datasource_id=dataset.id,
        datasource_type="table",
        datasource_name=dataset.table_name,
        viz_type=viz_type,
        params="{}",
        query_context=None,
        description=f"{code}. {description}",
        created_by_fk=admin.id,
        changed_by_fk=admin.id,
    )
    chart.owners = owners
    db.session.add(chart)
    db.session.flush()
    params["slice_id"] = chart.id
    chart.params = json.dumps(params, sort_keys=True)
    chart.changed_on = datetime.utcnow()
    return chart


def main():
    app = create_app()
    with app.app_context():
        from superset import security_manager
        from superset.extensions import db
        from superset.models.dashboard import Dashboard
        from superset.models.slice import Slice

        existing_dashboards = (
            db.session.query(Dashboard)
            .filter(
                (Dashboard.slug == DASHBOARD_SLUG)
                | (Dashboard.dashboard_title == DASHBOARD_TITLE)
            )
            .order_by(Dashboard.id)
            .all()
        )
        if existing_dashboards:
            raise SystemExit(
                "Dengue dashboard already exists; refusing replay: "
                f"{[item.id for item in existing_dashboards]}"
            )

        admin = security_manager.find_user(username="admin")
        if admin is None:
            raise SystemExit("Required owner admin does not exist")
        owners = [admin]

        datasets = {
            key: load_dataset(db, dataset_id, dataset_name)
            for key, (dataset_id, dataset_name) in DATASETS.items()
        }
        require_dataset_fields(datasets)
        specs = chart_specs(datasets)

        titles = [
            f"{code} · {spec[0]}"
            for code, spec in specs.items()
        ]
        existing_titles = (
            db.session.query(Slice.id, Slice.slice_name)
            .filter(Slice.slice_name.in_(titles))
            .order_by(Slice.id)
            .all()
        )
        if existing_titles:
            raise SystemExit(
                "Dengue chart title already exists; refusing replay: "
                f"{existing_titles}"
            )

        charts = {
            code: create_chart(db, owners, code, specs[code])
            for code in sorted(specs)
        }
        dashboard = Dashboard(
            dashboard_title=DASHBOARD_TITLE,
            slug=DASHBOARD_SLUG,
            published=False,
            description=(
                "لوحة تشغيلية أولية لحملة مكافحة الضنك بالجوف، مبنية على "
                "صفوف المصدر الفعلية وخطة المنازل الداخلية فقط."
            ),
            css=DASHBOARD_CSS,
            created_by_fk=admin.id,
            changed_by_fk=admin.id,
        )
        dashboard.owners = owners
        db.session.add(dashboard)
        db.session.flush()
        dashboard.slices = [charts[code] for code in sorted(charts)]
        dashboard.position_json = json.dumps(
            dashboard_layout(charts),
            sort_keys=True,
        )
        dashboard.json_metadata = json.dumps(
            dashboard_metadata(charts, datasets),
            sort_keys=True,
        )
        dashboard.changed_on = datetime.utcnow()
        db.session.flush()

        created = [
            (
                code,
                chart.id,
                chart.viz_type,
                chart.datasource_id,
                chart.slice_name,
            )
            for code, chart in sorted(charts.items())
        ]
        dashboard_id = dashboard.id
        if not APPLY:
            db.session.rollback()
            print(
                f"dry_run_ok|dashboard={dashboard_id}|charts={len(created)}|"
                "published=false"
            )
            for code, chart_id, viz_type, dataset_id, title in created:
                print(
                    f"would_create|{code}|{chart_id}|{viz_type}|"
                    f"dataset={dataset_id}|{title}"
                )
            return

        db.session.commit()
        print(
            f"created|dashboard={dashboard.id}|slug={dashboard.slug}|"
            f"charts={len(charts)}|published={dashboard.published}"
        )
        for code, chart in sorted(charts.items()):
            print(
                f"created_chart|{code}|{chart.id}|{chart.viz_type}|"
                f"dataset={chart.datasource_id}|{chart.slice_name}"
            )


if __name__ == "__main__":
    main()
