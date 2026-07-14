import json
from datetime import datetime

from superset.app import create_app


DATABASE_ID = 1
DASHBOARD_TITLE = "HF Stock, Use & Reporting Coverage"
DASHBOARD_SLUG = "hf-stock-use-position-evidence"
OLD_DASHBOARD_TITLE = "HF Inventory — Positions & Monthly Change"
OLD_DASHBOARD_SLUG = "hf-inventory-positions-monthly-change"


DATASETS = {
    "latest": {
        "schema": "supply_work",
        "table_name": "supply_hf_inventory_latest_position_semantic",
        "main_dttm_col": "latest_supported_effective_date",
        "description": (
            "Accepted HF latest-position product with current governorate and "
            "district context, routine/campaign source, age, zero-position "
            "flag, status, trace keys, and source watermarks."
        ),
        "metrics": [
            (
                "hf_product_position_rows",
                "COUNT(*)",
                "Evidenced HF/product/comparison-unit position groups.",
            ),
            (
                "hfs_represented",
                "COUNT(DISTINCT hf_uid)",
                "Distinct HFs represented by at least one supported position.",
            ),
            (
                "hfs_with_routine_evidence",
                "COUNT(DISTINCT CASE WHEN latest_reported_routine_available_flag THEN hf_uid END)",
                "Distinct HFs with at least one accepted routine closing.",
            ),
            (
                "latest_campaign_opening_rows",
                "SUM(CASE WHEN latest_supported_method = 'campaign_opening' THEN 1 ELSE 0 END)",
                "HF/product positions whose latest supported source is the January campaign opening.",
            ),
            (
                "latest_zero_position_rows",
                "SUM(CASE WHEN latest_supported_zero_quantity_flag THEN 1 ELSE 0 END)",
                "HF/product positions whose latest supported quantity equals zero; not a policy-defined stockout.",
            ),
            (
                "latest_supported_quantity",
                "SUM(latest_supported_quantity)",
                "Latest supported quantity; aggregate only within one product, unit, and compatible position context.",
            ),
            (
                "latest_reported_routine_quantity",
                "SUM(latest_reported_routine_quantity)",
                "Latest routine quantity; aggregate only within one product, unit, and compatible reporting context.",
            ),
        ],
    },
    "monthly": {
        "schema": "supply_work",
        "table_name": "supply_hf_inventory_monthly_change_semantic",
        "main_dttm_col": "business_month",
        "description": (
            "Accepted HF monthly stock-change product with exact basis and "
            "closing dates, recorded exceptional top-ups, bounded apparent "
            "stock use, unexplained increases, evidence status, geography, "
            "trace keys, and source watermarks."
        ),
        "metrics": [
            (
                "monthly_comparison_rows",
                "COUNT(*)",
                "Evidenced HF/product/month stock comparisons.",
            ),
            (
                "hfs_with_routine_stocktake",
                "COUNT(DISTINCT hf_uid)",
                "Distinct HFs contributing a routine closing in the selected month.",
            ),
            (
                "hfs_contributing_to_apparent_use",
                "COUNT(DISTINCT CASE WHEN quantity_available_flag THEN hf_uid END)",
                "Distinct HFs whose selected rows support bounded apparent stock use.",
            ),
            (
                "comparable_change_rows",
                "SUM(CASE WHEN quantity_available_flag THEN 1 ELSE 0 END)",
                "HF/product/month rows with a supported prior basis.",
            ),
            (
                "prior_position_gap_rows",
                "SUM(CASE WHEN NOT quantity_available_flag THEN 1 ELSE 0 END)",
                "HF/product/month rows whose prior position is unavailable or separated by a month gap.",
            ),
            (
                "unexplained_increase_rows",
                "SUM(CASE WHEN unexplained_stock_increase_quantity > 0 THEN 1 ELSE 0 END)",
                "Comparable rows whose closing exceeds basis plus recorded eligible top-ups.",
            ),
            (
                "reported_zero_closing_rows",
                "SUM(CASE WHEN reported_closing_zero_quantity_flag THEN 1 ELSE 0 END)",
                "Routine closing rows reporting quantity zero; not a policy-defined stockout.",
            ),
            (
                "bounded_apparent_stock_use_quantity",
                "SUM(bounded_apparent_consumption_quantity)",
                "Basis plus recorded eligible top-ups minus closing where nonnegative; not source-reported patient consumption.",
            ),
            (
                "unexplained_stock_increase_quantity",
                "SUM(unexplained_stock_increase_quantity)",
                "Magnitude by which closing exceeds basis plus recorded eligible top-ups.",
            ),
            (
                "recorded_routine_topup_quantity",
                "SUM(recorded_routine_topup_quantity)",
                "Recorded eligible exceptional routine top-ups within the comparison window.",
            ),
            (
                "basis_position_quantity",
                "SUM(basis_position_quantity)",
                "Prior supported quantity; aggregate only at compatible product/unit/date context.",
            ),
            (
                "reported_closing_quantity",
                "SUM(reported_closing_quantity)",
                "Reported routine closing quantity at compatible product/unit/month context.",
            ),
        ],
    },
    "coverage": {
        "schema": "supply_work",
        "table_name": "supply_hf_reporting_coverage_semantic",
        "main_dttm_col": "business_month",
        "description": (
            "Accepted routine reporting denominator over the declared 1,512-HF "
            "roster, completed months, exact universal mRDT/ACT items, and the "
            "primaquine family. Selective-product and due/late claims are excluded."
        ),
        "metrics": [
            (
                "expected_reporting_rows",
                "COUNT(*)",
                "Expected HF/month/reporting-item obligations in the selected scope.",
            ),
            (
                "expected_hfs",
                "COUNT(DISTINCT hf_uid)",
                "Distinct HFs expected to report in the selected month.",
            ),
            (
                "hfs_with_submission",
                "COUNT(DISTINCT CASE WHEN submission_received_flag THEN hf_uid END)",
                "Distinct expected HFs with a stocktake submission as of the data refresh.",
            ),
            (
                "hfs_with_usable_reporting_item",
                "COUNT(DISTINCT CASE WHEN usable_reporting_item_flag THEN hf_uid END)",
                "Distinct expected HFs with a usable report or reporting item.",
            ),
            (
                "usable_reporting_rows",
                "SUM(CASE WHEN usable_reporting_item_flag THEN 1 ELSE 0 END)",
                "Expected obligations with usable evidence.",
            ),
            (
                "reporting_coverage_percent",
                "100.0 * SUM(CASE WHEN usable_reporting_item_flag THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0)",
                "Usable expected obligations as a percentage of selected expected obligations.",
            ),
            (
                "submission_coverage_percent",
                "100.0 * SUM(CASE WHEN submission_received_flag THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0)",
                "Expected obligations whose HF submitted as a percentage of selected expected obligations.",
            ),
            (
                "reporting_followup_rows",
                "SUM(CASE WHEN NOT usable_reporting_item_flag THEN 1 ELSE 0 END)",
                "Expected obligations with no usable report/item as of the data refresh.",
            ),
        ],
    },
}


