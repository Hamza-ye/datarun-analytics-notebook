from sqlalchemy import text

from superset.app import create_app


DASHBOARD_TITLE = "AMDD/Routine Boundary Investigation"
DASHBOARD_SLUG = "amdd-routine-boundary-investigation"

EXPECTED_DATASETS = {
    "position": "supply_amdd_boundary_stock_position_dashboard",
    "mu": "supply_amdd_boundary_mu_stock_summary_dashboard",
    "projection": "supply_amdd_routine_boundary_reporting_projection",
    "issue": "supply_amdd_routine_boundary_issue_queue",
    "trace": "supply_amdd_routine_boundary_source_trace",
}

EXPECTED_CHARTS = {
    "AMDD Boundary - Stock Positions Modeled",
    "AMDD Boundary - Current Stock Quantity",
    "AMDD Boundary - HFs With Stockout",
    "AMDD Boundary - HFs Near Stockout",
    "AMDD Boundary - First Look Summary",
    "AMDD Boundary - MU Stock Risk Summary",
    "AMDD Boundary - Monthly Stock Risk Trend",
    "AMDD Boundary - HF Product Stock Queue",
    "AMDD Boundary - Stock Change Drilldown",
    "AMDD Boundary - Issue Class Drilldown",
    "AMDD Boundary - Source Trace Coverage",
}


def table_count(dataset):
    sql = text(f'SELECT COUNT(*) FROM "{dataset.schema}"."{dataset.table_name}"')
    with dataset.database.get_sqla_engine() as engine:
        with engine.connect() as connection:
            return connection.execute(sql).scalar()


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
        raise SystemExit("missing dashboard")
    if dashboard.slug != DASHBOARD_SLUG:
        raise SystemExit(f"unexpected dashboard slug: {dashboard.slug}")

    print(
        f"dashboard_id={dashboard.id}|slug={dashboard.slug}|"
        f"charts={len(dashboard.slices)}|published={dashboard.published}"
    )

    dashboard_chart_titles = {chart.slice_name for chart in dashboard.slices}
    missing_dashboard_charts = EXPECTED_CHARTS - dashboard_chart_titles
    if missing_dashboard_charts:
        raise SystemExit(
            "missing dashboard charts: " + ",".join(sorted(missing_dashboard_charts))
        )

    for key, table_name in EXPECTED_DATASETS.items():
        dataset = (
            db.session.query(SqlaTable)
            .filter(
                SqlaTable.schema == "supply_work",
                SqlaTable.table_name == table_name,
            )
            .order_by(SqlaTable.id)
            .first()
        )
        if dataset is None:
            raise SystemExit(f"missing dataset: {table_name}")
        missing_column_descriptions = [
            column.column_name
            for column in dataset.columns
            if not column.description
        ]
        missing_column_labels = [
            column.column_name
            for column in dataset.columns
            if hasattr(column, "verbose_name") and not column.verbose_name
        ]
        print(
            f"dataset_{key}_id={dataset.id}|table={dataset.table_name}|"
            f"rows={table_count(dataset)}|columns={len(dataset.columns)}|"
            f"metrics={len(dataset.metrics)}|"
            f"missing_col_desc={len(missing_column_descriptions)}|"
            f"missing_col_label={len(missing_column_labels)}"
        )
        if missing_column_descriptions:
            raise SystemExit(
                "missing column descriptions for "
                + table_name
                + ": "
                + ",".join(missing_column_descriptions)
            )
        if missing_column_labels:
            raise SystemExit(
                "missing column labels for "
                + table_name
                + ": "
                + ",".join(missing_column_labels)
            )

    for chart_title in sorted(EXPECTED_CHARTS):
        chart = (
            db.session.query(Slice)
            .filter(Slice.slice_name == chart_title)
            .order_by(Slice.id)
            .first()
        )
        if chart is None:
            raise SystemExit(f"missing chart: {chart_title}")
        if chart.slice_name not in dashboard_chart_titles:
            raise SystemExit(f"chart is not attached to dashboard: {chart_title}")
        print(f"chart_id={chart.id}|viz_type={chart.viz_type}|title={chart.slice_name}")

    print("validation_status=ok")
