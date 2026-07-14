import json
import re

from sqlalchemy import text
from superset.app import create_app


DASHBOARD_TITLE = "Malaria Service and HF Stock Alignment"
DASHBOARD_SLUG = "malaria-service-hf-stock-alignment"
DATASET_TABLE = "supply_hf_malaria_service_alignment_semantic"
ARABIC_TEXT = re.compile(r"[\u0600-\u06ff]")

EXPECTED_METRICS = {
    "alignment_intervals",
    "aligned_hfs",
    "scope_hfs",
    "stock_units_per_service_unit",
    "log_service_stock_alignment",
    "aligned_stock_apparent_use",
    "aligned_service_activity",
    "comparison_followup_rows",
    "diagnostic_pair_intervals",
    "diagnostic_stock_units_per_service_unit",
}

EXPECTED_CHARTS = {
    "mRDT per reported RDT examination | Latest ready month",
    "ACT courses per confirmed case | Latest ready month",
    "Primaquine tablets per confirmed case | Latest ready month",
    "HFs in latest comparison",
    "mRDT per reported RDT examination",
    "ACT courses per confirmed case",
    "Primaquine tablets per confirmed case",
    "Service and stock alignment | +1 together, 0 no stable pattern, -1 opposite",
    "ACT20 courses per confirmed case under 5",
    "Primaquine 7.5 mg tablets per confirmed case under 5",
    "Artesunate ampoules per malaria inpatient admission",
    "Governorates | Select a row to filter districts",
    "Districts | Select a row to filter HFs",
    "Health facilities | Result and exact comparison dates",
    "Excluded from indicator | Select a reason to see its effect",
    "Effect if available data were included | Diagnostic only",
    "Excluded row details | When needed",
}

PRIMARY_CHART_FILTERS = {
    "mRDT per reported RDT examination": (
        "comparison_family = 'mrdt_to_rdt_examinations'"
    ),
    "ACT courses per confirmed case": (
        "comparison_family = 'total_act_courses_to_confirmed_cases'"
    ),
    "Primaquine tablets per confirmed case": (
        "comparison_family = 'total_primaquine_tablets_to_confirmed_cases'"
    ),
}


def sql_filters(chart):
    params = json.loads(chart.params or "{}")
    return {
        item.get("sqlExpression")
        for item in params.get("adhoc_filters", [])
        if item.get("expressionType") == "SQL"
    }


app = create_app()