COLUMN_DESCRIPTIONS = {
    "hf_uid": "Stable health-facility org-unit UID.",
    "target_hf_code": "Health-facility code.",
    "target_hf_name": "Health-facility name.",
    "district_org_unit_name": "Current-reference district for management filtering.",
    "governorate_org_unit_name": "Current-reference governorate for management filtering.",
    "current_org_hierarchy_status": "Current org-reference mapping status; not historical topology.",
    "product_key": "Accepted stock product key.",
    "comparison_unit": "Accepted unit in which quantities for this product are compared.",
    "business_month": "Routine user-selected business month represented by its first day.",
    "latest_supported_source_label": "Plain-language source of the latest supported position.",
    "latest_supported_effective_date": "Effective date of the latest supported position.",
    "latest_supported_quantity": "Latest supported stock quantity in the accepted comparison unit.",
    "latest_supported_age_band": "Descriptive age from the build month; not a timeliness policy.",
    "latest_supported_zero_quantity_flag": "True when the latest supported quantity equals zero.",
    "latest_supported_evidence_status": "Evidence status of the latest supported position.",
    "latest_reported_routine_business_month": "Business month of the latest accepted routine closing.",
    "comparison_basis_label": "Plain-language source and continuity of the prior position.",
    "monthly_comparison_result": "Direct result class: bounded change, prior-position gap, or closing above supported availability.",
    "basis_effective_date": "Effective date of the prior supported position.",
    "closing_effective_date": "Month-end effective date of the routine closing.",
    "basis_position_quantity": "Supported prior position quantity.",
    "recorded_routine_topup_quantity": "Eligible recorded exceptional routine top-ups in the exact period.",
    "reported_closing_quantity": "Accepted routine month-end closing quantity.",
    "bounded_apparent_consumption_quantity": "Nonnegative basis plus eligible recorded top-ups minus closing; an apparent stock-use signal.",
    "unexplained_stock_increase_quantity": "Magnitude where closing exceeds basis plus recorded eligible top-ups.",
    "evidence_status": "Accepted comparison evidence status.",
    "source_standing_key": "Deterministic source/reference standing consumed by the build.",
    "lower_layer_build_timestamp": "Lower-layer projection build timestamp.",
    "semantic_build_timestamp": "Semantic-product build timestamp.",
    "coverage_grain": "HF-month, exact universal HF-product, or universal product-family reporting grain.",
    "reporting_item_key": "Accepted monthly report, exact product, or product-family obligation key.",
    "reporting_item_label": "Plain reporting item shown to management.",
    "reporting_item_label_ar": "Arabic reporting-item label.",
    "applicability_status": "Accepted bounded reason why the reporting item enters the denominator.",
    "expected_reporting_item_flag": "True for every denominator row.",
    "submission_received_flag": "A stocktake submission arrived for the HF/month as of the data refresh.",
    "reporting_item_received_flag": "The expected report or recognized product line appeared.",
    "usable_reporting_item_flag": "Accepted rules produced a usable report or item.",
    "reporting_state_label": "Plain reporting result without a due, late, or finality claim.",
    "reporting_state_label_ar": "Arabic plain reporting result.",
    "management_reporting_state": "Three-state management result: usable, received-needs-review, or no submission as of refresh.",
    "management_reporting_state_label": "Plain three-state management reporting result.",
    "management_reporting_state_label_ar": "Arabic three-state management reporting result.",
    "data_as_of_timestamp": "Routine adapter timestamp bounding the reporting-coverage result.",
}


COLUMN_LABELS = {
    "hf_uid": "HF UID",
    "target_hf_code": "HF Code",
    "target_hf_name": "Health Facility",
    "district_org_unit_name": "District",
    "governorate_org_unit_name": "Governorate",
    "current_org_hierarchy_status": "Geography Reference Status",
    "product_key": "Product",
    "comparison_unit": "Unit",
    "business_month": "Business Month",
    "latest_supported_source_label": "Latest Position Source",
    "latest_supported_effective_date": "Latest Position Date",
    "latest_supported_quantity": "Latest Position Quantity",
    "latest_supported_age_band": "Latest Position Age",
    "latest_supported_zero_quantity_flag": "Latest Quantity Is Zero",
    "latest_supported_evidence_status": "Latest Position Evidence",
    "latest_reported_routine_business_month": "Latest Routine Month",
    "comparison_basis_label": "Comparison Basis",
    "monthly_comparison_result": "Monthly Comparison Result",
    "basis_effective_date": "Prior Position Date",
    "closing_effective_date": "Month-end Closing Date",
    "basis_position_quantity": "Prior Position",
    "recorded_routine_topup_quantity": "Recorded Routine Top-up",
    "reported_closing_quantity": "Month-end Stock",
    "bounded_apparent_consumption_quantity": "Apparent Stock Use",
    "unexplained_stock_increase_quantity": "Unexplained Increase",
    "evidence_status": "Evidence Status",
    "source_standing_key": "Source Standing Key",
    "lower_layer_build_timestamp": "Lower-layer Build Time",
    "semantic_build_timestamp": "Semantic Build Time",
    "coverage_grain": "Coverage Grain",
    "reporting_item_key": "Reporting Item",
    "reporting_item_label": "Reporting Item",
    "reporting_item_label_ar": "التقرير / الصنف",
    "applicability_status": "Applicability Scope",
    "expected_reporting_item_flag": "Expected",
    "submission_received_flag": "HF Submitted",
    "reporting_item_received_flag": "Item Reported",
    "usable_reporting_item_flag": "Usable",
    "reporting_state_label": "Reporting Result",
    "reporting_state_label_ar": "نتيجة التقرير",
    "management_reporting_state": "Management Reporting Result",
    "management_reporting_state_label": "Management Reporting Result",
    "management_reporting_state_label_ar": "حالة التقرير للإدارة",
    "data_as_of_timestamp": "Data Included Through",
}


