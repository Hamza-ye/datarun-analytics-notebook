import json
from datetime import datetime

from superset.app import create_app


DATABASE_ID = 1
DASHBOARD_TITLE = "Malaria Service and HF Stock Alignment"
DASHBOARD_SLUG = "malaria-service-hf-stock-alignment"
DATASET_SCHEMA = "supply_work"
DATASET_TABLE = "supply_hf_malaria_service_alignment_semantic"


CHART_TITLE_ALIASES = {
    "mRDT per reported RDT examination | Latest ready month": (
        "mRDT لكل فحص مسجل | أحدث شهر جاهز",
        "mRDT لكل فحص مسجل | أحدث شهر مكتمل",
    ),
    "ACT courses per confirmed case | Latest ready month": (
        "دورات ACT لكل حالة مؤكدة | أحدث شهر جاهز",
        "دورات ACT لكل حالة مؤكدة | أحدث شهر مكتمل",
    ),
    "Primaquine tablets per confirmed case | Latest ready month": (
        "أقراص بريماكوين لكل حالة مؤكدة | أحدث شهر جاهز",
        "أقراص بريماكوين لكل حالة مؤكدة | أحدث شهر مكتمل",
    ),
    "HFs in latest comparison": (
        "المرافق التي دخلت أحدث مقارنة",
        "المرافق الداخلة في أحدث مقارنة",
    ),
    "mRDT per reported RDT examination": ("mRDT لكل فحص مسجل",),
    "ACT courses per confirmed case": ("دورات ACT لكل حالة مؤكدة",),
    "Primaquine tablets per confirmed case": (
        "أقراص بريماكوين لكل حالة مؤكدة",
    ),
    "Service and stock alignment | +1 together, 0 no stable pattern, -1 opposite": (
        "ترابط الخدمة مع استهلاك المخزون | +1 معاً، 0 بلا نمط، -1 عكسياً",
        "هل تتحرك الخدمة واستخدام المخزون معاً؟ | 1 قوي، 0 لا نمط ثابت",
    ),
    "ACT20 courses per confirmed case under 5": (
        "ACT20 لكل حالة مؤكدة دون الخامسة",
    ),
    "Primaquine 7.5 mg tablets per confirmed case under 5": (
        "بريماكوين 7.5 ملغ لكل حالة مؤكدة دون الخامسة",
    ),
    "Artesunate ampoules per malaria inpatient admission": (
        "أمبولات أرتيسونات لكل حالة تنويم ملاريا",
    ),
    "Governorates | Select a row to filter districts": (
        "المحافظات | اختر محافظة للانتقال إلى المديريات",
    ),
    "Districts | Select a row to filter HFs": (
        "المديريات | اختر مديرية للانتقال إلى المرافق",
    ),
    "Health facilities | Result and exact comparison dates": (
        "المرافق الصحية | النتيجة وتاريخا المقارنة",
        "المرافق الصحية | النتيجة والفترة التي صنعتها",
    ),
    "Excluded from indicator | Select a reason to see its effect": (
        "ما لم يدخل المؤشر | اضغط على السبب لرؤية أثره",
        "ملخص حالات المقارنة | اضغط على الحالة لرؤية أثرها",
    ),
    "Effect if available data were included | Diagnostic only": (
        "أثر السجلات المختارة إذا احتُسب المتاح | للتشخيص فقط",
        "أثر البيانات المختارة إذا حسبت كما هي | عرض تشخيصي فقط",
    ),
    "Excluded row details | When needed": (
        "تفاصيل السجلات التي لم تدخل المؤشر | عند الحاجة",
        "المقارنات التي تحتاج متابعة | عند الحاجة",
    ),
}


