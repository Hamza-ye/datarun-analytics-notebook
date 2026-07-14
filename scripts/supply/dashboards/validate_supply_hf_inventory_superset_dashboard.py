import json

from sqlalchemy import text
from superset.app import create_app


DASHBOARD_TITLE = "HF Stock, Use & Reporting Coverage"
DASHBOARD_SLUG = "hf-stock-use-position-evidence"


EXPECTED_DATASETS = {
    "latest": (
        "supply_hf_inventory_latest_position_semantic",
        {
            "hf_product_position_rows",
            "hfs_represented",
            "hfs_with_routine_evidence",
            "latest_campaign_opening_rows",
            "latest_zero_position_rows",
            "latest_supported_quantity",
            "latest_reported_routine_quantity",
        },
    ),
    "monthly": (
        "supply_hf_inventory_monthly_change_semantic",
        {
            "monthly_comparison_rows",
            "hfs_with_routine_stocktake",
            "hfs_contributing_to_apparent_use",
            "comparable_change_rows",
            "prior_position_gap_rows",
            "unexplained_increase_rows",
            "reported_zero_closing_rows",
            "bounded_apparent_stock_use_quantity",
            "unexplained_stock_increase_quantity",
            "recorded_routine_topup_quantity",
            "basis_position_quantity",
            "reported_closing_quantity",
        },
    ),
    "coverage": (
        "supply_hf_reporting_coverage_semantic",
        {
            "expected_reporting_rows",
            "expected_hfs",
            "hfs_with_submission",
            "hfs_with_usable_reporting_item",
            "usable_reporting_rows",
            "reporting_coverage_percent",
            "submission_coverage_percent",
            "reporting_followup_rows",
        },
    ),
}


EXPECTED_CHARTS = {
    "HF Stock - Expected HFs | المرافق المتوقعة",
    "HF Stock - HFs Reporting | المرافق التي أرسلت",
    "HF Stock - Usable HF Reports | تقارير صالحة",
    "HF Stock - Usable Reporting Coverage % | نسبة التغطية",
    "HF Stock - RDT Apparent Use (Cassettes)",
    "HF Stock - ACT Apparent Use (Treatment Courses)",
    "HF Stock - Primaquine Apparent Use (Tablets)",
    "HF Stock - Artesunate Injection Apparent Use (Ampoules)",
    "HF Stock - Monthly Reporting Status | حالة التقارير",
    "HF Stock - Universal Product Reporting Coverage % | تغطية الأصناف",
    "HF Stock - Positions Still From Campaign Opening",
    "HF Stock - Latest Positions Reporting Zero",
    "HF Stock - Latest Position Source By Product",
    "HF Stock - Latest Zero Positions By Governorate",
    "HF Stock - Reporting Follow-up HF Detail | قائمة المتابعة",
    "HF Stock - Apparent Use HF Detail",
    "HF Stock - Latest Position HF Detail",
}


CONSUMPTION_FILTERS = {
    "HF Stock - RDT Apparent Use (Cassettes)": "comparison_unit = 'cassette'",
    "HF Stock - ACT Apparent Use (Treatment Courses)": (
        "comparison_unit = 'treatment_course'"
    ),
    "HF Stock - Primaquine Apparent Use (Tablets)": (
        "comparison_unit = 'tablet'"
    ),
    "HF Stock - Artesunate Injection Apparent Use (Ampoules)": (
        "comparison_unit = 'ampoule'"
    ),
}


COVERAGE_CHART_RULES = {
    "HF Stock - Expected HFs | المرافق المتوقعة": (
        "expected_hfs",
        "coverage_grain = 'hf_month'",
        "Last month",
    ),
    "HF Stock - HFs Reporting | المرافق التي أرسلت": (
        "hfs_with_submission",
        "coverage_grain = 'hf_month'",
        "Last month",
    ),
    "HF Stock - Usable HF Reports | تقارير صالحة": (
        "hfs_with_usable_reporting_item",
        "coverage_grain = 'hf_month'",
        "Last month",
    ),
    "HF Stock - Usable Reporting Coverage % | نسبة التغطية": (
        "reporting_coverage_percent",
        "coverage_grain = 'hf_month'",
        "Last month",
    ),
    "HF Stock - Monthly Reporting Status | حالة التقارير": (
        "expected_reporting_rows",
        "coverage_grain = 'hf_month'",
        "2026-01-01 :",
    ),
    "HF Stock - Universal Product Reporting Coverage % | تغطية الأصناف": (
        "reporting_coverage_percent",
        "coverage_grain <> 'hf_month'",
        "2026-01-01 :",
    ),
    "HF Stock - Reporting Follow-up HF Detail | قائمة المتابعة": (
        "expected_reporting_rows",
        "NOT usable_reporting_item_flag",
        "Last month",
    ),
}


