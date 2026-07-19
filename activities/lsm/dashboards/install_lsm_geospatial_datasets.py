"""Create and curate the two LSM target-location map virtual datasets.

Run inside the Superset application container. The script is idempotent and
touches only the two datasets named below. It does not create or update charts,
dashboards, native filters, layouts, or saved queries.

Required environment variable:

LSM_SUPERSET_DATABASE_ID=<confirmed datarun_meta database ID>

Optional bounded update:

LSM_GEOSPATIAL_FIELD_ONLY=1
"""

import os
from datetime import datetime

from superset.app import create_app


SCHEMA = "lsm_work"

FIELD_DATASET = "lsm_field_observation_location_map"
INTERVENTION_DATASET = "lsm_intervention_location_map"
FIELD_ONLY = os.environ.get("LSM_GEOSPATIAL_FIELD_ONLY") == "1"

FIELD_SQL = """
SELECT
    fact.field_event_key,
    fact.submission_uid,
    fact.event_id,
    fact.workday_code,
    fact.workday_name,
    fact.workday_sort_order,
    fact.workday_date,
    fact.planned_workday_order,
    fact.planned_workday_name,
    fact.planned_workday_date,
    fact.recorded_assignment_uid,
    fact.operational_supervisor_person_filter_label,
    fact.field_team_person_filter_label,
    fact.target_org_unit_uid,
    fact.target_org_unit_code,
    fact.target_org_unit_name,
    fact.governorate_name,
    fact.district_name,
    fact.subdistrict_name,
    fact.breeding_source_type_code,
    fact.breeding_source_type_name,
    fact.breeding_source_type_name_ar,
    fact.breeding_source_length_code,
    fact.breeding_source_length_name,
    fact.breeding_source_length_sort_order,
    fact.breeding_source_width_code,
    fact.breeding_source_width_name,
    fact.breeding_source_width_sort_order,
    fact.breeding_source_depth_code,
    fact.breeding_source_depth_name,
    fact.breeding_source_depth_sort_order,
    fact.reported_breeding_source_count,
    fact.larval_presence_flag,
    fact.intervention_type_item_count,
    point.longitude,
    point.latitude
FROM lsm_work.lsm_field_event_fact AS fact
JOIN ref_core.platform_org_unit_point AS point
  ON point.org_unit_uid = fact.target_org_unit_uid
WHERE fact.production_classification = 'production'
  AND fact.event_role = 'breeding_source_inspection'
""".strip()

INTERVENTION_SQL = """
SELECT
    selection.field_intervention_selection_key,
    selection.field_event_key,
    selection.submission_uid,
    selection.event_id,
    selection.workday_code,
    selection.workday_name,
    selection.workday_sort_order,
    selection.workday_date,
    selection.planned_workday_order,
    selection.planned_workday_name,
    selection.planned_workday_date,
    selection.recorded_assignment_uid,
    selection.operational_supervisor_person_filter_label,
    selection.field_team_person_filter_label,
    selection.target_org_unit_uid,
    selection.target_org_unit_code,
    selection.target_org_unit_name,
    selection.governorate_name,
    selection.district_name,
    selection.subdistrict_name,
    selection.breeding_source_type_code,
    selection.breeding_source_type_name,
    selection.breeding_source_type_name_ar,
    selection.intervention_type_option_uid,
    selection.intervention_type_code,
    selection.intervention_type_sort_order,
    selection.intervention_type_name_en,
    selection.intervention_type_name_ar,
    selection.selected_inspection_count,
    point.longitude,
    point.latitude
FROM lsm_work.lsm_field_intervention_selection AS selection
JOIN ref_core.platform_org_unit_point AS point
  ON point.org_unit_uid = selection.target_org_unit_uid
""".strip()


def metric(expression, description, d3format=""):
    return {
        "expression": expression,
        "description": description,
        "d3format": d3format,
    }


COMMON_DIMENSIONS = {
    "workday_code",
    "workday_name",
    "workday_date",
    "planned_workday_name",
    "planned_workday_date",
    "recorded_assignment_uid",
    "operational_supervisor_person_filter_label",
    "field_team_person_filter_label",
    "target_org_unit_uid",
    "target_org_unit_code",
    "target_org_unit_name",
    "governorate_name",
    "district_name",
    "subdistrict_name",
    "breeding_source_type_code",
    "breeding_source_type_name",
    "breeding_source_type_name_ar",
    "longitude",
    "latitude",
}

