"""Curate the LSM supervision event-fact virtual dataset.

Run inside the Superset application container. This script is idempotent and
touches only dataset ID 204. Its SQL remains a minimal SELECT * from the
materialized database owner. It does not create or update charts, dashboards,
native filters, layouts, or saved queries.

Required environment variable:

LSM_SUPERSET_DATABASE_ID=<confirmed datarun_meta database ID>
"""

import os
from datetime import datetime

from superset.app import create_app


DATASET_ID = 204
DATASET_NAME = "lsm_supervision_event_fact"
SCHEMA = "lsm_work"

PRODUCTION_ENTRY = (
    "production_classification = 'production' "
    "AND event_role = 'reported_team_entry'"
)


def metric(expression, description, d3format=""):
    return {
        "expression": expression,
        "description": description,
        "d3format": d3format,
    }


METRICS = {
    "supervision_submissions": metric(
        "COUNT(DISTINCT submission_uid) FILTER "
        "(WHERE production_classification = 'production')",
        "Distinct accepted production supervision submissions. The expression remains responsive when Team filters retain only reported-team entries.",
    ),
    "reported_team_entries": metric(
        f"COUNT(*) FILTER (WHERE {PRODUCTION_ENTRY})",
        "Submitted production reported-team entries; repeated reports remain separate source entries.",
    ),
    "supervisors_reporting": metric(
        "COUNT(DISTINCT submitting_supervisor_team_uid) FILTER "
        f"(WHERE {PRODUCTION_ENTRY})",
        "Distinct supervisors represented by submitted production team entries.",
    ),
    "field_teams_reported": metric(
        "COUNT(DISTINCT selected_field_team_uid) FILTER "
        f"(WHERE {PRODUCTION_ENTRY})",
        "Distinct selected field teams represented by submitted production team entries.",
    ),
    "submitted_temporarily_managed_sources": metric(
        "COALESCE(SUM(temporarily_managed_habitats) FILTER "
        f"(WHERE {PRODUCTION_ENTRY}), 0)",
        "Supervisor-submitted temporary source-management count at reported-team-entry grain; repeated reports remain separate.",
    ),
    "submitted_permanently_managed_sources": metric(
        "COALESCE(SUM(permanently_managed_habitats) FILTER "
        f"(WHERE {PRODUCTION_ENTRY}), 0)",
        "Supervisor-submitted permanent source-management count at reported-team-entry grain; repeated reports remain separate.",
    ),
    "submitted_initiative_managed_sources": metric(
        "COALESCE(SUM(initiatively_managed_habitats) FILTER "
        f"(WHERE {PRODUCTION_ENTRY}), 0)",
        "Supervisor-submitted sources managed through community initiatives at reported-team-entry grain.",
    ),
    "submitted_local_authority_managed_sources": metric(
        "COALESCE(SUM(local_authorities_managed_habitats) FILTER "
        f"(WHERE {PRODUCTION_ENTRY}), 0)",
        "Supervisor-submitted sources managed through local authorities at reported-team-entry grain.",
    ),
    "submitted_sources_requiring_heavy_equipment": metric(
        "COALESCE(SUM(habitats_requiring_heavy_equipment) FILTER "
        f"(WHERE {PRODUCTION_ENTRY}), 0)",
        "Supervisor-submitted sources still requiring heavy equipment at reported-team-entry grain.",
    ),
    "submitted_tires_collected": metric(
        "COALESCE(SUM(total_tires_collected) FILTER "
        f"(WHERE {PRODUCTION_ENTRY}), 0)",
        "Supervisor-submitted tires collected at reported-team-entry grain.",
    ),
    "submitted_supporting_community_teams": metric(
        "COALESCE(SUM(community_initiative_teams) FILTER "
        f"(WHERE {PRODUCTION_ENTRY}), 0)",
        "Supervisor-submitted supporting community teams at reported-team-entry grain.",
    ),
    "submitted_community_participants": metric(
        "COALESCE(SUM(community_initiative_team_members) FILTER "
        f"(WHERE {PRODUCTION_ENTRY}), 0)",
        "Supervisor-submitted participants in supporting community teams at reported-team-entry grain.",
    ),
}


