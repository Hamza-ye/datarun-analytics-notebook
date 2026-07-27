"""Create or update one dengue virtual dataset from SQL supplied on stdin.

This helper is copied into the Superset container by the operator, then run
once per tracked SQL file. It changes no dashboard or chart. The default is a
transactional dry run; set DENGUE_SUPERSET_DATASET_APPLY=1 to commit.
"""

import os
import sys
from datetime import datetime

from superset.app import create_app


APPLY = os.environ.get("DENGUE_SUPERSET_DATASET_APPLY") == "1"
DATABASE_ID = 1
SCHEMA = "dengue_work"
DATASET_ID = os.environ.get("DENGUE_SUPERSET_DATASET_ID")
DATASET_NAME = os.environ.get("DENGUE_SUPERSET_DATASET_NAME")
DESCRIPTION = os.environ.get("DENGUE_SUPERSET_DATASET_DESCRIPTION", "")
MAIN_DTTM_COL = os.environ.get("DENGUE_SUPERSET_MAIN_DTTM_COL")
REQUIRED_COLUMNS = {
    item.strip()
    for item in os.environ.get(
        "DENGUE_SUPERSET_REQUIRED_COLUMNS",
        "team_user_first_names",
    ).split(",")
    if item.strip()
}
EXPECTED_COLUMNS = int(os.environ["DENGUE_SUPERSET_EXPECTED_COLUMNS"])
EXPECTED_METRICS = int(os.environ["DENGUE_SUPERSET_EXPECTED_METRICS"])
SQL = sys.stdin.read().strip().rstrip(";")


if not DATASET_NAME:
    raise SystemExit("DENGUE_SUPERSET_DATASET_NAME is required")
if not SQL:
    raise SystemExit("Dataset SQL on stdin is empty")


COLUMN_LABELS = {
    "activity_uid": "معرف النشاط",
    "campaign_start_date": "تاريخ بدء الحملة",
    "operation_date": "تاريخ التنفيذ",
    "campaign_day": "يوم الحملة",
    "operation_lane": "مسار العمل",
    "operation_lane_name_ar": "اسم مسار العمل بالعربية",
    "operation_lane_name_en": "اسم مسار العمل بالإنجليزية",
    "operation_lane_label": "مسار العمل",
    "template_uid": "معرف النموذج",
    "event_role": "دور الحدث",
    "fogging_cycle": "دورة الرش",
    "assignment_uid": "معرف التكليف",
    "team_uid": "معرف الفريق",
    "team_code": "رمز الفريق",
    "team_name": "الفريق",
    "team_user_first_names": "أسماء مستخدمي الفريق",
    "target_org_unit_uid": "معرف الهدف",
    "target_org_unit_code": "رمز الهدف",
    "target_org_unit_name": "الهدف",
    "local_area_uid": "معرف العزلة",
    "local_area_code": "رمز العزلة",
    "local_area_name": "العزلة",
    "district_uid": "معرف المديرية",
    "district_code": "رمز المديرية",
    "district_name": "المديرية",
    "governorate_uid": "معرف المحافظة",
    "governorate_code": "رمز المحافظة",
    "governorate_name": "المحافظة",
    "planned_population": "السكان المستهدفون بالحماية",
    "longitude": "خط الطول",
    "latitude": "خط العرض",
}


def humanize(name):
    return name.replace("_", " ").strip().title()


def column_description(name):
    if name == "team_user_first_names":
        return (
            "Current app_user.first_name values attached through "
            "ref_core.team_user_occupancy, ordered by app-user UID and "
            "joined with ' / '."
        )
    if name in {
        "operation_lane_name_ar",
        "operation_lane_name_en",
        "operation_lane_label",
    }:
        return (
            "Source data_template.translations name value for the active "
            "template; the combined label joins the available ar and en "
            "values with ' / '."
        )
    if (
        DATASET_NAME == "dengue_campaign_target"
        and name == "planned_population"
    ):
        return (
            "Owner-supplied population protection target for this org unit; "
            "shared by every campaign lane. Null where no source plan was "
            "provided."
        )
    if DATASET_NAME == "dengue_campaign_target":
        return (
            f"Current assignment-backed campaign target "
            f"{humanize(name)} at one-row-per-org-unit grain."
        )
    if DATASET_NAME == "dengue_campaign_filter_scope":
        return (
            f"Assignment/reference-backed {humanize(name)} used only to "
            "populate and cascade zero-row-safe dashboard filters."
        )
    return (
        f"Dengue campaign {humanize(name)} with current team-user occupancy "
        "added only as a query-time common dimension."
    )


app = create_app()