DATASETS = {
    FIELD_DATASET: {
        "sql": FIELD_SQL,
        "description": (
            "Production breeding-source inspections located at the recorded "
            "campaign target organization unit. Coordinates locate the target "
            "village/location, not the individual breeding source."
        ),
        "grain": "production breeding-source inspection",
        "expected_columns": 36,
        "datetime_columns": {"workday_date", "planned_workday_date"},
        "dimensions": COMMON_DIMENSIONS
        | {
            "breeding_source_length_code",
            "breeding_source_length_name",
            "breeding_source_width_code",
            "breeding_source_width_name",
            "breeding_source_depth_code",
            "breeding_source_depth_name",
            "large_source_screening_category",
            "large_source_screening_category_ar",
            "large_source_screening_rule_en",
            "large_source_screening_rule_ar",
            "larval_presence_flag",
        },
        "calculated_columns": {
            "large_source_screening_category": {
                "expression": (
                    "CASE "
                    "WHEN ("
                    "(CASE WHEN breeding_source_length_sort_order = 3 "
                    "THEN 1 ELSE 0 END) + "
                    "(CASE WHEN breeding_source_width_sort_order = 3 "
                    "THEN 1 ELSE 0 END) + "
                    "(CASE WHEN breeding_source_depth_sort_order = 3 "
                    "THEN 1 ELSE 0 END)"
                    ") >= 2 THEN 'Multiple large dimensions' "
                    "WHEN breeding_source_length_sort_order = 3 "
                    "OR breeding_source_width_sort_order = 3 "
                    "THEN 'Large footprint' "
                    "WHEN breeding_source_depth_sort_order = 3 "
                    "THEN 'Deep source' "
                    "WHEN breeding_source_length_sort_order IS NOT NULL "
                    "AND breeding_source_width_sort_order IS NOT NULL "
                    "AND breeding_source_depth_sort_order IS NOT NULL "
                    "THEN 'No large dimension' "
                    "END"
                ),
                "description": (
                    "Operational screening from the submitted categorical "
                    "size bands. It identifies sources for review and does "
                    "not confirm an exact size or heavy-equipment need."
                ),
                "verbose_name": "Large-Source Screening",
            },
            "large_source_screening_category_ar": {
                "expression": (
                    "CASE "
                    "WHEN ("
                    "(CASE WHEN breeding_source_length_sort_order = 3 "
                    "THEN 1 ELSE 0 END) + "
                    "(CASE WHEN breeding_source_width_sort_order = 3 "
                    "THEN 1 ELSE 0 END) + "
                    "(CASE WHEN breeding_source_depth_sort_order = 3 "
                    "THEN 1 ELSE 0 END)"
                    ") >= 2 THEN 'أكثر من بُعد كبير' "
                    "WHEN breeding_source_length_sort_order = 3 "
                    "OR breeding_source_width_sort_order = 3 "
                    "THEN 'طول أو عرض كبير' "
                    "WHEN breeding_source_depth_sort_order = 3 "
                    "THEN 'مصدر عميق' "
                    "WHEN breeding_source_length_sort_order IS NOT NULL "
                    "AND breeding_source_width_sort_order IS NOT NULL "
                    "AND breeding_source_depth_sort_order IS NOT NULL "
                    "THEN 'لا توجد أبعاد كبيرة' "
                    "END"
                ),
                "description": (
                    "Arabic operational label for the mutually exclusive "
                    "large-source screening category."
                ),
                "verbose_name": "Large-Source Screening (Arabic)",
            },
            "large_source_screening_rule_en": {
                "expression": (
                    "CASE "
                    "WHEN ("
                    "(CASE WHEN breeding_source_length_sort_order = 3 "
                    "THEN 1 ELSE 0 END) + "
                    "(CASE WHEN breeding_source_width_sort_order = 3 "
                    "THEN 1 ELSE 0 END) + "
                    "(CASE WHEN breeding_source_depth_sort_order = 3 "
                    "THEN 1 ELSE 0 END)"
                    ") >= 2 THEN "
                    "'At least two of: length >10 m, width >10 m, "
                    "depth >2 m' "
                    "WHEN breeding_source_length_sort_order = 3 "
                    "OR breeding_source_width_sort_order = 3 "
                    "THEN 'Length >10 m or width >10 m' "
                    "WHEN breeding_source_depth_sort_order = 3 "
                    "THEN 'Depth >2 m, without a large footprint' "
                    "WHEN breeding_source_length_sort_order IS NOT NULL "
                    "AND breeding_source_width_sort_order IS NOT NULL "
                    "AND breeding_source_depth_sort_order IS NOT NULL "
                    "THEN 'None of those highest bands' "
                    "END"
                ),
                "description": (
                    "Concise English rule explaining the assigned "
                    "large-source screening category."
                ),
                "verbose_name": "Screening Rule (English)",
                "filterable": False,
            },
            "large_source_screening_rule_ar": {
                "expression": (
                    "CASE "
                    "WHEN ("
                    "(CASE WHEN breeding_source_length_sort_order = 3 "
                    "THEN 1 ELSE 0 END) + "
                    "(CASE WHEN breeding_source_width_sort_order = 3 "
                    "THEN 1 ELSE 0 END) + "
                    "(CASE WHEN breeding_source_depth_sort_order = 3 "
                    "THEN 1 ELSE 0 END)"
                    ") >= 2 THEN "
                    "'بُعدان كبيران أو أكثر: الطول أكبر من 10 م، أو العرض "
                    "أكبر من 10 م، أو العمق أكبر من 2 م' "
                    "WHEN breeding_source_length_sort_order = 3 "
                    "OR breeding_source_width_sort_order = 3 "
                    "THEN 'الطول أو العرض أكبر من 10 م' "
                    "WHEN breeding_source_depth_sort_order = 3 "
                    "THEN 'العمق أكبر من 2 م، دون طول أو عرض أكبر من 10 م' "
                    "WHEN breeding_source_length_sort_order IS NOT NULL "
                    "AND breeding_source_width_sort_order IS NOT NULL "
                    "AND breeding_source_depth_sort_order IS NOT NULL "
                    "THEN 'لا يقع أي بُعد ضمن الفئات الكبيرة أعلاه' "
                    "END"
                ),
                "description": (
                    "Concise Arabic rule explaining the assigned "
                    "large-source screening category."
                ),
                "verbose_name": "Screening Rule (Arabic)",
                "filterable": False,
            },
        },
        "metrics": {
            "mapped_breeding_source_inspections": metric(
                "COUNT(DISTINCT field_event_key)",
                "Distinct production breeding-source inspections mapped to "
                "their campaign target location.",
            ),
            "mapped_target_locations_observed": metric(
                "COUNT(DISTINCT target_org_unit_uid)",
                "Distinct target locations with a mapped production "
                "breeding-source inspection.",
            ),
            "mapped_reported_breeding_sources": metric(
                "COALESCE(SUM(reported_breeding_source_count), 0)",
                "Submitted breeding-source count across mapped production "
                "inspection records.",
            ),
            "mapped_size_applicable_inspections": metric(
                "COUNT(DISTINCT field_event_key) FILTER (WHERE "
                "breeding_source_length_sort_order IS NOT NULL "
                "AND breeding_source_width_sort_order IS NOT NULL "
                "AND breeding_source_depth_sort_order IS NOT NULL)",
                "Mapped production inspections with complete applicable "
                "submitted length, width, and depth bands.",
            ),
            "mapped_larval_positive_inspections": metric(
                "COUNT(DISTINCT field_event_key) FILTER "
                "(WHERE larval_presence_flag)",
                "Mapped production inspections with recorded larval presence.",
            ),
        },
    },
    INTERVENTION_DATASET: {
        "sql": INTERVENTION_SQL,
        "description": (
            "Selected field intervention types located at the recorded "
            "campaign target organization unit. One row is one inspection and "
            "one selected intervention option. Coordinates locate the target "
            "village/location, not the individual intervention."
        ),
        "grain": "production inspection and selected intervention option",
        "expected_columns": 31,
        "datetime_columns": {"workday_date", "planned_workday_date"},
        "dimensions": COMMON_DIMENSIONS
        | {
            "intervention_type_option_uid",
            "intervention_type_code",
            "intervention_type_name_en",
            "intervention_type_name_ar",
            "intervention_type_display_name",
        },
        "calculated_columns": {
            "intervention_type_display_name": {
                "expression": (
                    "CASE intervention_type_code "
                    "WHEN 'temporary' THEN "
                    "'Temporary Source Management (Drainage)' "
                    "WHEN 'permanent' THEN "
                    "'Permanent Source Management (Filling/Removal)' "
                    "WHEN 'larviciding' THEN 'Larvicide Application' "
                    "ELSE intervention_type_name_en END"
                ),
                "description": (
                    "Operational English label derived from the stable "
                    "submitted intervention option code."
                ),
                "verbose_name": "Intervention Type",
            },
        },
        "metrics": {
            "mapped_intervention_selections": metric(
                "COALESCE(SUM(selected_inspection_count), 0)",
                "Selected inspection/intervention pairs mapped to campaign "
                "target locations. One inspection may select multiple types.",
            ),
            "mapped_inspections_with_selected_intervention": metric(
                "COUNT(DISTINCT field_event_key)",
                "Distinct mapped inspections with at least one selected "
                "intervention type.",
            ),
            "mapped_target_locations_with_intervention": metric(
                "COUNT(DISTINCT target_org_unit_uid)",
                "Distinct mapped target locations with a selected field "
                "intervention type.",
            ),
        },
    },
}