with app.app_context():
    from superset import db
    from superset.connectors.sqla.models import SqlaTable
    from superset.models.dashboard import Dashboard

    dataset = (
        db.session.query(SqlaTable)
        .filter(
            SqlaTable.schema == "supply_work",
            SqlaTable.table_name == DATASET_TABLE,
        )
        .one()
    )
    dashboard = (
        db.session.query(Dashboard)
        .filter(Dashboard.slug == DASHBOARD_SLUG)
        .one()
    )
    charts = {chart.slice_name: chart for chart in dashboard.slices}

    assert dashboard.dashboard_title == DASHBOARD_TITLE
    assert dashboard.published is False
    assert ARABIC_TEXT.search(dashboard.dashboard_title) is None
    actual_chart_titles = set(charts)
    assert actual_chart_titles == EXPECTED_CHARTS, (
        f"missing={sorted(EXPECTED_CHARTS - actual_chart_titles)}; "
        f"unexpected={sorted(actual_chart_titles - EXPECTED_CHARTS)}"
    )
    assert {metric.metric_name for metric in dataset.metrics} == EXPECTED_METRICS
    assert all(chart.datasource_id == dataset.id for chart in charts.values())
    assert all(ARABIC_TEXT.search(title) is None for title in charts)

    required_columns = {
        "comparison_label_ar",
        "interval_type_label_ar",
        "interval_type_label_en",
        "stock_family_status_label_ar",
        "stock_family_status_label_en",
        "alignment_status_label_ar",
        "alignment_status_label_en",
        "stock_apparent_use_30_day_equivalent",
        "interval_activity_30_day_equivalent_estimate",
        "latest_primary_aligned_month_flag",
        "correlation_eligible_flag",
        "diagnostic_pair_available_flag",
    }
    assert required_columns <= {column.column_name for column in dataset.columns}

    for title, family_filter in PRIMARY_CHART_FILTERS.items():
        filters = sql_filters(charts[title])
        assert "correlation_eligible_flag" in filters
        assert "interval_type = 'consecutive_routine_closing'" in filters
        assert family_filter in filters

    for title in {
        "mRDT per reported RDT examination | Latest ready month",
        "ACT courses per confirmed case | Latest ready month",
        "Primaquine tablets per confirmed case | Latest ready month",
        "HFs in latest comparison",
    }:
        assert "latest_primary_aligned_month_flag" in sql_filters(charts[title])

    exception_filters = sql_filters(
        charts["Excluded row details | When needed"]
    )
    assert "NOT correlation_eligible_flag" in exception_filters
    assert "latest_primary_aligned_month_flag" in exception_filters

    issue_summary_filters = sql_filters(
        charts["Excluded from indicator | Select a reason to see its effect"]
    )
    assert "NOT correlation_eligible_flag" in issue_summary_filters
    assert "latest_primary_aligned_month_flag" in issue_summary_filters

    issue_impact_filters = sql_filters(
        charts["Effect if available data were included | Diagnostic only"]
    )
    assert "NOT correlation_eligible_flag" in issue_impact_filters
    assert "diagnostic_pair_available_flag" in issue_impact_filters

    layout = json.loads(dashboard.position_json)
    children = layout["GRID_ID"]["children"]
    assert children.index("ROW-district") > children.index("ROW-governorate")
    assert children.index("ROW-hf") > children.index("ROW-district")
    assert children.index("ROW-exception-note") > children.index("ROW-hf")
    assert children.index("ROW-issue-summary") > children.index("ROW-exception-note")
    assert children.index("ROW-issue-impact") > children.index("ROW-issue-summary")
    assert children.index("ROW-exceptions") > children.index("ROW-exception-note")

    metadata = json.loads(dashboard.json_metadata)
    assert len(metadata.get("native_filter_configuration", [])) == 6
    assert metadata.get("cross_filters_enabled") is True
    assert all(
        ARABIC_TEXT.search(item["name"]) is None
        for item in metadata["native_filter_configuration"]
    )

    assert ARABIC_TEXT.search(dashboard.position_json) is None

    with dataset.database.get_sqla_engine() as engine:
        with engine.connect() as connection:
            summary = connection.execute(
                text(
                    """
                    SELECT
                        count(*) AS rows,
                        count(DISTINCT alignment_key) AS distinct_keys,
                        count(*) FILTER (
                            WHERE 'drdt' = ANY(stock_component_products)
                        ) AS drdt_rows,
                        count(DISTINCT business_month) FILTER (
                            WHERE latest_primary_aligned_month_flag
                        ) AS latest_primary_months,
                        count(*) FILTER (
                            WHERE correlation_eligible_flag
                        ) AS eligible_rows,
                        count(*) FILTER (
                            WHERE comparison_family IN (
                                'mrdt_to_rdt_examinations',
                                'total_act_courses_to_confirmed_cases',
                                'total_primaquine_tablets_to_confirmed_cases'
                            )
                              AND correlation_eligible_flag
                              AND interval_type = 'consecutive_routine_closing'
                        ) AS eligible_primary_routine_rows
                    FROM supply_work.supply_hf_malaria_service_alignment_semantic
                    """
                )
            ).mappings().one()
            latest = connection.execute(
                text(
                    """
                    SELECT
                        business_month,
                        comparison_family,
                        count(DISTINCT hf_uid) AS hfs,
                        sum(stock_apparent_use_quantity)
                            / nullif(sum(interval_allocated_activity_estimate), 0)
                            AS ratio
                    FROM supply_work.supply_hf_malaria_service_alignment_semantic
                    WHERE latest_primary_aligned_month_flag
                      AND correlation_eligible_flag
                      AND interval_type = 'consecutive_routine_closing'
                      AND comparison_family IN (
                          'mrdt_to_rdt_examinations',
                          'total_act_courses_to_confirmed_cases',
                          'total_primaquine_tablets_to_confirmed_cases'
                      )
                    GROUP BY business_month, comparison_family
                    ORDER BY comparison_family
                    """
                )
            ).mappings().all()

    assert summary["rows"] == summary["distinct_keys"]
    assert summary["drdt_rows"] == 0
    assert summary["latest_primary_months"] == 1
    assert summary["eligible_rows"] > 0
    assert summary["eligible_primary_routine_rows"] > 0
    assert len(latest) == 3
    assert all(row["hfs"] > 0 and row["ratio"] is not None for row in latest)

    print("SUPPLY_HF_MALARIA_SERVICE_ALIGNMENT_DASHBOARD_VALIDATION")
    print(f"dashboard_id={dashboard.id}")
    print(f"dashboard_url=/superset/dashboard/{dashboard.id}/")
    print(f"dataset_id={dataset.id}")
    print(f"dataset_rows={summary['rows']}")
    print(f"eligible_rows={summary['eligible_rows']}")
    print(f"latest_primary_month={latest[0]['business_month']}")
    for row in latest:
        print(
            "latest="
            f"{row['comparison_family']}|hfs={row['hfs']}|ratio={row['ratio']}"
        )
