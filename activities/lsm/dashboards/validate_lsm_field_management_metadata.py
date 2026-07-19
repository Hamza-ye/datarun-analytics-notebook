"""Validate saved Superset metadata for the LSM field virtual datasets.

Run inside the Superset application container. This script is read-only and
does not fetch source metadata or alter any Superset asset.
"""

from superset.app import create_app


EXPECTED = {
    200: {
        "name": "lsm_field_event_fact",
        "columns": 135,
        "managed_metrics": 26,
        "main_dttm_col": "workday_date",
        "datetime_columns": {
            "activity_start_date",
            "activity_end_date",
            "submission_created_date",
            "submission_last_modified_date",
            "start_entry_time",
            "finished_entry_time",
            "source_date",
            "workday_date",
            "planned_workday_date",
        },
    },
    201: {
        "name": "lsm_village_workday_status",
        "columns": 74,
        "managed_metrics": 39,
        "main_dttm_col": "workday_date",
        "datetime_columns": {
            "workday_date",
            "planned_workday_date",
            "first_source_date",
            "latest_source_date",
            "first_submission_created_date",
            "latest_submission_created_date",
            "latest_form_start_time",
            "latest_form_finish_time",
        },
    },
    202: {
        "name": "lsm_field_intervention_selection",
        "columns": 57,
        "managed_metrics": 2,
        "main_dttm_col": "workday_date",
        "datetime_columns": {
            "workday_date",
            "planned_workday_date",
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
            or dataset.schema != "lsm_work"
            or dataset.table_name != expected["name"]
        ):
            raise SystemExit(
                f"Dataset {dataset_id} has unexpected boundary: "
                f"{dataset.database_id}|{dataset.schema}|{dataset.table_name}"
            )
        expected_sql = (
            f"SELECT * FROM lsm_work.{expected['name']}"
        )
        if dataset.sql != expected_sql or not dataset.is_sqllab_view:
            raise SystemExit(
                f"Dataset {dataset_id} has unexpected virtual SQL: "
                f"{dataset.sql!r}"
            )
        if dataset.main_dttm_col != expected["main_dttm_col"]:
            raise SystemExit(
                f"Dataset {dataset_id} main datetime is "
                f"{dataset.main_dttm_col!r}"
            )
        owner_names = {owner.username for owner in dataset.owners}
        if "admin" not in owner_names:
            raise SystemExit(
                f"Dataset {dataset_id} is not owned by admin"
            )
        if not dataset.description:
            raise SystemExit(
                f"Dataset {dataset_id} is missing its description"
            )
        if len(dataset.columns) != expected["columns"]:
            raise SystemExit(
                f"Dataset {dataset_id} columns={len(dataset.columns)}, "
                f"expected={expected['columns']}"
            )
        metric_names = {metric.metric_name for metric in dataset.metrics}
        if "count" in metric_names:
            raise SystemExit(
                f"Dataset {dataset_id} exposes vague count metric"
            )
        if len(dataset.metrics) != expected["managed_metrics"]:
            raise SystemExit(
                f"Dataset {dataset_id} total metrics={len(dataset.metrics)}, "
                f"expected={expected['managed_metrics']}"
            )

        actual_datetime_columns = {
            column.column_name
            for column in dataset.columns
            if column.is_dttm
        }
        if actual_datetime_columns != expected["datetime_columns"]:
            raise SystemExit(
                f"Dataset {dataset_id} datetime mismatch: "
                f"actual={sorted(actual_datetime_columns)}, "
                f"expected={sorted(expected['datetime_columns'])}"
            )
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
        incomplete_metrics = [
            metric.metric_name
            for metric in dataset.metrics
            if not metric.expression or not metric.description
        ]
        if (
            missing_column_descriptions
            or missing_column_labels
            or incomplete_metrics
        ):
            raise SystemExit(
                f"Dataset {dataset_id} incomplete metadata: "
                f"column_descriptions={missing_column_descriptions}, "
                f"column_labels={missing_column_labels}, "
                f"metrics={incomplete_metrics}"
            )

        print(
            f"dataset={dataset_id}|name={dataset.table_name}|"
            f"virtual=true|columns={len(dataset.columns)}|"
            f"managed_metrics={expected['managed_metrics']}|"
            f"builtin_metrics=0|owner=admin|"
            "missing_metadata=0"
        )

    db.session.rollback()
    print("PASS|datasets=3|mode=read_only_metadata")