METRICS = [
    (
        "alignment_intervals",
        "COUNT(*)",
        "HF stock intervals in the selected comparison scope.",
        "Comparison intervals",
    ),
    (
        "aligned_hfs",
        "COUNT(DISTINCT CASE WHEN correlation_eligible_flag THEN hf_uid END)",
        "Distinct HFs with exact identity, calculable stock use, and complete surveillance-week coverage.",
        "HFs in comparison",
    ),
    (
        "scope_hfs",
        "COUNT(DISTINCT hf_uid)",
        "Distinct HFs represented by the selected rows, whether or not the rows enter the strict comparison.",
        "HFs in selected rows",
    ),
    (
        "stock_units_per_service_unit",
        "SUM(CASE WHEN correlation_eligible_flag THEN stock_apparent_use_quantity END) / NULLIF(SUM(CASE WHEN correlation_eligible_flag THEN interval_allocated_activity_estimate END), 0)",
        "Ratio of summed apparent stock use to summed interval-aligned service activity over the same HFs and days; not a dosing or adequacy standard.",
        "Stock units per service unit",
    ),
    (
        "log_service_stock_alignment",
        "CORR(LN(1 + CASE WHEN correlation_eligible_flag THEN stock_apparent_use_30_day_equivalent END)::double precision, LN(1 + CASE WHEN correlation_eligible_flag THEN interval_activity_30_day_equivalent_estimate END)::double precision)",
        "Pearson correlation after log1p transformation of 30-day-equivalent stock use and service activity. This reduces interval-length and extreme-value distortion.",
        "Service-stock alignment",
    ),
    (
        "aligned_stock_apparent_use",
        "SUM(CASE WHEN correlation_eligible_flag THEN stock_apparent_use_quantity END)",
        "Apparent stock use over eligible exact intervals.",
        "Apparent stock use",
    ),
    (
        "aligned_service_activity",
        "SUM(CASE WHEN correlation_eligible_flag THEN interval_allocated_activity_estimate END)",
        "Surveillance activity allocated to the exact stock interval by overlap days.",
        "Service activity for same interval",
    ),
    (
        "comparison_followup_rows",
        "SUM(CASE WHEN NOT correlation_eligible_flag THEN 1 ELSE 0 END)",
        "Rows that remain visible but are not eligible for the service-stock comparison.",
        "Rows excluded from indicator",
    ),
    (
        "diagnostic_pair_intervals",
        "SUM(CASE WHEN diagnostic_pair_available_flag THEN 1 ELSE 0 END)",
        "Excluded rows with both apparent stock use and any overlapping service activity, including partial coverage; for impact review only.",
        "Rows with measurable effect",
    ),
    (
        "diagnostic_stock_units_per_service_unit",
        "SUM(CASE WHEN diagnostic_pair_available_flag THEN stock_apparent_use_quantity END) / NULLIF(SUM(CASE WHEN diagnostic_pair_available_flag THEN interval_allocated_activity_estimate END), 0)",
        "Counterfactual ratio over every available stock/service pair, including excluded rows. It must not replace the strict comparable ratio.",
        "Ratio if available data were included",
    ),
]


COLUMN_LABELS = {
    "business_month": "Closing month",
    "target_hf_code": "HF code",
    "target_hf_name": "Health facility",
    "governorate_org_unit_name": "Governorate",
    "district_org_unit_name": "District",
    "comparison_family": "Comparison",
    "comparison_label": "Comparison question",
    "interval_type_label_en": "Interval type",
    "stock_interval_start_exclusive": "After previous balance date",
    "stock_interval_end_inclusive": "Through closing date",
    "stock_interval_day_count": "Interval days",
    "stock_quantity_unit": "Stock unit",
    "stock_apparent_use_quantity": "Apparent stock use",
    "stock_apparent_use_30_day_equivalent": "30-day apparent stock use",
    "surveillance_metric_unit": "Service unit",
    "interval_allocated_activity_estimate": "Estimated service activity for same days",
    "interval_activity_30_day_equivalent_estimate": "30-day service activity estimate",
    "stock_to_interval_activity_ratio": "Stock units per service unit",
    "correlation_eligible_flag": "Included in comparison",
    "diagnostic_pair_available_flag": "Effect can be measured",
    "diagnostic_stock_to_available_activity_ratio": "Ratio if available data were included",
    "alignment_status_label_en": "Inclusion or exclusion reason",
    "stock_family_status_label_en": "Apparent-use calculation status",
    "expected_surveillance_week_count": "Expected surveillance weeks",
    "observed_surveillance_week_count": "Available surveillance weeks",
    "hf_identity_match_status": "HF code match",
    "alignment_key": "Comparison key",
    "source_standing_key": "Stock source standing key",
    "surveillance_max_week_start_date": "Latest surveillance week in build",
    "alignment_build_timestamp": "Alignment build time",
}