DATETIME_COLUMNS = {
    "activity_start_date",
    "activity_end_date",
    "submission_created_date",
    "submission_last_modified_date",
    "start_entry_time",
    "finished_entry_time",
    "source_date",
    "workday_date",
}


DIMENSION_COLUMNS = {
    "event_role",
    "production_classification",
    "workday_option_uid",
    "workday_code",
    "workday_name",
    "workday_date",
    "recorded_creator_first_name",
    "recorded_creator_login",
    "recorded_assignment_uid",
    "submitting_supervisor_team_uid",
    "submitting_supervisor_team_code",
    "submitting_supervisor_team_name",
    "operational_supervisor_person_filter_label",
    "submission_org_unit_uid",
    "submission_org_unit_code",
    "submission_org_unit_name",
    "submission_context_governorate_uid",
    "submission_context_governorate_code",
    "submission_context_governorate_name",
    "submission_context_district_uid",
    "submission_context_district_code",
    "submission_context_district_name",
    "submission_context_subdistrict_uid",
    "submission_context_subdistrict_code",
    "submission_context_subdistrict_name",
    "selected_field_team_uid",
    "selected_field_team_code",
    "selected_field_team_name",
    "field_team_person_filter_label",
    "official_initiative_parties_text",
}


LABEL_ACRONYMS = {
    "id": "ID",
    "lsm": "LSM",
    "uid": "UID",
}


LABEL_OVERRIDES = {
    "workday_name": "Workday",
    "workday_date": "Workday Date",
    "operational_supervisor_person_filter_label": "Operational Supervisor",
    "field_team_person_filter_label": "Team",
    "submission_org_unit_name": "Submitting Assignment Organization Unit",
    "submission_context_governorate_name": (
        "Submitting Assignment Governorate Context"
    ),
    "submission_context_district_name": (
        "Submitting Assignment District Context"
    ),
    "submission_context_subdistrict_name": (
        "Submitting Assignment Subdistrict Context"
    ),
    "official_initiative_parties_text": (
        "Official/Community Supporting Parties"
    ),
    "temporarily_managed_habitats": "Temporarily Managed Sources",
    "permanently_managed_habitats": "Permanently Managed Sources",
    "initiatively_managed_habitats": (
        "Sources Managed Through Community Initiatives"
    ),
    "local_authorities_managed_habitats": (
        "Sources Managed Through Local Authorities"
    ),
    "habitats_requiring_heavy_equipment": (
        "Sources Requiring Heavy Equipment"
    ),
    "total_tires_collected": "Tires Collected",
    "community_initiative_teams": "Supporting Community Teams",
    "community_initiative_team_members": "Community Participants",
}


