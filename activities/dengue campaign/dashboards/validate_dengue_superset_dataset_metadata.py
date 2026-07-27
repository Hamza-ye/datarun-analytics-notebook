"""Read-only validation of the three dengue Superset datasets."""

from superset.app import create_app


EXPECTED = {
    207: {
        "name": "dengue_campaign_event",
        "columns": 183,
        "metrics": 10,
        "main_dttm_col": "operation_timestamp",
        "datetime_columns": {
            "campaign_start_date",
            "operation_timestamp",
            "operation_date",
        },
    },
    208: {
        "name": "dengue_indoor_target_cycle",
        "columns": 34,
        "metrics": 8,
        "main_dttm_col": "cycle_start_date",
        "datetime_columns": {
            "campaign_start_date",
            "cycle_start_date",
            "cycle_end_date",
        },
    },
    211: {
        "name": "dengue_campaign_filter_scope",
        "columns": 28,
        "metrics": 0,
        "main_dttm_col": "operation_date",
        "datetime_columns": {
            "campaign_start_date",
            "operation_date",
        },
    },
    213: {
        "name": "dengue_campaign_target",
        "columns": 17,
        "metrics": 2,
        "main_dttm_col": "campaign_start_date",
        "datetime_columns": {
            "campaign_start_date",
        },
    },
}


app = create_app()

with app.app_context():
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db

    for dataset_id, expected in EXPECTED.items():
        dataset = db.session.get(SqlaTable, dataset_id)
        if dataset is None:
            raise SystemExit(f"Dataset {dataset_id} not found")
        if (
            dataset.database_id != 1
            or dataset.schema != "dengue_work"
            or dataset.table_name != expected["name"]
        ):
            raise SystemExit(
                f"Dataset {dataset_id} has unexpected boundary: "
                f"{dataset.database_id}|{dataset.schema}|{dataset.table_name}"
            )
        if dataset.main_dttm_col != expected["main_dttm_col"]:
            raise SystemExit(
                f"Dataset {dataset_id} main datetime is "
                f"{dataset.main_dttm_col!r}"
            )
        if len(dataset.columns) != expected["columns"]:
            raise SystemExit(
                f"Dataset {dataset_id} columns={len(dataset.columns)}, "
                f"expected={expected['columns']}"
            )
        if len(dataset.metrics) != expected["metrics"]:
            raise SystemExit(
                f"Dataset {dataset_id} metrics={len(dataset.metrics)}, "
                f"expected={expected['metrics']}"
            )

        datetime_columns = {
            column.column_name
            for column in dataset.columns
            if column.is_dttm
        }
        if datetime_columns != expected["datetime_columns"]:
            raise SystemExit(
                f"Dataset {dataset_id} datetime mismatch: "
                f"{sorted(datetime_columns)}"
            )

        missing_column_metadata = [
            column.column_name
            for column in dataset.columns
            if not column.description
            or (
                hasattr(column, "verbose_name")
                and not column.verbose_name
            )
        ]
        incomplete_metrics = [
            metric.metric_name
            for metric in dataset.metrics
            if not metric.expression
            or not metric.description
            or (
                hasattr(metric, "verbose_name")
                and not metric.verbose_name
            )
        ]
        if missing_column_metadata or incomplete_metrics:
            raise SystemExit(
                f"Dataset {dataset_id} metadata incomplete: "
                f"columns={missing_column_metadata}, "
                f"metrics={incomplete_metrics}"
            )

        print(
            f"dataset={dataset_id}|name={dataset.table_name}|"
            f"columns={len(dataset.columns)}|"
            f"metrics={len(dataset.metrics)}|missing_metadata=0"
        )

    db.session.rollback()
    print("PASS|datasets=4|mode=read_only_metadata")