METRIC_LABELS = {
    "hf_product_position_rows": "HF/Product Positions",
    "hfs_represented": "HFs Represented",
    "hfs_with_routine_evidence": "HFs With Routine Evidence",
    "latest_campaign_opening_rows": "Positions Still From Campaign Opening",
    "latest_zero_position_rows": "Latest Positions Reporting Zero",
    "latest_supported_quantity": "Latest Position Quantity",
    "latest_reported_routine_quantity": "Latest Routine Quantity",
    "monthly_comparison_rows": "HF/Product/Month Comparisons",
    "hfs_with_routine_stocktake": "HFs With Routine Stocktake",
    "hfs_contributing_to_apparent_use": "HFs Contributing To Apparent Use",
    "comparable_change_rows": "Comparable Stock Changes",
    "prior_position_gap_rows": "Prior Position Missing / Gap",
    "unexplained_increase_rows": "Closing Above Supported Availability",
    "reported_zero_closing_rows": "Month-end Rows Reporting Zero",
    "bounded_apparent_stock_use_quantity": "Apparent Stock Use",
    "unexplained_stock_increase_quantity": "Unexplained Increase",
    "recorded_routine_topup_quantity": "Recorded Routine Top-up",
    "basis_position_quantity": "Prior Position",
    "reported_closing_quantity": "Month-end Stock",
    "expected_reporting_rows": "Expected Reporting Items",
    "expected_hfs": "Expected HFs",
    "hfs_with_submission": "HFs Reporting",
    "hfs_with_usable_reporting_item": "HFs With Usable Report",
    "usable_reporting_rows": "Usable Reporting Items",
    "reporting_coverage_percent": "Usable Reporting Coverage (%)",
    "submission_coverage_percent": "Submission Coverage (%)",
    "reporting_followup_rows": "Items Requiring Follow-up",
}


TEMPORAL_COLUMNS = {
    "business_month",
    "latest_evidence_effective_date",
    "latest_evidence_business_month",
    "latest_supported_effective_date",
    "latest_supported_business_month",
    "latest_reported_routine_effective_date",
    "latest_reported_routine_business_month",
    "basis_effective_date",
    "basis_business_month",
    "closing_effective_date",
    "closing_business_month",
    "routine_max_submission_created_date",
    "routine_max_submission_last_modified_date",
    "amdd_max_submission_created_date",
    "amdd_max_submission_last_modified_date",
    "org_unit_reference_last_modified_date",
    "lower_layer_build_timestamp",
    "semantic_build_timestamp",
    "data_as_of_timestamp",
}


OLD_DRAFT_CHART_TITLES = {
    "HF Inventory - HFs With Supported Positions",
    "HF Inventory - HF Product Positions",
    "HF Inventory - Groups With Routine Report",
    "HF Inventory - Latest Campaign Opening Positions",
    "HF Inventory - Latest Position Method and Status",
    "HF Inventory - Evidence Standing",
    "HF Inventory - Latest Position HF Product Detail",
    "HF Inventory - Calculable Monthly Intervals",
    "HF Inventory - Calculable Share of Evidenced Intervals",
    "HF Inventory - Gap or Unavailable Intervals",
    "HF Inventory - Unexplained Increase Intervals",
    "HF Inventory - Monthly Interval Evidence Trend",
    "HF Inventory - Monthly Change Product Summary",
    "HF Inventory - Monthly Change HF Product Detail",
    "HF Stock - HFs Represented",
    "HF Stock - HFs With Routine Evidence",
    "HF Stock - HFs Contributing To Apparent Use",
    "HF Stock - Monthly Evidence Result",
}


def humanize(name):
    return name.replace("_", " ").title()


def metric(name, expression, description, table_id):
    from superset.connectors.sqla.models import SqlMetric

    return SqlMetric(
        metric_name=name,
        verbose_name=METRIC_LABELS.get(name, humanize(name)),
        table_id=table_id,
        expression=expression,
        description=description,
        d3format="",
    )


def temporal_filter(column_name, comparator="No filter"):
    return {
        "clause": "WHERE",
        "comparator": comparator,
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "isExtra": False,
        "isNew": False,
        "operator": "TEMPORAL_RANGE",
        "sqlExpression": None,
        "subject": column_name,
    }


def sql_filter(expression):
    return {
        "clause": "WHERE",
        "comparator": None,
        "datasourceWarning": False,
        "expressionType": "SQL",
        "isExtra": False,
        "isNew": False,
        "operator": None,
        "sqlExpression": expression,
        "subject": None,
    }


def simple_metric(column_name, label, aggregate="SUM"):
    return {
        "aggregate": aggregate,
        "column": {"column_name": column_name},
        "datasourceWarning": False,
        "expressionType": "SIMPLE",
        "hasCustomLabel": True,
        "label": label,
        "optionName": f"metric_{column_name}_{aggregate}".lower(),
        "sqlExpression": None,
    }


def base_params(dataset, viz_type, fixed_filters=None):
    comparator = (
        "2026-01-01 :"
        if dataset.table_name
        in {
            "supply_hf_inventory_monthly_change_semantic",
            "supply_hf_reporting_coverage_semantic",
        }
        else "No filter"
    )
    filters = [temporal_filter(dataset.main_dttm_col, comparator)]
    filters.extend(sql_filter(item) for item in (fixed_filters or []))
    return {
        "datasource": f"{dataset.id}__table",
        "viz_type": viz_type,
        "adhoc_filters": filters,
    }


def big_number_params(
    dataset,
    metric_name,
    fixed_filters=None,
    time_range=None,
    number_format="SMART_NUMBER",
):
    params = base_params(dataset, "big_number_total", fixed_filters=fixed_filters)
    if time_range is not None:
        params["adhoc_filters"][0] = temporal_filter(
            dataset.main_dttm_col, time_range
        )
    params.update(
        {
            "metric": metric_name,
            "header_font_size": 0.34,
            "subheader_font_size": 0.12,
            "y_axis_format": number_format,
        }
    )
    return params