COLUMN_DESCRIPTIONS = {
    "event_role": (
        "Exact event role: submission root or one submitted reported-team "
        "entry. Root rows never count as team entries."
    ),
    "production_classification": (
        "Accepted classification separating production supervision evidence "
        "from confirmed training records."
    ),
    "submission_created_date": (
        "Operational creation time of the submitted supervision form."
    ),
    "submission_last_modified_date": (
        "Source submission modification time retained as submission context."
    ),
    "start_entry_time": (
        "Time the supervisor started entering the submitted form."
    ),
    "finished_entry_time": (
        "Time the supervisor finished entering the submitted form."
    ),
    "source_date": "Visit date selected in the submitted supervision form.",
    "workday_name": (
        "Campaign Workday selected in the submitted supervision form and "
        "repeated from the root onto every reported-team entry."
    ),
    "workday_date": (
        "Operational date derived from the activity start date and submitted "
        "Workday order."
    ),
    "recorded_creator_login": (
        "Login that created the submitted supervision form."
    ),
    "recorded_creator_first_name": (
        "First name resolved for the login that submitted the form."
    ),
    "operational_supervisor_person_filter_label": (
        "Submitting supervisor label with current occupant first names and "
        "stable team code."
    ),
    "field_team_person_filter_label": (
        "Selected field-team label with current occupant first names and "
        "stable team code; null on submission-root rows."
    ),
    "submission_org_unit_name": (
        "Organization unit recorded on the submitting supervisor assignment. "
        "It is not the selected field team's target location."
    ),
    "submission_context_governorate_name": (
        "Governorate resolved from the submitting assignment's recorded "
        "organization unit; not a conformed field-target geography filter."
    ),
    "submission_context_district_name": (
        "District resolved from the submitting assignment's recorded "
        "organization unit; not the selected team's complete target scope."
    ),
    "submission_context_subdistrict_name": (
        "Subdistrict resolved from the submitting assignment's recorded "
        "organization unit; not the selected team's complete target scope."
    ),
    "cumulative_covered_villages": (
        "Supervisor-submitted cumulative covered locations for one team and "
        "Workday. Do not sum across Workdays or repeated reports."
    ),
    "cumulative_remaining_villages": (
        "Supervisor-submitted cumulative remaining locations for one team and "
        "Workday. Do not sum across Workdays or repeated reports."
    ),
    "cumulative_performance_ratio": (
        "Supervisor-submitted cumulative performance percentage for one team "
        "and Workday. Do not average or sum across teams or Workdays."
    ),
    "temporarily_managed_habitats": (
        "Supervisor-submitted temporary source-management count for this "
        "reported-team entry."
    ),
    "permanently_managed_habitats": (
        "Supervisor-submitted permanent source-management count for this "
        "reported-team entry."
    ),
    "initiatively_managed_habitats": (
        "Supervisor-submitted sources managed through community initiatives "
        "for this reported-team entry."
    ),
    "local_authorities_managed_habitats": (
        "Supervisor-submitted sources managed through local authorities for "
        "this reported-team entry."
    ),
    "habitats_requiring_heavy_equipment": (
        "Supervisor-submitted sources still requiring heavy equipment for "
        "this reported-team entry."
    ),
    "total_tires_collected": (
        "Supervisor-submitted tires collected for this reported-team entry."
    ),
    "community_initiative_teams": (
        "Supervisor-submitted supporting community teams for this "
        "reported-team entry."
    ),
    "community_initiative_team_members": (
        "Supervisor-submitted participants in supporting community teams for "
        "this reported-team entry."
    ),
    "official_initiative_parties_text": (
        "Official or community supporting parties exactly as submitted in "
        "the mandatory free-text field; not an option set or multi-select."
    ),
}


def label_for(name):
    if name in LABEL_OVERRIDES:
        return LABEL_OVERRIDES[name]
    return " ".join(
        LABEL_ACRONYMS.get(part, part.capitalize())
        for part in name.split("_")
    )


def description_for(name):
    if name in COLUMN_DESCRIPTIONS:
        return COLUMN_DESCRIPTIONS[name]
    plain = name.replace("_", " ")
    if name.endswith("_canonical_element_id"):
        return (
            f"Canonical element identity resolving {plain[:-21]} from the "
            "submitted supervision template."
        )
    if name.endswith("_key"):
        return f"Stable technical key for {plain[:-4]} at event grain."
    if name.endswith("_uid"):
        return f"Stable DataRun UID for {plain[:-4]} at event grain."
    if name.endswith("_code"):
        return f"Source or resolved code for {plain[:-5]} at event grain."
    if name.endswith("_name"):
        return f"Readable name for {plain[:-5]} at event grain."
    if name.endswith("_count"):
        return f"Count of {plain[:-6]} retained at event grain."
    if name.endswith("_date") or name.endswith("_time"):
        return (
            f"Operational {plain} at event grain; not Airbyte extraction or "
            "event/tall transformation time."
        )
    if name.endswith("_order") or name.endswith("_index"):
        return f"Ordering value for {plain} at event grain."
    return f"LSM supervision {plain} retained at exact event grain."


def require_database_id():
    raw_value = os.environ.get("LSM_SUPERSET_DATABASE_ID")
    if not raw_value:
        raise RuntimeError("LSM_SUPERSET_DATABASE_ID is required")
    database_id = int(raw_value)
    if database_id <= 0:
        raise RuntimeError("LSM_SUPERSET_DATABASE_ID must be positive")
    return database_id


def set_if_present(obj, attribute, value):
    if hasattr(obj, attribute):
        setattr(obj, attribute, value)