LABEL_OVERRIDES = {
    "workday_name": "Workday",
    "workday_date": "Workday Date",
    "planned_workday_name": "Planned Workday",
    "planned_workday_date": "Planned Workday Date",
    "operational_supervisor_person_filter_label": "Operational Supervisor",
    "field_team_person_filter_label": "Team",
    "target_org_unit_name": "Target Location",
    "governorate_name": "Governorate",
    "district_name": "District",
    "subdistrict_name": "Subdistrict",
    "breeding_source_type_name": "Breeding Source Type",
    "breeding_source_type_name_ar": "Breeding Source Type (Arabic)",
    "breeding_source_length_name": "Length Band",
    "breeding_source_width_name": "Width Band",
    "breeding_source_depth_name": "Depth Band",
    "intervention_type_name_en": "Intervention Type (English)",
    "intervention_type_name_ar": "Intervention Type (Arabic)",
    "longitude": "Target Longitude",
    "latitude": "Target Latitude",
    "mapped_breeding_source_inspections": "Breeding-Source Inspections",
    "mapped_target_locations_observed": "Target Locations Observed",
    "mapped_reported_breeding_sources": "Reported Breeding Sources",
    "mapped_size_applicable_inspections": "Size-Applicable Inspections",
    "mapped_larval_positive_inspections": "Larval-Positive Inspections",
    "mapped_intervention_selections": "Intervention Selections",
    "mapped_inspections_with_selected_intervention": (
        "Inspections With Selected Intervention"
    ),
    "mapped_target_locations_with_intervention": (
        "Target Locations With Intervention"
    ),
}

