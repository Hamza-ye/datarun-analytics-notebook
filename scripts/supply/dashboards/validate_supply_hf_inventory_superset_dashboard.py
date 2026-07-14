import json

from sqlalchemy import text
from superset.app import create_app


DASHBOARD_TITLE = "HF Stock Use & Position Evidence"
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
}


EXPECTED_CHARTS = {
    "HF Stock - HFs Represented",
    "HF Stock - HFs With Routine Evidence",
    "HF Stock - Positions Still From Campaign Opening",
    "HF Stock - Latest Positions Reporting Zero",
    "HF Stock - RDT Apparent Use (Cassettes)",
    "HF Stock - ACT Apparent Use (Treatment Courses)",
    "HF Stock - Primaquine Apparent Use (Tablets)",
    "HF Stock - Artesunate Injection Apparent Use (Ampoules)",
    "HF Stock - HFs Contributing To Apparent Use",
    "HF Stock - Monthly Evidence Result",
    "HF Stock - Latest Position Source By Product",
    "HF Stock - Latest Zero Positions By Governorate",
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
        return query_one(
            dataset,
            """
            SELECT count(*) AS rows
            FROM (
                SELECT hf_uid, product_key, comparison_unit
                FROM supply_work.supply_hf_inventory_position
                GROUP BY hf_uid, product_key, comparison_unit
            ) population
            """,
        )["rows"]
    return query_one(
        dataset,
        "SELECT count(*) AS rows FROM supply_work.supply_hf_inventory_interval",
    )["rows"]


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
    else:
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
    return query_one(dataset, sql)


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
        if key == "latest" and summary["rows_without_management_geography"] != 0:
            raise SystemExit("latest management geography is incomplete")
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

        temporal_comparators = {
            item.get("comparator")
            for item in params.get("adhoc_filters", [])
            if item.get("operator") == "TEMPORAL_RANGE"
        }
        expected_comparator = (
            "2026-01-01 :"
            if chart.datasource_id == dataset_ids_by_key["monthly"]
            else "No filter"
        )
        if temporal_comparators != {expected_comparator}:
            raise SystemExit(
                f"unexpected temporal scope in {title}: {temporal_comparators}"
            )

        if title in CONSUMPTION_FILTERS:
            expressions = {
                item.get("sqlExpression")
                for item in params.get("adhoc_filters", [])
                if item.get("expressionType") == "SQL"
            }
            if expressions != {CONSUMPTION_FILTERS[title]}:
                raise SystemExit(
                    f"unsafe product-unit scope in {title}: {expressions}"
                )
            if params.get("metrics") != [
                "bounded_apparent_stock_use_quantity"
            ]:
                raise SystemExit(f"unexpected stock-use metric in {title}")
            if params.get("groupby") != ["product_key"]:
                raise SystemExit(f"stock-use chart must retain product in {title}")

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
    ).lower()
    for required_term in (
        "apparent",
        "malaria tests",
        "positive cases",
        "cross-filter",
    ):
        if required_term not in markdown_text:
            raise SystemExit(f"management explainer missing: {required_term}")
    for required_arabic_term in (
        "الاستهلاك الظاهري",
        "الرصيد السابق",
        "زيادة غير مفسرة",
        "نفاد مخزون",
    ):
        if required_arabic_term not in markdown_text:
            raise SystemExit(
                f"Arabic management glossary missing: {required_arabic_term}"
            )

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
        "Latest Position Source",
        "Monthly Comparison Result",
    }
    if filter_names != expected_filters:
        raise SystemExit(
            f"native filter mismatch: {filter_names} != {expected_filters}"
        )
    if any(item.get("defaultDataMask", {}).get("filterState") for item in filters):
        raise SystemExit("management dashboard must not hide scope in defaults")

    print("validation_status=ok")