TEMPORAL_COLUMNS = {
    "business_month",
    "stock_interval_start_exclusive",
    "stock_interval_end_inclusive",
    "first_surveillance_week_start",
    "last_surveillance_week_start",
    "routine_max_submission_created_date",
    "routine_max_submission_last_modified_date",
    "amdd_max_submission_created_date",
    "amdd_max_submission_last_modified_date",
    "org_unit_reference_last_modified_date",
    "lower_layer_build_timestamp",
    "stock_semantic_build_timestamp",
    "surveillance_max_week_start_date",
    "surveillance_max_build_timestamp",
    "alignment_build_timestamp",
}


PRIMARY_FAMILIES = (
    "'mrdt_to_rdt_examinations',"
    "'total_act_courses_to_confirmed_cases',"
    "'total_primaquine_tablets_to_confirmed_cases'"
)
BASE_ELIGIBLE_FILTERS = [
    "correlation_eligible_flag",
    "interval_type = 'consecutive_routine_closing'",
]
LATEST_FILTERS = BASE_ELIGIBLE_FILTERS + ["latest_primary_aligned_month_flag"]


def humanize(name):
    return name.replace("_", " ").title()


def temporal_filter(column_name):
    return {
        "clause": "WHERE",
        "comparator": "No filter",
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


def base_params(dataset, viz_type, fixed_filters=None):
    filters = [temporal_filter(dataset.main_dttm_col)]
    filters.extend(sql_filter(item) for item in (fixed_filters or []))
    return {
        "datasource": f"{dataset.id}__table",
        "viz_type": viz_type,
        "adhoc_filters": filters,
    }


def big_number_params(dataset, metric_name, fixed_filters):
    params = base_params(dataset, "big_number_total", fixed_filters)
    params.update(
        {
            "metric": metric_name,
            "header_font_size": 0.32,
            "subheader_font_size": 0.11,
            "y_axis_format": ",.2f" if "units_per" in metric_name else "SMART_NUMBER",
        }
    )
    return params


def time_series_params(
    dataset,
    metric_name,
    fixed_filters,
    groupby=None,
    y_axis_format=",.2f",
    y_axis_bounds=None,
):
    params = base_params(dataset, "echarts_timeseries_line", fixed_filters)
    params.update(
        {
            "emit_filter": True,
            "granularity_sqla": dataset.main_dttm_col,
            "groupby": groupby or [],
            "metrics": [metric_name],
            "row_limit": 10000,
            "show_legend": bool(groupby),
            "time_grain_sqla": "P1M",
            "x_axis": dataset.main_dttm_col,
            "y_axis_format": y_axis_format,
        }
    )
    if y_axis_bounds is not None:
        params["y_axis_bounds"] = y_axis_bounds
    return params


def table_params(dataset, columns, fixed_filters, row_limit=500):
    params = base_params(dataset, "table", fixed_filters)
    params.update(
        {
            "all_columns": columns,
            "allow_rearrange_columns": True,
            "include_search": True,
            "order_desc": True,
            "query_mode": "raw",
            "row_limit": row_limit,
            "server_pagination": False,
            "table_timestamp_format": "smart_date",
        }
    )
    return params


def aggregate_table_params(
    dataset,
    groupby,
    metrics,
    fixed_filters,
    row_limit=200,
    sort_metric="aligned_hfs",
):
    params = base_params(dataset, "table", fixed_filters)
    params.update(
        {
            "allow_rearrange_columns": True,
            "emit_filter": True,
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
            "timeseries_limit_metric": sort_metric,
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
<div>
<h2>Does apparent HF stock use move with reported malaria services?</h2>
<p>The dashboard automatically opens on the latest ready month and compares
<strong>the same HFs over the same days</strong>: RDT examinations with mRDT,
and confirmed cases with ACT and primaquine. Cards show apparent stock use per
reported service unit.</p>
<p>The main view uses intervals between consecutive routine closings so the
trend remains monthly and clear. Campaign-opening intervals remain in the data
but do not mix with that trend. These are comparison signals, not dosage or
stock-adequacy standards.</p>
</div>
""".strip()


EXCEPTION_MARKDOWN = """
<div>
<p><strong>Rows excluded from the indicator:</strong> this section is separate
from the main picture. Select an exclusion reason to see the affected HFs and
whether the available data have a measurable effect. A blank ratio means one
side of the comparison is genuinely unavailable.</p>
</div>
""".strip()


def dashboard_layout(chart_ids, slices):
    children = [
        "ROW-intro",
        "ROW-kpis",
        "HEADER-primary-trends",
        "ROW-primary-trends",
        "ROW-correlation",
        "HEADER-secondary",
        "ROW-secondary",
        "HEADER-hierarchy",
        "ROW-governorate",
        "ROW-district",
        "ROW-hf",
        "ROW-exception-note",
        "ROW-issue-summary",
        "ROW-issue-impact",
        "ROW-exceptions",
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
        "MARKDOWN-exception": {
            "children": [],
            "id": "MARKDOWN-exception",
            "meta": {"code": EXCEPTION_MARKDOWN, "height": 12, "width": 12},
            "parents": ["ROOT_ID", "GRID_ID", "ROW-exception-note"],
            "type": "MARKDOWN",
        },
        "ROW-exception-note": row_component(
            "ROW-exception-note", ["MARKDOWN-exception"]
        ),
    }
    add_chart_row(
        layout,
        "ROW-kpis",
        [
            {"chart_id": chart_ids["mrdt_latest"], "width": 3, "height": 22},
            {"chart_id": chart_ids["act_latest"], "width": 3, "height": 22},
            {"chart_id": chart_ids["pmq_latest"], "width": 3, "height": 22},
            {"chart_id": chart_ids["aligned_hfs"], "width": 3, "height": 22},
        ],
        slices,
    )
    layout["HEADER-primary-trends"] = header_component(
        "HEADER-primary-trends",
        "Monthly trend: apparent stock use per reported service unit",
    )
    add_chart_row(
        layout,
        "ROW-primary-trends",
        [
            {"chart_id": chart_ids["mrdt_trend"], "width": 4, "height": 42},
            {"chart_id": chart_ids["act_trend"], "width": 4, "height": 42},
            {"chart_id": chart_ids["pmq_trend"], "width": 4, "height": 42},
        ],
        slices,
    )
    add_chart_row(
        layout,
        "ROW-correlation",
        [{"chart_id": chart_ids["alignment_trend"], "width": 12, "height": 44}],
        slices,
    )
    layout["HEADER-secondary"] = header_component(
        "HEADER-secondary", "Supporting views: children and severe cases"
    )
    add_chart_row(
        layout,
        "ROW-secondary",
        [
            {"chart_id": chart_ids["act20_trend"], "width": 4, "height": 40},
            {"chart_id": chart_ids["pmq75_trend"], "width": 4, "height": 40},
            {"chart_id": chart_ids["artinj_trend"], "width": 4, "height": 40},
        ],
        slices,
    )
    layout["HEADER-hierarchy"] = header_component(
        "HEADER-hierarchy",
        "From national view to governorate, district, and health facility",
    )
    add_chart_row(
        layout,
        "ROW-governorate",
        [{"chart_id": chart_ids["governorate_table"], "width": 12, "height": 52}],
        slices,
    )
    add_chart_row(
        layout,
        "ROW-district",
        [{"chart_id": chart_ids["district_table"], "width": 12, "height": 52}],
        slices,
    )
    add_chart_row(
        layout,
        "ROW-hf",
        [{"chart_id": chart_ids["hf_table"], "width": 12, "height": 60}],
        slices,
    )
    add_chart_row(
        layout,
        "ROW-issue-summary",
        [{"chart_id": chart_ids["issue_summary"], "width": 12, "height": 42}],
        slices,
    )
    add_chart_row(
        layout,
        "ROW-issue-impact",
        [{"chart_id": chart_ids["issue_impact_trend"], "width": 12, "height": 42}],
        slices,
    )
    add_chart_row(
        layout,
        "ROW-exceptions",
        [{"chart_id": chart_ids["exception_detail"], "width": 12, "height": 52}],
        slices,
    )
    return layout


def native_filter(filter_id, name, column_name, chart_ids):
    return {
        "id": filter_id,
        "type": "NATIVE_FILTER",
        "name": name,
        "filterType": "filter_select",
        "description": f"Filter by {name}.",
        "targets": [{"datasetId": DATASET_ID, "column": {"name": column_name}}],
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


def dashboard_metadata(chart_ids):
    all_ids = list(chart_ids.values())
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
                "governorate_org_unit_name",
                all_ids,
            ),
            native_filter(
                "NATIVE_FILTER-district",
                "District",
                "district_org_unit_name",
                all_ids,
            ),
            native_filter(
                "NATIVE_FILTER-hf", "Health facility", "target_hf_name", all_ids
            ),
            native_filter(
                "NATIVE_FILTER-month", "Closing month", "business_month", all_ids
            ),
            native_filter(
                "NATIVE_FILTER-comparison",
                "Comparison question",
                "comparison_label",
                all_ids,
            ),
            native_filter(
                "NATIVE_FILTER-alignment-status",
                "Inclusion or exclusion reason",
                "alignment_status_label_en",
                all_ids,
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


DASHBOARD_CSS = """
.dashboard-component-chart-holder {
  border: 1px solid #dbe3ec;
  border-radius: 10px;
  box-shadow: 0 1px 4px rgba(18, 31, 53, 0.08);
}
.dashboard-component-header {
  color: #15324b;
  font-weight: 700;
  margin-top: 16px;
}
.dashboard-markdown {
  background: #f4f9fc;
  border-right: 5px solid #168aad;
  border-radius: 8px;
  padding: 12px 18px;
}
""".strip()


def get_admin_id():
    from superset import security_manager

    admin = security_manager.find_user(username="admin")
    return admin.id if admin else None


def upsert_dataset(db, admin_id):
    from superset.connectors.sqla.models import SqlaTable, SqlMetric

    dataset = (
        db.session.query(SqlaTable)
        .filter(
            SqlaTable.database_id == DATABASE_ID,
            SqlaTable.schema == DATASET_SCHEMA,
            SqlaTable.table_name == DATASET_TABLE,
        )
        .order_by(SqlaTable.id)
        .first()
    )
    if dataset is None:
        dataset = SqlaTable(
            database_id=DATABASE_ID,
            schema=DATASET_SCHEMA,
            table_name=DATASET_TABLE,
            created_by_fk=admin_id,
            changed_by_fk=admin_id,
        )
        db.session.add(dataset)
        db.session.flush()
    dataset.description = (
        "Periodic HF stock-interval and malaria-service alignment. Exact canonical "
        "HF code only; exact stock dates; overlap-day allocation of weekly service "
        "facts; no routine or surveillance fact is changed."
    )
    dataset.main_dttm_col = "business_month"
    dataset.is_sqllab_view = False
    dataset.changed_by_fk = admin_id
    dataset.changed_on = datetime.utcnow()
    dataset.fetch_metadata()

    for column in dataset.columns:
        column.is_dttm = column.column_name in TEMPORAL_COLUMNS
        label = COLUMN_LABELS.get(column.column_name, humanize(column.column_name))
        column.description = (
            f"{label}. Carried or derived by the accepted periodic HF malaria "
            "service-alignment projection."
        )
        if hasattr(column, "verbose_name"):
            column.verbose_name = label

    desired = {item[0] for item in METRICS}
    existing = {item.metric_name: item for item in dataset.metrics}
    for name, saved in existing.items():
        if name not in desired:
            db.session.delete(saved)
    for name, expression, description, label in METRICS:
        saved = existing.get(name)
        if saved is None:
            saved = SqlMetric(metric_name=name, table_id=dataset.id)
            db.session.add(saved)
        saved.expression = expression
        saved.description = description
        saved.metric_type = "EXPRESSION"
        saved.d3format = ""
        if hasattr(saved, "verbose_name"):
            saved.verbose_name = label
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
    if chart is None and title in CHART_TITLE_ALIASES:
        chart = (
            db.session.query(Slice)
            .filter(Slice.slice_name.in_(CHART_TITLE_ALIASES[title]))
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


def upsert_dashboard(db, chart_ids, slices, admin_id):
    from superset.models.dashboard import Dashboard

    dashboard = (
        db.session.query(Dashboard)
        .filter(Dashboard.slug == DASHBOARD_SLUG)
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
        "Unpublished management draft answering whether apparent HF stock use "
        "moves with malaria testing and treatment activity over the same HFs "
        "and exact dates. Exceptions are kept below the management story."
    )
    dashboard.css = DASHBOARD_CSS
    dashboard.position_json = json.dumps(dashboard_layout(chart_ids, slices))
    dashboard.json_metadata = json.dumps(dashboard_metadata(chart_ids))
    dashboard.slices = [slices[chart_id] for chart_id in chart_ids.values()]
    dashboard.changed_by_fk = admin_id
    dashboard.changed_on = datetime.utcnow()
    db.session.flush()
    return dashboard


app = create_app()

with app.app_context():
    from superset import db

    admin_id = get_admin_id()
    dataset = upsert_dataset(db, admin_id)
    DATASET_ID = dataset.id

    primary_filter = f"comparison_family IN ({PRIMARY_FAMILIES})"

    def family_filters(family, latest=False):
        return (LATEST_FILTERS if latest else BASE_ELIGIBLE_FILTERS) + [
            f"comparison_family = '{family}'"
        ]

    chart_specs = {
        "mrdt_latest": (
            "mRDT per reported RDT examination | Latest ready month",
            "big_number_total",
            big_number_params(
                dataset,
                "stock_units_per_service_unit",
                family_filters("mrdt_to_rdt_examinations", latest=True),
            ),
            "Latest automatically ready month: apparent mRDT use per reported RDT examination over consecutive routine intervals.",
        ),
        "act_latest": (
            "ACT courses per confirmed case | Latest ready month",
            "big_number_total",
            big_number_params(
                dataset,
                "stock_units_per_service_unit",
                family_filters(
                    "total_act_courses_to_confirmed_cases", latest=True
                ),
            ),
            "Latest automatically ready month: total apparent ACT-course use per reported confirmed case.",
        ),
        "pmq_latest": (
            "Primaquine tablets per confirmed case | Latest ready month",
            "big_number_total",
            big_number_params(
                dataset,
                "stock_units_per_service_unit",
                family_filters(
                    "total_primaquine_tablets_to_confirmed_cases", latest=True
                ),
            ),
            "Latest automatically ready month: reported-strength primaquine apparent use per confirmed case.",
        ),
        "aligned_hfs": (
            "HFs in latest comparison",
            "big_number_total",
            big_number_params(
                dataset,
                "aligned_hfs",
                LATEST_FILTERS + [primary_filter],
            ),
            "Distinct HFs contributing to at least one primary comparison in the latest automatically ready month.",
        ),
        "mrdt_trend": (
            "mRDT per reported RDT examination",
            "echarts_timeseries_line",
            time_series_params(
                dataset,
                "stock_units_per_service_unit",
                family_filters("mrdt_to_rdt_examinations"),
            ),
            "Monthly apparent mRDT use per reported RDT examination over the same eligible HFs and exact intervals.",
        ),
        "act_trend": (
            "ACT courses per confirmed case",
            "echarts_timeseries_line",
            time_series_params(
                dataset,
                "stock_units_per_service_unit",
                family_filters("total_act_courses_to_confirmed_cases"),
            ),
            "Monthly total apparent ACT-course use per reported confirmed case.",
        ),
        "pmq_trend": (
            "Primaquine tablets per confirmed case",
            "echarts_timeseries_line",
            time_series_params(
                dataset,
                "stock_units_per_service_unit",
                family_filters("total_primaquine_tablets_to_confirmed_cases"),
            ),
            "Monthly apparent primaquine-tablet use across observed strengths per reported confirmed case.",
        ),
        "alignment_trend": (
            "Service and stock alignment | +1 together, 0 no stable pattern, -1 opposite",
            "echarts_timeseries_line",
            time_series_params(
                dataset,
                "log_service_stock_alignment",
                BASE_ELIGIBLE_FILTERS + [primary_filter],
                groupby=["comparison_label"],
                y_axis_format=",.2f",
                y_axis_bounds=[-1, 1],
            ),
            "Monthly log-scale correlation across HFs after normalizing both stock use and service activity to 30 days.",
        ),
        "act20_trend": (
            "ACT20 courses per confirmed case under 5",
            "echarts_timeseries_line",
            time_series_params(
                dataset,
                "stock_units_per_service_unit",
                family_filters("act20_to_under5_confirmed_cases"),
            ),
            "ACT20 apparent use compared with reported under-five confirmed cases.",
        ),
        "pmq75_trend": (
            "Primaquine 7.5 mg tablets per confirmed case under 5",
            "echarts_timeseries_line",
            time_series_params(
                dataset,
                "stock_units_per_service_unit",
                family_filters("primaquine_7_5mg_to_under5_confirmed_cases"),
            ),
            "Secondary pediatric comparison; the observed sample remains smaller and is shown separately.",
        ),
        "artinj_trend": (
            "Artesunate ampoules per malaria inpatient admission",
            "echarts_timeseries_line",
            time_series_params(
                dataset,
                "stock_units_per_service_unit",
                family_filters(
                    "artesunate_injection_to_inpatient_admissions"
                ),
            ),
            "Selective severe-case comparison of apparent artesunate-injection use with malaria inpatient admissions.",
        ),
        "governorate_table": (
            "Governorates | Select a row to filter districts",
            "table",
            aggregate_table_params(
                dataset,
                [
                    "governorate_org_unit_name",
                    "comparison_label",
                ],
                [
                    "aligned_hfs",
                    "aligned_stock_apparent_use",
                    "aligned_service_activity",
                    "stock_units_per_service_unit",
                    "comparison_followup_rows",
                ],
                [
                    "latest_primary_aligned_month_flag",
                    "interval_type = 'consecutive_routine_closing'",
                    primary_filter,
                ],
                row_limit=100,
            ),
            "Governorate aggregation using the same primary metrics as the national view. Selecting a row cross-filters district and HF sections.",
        ),
        "district_table": (
            "Districts | Select a row to filter HFs",
            "table",
            aggregate_table_params(
                dataset,
                [
                    "governorate_org_unit_name",
                    "district_org_unit_name",
                    "comparison_label",
                ],
                [
                    "aligned_hfs",
                    "aligned_stock_apparent_use",
                    "aligned_service_activity",
                    "stock_units_per_service_unit",
                    "comparison_followup_rows",
                ],
                [
                    "latest_primary_aligned_month_flag",
                    "interval_type = 'consecutive_routine_closing'",
                    primary_filter,
                ],
                row_limit=250,
            ),
            "District aggregation using the same metric definitions; governorate and dashboard filters narrow this table.",
        ),
        "hf_table": (
            "Health facilities | Result and exact comparison dates",
            "table",
            aggregate_table_params(
                dataset,
                [
                    "business_month",
                    "governorate_org_unit_name",
                    "district_org_unit_name",
                    "target_hf_name",
                    "target_hf_code",
                    "comparison_label",
                    "stock_interval_start_exclusive",
                    "stock_interval_end_inclusive",
                ],
                [
                    "aligned_stock_apparent_use",
                    "aligned_service_activity",
                    "stock_units_per_service_unit",
                    "comparison_followup_rows",
                ],
                [
                    "latest_primary_aligned_month_flag",
                    "interval_type = 'consecutive_routine_closing'",
                    primary_filter,
                ],
                row_limit=500,
            ),
            "HF-level drill with exact interval dates. Eligible metrics and excluded-row count stay separate so exclusions can be filtered without redefining the big picture.",
        ),
        "issue_summary": (
            "Excluded from indicator | Select a reason to see its effect",
            "table",
            aggregate_table_params(
                dataset,
                [
                    "alignment_status_label_en",
                    "comparison_label",
                ],
                [
                    "scope_hfs",
                    "alignment_intervals",
                    "diagnostic_pair_intervals",
                    "diagnostic_stock_units_per_service_unit",
                ],
                [
                    "NOT correlation_eligible_flag",
                    "latest_primary_aligned_month_flag",
                    "interval_type = 'consecutive_routine_closing'",
                    primary_filter,
                ],
                row_limit=100,
                sort_metric="scope_hfs",
            ),
            "Plain-language exclusion summary and cross-filter surface. It explains rows that did not enter the strict indicator; it does not define or change the indicator.",
        ),
        "issue_impact_trend": (
            "Effect if available data were included | Diagnostic only",
            "echarts_timeseries_line",
            time_series_params(
                dataset,
                "diagnostic_stock_units_per_service_unit",
                [
                    "NOT correlation_eligible_flag",
                    "diagnostic_pair_available_flag",
                    "interval_type = 'consecutive_routine_closing'",
                    primary_filter,
                ],
                groupby=["comparison_label"],
            ),
            "Counterfactual trend over available pairs. Clicking an exclusion reason filters this chart to the selected rows and demonstrates their measurable effect without promoting it into accepted metrics.",
        ),
        "exception_detail": (
            "Excluded row details | When needed",
            "table",
            table_params(
                dataset,
                [
                    "business_month",
                    "governorate_org_unit_name",
                    "district_org_unit_name",
                    "target_hf_name",
                    "target_hf_code",
                    "comparison_label",
                    "interval_type_label_en",
                    "stock_family_status_label_en",
                    "alignment_status_label_en",
                    "expected_surveillance_week_count",
                    "observed_surveillance_week_count",
                ],
                [
                    "NOT correlation_eligible_flag",
                    "latest_primary_aligned_month_flag",
                ],
                row_limit=500,
            ),
            "Latest ready-month rows excluded from the indicator, placed after the management story for focused follow-up only.",
        ),
    }

    slices = {}
    chart_ids = {}
    for key, (title, viz_type, params, description) in chart_specs.items():
        chart = upsert_chart(
            db, title, dataset, viz_type, params, admin_id, description
        )
        slices[chart.id] = chart
        chart_ids[key] = chart.id

    dashboard = upsert_dashboard(db, chart_ids, slices, admin_id)
    db.session.commit()

    print("SUPPLY_HF_MALARIA_SERVICE_ALIGNMENT_DASHBOARD_DRAFT")
    print(f"dashboard_id={dashboard.id}")
    print(f"dashboard_slug={dashboard.slug}")
    print(f"dashboard_url=/superset/dashboard/{dashboard.id}/")
    print(f"published={dashboard.published}")
    print(f"dataset_id={dataset.id}|table={dataset.table_name}")
    for key, chart_id in chart_ids.items():
        print(f"chart_{key}_id={chart_id}")
