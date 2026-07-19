"""Validate saved metadata for the LSM supervision event virtual dataset.

Run inside the Superset application container. This script is read-only and
does not fetch source metadata or alter any Superset asset.
"""

from superset.app import create_app


DATASET_ID = 204
DATASET_NAME = "lsm_supervision_event_fact"

EXPECTED_DATETIME_COLUMNS = {
    "activity_start_date",
    "activity_end_date",
    "submission_created_date",
    "submission_last_modified_date",
    "start_entry_time",
    "finished_entry_time",
    "source_date",
    "workday_date",
}

EXPECTED_METRICS = {
    "supervision_submissions",
    "reported_team_entries",
    "supervisors_reporting",
    "field_teams_reported",
    "submitted_temporarily_managed_sources",
    "submitted_permanently_managed_sources",
    "submitted_initiative_managed_sources",
    "submitted_local_authority_managed_sources",
    "submitted_sources_requiring_heavy_equipment",
    "submitted_tires_collected",
    "submitted_supporting_community_teams",
    "submitted_community_participants",
}

FORBIDDEN_METRICS = {
    "count",
    "cumulative_covered_villages",
    "cumulative_remaining_villages",
    "cumulative_performance_ratio",
    "derived_covered_ratio",
}

SUBMISSION_CONTEXT_GOVERNORATE = {
    "submission_context_governorate_uid",
    "submission_context_governorate_code",
    "submission_context_governorate_name",
}

FORBIDDEN_SUBMISSION_CONTEXT_COLUMNS = {
    "submission_context_district_uid",
    "submission_context_district_code",
    "submission_context_district_name",
    "submission_context_subdistrict_uid",
    "submission_context_subdistrict_code",
    "submission_context_subdistrict_name",
}


app = create_app()

with app.app_context():
    from superset.connectors.sqla.models import SqlaTable
    from superset.extensions import db
    from superset.models.slice import Slice

    dataset = db.session.get(SqlaTable, DATASET_ID)
    if dataset is None:
        raise SystemExit(f"Dataset {DATASET_ID} not found")
    if (
        dataset.database_id != 1
        or dataset.schema != "lsm_work"
        or dataset.table_name != DATASET_NAME
    ):
        raise SystemExit(
            f"Dataset {DATASET_ID} has unexpected boundary: "
            f"{dataset.database_id}|{dataset.schema}|{dataset.table_name}"
        )
    expected_sql = f"SELECT * FROM lsm_work.{DATASET_NAME}"
    if dataset.sql != expected_sql or not dataset.is_sqllab_view:
        raise SystemExit(
            f"Dataset {DATASET_ID} has unexpected virtual SQL: "
            f"{dataset.sql!r}"
        )
    if dataset.main_dttm_col != "workday_date":
        raise SystemExit(
            f"Dataset {DATASET_ID} main datetime is "
            f"{dataset.main_dttm_col!r}"
        )
    if {owner.username for owner in dataset.owners} != {"admin"}:
        raise SystemExit(
            f"Dataset {DATASET_ID} has unexpected owners: "
            f"{[owner.username for owner in dataset.owners]}"
        )
    if not dataset.description:
        raise SystemExit(f"Dataset {DATASET_ID} is missing its description")
    if len(dataset.columns) != 89:
        raise SystemExit(
            f"Dataset {DATASET_ID} columns={len(dataset.columns)}, "
            "expected=89"
        )

    metric_names = {metric.metric_name for metric in dataset.metrics}
    if metric_names != EXPECTED_METRICS:
        raise SystemExit(
            "Metric set mismatch: "
            f"missing={sorted(EXPECTED_METRICS - metric_names)}, "
            f"extra={sorted(metric_names - EXPECTED_METRICS)}"
        )
    if metric_names & FORBIDDEN_METRICS:
        raise SystemExit(
            "Dataset exposes forbidden additive/snapshot metrics: "
            f"{sorted(metric_names & FORBIDDEN_METRICS)}"
        )

    actual_datetime_columns = {
        column.column_name
        for column in dataset.columns
        if column.is_dttm
    }
    if actual_datetime_columns != EXPECTED_DATETIME_COLUMNS:
        raise SystemExit(
            "Datetime mismatch: "
            f"actual={sorted(actual_datetime_columns)}, "
            f"expected={sorted(EXPECTED_DATETIME_COLUMNS)}"
        )

    column_by_name = {
        column.column_name: column for column in dataset.columns
    }
    missing_columns = {
        "official_initiative_parties_text",
        "operational_supervisor_person_filter_label",
        "field_team_person_filter_label",
    } - set(column_by_name)
    if missing_columns:
        raise SystemExit(
            f"Dataset missing required columns: {sorted(missing_columns)}"
        )
    invalid_source_context_dimensions = [
        name
        for name in SUBMISSION_CONTEXT_GOVERNORATE
        if not (
            column_by_name[name].groupby
            and column_by_name[name].filterable
        )
    ]
    if invalid_source_context_dimensions:
        raise SystemExit(
            "Submitting-assignment geography is not available as explicitly "
            "named source context: "
            f"{sorted(invalid_source_context_dimensions)}"
        )
    stale_submission_context = (
        FORBIDDEN_SUBMISSION_CONTEXT_COLUMNS & set(column_by_name)
    )
    if stale_submission_context:
        raise SystemExit(
            "Dataset exposes district/subdistrict context that does not "
            "belong to the submitting supervision assignment: "
            f"{sorted(stale_submission_context)}"
        )
    fabricated_target_geography = {
        "governorate_uid",
        "governorate_code",
        "governorate_name",
        "district_uid",
        "district_code",
        "district_name",
        "subdistrict_uid",
        "subdistrict_code",
        "subdistrict_name",
        "target_org_unit_uid",
        "target_org_unit_code",
        "target_org_unit_name",
    } & set(column_by_name)
    if fabricated_target_geography:
        raise SystemExit(
            "Dataset exposes fabricated selected-team target geography: "
            f"{sorted(fabricated_target_geography)}"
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
            "Dataset metadata is incomplete: "
            f"column_descriptions={missing_column_descriptions}, "
            f"column_labels={missing_column_labels}, "
            f"metrics={incomplete_metrics}"
        )

    chart_count = (
        db.session.query(Slice)
        .filter(
            Slice.datasource_type == "table",
            Slice.datasource_id == DATASET_ID,
        )
        .count()
    )
    if chart_count:
        raise SystemExit(
            f"Dataset {DATASET_ID} unexpectedly has {chart_count} charts"
        )

    db.session.rollback()
    print(
        f"dataset={DATASET_ID}|name={DATASET_NAME}|virtual=true|"
        "columns=89|managed_metrics=12|builtin_metrics=0|owner=admin|"
        "submission_assignment_governorate=dimension|"
        "selected_team_target_geography=absent|charts=0|"
        "missing_metadata=0"
    )
    print("PASS|datasets=1|mode=read_only_metadata")