COLUMN_DESCRIPTIONS = {
    "workday_name": "Campaign Workday selected in the submitted field form.",
    "workday_date": (
        "Operational date derived from activity start date and submitted "
        "Workday order."
    ),
    "planned_workday_name": (
        "Campaign Workday planned on the recorded target assignment."
    ),
    "planned_workday_date": (
        "Planned calendar date derived from activity start date and assignment "
        "day order."
    ),
    "operational_supervisor_person_filter_label": (
        "Management-readable operational supervisor and stable team code."
    ),
    "field_team_person_filter_label": (
        "Management-readable field team and stable team code."
    ),
    "target_org_unit_name": (
        "Campaign target location recorded for the submitted field work."
    ),
    "governorate_name": "Governorate containing the recorded target location.",
    "district_name": "District containing the recorded target location.",
    "subdistrict_name": "Subdistrict containing the recorded target location.",
    "breeding_source_type_name": "Readable submitted breeding-source type.",
    "breeding_source_type_name_ar": (
        "Arabic label for the submitted breeding-source type."
    ),
    "breeding_source_length_name": (
        "Submitted categorical source length band; not an exact measurement."
    ),
    "breeding_source_width_name": (
        "Submitted categorical source width band; not an exact measurement."
    ),
    "breeding_source_depth_name": (
        "Submitted categorical source depth band; not an exact measurement."
    ),
    "intervention_type_name_en": (
        "Checked English label for the selected intervention option."
    ),
    "intervention_type_name_ar": (
        "Checked Arabic label for the selected intervention option."
    ),
    "longitude": (
        "Longitude of the campaign target organization unit in WGS84; not an "
        "individual breeding-source coordinate."
    ),
    "latitude": (
        "Latitude of the campaign target organization unit in WGS84; not an "
        "individual breeding-source coordinate."
    ),
}


def label_for(name):
    if name in LABEL_OVERRIDES:
        return LABEL_OVERRIDES[name]
    acronyms = {"id": "ID", "uid": "UID", "lsm": "LSM"}
    return " ".join(
        acronyms.get(part, part.capitalize()) for part in name.split("_")
    )


