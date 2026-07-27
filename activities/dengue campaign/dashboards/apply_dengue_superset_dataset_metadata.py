"""Apply the checked metadata contract to the three dengue Superset datasets."""

from superset.app import create_app


DATASETS = {
    207: {
        "name": "dengue_campaign_event",
        "grain": "one active non-test submission event",
        "description": (
            "Atomic Al Jawf dengue campaign observations: one active non-test "
            "submission event, with root answers copied onto repeat roles and "
            "no aggregate materialization. Current team-user first names are "
            "joined at query time through ref_core.team_user_occupancy."
        ),
        "main_dttm_col": "operation_timestamp",
        "datetime_columns": {
            "campaign_start_date",
            "operation_timestamp",
            "operation_date",
        },
        "metrics": [
            (
                "submission_roots",
                "COUNT(DISTINCT CASE WHEN event_type = 'root' "
                "THEN submission_uid END)",
                "Source submissions, counted only from root event rows.",
                "",
                "الاستمارات المرسلة",
            ),
            (
                "total_indoor_houses_sprayed",
                "COALESCE(SUM(CASE WHEN event_role = 'spray_worker' "
                "THEN indoor_houses_sprayed END), 0)",
                "Source-reported houses sprayed on indoor worker-detail rows.",
                ",d",
                "المنازل المرشوشة داخلياً",
            ),
            (
                "total_outdoor_reported_area_m2",
                "COALESCE(SUM(CASE WHEN event_role = 'fogged_area' "
                "THEN outdoor_reported_area_m2 END), 0)",
                "Outdoor rectangular area from submitted length × width, in square metres.",
                ",.2f",
                "مساحة الرش الخارجي المبلغ عنها (م²)",
            ),
            (
                "total_larval_habitats_reported",
                "COALESCE(SUM(CASE WHEN event_role = 'larval_habitat' "
                "THEN larval_habitat_count END), 0)",
                "Source-reported breeding-habitat count on larval-control detail rows.",
                ",d",
                "مصادر التوالد المبلغ عنها",
            ),
            (
                "indoor_buildings_inspected",
                "COUNT(DISTINCT CASE WHEN operation_lane = 'indoor_entomology' "
                "AND event_type = 'root' THEN submission_uid END)",
                "Distinct indoor-entomology root submissions, used as inspected buildings.",
                ",d",
                "المباني المفحوصة داخلياً",
            ),
            (
                "total_indoor_habitats_explored",
                "COALESCE(SUM(CASE WHEN event_role = 'indoor_habitat' "
                "THEN indoor_habitats_explored END), 0)",
                "Submitted explored indoor habitat count.",
                ",d",
                "المصادر الداخلية المستكشفة",
            ),
            (
                "total_indoor_habitats_positive_any_mosquito",
                "COALESCE(SUM(CASE WHEN event_role = 'indoor_habitat' "
                "THEN indoor_habitats_positive_any_mosquito END), 0)",
                "Submitted indoor habitat count positive for any mosquito larvae.",
                ",d",
                "المصادر الداخلية الإيجابية لأي بعوض",
            ),
            (
                "reported_indoor_habitat_positivity_ratio",
                "COALESCE(SUM(CASE WHEN event_role = 'indoor_habitat' "
                "THEN indoor_habitats_positive_any_mosquito END) / "
                "NULLIF(SUM(CASE WHEN event_role = 'indoor_habitat' "
                "THEN indoor_habitats_explored END), 0), 0)",
                "Positive indoor habitats for any mosquito larvae divided by explored habitats; not WHO House Index.",
                ".2%",
                "نسبة إيجابية المصادر الداخلية المبلغ عنها",
            ),
            (
                "total_adult_mosquitoes_collected",
                "COALESCE(SUM(CASE WHEN event_role = 'adult_classification' "
                "THEN adult_mosquitoes_collected END), 0)",
                "Source-reported adult mosquitoes collected.",
                ",d",
                "البعوض البالغ المجموع",
            ),
            (
                "total_outdoor_habitats_reported",
                "COALESCE(SUM(CASE WHEN event_role = 'outdoor_habitat' "
                "THEN outdoor_habitat_count END), 0)",
                "Source-reported outdoor habitat count.",
                ",d",
                "المصادر الخارجية المبلغ عنها",
            ),
        ],
    },
    208: {
        "name": "dengue_indoor_target_cycle",
        "grain": "one planned indoor target and fogging cycle",
        "description": (
            "Zero-row-safe indoor fogging plan and observed coverage: 57 "
            "planned targets crossed with cycles 1-3, current team context, "
            "query-time observed worker totals, and current team-user first "
            "names."
        ),
        "main_dttm_col": "cycle_start_date",
        "datetime_columns": {
            "campaign_start_date",
            "cycle_start_date",
            "cycle_end_date",
        },
        "metrics": [
            (
                "unique_planned_houses",
                "SUM(planned_houses) / "
                "NULLIF(COUNT(DISTINCT fogging_cycle), 0)",
                "Unique planned houses across the selected cycles; each target plan repeats independently by cycle.",
                ",d",
                "المنازل المخططة الفريدة",
            ),
            (
                "planned_house_visits",
                "SUM(planned_houses)",
                "Planned target-house-cycle visits in the selected cycles.",
                ",d",
                "زيارات المنازل المخططة",
            ),
            (
                "observed_house_visits",
                "COALESCE(SUM(observed_houses_sprayed), 0)",
                "Source-reported houses sprayed in the selected target-cycle rows.",
                ",d",
                "زيارات المنازل المنفذة",
            ),
            (
                "indoor_house_coverage",
                "COALESCE(SUM(observed_houses_sprayed) / "
                "NULLIF(SUM(planned_houses), 0), 0)",
                "Observed sprayed houses divided by planned house visits in the selected cycles.",
                ".2%",
                "تغطية الرش الداخلي",
            ),
            (
                "planned_targets",
                "COUNT(DISTINCT target_org_unit_uid)",
                "Distinct indoor targets in the selected plan context.",
                ",d",
                "الأهداف المخططة",
            ),
            (
                "reported_indoor_submissions",
                "COALESCE(SUM(reported_submissions), 0)",
                "Indoor fogging root submissions across selected target-cycle rows.",
                ",d",
                "استمارات الرش الداخلي",
            ),
            (
                "active_campaign_teams",
                "MAX(active_campaign_teams)",
                "Distinct current teams configured under the campaign activity.",
                ",d",
                "الفرق النشطة في الحملة",
            ),
            (
                "current_campaign_day",
                "MAX(current_campaign_day)",
                "Current day number derived from the current activity start date, only within days 1-9.",
                ",d",
                "يوم الحملة الحالي",
            ),
        ],
    },
    211: {
        "name": "dengue_campaign_filter_scope",
        "grain": "one assignment, campaign day, and applicable event role",
        "description": (
            "Filter-only current assignment and reference domain for the "
            "dengue management dashboard. It supplies selectable values "
            "before production submissions exist and is never a measure "
            "source."
        ),
        "main_dttm_col": "operation_date",
        "datetime_columns": {
            "campaign_start_date",
            "operation_date",
        },
        "metrics": [],
    },
    213: {
        "name": "dengue_campaign_target",
        "grain": "one current campaign-assigned org-unit target",
        "description": (
            "Current campaign-wide target universe with the owner-supplied "
            "population protection target stored once per org unit and "
            "reusable ref_core coordinates. Indoor planned houses are "
            "intentionally absent."
        ),
        "main_dttm_col": "campaign_start_date",
        "datetime_columns": {
            "campaign_start_date",
        },
        "metrics": [
            (
                "campaign_targets",
                "COUNT(DISTINCT target_org_unit_uid)",
                "Distinct current assignment-backed campaign target org units.",
                ",d",
                "أهداف الحملة",
            ),
            (
                "known_population_protection_target",
                "COALESCE(SUM(planned_population), 0)",
                "Owner-supplied population protection target summed once per org unit; excludes targets without a supplied value.",
                ",d",
                "السكان المستهدفون بالحماية (القيم المتوفرة)",
            ),
        ],
    },
}


