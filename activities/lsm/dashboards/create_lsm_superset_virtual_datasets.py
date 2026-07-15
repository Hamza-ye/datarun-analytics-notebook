"""Create the seven checked LSM Superset virtual datasets idempotently.

MCP remains the normal creation path. This app-context installer is the
reproducible fallback when MCP virtual-SQL sampling is too slow. For a missing
dataset it first loads physical PostgreSQL view metadata, then attaches the
contracted virtual SQL. Existing datasets are verified and retain their IDs.

Required environment variable:

LSM_SUPERSET_DATABASE_ID=<confirmed datarun_meta database ID>
"""

import os
from datetime import datetime

from superset.app import create_app


SCHEMA = "lsm_work"

WORKDAY_DATASETS = {
    "lsm_submission_status_workday",
    "lsm_field_progress_workday",
    "lsm_supervision_progress_workday",
    "lsm_larvicide_reported_workday",
    "lsm_field_intervention_workday",
}

DATASETS = {
    "lsm_submission_status_workday": {
        "sql": "SELECT * FROM lsm_work.lsm_submission_status_workday",
        "description": (
            "July 2026 LSM form/team/workday readiness and production "
            "reporting status. Configured zero rows remain visible and do "
            "not imply lateness or poor performance."
        ),
    },
    "lsm_field_progress_workday": {
        "sql": "SELECT * FROM lsm_work.lsm_field_progress_workday",
        "description": (
            "July 2026 direct LSM field progress by team, target geography, "
            "and selected workday. Stable go-live snapshot and current live "
            "scope remain separate."
        ),
    },
    "lsm_supervision_progress_workday": {
        "sql": "SELECT * FROM lsm_work.lsm_supervision_progress_workday",
        "description": (
            "July 2026 supervisor/selected-field-team/workday reporting and "
            "direct-field reconciliation. Source, derived, and direct "
            "progress remain separate and are not blended into a score."
        ),
    },
    "lsm_larvicide_reported_workday": {
        "sql": "SELECT * FROM lsm_work.lsm_larvicide_reported_workday",
        "description": (
            "July 2026 reported larvicide movement quantities by supervisor, "
            "applicable selected team, workday, product, native unit, base "
            "unit, and movement. Opening/closing are supervisor-level and "
            "legitimately omit selected team. This is not an inventory "
            "balance or custody ledger."
        ),
    },
    "lsm_entomology_observation_summary": {
        "sql": "SELECT * FROM lsm_work.lsm_entomology_observation_summary",
        "description": (
            "July 2026 indoor/outdoor entomology observations with explicit "
            "phase and compatible surveillance context. It does not claim "
            "causal campaign effect."
        ),
    },
    "lsm_data_quality_issue": {
        "sql": "SELECT * FROM lsm_work.lsm_data_quality_issue",
        "description": (
            "July 2026 LSM data-quality issue rows by issue code and affected "
            "lineage key. Warnings and unresolved issues stay visible and "
            "are not blended into a score."
        ),
    },
    "lsm_field_intervention_workday": {
        "sql": (
            "SELECT field_progress_workday_key, field_team_uid, "
            "field_team_code, field_team_name, "
            "operational_supervisor_team_uid, "
            "operational_supervisor_team_code, "
            "operational_supervisor_team_name, governorate_uid, "
            "governorate_code, governorate_name, district_uid, "
            "district_code, district_name, workday_option_uid, "
            "workday_code, workday_name, workday_sort_order, "
            "workday_date, "
            "category.key AS intervention_code, "
            "category.value::bigint AS intervention_detail_count, "
            "metric_quality_status "
            "FROM lsm_work.lsm_field_progress_workday progress "
            "CROSS JOIN LATERAL jsonb_each_text("
            "progress.intervention_category_counts_json) category"
        ),
        "description": (
            "July 2026 LSM field intervention mix by field progress row and "
            "intervention code. Empty before field production is a valid "
            "state."
        ),
    },
}


def require_database_id():
    raw_value = os.environ.get("LSM_SUPERSET_DATABASE_ID")
    if not raw_value:
        raise RuntimeError("LSM_SUPERSET_DATABASE_ID is required")
    return int(raw_value)


def main():
    database_id = require_database_id()
    app = create_app()

    with app.app_context():
        from superset import security_manager
        from superset.connectors.sqla.models import SqlaTable
        from superset.extensions import db
        from superset.models.core import Database

        database = db.session.get(Database, database_id)
        if database is None:
            raise RuntimeError(f"Superset database ID {database_id} not found")
        if database.database_name != "datarun_meta":
            raise RuntimeError(
                f"database ID {database_id} is {database.database_name!r}, "
                "expected 'datarun_meta'"
            )

        admin = security_manager.find_user(username="admin")
        if admin is None:
            raise RuntimeError("Superset admin user not found")
        admin_id = admin.id
        saved = {}

        for dataset_name, spec in DATASETS.items():
            matches = (
                db.session.query(SqlaTable)
                .filter(
                    SqlaTable.database_id == database_id,
                    SqlaTable.schema == SCHEMA,
                    SqlaTable.table_name == dataset_name,
                )
                .order_by(SqlaTable.id)
                .all()
            )
            if len(matches) > 1:
                raise RuntimeError(
                    f"duplicate Superset datasets for {SCHEMA}.{dataset_name}: "
                    f"{[item.id for item in matches]}"
                )

            created = not matches
            if created:
                dataset = SqlaTable(
                    database_id=database_id,
                    schema=SCHEMA,
                    table_name=dataset_name,
                    created_by_fk=admin_id,
                    changed_by_fk=admin_id,
                )
                db.session.add(dataset)
                db.session.flush()
                # Inspect physical checked views without executing their full
                # virtual SELECT. The intervention dataset is the one
                # contracted derivation, so it needs its SQL before metadata
                # discovery.
                if dataset_name == "lsm_field_intervention_workday":
                    dataset.sql = spec["sql"]
                dataset.fetch_metadata()
            else:
                dataset = matches[0]

            if (
                dataset_name in WORKDAY_DATASETS
                and not any(
                    column.column_name == "workday_date"
                    for column in dataset.columns
                )
            ):
                # Refresh only datasets affected by the operational calendar
                # addition. Physical checked views can use cheap catalog
                # introspection; the intervention derivation must retain its
                # virtual SQL while Superset discovers the added date.
                if dataset_name != "lsm_field_intervention_workday":
                    dataset.sql = None
                else:
                    dataset.sql = spec["sql"]
                dataset.fetch_metadata()

            dataset.sql = spec["sql"]
            dataset.description = spec["description"]
            dataset.is_sqllab_view = False
            dataset.changed_by_fk = admin_id
            dataset.changed_on = datetime.utcnow()
            if hasattr(dataset, "owners"):
                dataset.owners = [admin]
            saved[dataset_name] = dataset.id
            print(
                f"dataset={dataset_name}|id={dataset.id}|"
                f"action={'created' if created else 'reused'}|"
                f"columns={len(dataset.columns)}"
            )

        db.session.commit()
        if set(saved) != set(DATASETS):
            raise RuntimeError("saved dataset map is incomplete")


if __name__ == "__main__":
    main()