def description_for(name, grain):
    if name in COLUMN_DESCRIPTIONS:
        return COLUMN_DESCRIPTIONS[name]
    plain = name.replace("_", " ")
    if name.endswith("_key"):
        return f"Stable technical key for {plain[:-4]} at {grain} grain."
    if name.endswith("_uid"):
        return f"Stable DataRun UID for {plain[:-4]} at {grain} grain."
    if name.endswith("_code"):
        return f"Source or resolved code for {plain[:-5]} at {grain} grain."
    if name.endswith("_name"):
        return f"Readable name for {plain[:-5]} at {grain} grain."
    if name.endswith("_count"):
        return f"Count of {plain[:-6]} at {grain} grain."
    if name.endswith("_flag"):
        return f"Submitted boolean for {plain[:-5]} at {grain} grain."
    if name.endswith("_order"):
        return f"Stable ordering value for {plain[:-6]} at {grain} grain."
    return f"LSM {plain} retained at {grain} grain."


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
        from superset.connectors.sqla.models import (
            SqlaTable,
            SqlMetric,
            TableColumn,
        )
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

        saved = {}
        selected_datasets = (
            {FIELD_DATASET: DATASETS[FIELD_DATASET]}
            if FIELD_ONLY
            else DATASETS
        )
        for dataset_name, spec in selected_datasets.items():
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
                    f"duplicate datasets for {SCHEMA}.{dataset_name}: "
                    f"{[dataset.id for dataset in matches]}"
                )

            created = not matches
            if created:
                dataset = SqlaTable(
                    database_id=database_id,
                    schema=SCHEMA,
                    table_name=dataset_name,
                    created_by_fk=admin.id,
                    changed_by_fk=admin.id,
                )
                db.session.add(dataset)
                db.session.flush()
            else:
                dataset = matches[0]

            dataset.sql = spec["sql"]
            dataset.is_sqllab_view = True
            dataset.description = spec["description"]
            dataset.main_dttm_col = "workday_date"
            dataset.changed_by_fk = admin.id
            dataset.changed_on = datetime.utcnow()
            if hasattr(dataset, "owners"):
                dataset.owners = [admin]

            metadata_result = dataset.fetch_metadata()
            physical_columns = {
                column.column_name
                for column in dataset.columns
                if not column.expression
            }
            expected_physical = spec["expected_columns"]
            if len(physical_columns) != expected_physical:
                raise RuntimeError(
                    f"{dataset_name} physical columns={len(physical_columns)}, "
                    f"expected={expected_physical}"
                )

            existing_columns = {
                column.column_name: column for column in dataset.columns
            }
            for column_name, column_spec in spec[
                "calculated_columns"
            ].items():
                column = existing_columns.get(column_name)
                if column is None:
                    column = TableColumn(
                        column_name=column_name,
                        type="VARCHAR",
                        table=dataset,
                    )
                    db.session.add(column)
                column.expression = column_spec["expression"]
                column.description = column_spec["description"]
                set_if_present(
                    column, "verbose_name", column_spec["verbose_name"]
                )
                column.groupby = column_spec.get("groupby", True)
                column.filterable = column_spec.get("filterable", True)
                column.is_dttm = False

            for column in dataset.columns:
                if column.column_name in spec["calculated_columns"]:
                    continue
                column.description = description_for(
                    column.column_name, spec["grain"]
                )
                set_if_present(
                    column, "verbose_name", label_for(column.column_name)
                )
                column.is_dttm = (
                    column.column_name in spec["datetime_columns"]
                )
                is_dimension = column.column_name in spec["dimensions"]
                column.groupby = is_dimension
                column.filterable = is_dimension

            existing_metrics = {
                item.metric_name: item for item in dataset.metrics
            }
            for metric_name, item in existing_metrics.items():
                if metric_name not in spec["metrics"]:
                    db.session.delete(item)
            for metric_name, metric_spec in spec["metrics"].items():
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
            saved[dataset_name] = dataset.id
            print(
                f"dataset={dataset_name}|id={dataset.id}|"
                f"action={'created' if created else 'updated'}|virtual=true|"
                f"physical_columns={expected_physical}|"
                f"calculated_columns={len(spec['calculated_columns'])}|"
                f"managed_metrics={len(spec['metrics'])}|"
                f"metadata_added={len(metadata_result.added)}|"
                f"metadata_removed={len(metadata_result.removed)}|"
                f"metadata_modified={len(metadata_result.modified)}"
            )

        db.session.commit()
        print(
            "dataset_ids="
            + ",".join(
                f"{name}:{saved[name]}" for name in sorted(saved)
            )
        )


if __name__ == "__main__":
    main()