def main():
    database_id = require_database_id()
    app = create_app()

    with app.app_context():
        from superset import security_manager
        from superset.connectors.sqla.models import SqlMetric, SqlaTable
        from superset.extensions import db
        from superset.models.core import Database

        database = db.session.get(Database, database_id)
        if database is None:
            raise RuntimeError(
                f"Superset database ID {database_id} not found"
            )
        if database.database_name != "datarun_meta":
            raise RuntimeError(
                f"database ID {database_id} is {database.database_name!r}, "
                "expected 'datarun_meta'"
            )

        admin = security_manager.find_user(username="admin")
        if admin is None:
            raise RuntimeError("Superset admin user not found")

        dataset = db.session.get(SqlaTable, DATASET_ID)
        if dataset is None:
            raise RuntimeError(f"dataset {DATASET_ID} not found")
        if (
            dataset.database_id != database_id
            or dataset.schema != SCHEMA
            or dataset.table_name != DATASET_NAME
        ):
            raise RuntimeError(
                f"dataset {DATASET_ID} has unexpected boundary: "
                f"{dataset.database_id}|{dataset.schema}|{dataset.table_name}"
            )

        dataset.sql = f"SELECT * FROM {SCHEMA}.{DATASET_NAME}"
        dataset.is_sqllab_view = True
        dataset.description = (
            "Exact active July 2026 supervision-form event fact. One row is "
            "one submission root or one reported-team entry. Submitted "
            "supervisor values remain source-visible without latest-report "
            "selection, field reconciliation, or fabricated team geography."
        )
        dataset.main_dttm_col = "workday_date"
        dataset.changed_by_fk = admin.id
        dataset.changed_on = datetime.utcnow()
        if hasattr(dataset, "owners"):
            dataset.owners = [admin]

        metadata_result = dataset.fetch_metadata()
        column_names = {column.column_name for column in dataset.columns}
        if len(column_names) != 95:
            raise RuntimeError(
                f"{DATASET_NAME} columns={len(column_names)}, expected=95"
            )
        missing_datetime = DATETIME_COLUMNS - column_names
        if missing_datetime:
            raise RuntimeError(
                f"missing datetime columns: {sorted(missing_datetime)}"
            )

        missing_descriptions = []
        missing_labels = []
        for column in dataset.columns:
            column.description = description_for(column.column_name)
            set_if_present(
                column, "verbose_name", label_for(column.column_name)
            )
            column.is_dttm = column.column_name in DATETIME_COLUMNS
            is_dimension = column.column_name in DIMENSION_COLUMNS
            column.groupby = is_dimension
            column.filterable = is_dimension
            if not column.description:
                missing_descriptions.append(column.column_name)
            if (
                hasattr(column, "verbose_name")
                and not column.verbose_name
            ):
                missing_labels.append(column.column_name)

        existing_metrics = {
            item.metric_name: item for item in dataset.metrics
        }
        for metric_name, item in existing_metrics.items():
            if metric_name not in METRICS:
                db.session.delete(item)
        for metric_name, metric_spec in METRICS.items():
            item = existing_metrics.get(metric_name)
            if item is None:
                item = SqlMetric(
                    metric_name=metric_name,
                    table_id=dataset.id,
                )
                db.session.add(item)
            item.expression = metric_spec["expression"]
            item.description = metric_spec["description"]
            item.d3format = metric_spec["d3format"]
            set_if_present(item, "verbose_name", label_for(metric_name))

        db.session.flush()
        if missing_descriptions or missing_labels:
            raise RuntimeError(
                "incomplete metadata: "
                f"descriptions={missing_descriptions}, "
                f"labels={missing_labels}"
            )

        db.session.commit()
        print(
            f"dataset={DATASET_NAME}|id={dataset.id}|"
            "action=updated|virtual=true|"
            f"sql={dataset.sql}|columns={len(dataset.columns)}|"
            f"managed_metrics={len(METRICS)}|"
            f"metadata_added={len(metadata_result.added)}|"
            f"metadata_removed={len(metadata_result.removed)}|"
            f"metadata_modified={len(metadata_result.modified)}|"
            "missing_col_desc=0|missing_col_label=0|owner=admin"
        )


if __name__ == "__main__":
    main()