def time_series_params(
    dataset,
    metric_name,
    groupby=None,
    kind="line",
    fixed_filters=None,
    y_axis_format="SMART_NUMBER",
):
    viz_type = (
        "echarts_timeseries_line"
        if kind == "line"
        else "echarts_timeseries_bar"
    )
    params = base_params(dataset, viz_type, fixed_filters=fixed_filters)
    params.update(
        {
            "emit_filter": True,
            "granularity_sqla": dataset.main_dttm_col,
            "groupby": groupby or [],
            "metrics": [metric_name],
            "row_limit": 10000,
            "show_legend": True,
            "stack": "Stack" if kind == "bar" and groupby else None,
            "time_grain_sqla": "P1M",
            "x_axis": dataset.main_dttm_col,
            "y_axis_format": y_axis_format,
        }
    )
    return params


def categorical_bar_params(
    dataset,
    x_axis,
    metric_name,
    groupby=None,
    fixed_filters=None,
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
            "metrics": [metric_name],
            "orientation": "horizontal",
            "row_limit": 10000,
            "show_legend": True,
            "stack": "Stack" if groupby else None,
            "x_axis": x_axis,
            "y_axis_format": "SMART_NUMBER",
        }
    )
    return params


def table_params(
    dataset,
    groupby,
    metrics,
    row_limit=500,
    fixed_filters=None,
    time_range=None,
):
    params = base_params(dataset, "table", fixed_filters=fixed_filters)
    if time_range is not None:
        params["adhoc_filters"][0] = temporal_filter(
            dataset.main_dttm_col, time_range
        )
    params.update(
        {
            "all_columns": groupby,
            "allow_rearrange_columns": True,
            "groupby": groupby,
            "include_search": True,
            "metrics": metrics,
            "order_desc": True,
            "query_mode": "aggregate",
            "row_limit": row_limit,
            "server_pagination": False,
            "show_cell_bars": True,
            "show_totals": False,
            "table_timestamp_format": "smart_date",
            "timeseries_limit_metric": metrics[0],
        }
    )
    return params


def chart_component(chart_id, row_id, column_id, width, height, slices):
    chart = slices[chart_id]
    return {
        "children": [],
        "id": f"CHART-{chart_id}",
        "meta": {
            "chartId": chart_id,
            "height": height,
            "sliceName": chart.slice_name,
            "uuid": str(chart.uuid),
            "width": width,
        },
        "parents": ["ROOT_ID", "GRID_ID", row_id, column_id],
        "type": "CHART",
    }


def column_component(column_id, row_id, child_id, width):
    return {
        "children": [child_id],
        "id": column_id,
        "meta": {"background": "BACKGROUND_TRANSPARENT", "width": width},
        "parents": ["ROOT_ID", "GRID_ID", row_id],
        "type": "COLUMN",
    }


def row_component(row_id, child_ids):
    return {
        "children": child_ids,
        "id": row_id,
        "meta": {"background": "BACKGROUND_TRANSPARENT"},
        "parents": ["ROOT_ID", "GRID_ID"],
        "type": "ROW",
    }


def header_component(header_id, text):
    return {
        "children": [],
        "id": header_id,
        "meta": {
            "background": "BACKGROUND_TRANSPARENT",
            "headerSize": "MEDIUM_HEADER",
            "text": text,
        },
        "parents": ["ROOT_ID", "GRID_ID"],
        "type": "HEADER",
    }


def add_chart_row(layout, row_id, row_specs, slices):
    column_ids = []
    for index, spec in enumerate(row_specs, start=1):
        chart_id = spec["chart_id"]
        column_id = f"{row_id}-COLUMN-{index}"
        chart_key = f"CHART-{chart_id}"
        layout[chart_key] = chart_component(
            chart_id,
            row_id,
            column_id,
            spec["width"],
            spec["height"],
            slices,
        )
        layout[column_id] = column_component(
            column_id, row_id, chart_key, spec["width"]
        )
        column_ids.append(column_id)
    layout[row_id] = row_component(row_id, column_ids)


INTRO_MARKDOWN = """
<div dir="rtl" style="text-align: right;">
<h2>ماذا تجيب عنه هذه اللوحة؟</h2>
<p><strong>كم مرفقاً كان متوقعاً منه التقرير، وكم مرفقاً أرسل تقريراً صالحاً؟</strong>
تبدأ البطاقات بهذه الإجابة لآخر شهر مكتمل في البيانات.</p>
<p><strong>ما كمية المخزون التي خرجت ظاهرياً من أرصدة المرافق؟</strong>
تعرض الرسوم الاستهلاك الظاهري لكل صنف بوحدته، ومعه اتجاه تغطية التقارير للأصناف
العامة. اضغط على الشهر أو الصنف أو المحافظة للوصول إلى المرافق التي صنعت النتيجة.</p>
</div>
""".strip()


ARABIC_GLOSSARY_MARKDOWN = """
<div dir="rtl" style="text-align: right;">
<p><strong>تغطية التقارير:</strong> نسبة التقارير أو الأصناف المتوقعة التي وصل
عنها رصيد صالح للاحتساب حتى تاريخ تحديث البيانات. لا تعني الالتزام بالموعد.</p>
<p><strong>الاستهلاك الظاهري:</strong> الرصيد السابق + الإمداد الروتيني الإضافي
المسجل − رصيد نهاية الشهر. هو تغير في المخزون، وليس صرفاً مؤكداً للمرضى.</p>
<p><strong>يحتاج متابعة:</strong> لم يصل التقرير، أو لم يذكر الصنف، أو وصل سجل
لا يمكن استخدامه قبل المراجعة. تظهر التفاصيل في قائمة متابعة واحدة أسفل اللوحة.</p>
</div>
""".strip()