COLUMN_LABELS = {
    "campaign_start_date": "تاريخ بدء الحملة",
    "operation_lane": "مسار العمل",
    "operation_date": "تاريخ التنفيذ",
    "campaign_day": "يوم الحملة",
    "fogging_cycle": "دورة الرش",
    "operation_lane_name_ar": "اسم مسار العمل بالعربية",
    "operation_lane_name_en": "اسم مسار العمل بالإنجليزية",
    "operation_lane_label": "مسار العمل",
    "event_type": "نوع الحدث",
    "event_role": "دور الحدث",
    "team_code": "رمز الفريق",
    "team_name": "الفريق",
    "team_user_first_names": "أسماء مستخدمي الفريق",
    "target_org_unit_code": "رمز الهدف",
    "target_org_unit_name": "الهدف",
    "local_area_name": "العزلة",
    "district_name": "المديرية",
    "governorate_name": "المحافظة",
    "cycle_start_date": "بداية الدورة",
    "cycle_end_date": "نهاية الدورة",
    "planned_houses": "المنازل المخططة",
    "planned_population": "السكان المستهدفون بالحماية",
    "reported_submissions": "الاستمارات المرسلة",
    "observed_houses_sprayed": "المنازل المرشوشة",
    "planned_minus_observed_houses": "الفرق بين المخطط والمنفذ",
    "indoor_house_coverage_ratio": "نسبة تغطية الرش الداخلي",
    "longitude": "خط الطول",
    "latitude": "خط العرض",
}