OLD_DRAFT_CHARTS = {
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


def query_one(dataset, sql):
    with dataset.database.get_sqla_engine() as engine:
        with engine.connect() as connection:
            return connection.execute(text(sql)).mappings().one()


def table_count(dataset):
    return query_one(
        dataset,
        f'SELECT count(*) AS rows FROM "{dataset.schema}"."{dataset.table_name}"',
    )["rows"]


def reconciled_lower_count(dataset, key):
    if key == "latest":
        sql = """
            SELECT count(*) AS rows
            FROM (
                SELECT hf_uid, product_key, comparison_unit
                FROM supply_work.supply_hf_inventory_position
                GROUP BY hf_uid, product_key, comparison_unit
            ) population
        """
    elif key == "monthly":
        sql = """
            SELECT count(*) AS rows
            FROM supply_work.supply_hf_inventory_interval
        """
    else:
        sql = """
            SELECT
                count(DISTINCT hf_uid)
                * count(DISTINCT business_month)
                * count(DISTINCT reporting_item_key) AS rows
            FROM supply_work.supply_hf_reporting_coverage_semantic
        """
    return query_one(dataset, sql)["rows"]


def management_summary(dataset, key):
    if key == "latest":
        sql = """
            SELECT
                count(DISTINCT hf_uid) AS hfs_represented,
                count(DISTINCT hf_uid) FILTER (
                    WHERE latest_reported_routine_available_flag
                ) AS hfs_with_routine_evidence,
                count(*) FILTER (
                    WHERE latest_supported_method = 'campaign_opening'
                ) AS positions_still_from_campaign_opening,
                count(*) FILTER (
                    WHERE latest_supported_zero_quantity_flag
                ) AS latest_positions_reporting_zero,
                count(*) FILTER (
                    WHERE district_org_unit_uid IS NULL
                       OR governorate_org_unit_uid IS NULL
                ) AS rows_without_management_geography
            FROM supply_work.supply_hf_inventory_latest_position_semantic
        """
    elif key == "monthly":
        sql = """
            SELECT
                count(*) AS hf_product_month_rows,
                count(DISTINCT hf_uid) AS hfs_with_routine_stocktake,
                count(DISTINCT hf_uid) FILTER (
                    WHERE quantity_available_flag
                ) AS hfs_contributing_to_apparent_use,
                count(*) FILTER (
                    WHERE NOT quantity_available_flag
                ) AS prior_position_gap_rows,
                count(*) FILTER (
                    WHERE unexplained_stock_increase_quantity > 0
                ) AS closing_above_supported_availability_rows
            FROM supply_work.supply_hf_inventory_monthly_change_semantic
            WHERE business_month >= DATE '2026-01-01'
        """
    else:
        sql = """
            WITH latest_month AS (
                SELECT max(business_month) AS business_month
                FROM supply_work.supply_hf_reporting_coverage_semantic
            )
            SELECT
                count(DISTINCT c.hf_uid) AS expected_hfs,
                count(DISTINCT c.business_month) AS completed_months,
                count(DISTINCT c.reporting_item_key)
                    AS accepted_reporting_items,
                min(c.business_month) AS first_business_month,
                max(c.business_month) AS latest_completed_month,
                max(c.data_as_of_timestamp) AS data_as_of_timestamp,
                count(*) FILTER (
                    WHERE c.business_month = lm.business_month
                      AND c.coverage_grain = 'hf_month'
                ) AS latest_expected_hfs,
                count(*) FILTER (
                    WHERE c.business_month = lm.business_month
                      AND c.coverage_grain = 'hf_month'
                      AND c.submission_received_flag
                ) AS latest_hfs_reporting,
                count(*) FILTER (
                    WHERE c.business_month = lm.business_month
                      AND c.coverage_grain = 'hf_month'
                      AND c.usable_reporting_item_flag
                ) AS latest_usable_hf_reports,
                count(*) FILTER (
                    WHERE c.business_month = lm.business_month
                      AND c.coverage_grain = 'hf_month'
                      AND NOT c.usable_reporting_item_flag
                ) AS latest_hfs_requiring_followup,
                count(*) FILTER (
                    WHERE c.reporting_item_key IN (
                        'drdt',
                        'artesunate_injection',
                        'primaquine_15mg',
                        'primaquine_7_5mg'
                    )
                ) AS selective_denominator_rows,
                count(*) FILTER (
                    WHERE c.district_org_unit_uid IS NULL
                       OR c.governorate_org_unit_uid IS NULL
                ) AS rows_without_management_geography
            FROM supply_work.supply_hf_reporting_coverage_semantic c
            CROSS JOIN latest_month lm
            GROUP BY lm.business_month
        """
    return query_one(dataset, sql)


def chart_filters(params):
    temporal = {
        item.get("comparator")
        for item in params.get("adhoc_filters", [])
        if item.get("operator") == "TEMPORAL_RANGE"
    }
    sql = {
        item.get("sqlExpression")
        for item in params.get("adhoc_filters", [])
        if item.get("expressionType") == "SQL"
    }
    return temporal, sql


app = create_app()

with app.app_context():
    from superset import db
    from superset.connectors.sqla.models import SqlaTable
    from superset.models.dashboard import Dashboard
    from superset.models.slice import Slice

    dashboard = (
        db.session.query(Dashboard)
        .filter(Dashboard.dashboard_title == DASHBOARD_TITLE)
        .order_by(Dashboard.id)
        .first()
    )
    if dashboard is None:
        raise SystemExit("missing management dashboard draft")
    if dashboard.slug != DASHBOARD_SLUG:
        raise SystemExit(f"unexpected dashboard slug: {dashboard.slug}")
    if dashboard.published:
        raise SystemExit("dashboard must remain unpublished pending user review")

    chart_titles = {chart.slice_name for chart in dashboard.slices}
    if chart_titles != EXPECTED_CHARTS:
        raise SystemExit(
            "dashboard chart mismatch: missing="
            + ",".join(sorted(EXPECTED_CHARTS - chart_titles))
            + " unexpected="
            + ",".join(sorted(chart_titles - EXPECTED_CHARTS))
        )
    print(
        f"dashboard_id={dashboard.id}|slug={dashboard.slug}|"
        f"charts={len(dashboard.slices)}|published={dashboard.published}"
    )

    dataset_ids = set()
    dataset_ids_by_key = {}
    for key, (table_name, expected_metrics) in EXPECTED_DATASETS.items():
        dataset = (
            db.session.query(SqlaTable)
            .filter(
                SqlaTable.database_id == 1,
                SqlaTable.schema == "supply_work",
                SqlaTable.table_name == table_name,
            )
            .order_by(SqlaTable.id)
            .first()
        )
        if dataset is None:
            raise SystemExit(f"missing dataset: {table_name}")
        dataset_ids.add(dataset.id)
        dataset_ids_by_key[key] = dataset.id

        rows = table_count(dataset)
        expected_rows = reconciled_lower_count(dataset, key)
        if rows != expected_rows:
            raise SystemExit(
                f"semantic/lower reconciliation failed for {table_name}: "
                f"{rows} != {expected_rows}"
            )
        actual_metrics = {item.metric_name for item in dataset.metrics}
        if actual_metrics != expected_metrics:
            raise SystemExit(
                f"metric mismatch for {table_name}: "
                f"missing={expected_metrics - actual_metrics} "
                f"unexpected={actual_metrics - expected_metrics}"
            )
        missing_descriptions = [
            column.column_name for column in dataset.columns if not column.description
        ]
        missing_labels = [
            column.column_name
            for column in dataset.columns
            if hasattr(column, "verbose_name") and not column.verbose_name
        ]
        if missing_descriptions or missing_labels:
            raise SystemExit(
                f"dataset metadata incomplete for {table_name}: "
                f"descriptions={missing_descriptions} labels={missing_labels}"
            )

        summary = management_summary(dataset, key)
        if summary.get("rows_without_management_geography", 0) != 0:
            raise SystemExit(f"{key} management geography is incomplete")
        if key == "coverage":
            if summary["expected_hfs"] != 1512:
                raise SystemExit("coverage denominator is not the accepted 1,512 HFs")
            if summary["accepted_reporting_items"] != 7:
                raise SystemExit("coverage item scope is not the accepted seven items")
            if summary["first_business_month"].isoformat() != "2026-01-01":
                raise SystemExit("coverage does not begin in January 2026")
            if summary["selective_denominator_rows"] != 0:
                raise SystemExit("selective products leaked into coverage denominator")
            if summary["latest_expected_hfs"] != 1512:
                raise SystemExit("latest completed month lacks the full HF denominator")

        print(
            f"dataset_{key}_id={dataset.id}|table={table_name}|rows={rows}|"
            f"columns={len(dataset.columns)}|metrics={len(dataset.metrics)}"
        )
        print(
            "management_summary_"
            + key
            + "="
            + "|".join(f"{name}:{value}" for name, value in summary.items())
        )

    chart_dataset_ids = set()
    for title in sorted(EXPECTED_CHARTS):
        chart = (
            db.session.query(Slice)
            .filter(Slice.slice_name == title)
            .order_by(Slice.id)
            .first()
        )
        if chart is None or chart.slice_name not in chart_titles:
            raise SystemExit(f"missing or detached chart: {title}")
        chart_dataset_ids.add(chart.datasource_id)
        params = json.loads(chart.params or "{}")
        temporal_comparators, expressions = chart_filters(params)

        if chart.datasource_id == dataset_ids_by_key["latest"]:
            expected_comparator = "No filter"
        elif title in COVERAGE_CHART_RULES:
            expected_comparator = COVERAGE_CHART_RULES[title][2]
        else:
            expected_comparator = "2026-01-01 :"
        if temporal_comparators != {expected_comparator}:
            raise SystemExit(
                f"unexpected temporal scope in {title}: {temporal_comparators}"
            )

        if title in CONSUMPTION_FILTERS:
            if expressions != {CONSUMPTION_FILTERS[title]}:
                raise SystemExit(f"unsafe product-unit scope in {title}: {expressions}")
            if params.get("metrics") != ["bounded_apparent_stock_use_quantity"]:
                raise SystemExit(f"unexpected stock-use metric in {title}")
            if params.get("groupby") != ["product_key"]:
                raise SystemExit(f"stock-use chart must retain product in {title}")

        if title in COVERAGE_CHART_RULES:
            metric_name, fixed_filter, _ = COVERAGE_CHART_RULES[title]
            if expressions != {fixed_filter}:
                raise SystemExit(f"unsafe reporting scope in {title}: {expressions}")
            actual_metric = params.get("metric") or (params.get("metrics") or [None])[0]
            if actual_metric != metric_name:
                raise SystemExit(
                    f"unexpected reporting metric in {title}: {actual_metric}"
                )
            if chart.datasource_id != dataset_ids_by_key["coverage"]:
                raise SystemExit(f"reporting chart has wrong dataset: {title}")
            if title == "HF Stock - Monthly Reporting Status | حالة التقارير":
                if params.get("groupby") != [
                    "management_reporting_state_label_ar"
                ]:
                    raise SystemExit("monthly reporting chart must use three states")
            if title == (
                "HF Stock - Universal Product Reporting Coverage % | تغطية الأصناف"
            ):
                if params.get("groupby") != ["reporting_item_label_ar"]:
                    raise SystemExit("product coverage must retain reporting item")
            if title == "HF Stock - Reporting Follow-up HF Detail | قائمة المتابعة":
                required_columns = {
                    "business_month",
                    "data_as_of_timestamp",
                    "target_hf_name",
                    "reporting_item_label_ar",
                    "reporting_state_label_ar",
                    "reporting_coverage_key",
                }
                if not required_columns.issubset(set(params.get("all_columns", []))):
                    raise SystemExit("follow-up table lacks action or trace fields")

        if chart.viz_type.startswith("echarts_") and not params.get(
            "emit_filter", False
        ):
            raise SystemExit(f"visual chart does not emit cross-filter: {title}")
        print(f"chart_id={chart.id}|viz_type={chart.viz_type}|title={title}")

    if chart_dataset_ids != dataset_ids:
        raise SystemExit(
            f"dashboard datasource mismatch: {chart_dataset_ids} != {dataset_ids}"
        )

    old_count = (
        db.session.query(Slice).filter(Slice.slice_name.in_(OLD_DRAFT_CHARTS)).count()
    )
    if old_count:
        raise SystemExit(f"rejected audit-workbook charts remain: {old_count}")

    position = json.loads(dashboard.position_json or "{}")
    markdown = [
        item
        for item in position.values()
        if isinstance(item, dict) and item.get("type") == "MARKDOWN"
    ]
    if len(markdown) != 2:
        raise SystemExit(
            "dashboard must contain the management explainer and Arabic glossary"
        )
    markdown_text = "\n".join(
        item.get("meta", {}).get("code", "") for item in markdown
    )
    for required_term in (
        "المرافق",
        "تغطية التقارير",
        "الاستهلاك الظاهري",
        "تاريخ تحديث البيانات",
        "يحتاج متابعة",
    ):
        if required_term not in markdown_text:
            raise SystemExit(f"management explanation missing: {required_term}")

    metadata = json.loads(dashboard.json_metadata or "{}")
    if not metadata.get("cross_filters_enabled"):
        raise SystemExit("dashboard cross-filtering must be enabled")
    filters = metadata.get("native_filter_configuration", [])
    filter_names = {item.get("name") for item in filters}
    expected_filters = {
        "Governorate",
        "District",
        "Product",
        "Health Facility",
        "Business Month",
        "Reporting Item",
        "Latest Position Source",
        "Monthly Comparison Result",
        "Reporting Result",
    }
    if filter_names != expected_filters:
        raise SystemExit(f"native filter mismatch: {filter_names} != {expected_filters}")
    if any(item.get("defaultDataMask", {}).get("filterState") for item in filters):
        raise SystemExit("management dashboard must not hide scope in defaults")

    print("validation_status=ok")