def dashboard_layout(chart_ids, slices):
    children = [
        "ROW-intro",
        "ROW-arabic-glossary",
        "ROW-kpis",
        "HEADER-use",
        "ROW-use-1",
        "ROW-use-2",
        "HEADER-coverage",
        "ROW-coverage",
        "HEADER-position",
        "ROW-position-kpis",
        "ROW-position",
        "HEADER-followup",
        "ROW-coverage-detail",
        "HEADER-drill",
        "ROW-monthly-detail",
        "ROW-latest-detail",
    ]
    layout = {
        "DASHBOARD_VERSION_KEY": "v2",
        "HEADER_ID": {
            "children": [],
            "id": "HEADER_ID",
            "meta": {"text": DASHBOARD_TITLE},
            "type": "HEADER",
        },
        "ROOT_ID": {"children": ["GRID_ID"], "id": "ROOT_ID", "type": "ROOT"},
        "GRID_ID": {
            "children": children,
            "id": "GRID_ID",
            "parents": ["ROOT_ID"],
            "type": "GRID",
        },
        "MARKDOWN-intro": {
            "children": [],
            "id": "MARKDOWN-intro",
            "meta": {"code": INTRO_MARKDOWN, "height": 18, "width": 12},
            "parents": ["ROOT_ID", "GRID_ID", "ROW-intro"],
            "type": "MARKDOWN",
        },
        "ROW-intro": row_component("ROW-intro", ["MARKDOWN-intro"]),
        "MARKDOWN-arabic-glossary": {
            "children": [],
            "id": "MARKDOWN-arabic-glossary",
            "meta": {
                "code": ARABIC_GLOSSARY_MARKDOWN,
                "height": 18,
                "width": 12,
            },
            "parents": ["ROOT_ID", "GRID_ID", "ROW-arabic-glossary"],
            "type": "MARKDOWN",
        },
        "ROW-arabic-glossary": row_component(
            "ROW-arabic-glossary", ["MARKDOWN-arabic-glossary"]
        ),
    }
    add_chart_row(
        layout,
        "ROW-kpis",
        [
            {"chart_id": chart_ids["expected_hfs"], "width": 3, "height": 22},
            {"chart_id": chart_ids["reporting_hfs"], "width": 3, "height": 22},
            {"chart_id": chart_ids["usable_reporting_hfs"], "width": 3, "height": 22},
            {"chart_id": chart_ids["reporting_coverage"], "width": 3, "height": 22},
        ],
        slices,
    )
    layout["HEADER-use"] = header_component(
        "HEADER-use", "Apparent stock use by comparable product unit"
    )
    add_chart_row(
        layout,
        "ROW-use-1",
        [
            {"chart_id": chart_ids["rdt_use"], "width": 6, "height": 46},
            {"chart_id": chart_ids["act_use"], "width": 6, "height": 46},
        ],
        slices,
    )
    add_chart_row(
        layout,
        "ROW-use-2",
        [
            {"chart_id": chart_ids["pmq_use"], "width": 6, "height": 46},
            {"chart_id": chart_ids["artesunate_use"], "width": 6, "height": 46},
        ],
        slices,
    )
    layout["HEADER-coverage"] = header_component(
        "HEADER-coverage", "Reporting coverage beside the stock-use signal"
    )
    add_chart_row(
        layout,
        "ROW-coverage",
        [
            {"chart_id": chart_ids["monthly_reporting_status"], "width": 5, "height": 44},
            {"chart_id": chart_ids["product_reporting_coverage"], "width": 7, "height": 44},
        ],
        slices,
    )
    layout["HEADER-position"] = header_component(
        "HEADER-position", "Latest supported HF stock positions"
    )
    add_chart_row(
        layout,
        "ROW-position-kpis",
        [
            {"chart_id": chart_ids["campaign_positions"], "width": 6, "height": 22},
            {"chart_id": chart_ids["zero_positions"], "width": 6, "height": 22},
        ],
        slices,
    )
    add_chart_row(
        layout,
        "ROW-position",
        [
            {"chart_id": chart_ids["position_source"], "width": 7, "height": 48},
            {"chart_id": chart_ids["zero_by_governorate"], "width": 5, "height": 48},
        ],
        slices,
    )
    layout["HEADER-followup"] = header_component(
        "HEADER-followup", "Reporting follow-up for the latest completed month"
    )
    add_chart_row(
        layout,
        "ROW-coverage-detail",
        [{"chart_id": chart_ids["coverage_detail"], "width": 12, "height": 62}],
        slices,
    )
    layout["HEADER-drill"] = header_component(
        "HEADER-drill", "Stock details only when a result needs explanation"
    )
    add_chart_row(
        layout,
        "ROW-monthly-detail",
        [{"chart_id": chart_ids["monthly_detail"], "width": 12, "height": 70}],
        slices,
    )
    add_chart_row(
        layout,
        "ROW-latest-detail",
        [{"chart_id": chart_ids["latest_detail"], "width": 12, "height": 62}],
        slices,
    )
    return layout