with app.app_context():
    from superset import security_manager
    from superset.connectors.sqla.models import SqlMetric, SqlaTable
    from superset.extensions import db

    admin = security_manager.find_user(username="admin")
    if admin is None:
        raise SystemExit("Required owner admin does not exist")

    matches = (
        db.session.query(SqlaTable)
        .filter(
            SqlaTable.database_id == DATABASE_ID,
            SqlaTable.schema == SCHEMA,
            SqlaTable.table_name == DATASET_NAME,
        )
        .order_by(SqlaTable.id)
        .all()
    )
    if len(matches) > 1:
        raise SystemExit(
            f"Duplicate dataset boundary for {SCHEMA}.{DATASET_NAME}: "
            f"{[dataset.id for dataset in matches]}"
        )

    if DATASET_ID:
        dataset = db.session.get(SqlaTable, int(DATASET_ID))
        if dataset is None:
            raise SystemExit(f"Dataset {DATASET_ID} not found")
        if not matches or matches[0].id != dataset.id:
            raise SystemExit(
                f"Dataset {DATASET_ID} does not own "
                f"{SCHEMA}.{DATASET_NAME}"
            )
        action = "updated"
    else:
        if matches:
            dataset = matches[0]
            action = "reused"
        else:
            dataset = SqlaTable(
                database_id=DATABASE_ID,
                schema=SCHEMA,
                table_name=DATASET_NAME,
                created_by_fk=admin.id,
                changed_by_fk=admin.id,
            )
            db.session.add(dataset)
            db.session.flush()
            action = "created"

    if (
        dataset.database_id != DATABASE_ID
        or dataset.schema != SCHEMA
        or dataset.table_name != DATASET_NAME
    ):
        raise SystemExit(f"Dataset {dataset.id} boundary changed")

    before_metric_names = {
        metric.metric_name for metric in dataset.metrics
    }
    dataset.sql = SQL
    dataset.description = DESCRIPTION
    dataset.main_dttm_col = MAIN_DTTM_COL
    dataset.is_sqllab_view = False
    dataset.changed_by_fk = admin.id
    dataset.changed_on = datetime.utcnow()
    if hasattr(dataset, "owners"):
        dataset.owners = [admin]
    dataset.fetch_metadata()

    # Superset may create a default ``count`` metric while fetching metadata.
    # Dataset SQL replacement must preserve the existing managed metric set,
    # and the filter-only dataset intentionally has no measures.
    generated_metrics = (
        db.session.query(SqlMetric)
        .filter(
            SqlMetric.table_id == dataset.id,
            SqlMetric.metric_name.notin_(before_metric_names),
        )
        .all()
    )
    for metric in generated_metrics:
        db.session.delete(metric)
    db.session.flush()

    columns = {
        column.column_name: column for column in dataset.columns
    }
    metric_names = {
        metric.metric_name
        for metric in db.session.query(SqlMetric)
        .filter(SqlMetric.table_id == dataset.id)
        .all()
    }
    if len(columns) != EXPECTED_COLUMNS:
        raise SystemExit(
            f"Dataset {dataset.id} columns={len(columns)}, "
            f"expected={EXPECTED_COLUMNS}"
        )
    if len(metric_names) != EXPECTED_METRICS:
        raise SystemExit(
            f"Dataset {dataset.id} metrics={sorted(metric_names)}, "
            f"expected_count={EXPECTED_METRICS}"
        )
    if DATASET_ID and metric_names != before_metric_names:
        raise SystemExit(
            f"Dataset {dataset.id} managed metric names changed: "
            f"before={sorted(before_metric_names)}, "
            f"after={sorted(metric_names)}"
        )
    missing_required_columns = sorted(REQUIRED_COLUMNS - set(columns))
    if missing_required_columns:
        raise SystemExit(
            f"Dataset {dataset.id} lacks required columns: "
            f"{missing_required_columns}"
        )

    for column in dataset.columns:
        if DATASET_NAME in {
            "dengue_campaign_filter_scope",
            "dengue_campaign_target",
        }:
            column.description = column_description(column.column_name)
            if hasattr(column, "verbose_name"):
                column.verbose_name = COLUMN_LABELS.get(
                    column.column_name,
                    humanize(column.column_name),
                )
        elif column.column_name in {
            "team_user_first_names",
            "operation_lane_name_ar",
            "operation_lane_name_en",
            "operation_lane_label",
        }:
            column.description = column_description(column.column_name)
            if hasattr(column, "verbose_name"):
                column.verbose_name = COLUMN_LABELS[column.column_name]
        if MAIN_DTTM_COL and column.column_name == MAIN_DTTM_COL:
            column.is_dttm = True

    db.session.flush()
    dataset_id = dataset.id
    if not APPLY:
        db.session.rollback()
        print(
            f"dry_run_ok|dataset={dataset_id}|name={DATASET_NAME}|"
            f"action={action}|columns={EXPECTED_COLUMNS}|"
            f"metrics={EXPECTED_METRICS}"
        )
        raise SystemExit(0)

    db.session.commit()
    print(
        f"applied|dataset={dataset_id}|name={DATASET_NAME}|"
        f"action={action}|columns={EXPECTED_COLUMNS}|"
        f"metrics={EXPECTED_METRICS}"
    )