COLUMN_DESCRIPTIONS = {
    "event_type": "Root or repeat; root-only counts must filter to root.",
    "event_role": "Template-specific event meaning used to select applicable measures.",
    "campaign_day": "Operation date offset from the current activity start date, within days 1-9.",
    "fogging_cycle": "Submitted fogging-cycle option, applicable only to indoor/outdoor fogging.",
    "indoor_habitats_positive_any_mosquito": (
        "Submitted indoor habitat count positive for any mosquito larvae, "
        "not specifically Aedes."
    ),
    "outdoor_reported_area_m2": (
        "Row-level outdoor rectangular area calculated as submitted length × width."
    ),
    "planned_houses": (
        "Workbook planned houses at the target, applied independently to each cycle."
    ),
    "indoor_house_coverage_ratio": (
        "Observed sprayed houses divided by planned houses on one target-cycle row."
    ),
    "team_user_first_names": (
        "Current app_user.first_name values attached through "
        "ref_core.team_user_occupancy, ordered by app-user UID and joined "
        "with ' / '."
    ),
    "operation_lane_name_ar": (
        "Arabic template name read from data_template.translations."
    ),
    "operation_lane_name_en": (
        "English template name read from data_template.translations."
    ),
    "operation_lane_label": (
        "Available Arabic and English template names joined with ' / '; "
        "no invented lane label."
    ),
    "planned_population": (
        "Owner-supplied population protection target for the org unit, "
        "shared by every campaign lane."
    ),
}


def humanize(name):
    return name.replace("_", " ").strip().title()


def description_for(name, grain):
    if name in COLUMN_DESCRIPTIONS:
        return COLUMN_DESCRIPTIONS[name]
    if name.endswith("_uid"):
        return f"Stable source UID for {humanize(name[:-4])} at {grain} grain."
    if name.endswith("_code"):
        return f"Source code for {humanize(name[:-5])} at {grain} grain."
    if name.endswith("_label_ar"):
        return f"Arabic source display label for {humanize(name[:-9])}."
    if name.startswith("planned_"):
        return f"Activity-owned {humanize(name)} at {grain} grain."
    if name.startswith("observed_"):
        return f"Source-observed {humanize(name)} at {grain} grain."
    return f"Dengue campaign field {humanize(name)} at {grain} grain."


def set_if_present(item, attribute, value):
    if hasattr(item, attribute):
        setattr(item, attribute, value)


app = create_app()

with app.app_context():
    from superset import db
    from superset.connectors.sqla.models import SqlaTable, SqlMetric

    for dataset_id, spec in DATASETS.items():
        dataset = db.session.get(SqlaTable, dataset_id)
        if dataset is None:
            raise SystemExit(f"Dataset {dataset_id} not found")
        if (
            dataset.database_id != 1
            or dataset.schema != "dengue_work"
            or dataset.table_name != spec["name"]
        ):
            raise SystemExit(
                f"Unexpected dataset boundary for {dataset_id}: "
                f"{dataset.database_id}|{dataset.schema}|{dataset.table_name}"
            )

        if not dataset.columns:
            dataset.fetch_metadata()
        dataset.description = spec["description"]
        dataset.main_dttm_col = spec["main_dttm_col"]

        for column in dataset.columns:
            column.description = description_for(
                column.column_name,
                spec["grain"],
            )
            set_if_present(
                column,
                "verbose_name",
                COLUMN_LABELS.get(
                    column.column_name,
                    humanize(column.column_name),
                ),
            )
            column.is_dttm = column.column_name in spec["datetime_columns"]

        expected_metrics = {item[0] for item in spec["metrics"]}
        existing_metrics = {
            metric.metric_name: metric for metric in dataset.metrics
        }
        for metric in list(dataset.metrics):
            if metric.metric_name not in expected_metrics:
                db.session.delete(metric)

        for (
            metric_name,
            expression,
            description,
            d3format,
            verbose_name,
        ) in spec["metrics"]:
            metric = existing_metrics.get(metric_name)
            if metric is None:
                metric = SqlMetric(
                    metric_name=metric_name,
                    table_id=dataset.id,
                )
                db.session.add(metric)
            metric.expression = expression
            metric.description = description
            metric.d3format = d3format
            set_if_present(metric, "verbose_name", verbose_name)

        db.session.flush()
        missing_descriptions = [
            column.column_name
            for column in dataset.columns
            if not column.description
        ]
        missing_labels = [
            column.column_name
            for column in dataset.columns
            if hasattr(column, "verbose_name") and not column.verbose_name
        ]
        if missing_descriptions or missing_labels:
            raise SystemExit(
                f"Dataset {dataset_id} metadata incomplete: "
                f"descriptions={missing_descriptions}, labels={missing_labels}"
            )
        print(
            f"dataset={dataset_id}|name={dataset.table_name}|"
            f"columns={len(dataset.columns)}|"
            f"metrics={len(expected_metrics)}|missing_metadata=0"
        )

    db.session.commit()