def native_filter(filter_id, name, targets, chart_ids):
    return {
        "id": filter_id,
        "type": "NATIVE_FILTER",
        "name": name,
        "filterType": "filter_select",
        "description": f"Cross-filter by {name.lower()}.",
        "targets": [
            {"datasetId": dataset_id, "column": {"name": column_name}}
            for dataset_id, column_name in targets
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
        "defaultDataMask": {"extraFormData": {}, "filterState": {}, "ownState": {}},
        "cascadeParentIds": [],
        "sortMetric": None,
        "chartsInScope": chart_ids,
        "tabsInScope": [],
    }


def dashboard_metadata(chart_ids, datasets):
    all_ids = list(chart_ids.values())
    latest_keys = {
        "campaign_positions",
        "zero_positions",
        "position_source",
        "zero_by_governorate",
        "latest_detail",
    }
    coverage_keys = {
        "expected_hfs",
        "reporting_hfs",
        "usable_reporting_hfs",
        "reporting_coverage",
        "monthly_reporting_status",
        "product_reporting_coverage",
        "coverage_detail",
    }
    latest_ids = [chart_ids[key] for key in latest_keys]
    coverage_ids = [chart_ids[key] for key in coverage_keys]
    monthly_ids = [
        chart_id
        for key, chart_id in chart_ids.items()
        if key not in latest_keys | coverage_keys
    ]
    return {
        "filter_scopes": {},
        "expanded_slices": {},
        "refresh_frequency": 0,
        "timed_refresh_immune_slices": [],
        "color_scheme": "supersetColors",
        "label_colors": {},
        "shared_label_colors": {},
        "color_scheme_domain": [],
        "cross_filters_enabled": True,
        "native_filter_configuration": [
            native_filter(
                "NATIVE_FILTER-governorate",
                "Governorate",
                [
                    (datasets["latest"].id, "governorate_org_unit_name"),
                    (datasets["monthly"].id, "governorate_org_unit_name"),
                    (datasets["coverage"].id, "governorate_org_unit_name"),
                ],
                all_ids,
            ),
            native_filter(
                "NATIVE_FILTER-district",
                "District",
                [
                    (datasets["latest"].id, "district_org_unit_name"),
                    (datasets["monthly"].id, "district_org_unit_name"),
                    (datasets["coverage"].id, "district_org_unit_name"),
                ],
                all_ids,
            ),
            native_filter(
                "NATIVE_FILTER-product",
                "Product",
                [
                    (datasets["latest"].id, "product_key"),
                    (datasets["monthly"].id, "product_key"),
                ],
                latest_ids + monthly_ids,
            ),
            native_filter(
                "NATIVE_FILTER-hf",
                "Health Facility",
                [
                    (datasets["latest"].id, "target_hf_name"),
                    (datasets["monthly"].id, "target_hf_name"),
                    (datasets["coverage"].id, "target_hf_name"),
                ],
                all_ids,
            ),
            native_filter(
                "NATIVE_FILTER-month",
                "Business Month",
                [
                    (datasets["monthly"].id, "business_month"),
                    (datasets["coverage"].id, "business_month"),
                ],
                monthly_ids + coverage_ids,
            ),
            native_filter(
                "NATIVE_FILTER-reporting-item",
                "Reporting Item",
                [(datasets["coverage"].id, "reporting_item_label")],
                coverage_ids,
            ),
            native_filter(
                "NATIVE_FILTER-source",
                "Latest Position Source",
                [(datasets["latest"].id, "latest_supported_source_label")],
                latest_ids,
            ),
            native_filter(
                "NATIVE_FILTER-result",
                "Monthly Comparison Result",
                [(datasets["monthly"].id, "monthly_comparison_result")],
                monthly_ids,
            ),
            native_filter(
                "NATIVE_FILTER-reporting-result",
                "Reporting Result",
                [(datasets["coverage"].id, "reporting_state_label")],
                coverage_ids,
            ),
        ],
        "global_chart_configuration": {
            "scope": {"rootPath": ["ROOT_ID"], "excluded": []},
            "chartsInScope": all_ids,
        },
        "chart_configuration": {
            str(chart_id): {
                "id": chart_id,
                "crossFilters": {
                    "scope": "global",
                    "chartsInScope": [
                        other_id for other_id in all_ids if other_id != chart_id
                    ],
                },
            }
            for chart_id in all_ids
        },
    }


SUPPLY_CSS = """
.dashboard-component-chart-holder {
  border: 1px solid #d8dee8;
  border-radius: 8px;
  box-shadow: 0 1px 3px rgba(18, 31, 53, 0.08);
}

.dashboard-component-header {
  color: #172b4d;
  font-weight: 700;
  margin-top: 14px;
}

.dashboard-markdown {
  background: #f4f8fc;
  border-left: 5px solid #1f77b4;
  border-radius: 6px;
  padding: 12px 18px;
}
""".strip()


def get_admin_id():
    from superset import security_manager

    admin = security_manager.find_user(username="admin")
    return admin.id if admin else None


def upsert_dataset(db, spec, admin_id):
    from superset.connectors.sqla.models import SqlaTable

    dataset = (
        db.session.query(SqlaTable)
        .filter(
            SqlaTable.database_id == DATABASE_ID,
            SqlaTable.schema == spec["schema"],
            SqlaTable.table_name == spec["table_name"],
        )
        .order_by(SqlaTable.id)
        .first()
    )
    if dataset is None:
        dataset = SqlaTable(
            database_id=DATABASE_ID,
            schema=spec["schema"],
            table_name=spec["table_name"],
            created_by_fk=admin_id,
            changed_by_fk=admin_id,
        )
        db.session.add(dataset)
        db.session.flush()
    dataset.description = spec["description"]
    dataset.main_dttm_col = spec["main_dttm_col"]
    dataset.is_sqllab_view = False
    dataset.changed_by_fk = admin_id
    dataset.changed_on = datetime.utcnow()
    dataset.fetch_metadata()

    for column in dataset.columns:
        column.is_dttm = column.column_name in TEMPORAL_COLUMNS
        label = COLUMN_LABELS.get(column.column_name, humanize(column.column_name))
        column.description = COLUMN_DESCRIPTIONS.get(
            column.column_name,
            f"{label} carried by the accepted HF inventory semantic contract.",
        )
        if hasattr(column, "verbose_name"):
            column.verbose_name = label

    desired_names = {item[0] for item in spec["metrics"]}
    existing = {item.metric_name: item for item in dataset.metrics}
    for name, existing_metric in existing.items():
        if name not in desired_names:
            db.session.delete(existing_metric)
    for name, expression, description in spec["metrics"]:
        saved_metric = existing.get(name)
        if saved_metric is None:
            saved_metric = metric(name, expression, description, dataset.id)
            db.session.add(saved_metric)
        saved_metric.expression = expression
        if hasattr(saved_metric, "verbose_name"):
            saved_metric.verbose_name = METRIC_LABELS.get(name, humanize(name))
        saved_metric.description = description
        saved_metric.metric_type = "EXPRESSION"
        saved_metric.d3format = ""
    db.session.flush()
    return dataset


def upsert_chart(db, title, dataset, viz_type, params, admin_id, description):
    from superset.models.slice import Slice

    chart = (
        db.session.query(Slice)
        .filter(Slice.slice_name == title)
        .order_by(Slice.id)
        .first()
    )
    if chart is None:
        chart = Slice(
            slice_name=title,
            viz_type=viz_type,
            datasource_id=dataset.id,
            datasource_type="table",
            datasource_name=dataset.table_name,
            created_by_fk=admin_id,
            changed_by_fk=admin_id,
        )
        db.session.add(chart)
        db.session.flush()
    chart.slice_name = title
    chart.viz_type = viz_type
    chart.datasource_id = dataset.id
    chart.datasource_type = "table"
    chart.datasource_name = dataset.table_name
    chart.params = json.dumps(params, sort_keys=True)
    chart.query_context = None
    chart.description = description
    chart.changed_by_fk = admin_id
    chart.changed_on = datetime.utcnow()
    return chart


def upsert_dashboard(db, chart_ids, slices, datasets, admin_id):
    from superset.models.dashboard import Dashboard

    dashboard = (
        db.session.query(Dashboard)
        .filter(Dashboard.slug.in_([DASHBOARD_SLUG, OLD_DASHBOARD_SLUG]))
        .order_by(Dashboard.id)
        .first()
    )
    if dashboard is None:
        dashboard = (
            db.session.query(Dashboard)
            .filter(
                Dashboard.dashboard_title.in_(
                    [DASHBOARD_TITLE, OLD_DASHBOARD_TITLE]
                )
            )
            .order_by(Dashboard.id)
            .first()
        )
    if dashboard is None:
        dashboard = Dashboard(
            dashboard_title=DASHBOARD_TITLE,
            slug=DASHBOARD_SLUG,
            published=False,
            created_by_fk=admin_id,
            changed_by_fk=admin_id,
        )
        db.session.add(dashboard)
        db.session.flush()
    dashboard.dashboard_title = DASHBOARD_TITLE
    dashboard.slug = DASHBOARD_SLUG
    dashboard.published = False
    dashboard.description = (
        "Unpublished management review draft showing expected-versus-reported "
        "HF coverage, universal-product reporting coverage, product-specific "
        "apparent stock use, latest supported stock positions, and direct HF "
        "follow-up. Built only from accepted HF inventory semantic products."
    )
    dashboard.css = SUPPLY_CSS
    dashboard.position_json = json.dumps(dashboard_layout(chart_ids, slices))
    dashboard.json_metadata = json.dumps(dashboard_metadata(chart_ids, datasets))
    dashboard.slices = [slices[chart_id] for chart_id in chart_ids.values()]
    dashboard.changed_by_fk = admin_id
    dashboard.changed_on = datetime.utcnow()
    db.session.flush()
    return dashboard


def delete_rejected_draft_charts(db, active_ids):
    from superset.models.slice import Slice

    old_charts = db.session.query(Slice).filter(
        Slice.slice_name.in_(OLD_DRAFT_CHART_TITLES)
    )
    for chart in old_charts:
        if chart.id not in active_ids:
            db.session.delete(chart)


app = create_app()

with app.app_context():
    from superset import db

    admin_id = get_admin_id()
    datasets = {
        key: upsert_dataset(db, spec, admin_id) for key, spec in DATASETS.items()
    }
    latest = datasets["latest"]
    monthly = datasets["monthly"]
    coverage = datasets["coverage"]

    chart_specs = {
        "expected_hfs": (
            "HF Stock - Expected HFs | المرافق المتوقعة",
            coverage,
            "big_number_total",
            big_number_params(
                coverage,
                "expected_hfs",
                fixed_filters=["coverage_grain = 'hf_month'"],
                time_range="Last month",
            ),
            "Expected HFs in the accepted roster for the latest completed month.",
        ),
        "reporting_hfs": (
            "HF Stock - HFs Reporting | المرافق التي أرسلت",
            coverage,
            "big_number_total",
            big_number_params(
                coverage,
                "hfs_with_submission",
                fixed_filters=["coverage_grain = 'hf_month'"],
                time_range="Last month",
            ),
            "Expected HFs with a submission as of the displayed data refresh.",
        ),
        "usable_reporting_hfs": (
            "HF Stock - Usable HF Reports | تقارير صالحة",
            coverage,
            "big_number_total",
            big_number_params(
                coverage,
                "hfs_with_usable_reporting_item",
                fixed_filters=["coverage_grain = 'hf_month'"],
                time_range="Last month",
            ),
            "Expected HFs with a usable monthly stocktake for the latest completed month.",
        ),
        "reporting_coverage": (
            "HF Stock - Usable Reporting Coverage % | نسبة التغطية",
            coverage,
            "big_number_total",
            big_number_params(
                coverage,
                "reporting_coverage_percent",
                fixed_filters=["coverage_grain = 'hf_month'"],
                time_range="Last month",
                number_format=",.1f",
            ),
            "Usable monthly HF reports as a percentage of 1,512 expected HFs.",
        ),
        "campaign_positions": (
            "HF Stock - Positions Still From Campaign Opening",
            latest,
            "big_number_total",
            big_number_params(latest, "latest_campaign_opening_rows"),
            "HF/product positions whose latest supported source remains the January campaign opening.",
        ),
        "zero_positions": (
            "HF Stock - Latest Positions Reporting Zero",
            latest,
            "big_number_total",
            big_number_params(latest, "latest_zero_position_rows"),
            "Latest supported HF/product quantities equal to zero; not a policy-defined stockout.",
        ),
        "rdt_use": (
            "HF Stock - RDT Apparent Use (Cassettes)",
            monthly,
            "echarts_timeseries_line",
            time_series_params(
                monthly,
                "bounded_apparent_stock_use_quantity",
                groupby=["product_key"],
                fixed_filters=["comparison_unit = 'cassette'"],
            ),
            "Monthly bounded apparent stock use for mRDT and dRDT cassettes, ready for later comparison with surveillance test volume.",
        ),
        "act_use": (
            "HF Stock - ACT Apparent Use (Treatment Courses)",
            monthly,
            "echarts_timeseries_line",
            time_series_params(
                monthly,
                "bounded_apparent_stock_use_quantity",
                groupby=["product_key"],
                fixed_filters=["comparison_unit = 'treatment_course'"],
            ),
            "Monthly bounded apparent stock use for ACT treatment courses, ready for later comparison with positive cases under regimen mapping.",
        ),
        "pmq_use": (
            "HF Stock - Primaquine Apparent Use (Tablets)",
            monthly,
            "echarts_timeseries_line",
            time_series_params(
                monthly,
                "bounded_apparent_stock_use_quantity",
                groupby=["product_key"],
                fixed_filters=["comparison_unit = 'tablet'"],
            ),
            "Monthly bounded apparent stock use for primaquine tablets, separated by product strength and ready for later positive-case/regimen comparison.",
        ),
        "artesunate_use": (
            "HF Stock - Artesunate Injection Apparent Use (Ampoules)",
            monthly,
            "echarts_timeseries_line",
            time_series_params(
                monthly,
                "bounded_apparent_stock_use_quantity",
                groupby=["product_key"],
                fixed_filters=["comparison_unit = 'ampoule'"],
            ),
            "Monthly bounded apparent stock use for artesunate injection ampoules.",
        ),
        "monthly_reporting_status": (
            "HF Stock - Monthly Reporting Status | حالة التقارير",
            coverage,
            "echarts_timeseries_bar",
            time_series_params(
                coverage,
                "expected_reporting_rows",
                groupby=["management_reporting_state_label_ar"],
                kind="bar",
                fixed_filters=["coverage_grain = 'hf_month'"],
            ),
            "All 1,512 expected HFs by plain reporting result for each completed month.",
        ),
        "product_reporting_coverage": (
            "HF Stock - Universal Product Reporting Coverage % | تغطية الأصناف",
            coverage,
            "echarts_timeseries_line",
            time_series_params(
                coverage,
                "reporting_coverage_percent",
                groupby=["reporting_item_label_ar"],
                fixed_filters=["coverage_grain <> 'hf_month'"],
                y_axis_format=",.1f",
            ),
            "Usable reporting coverage for universal mRDT/ACT products and the primaquine family; selective-product denominators are excluded.",
        ),
        "position_source": (
            "HF Stock - Latest Position Source By Product",
            latest,
            "echarts_timeseries_bar",
            categorical_bar_params(
                latest,
                "product_key",
                "hf_product_position_rows",
                groupby=["latest_supported_source_label"],
            ),
            "Current supported HF/product position count by product and routine-versus-campaign source.",
        ),
        "zero_by_governorate": (
            "HF Stock - Latest Zero Positions By Governorate",
            latest,
            "echarts_timeseries_bar",
            categorical_bar_params(
                latest,
                "governorate_org_unit_name",
                "latest_zero_position_rows",
                fixed_filters=["latest_supported_zero_quantity_flag"],
            ),
            "Latest supported zero-quantity HF/product positions by current-reference governorate.",
        ),
        "coverage_detail": (
            "HF Stock - Reporting Follow-up HF Detail | قائمة المتابعة",
            coverage,
            "table",
            table_params(
                coverage,
                [
                    "business_month",
                    "data_as_of_timestamp",
                    "governorate_org_unit_name",
                    "district_org_unit_name",
                    "target_hf_name",
                    "target_hf_code",
                    "reporting_item_label_ar",
                    "reporting_state_label_ar",
                    "submission_count",
                    "source_product_line_count",
                    "reporting_coverage_key",
                ],
                ["expected_reporting_rows"],
                row_limit=1000,
                fixed_filters=["NOT usable_reporting_item_flag"],
                time_range="Last month",
            ),
            "Latest completed-month HFs and universal reporting items requiring follow-up, with the data refresh timestamp and semantic trace key.",
        ),
        "monthly_detail": (
            "HF Stock - Apparent Use HF Detail",
            monthly,
            "table",
            table_params(
                monthly,
                [
                    "business_month",
                    "governorate_org_unit_name",
                    "district_org_unit_name",
                    "target_hf_name",
                    "target_hf_code",
                    "product_key",
                    "comparison_unit",
                    "comparison_basis_label",
                    "basis_effective_date",
                    "closing_effective_date",
                    "monthly_comparison_result",
                    "evidence_status",
                    "semantic_monthly_change_key",
                ],
                [
                    "monthly_comparison_rows",
                    simple_metric("basis_position_quantity", "Prior position"),
                    simple_metric(
                        "recorded_routine_topup_quantity",
                        "Recorded routine top-up",
                    ),
                    simple_metric("reported_closing_quantity", "Month-end stock"),
                    simple_metric(
                        "bounded_apparent_consumption_quantity",
                        "Apparent stock use",
                    ),
                    simple_metric(
                        "unexplained_stock_increase_quantity",
                        "Unexplained increase",
                    ),
                ],
                row_limit=500,
            ),
            "HF/product/month evidence behind apparent stock use and review states, with exact basis/closing dates and semantic trace key.",
        ),
        "latest_detail": (
            "HF Stock - Latest Position HF Detail",
            latest,
            "table",
            table_params(
                latest,
                [
                    "governorate_org_unit_name",
                    "district_org_unit_name",
                    "target_hf_name",
                    "target_hf_code",
                    "product_key",
                    "comparison_unit",
                    "latest_supported_source_label",
                    "latest_supported_effective_date",
                    "latest_supported_age_band",
                    "latest_supported_zero_quantity_flag",
                    "latest_supported_evidence_status",
                    "latest_reported_routine_business_month",
                    "latest_supported_position_key",
                ],
                [
                    "hf_product_position_rows",
                    simple_metric(
                        "latest_supported_quantity", "Latest position quantity"
                    ),
                    simple_metric(
                        "latest_reported_routine_quantity",
                        "Latest routine quantity",
                    ),
                ],
                row_limit=500,
            ),
            "Latest HF/product position source, date, age, zero flag, quantity, evidence status, and lower position key.",
        ),
    }

    slices = {}
    chart_ids = {}
    for key, (title, dataset, viz_type, params, description) in chart_specs.items():
        chart = upsert_chart(
            db, title, dataset, viz_type, params, admin_id, description
        )
        slices[chart.id] = chart
        chart_ids[key] = chart.id

    dashboard = upsert_dashboard(db, chart_ids, slices, datasets, admin_id)
    delete_rejected_draft_charts(db, set(chart_ids.values()))
    db.session.commit()

    print("SUPPLY_HF_STOCK_MANAGEMENT_DASHBOARD_DRAFT")
    print(f"dashboard_id={dashboard.id}")
    print(f"dashboard_slug={dashboard.slug}")
    print(f"dashboard_url=/superset/dashboard/{dashboard.id}/")
    print(f"published={dashboard.published}")
    for key, dataset in datasets.items():
        print(f"dataset_{key}_id={dataset.id}|table={dataset.table_name}")
    for key, chart_id in chart_ids.items():
        print(f"chart_{key}_id={chart_id}")
