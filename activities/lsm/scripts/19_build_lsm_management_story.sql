-- Build the accepted LSM field-risk and field-intervention serving slice.
--
-- The layered field-detail calculation is materialized once at the accepted
-- operational grain. Intervention multi-select counts are stored as JSON on
-- that row and exposed through a thin companion view, so category explosion
-- cannot multiply habitat, positivity, or product-quantity measures.

\set ON_ERROR_STOP on
\pset pager off

BEGIN;
SET LOCAL statement_timeout = '5min';

CREATE SCHEMA IF NOT EXISTS lsm_work;

DROP VIEW IF EXISTS
    lsm_work.lsm_field_intervention_category_workday_dashboard;
DROP VIEW IF EXISTS lsm_work.lsm_field_risk_response_workday_dashboard;
DROP MATERIALIZED VIEW IF EXISTS lsm_work.lsm_field_risk_response_workday;
DROP VIEW IF EXISTS lsm_work.lsm_field_risk_response_workday_source;

CREATE OR REPLACE VIEW lsm_work.lsm_field_risk_response_workday_source AS
WITH workday_option AS (
    SELECT DISTINCT
        option_value.uid AS workday_option_uid,
        option_value.code AS workday_code,
        option_value.name AS workday_name,
        option_value.sort_order AS workday_sort_order
    FROM public.canonical_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
       AND option_value.deleted_at IS NULL
    WHERE element.template_uid IN (
        'Eelt7ZePvz0', 'QIMwgBqVsqW', 'gGyX1CVnOaw'
    )
      AND lower(element.safe_name) = 'workdays'
),
intervention_label AS (
    WITH intervention_element AS (
        SELECT element.option_set_uid
        FROM public.canonical_element element
        WHERE element.template_uid = 'Eelt7ZePvz0'
          AND element.canonical_path = 'breedingsources.lsm_type'
    ),
    candidate AS (
        SELECT
            option_value.uid AS option_uid,
            option_value.code AS option_code,
            option_value.name AS option_name,
            option_value.uid::text AS accepted_label
        FROM intervention_element element
        JOIN public.option_set option_set
            ON option_set.uid = element.option_set_uid
        JOIN public.option_value option_value
            ON option_value.option_set_id = option_set.id
           AND option_value.deleted_at IS NULL
        UNION ALL
        SELECT
            option_value.uid,
            option_value.code,
            option_value.name,
            option_value.code::text
        FROM intervention_element element
        JOIN public.option_set option_set
            ON option_set.uid = element.option_set_uid
        JOIN public.option_value option_value
            ON option_value.option_set_id = option_set.id
           AND option_value.deleted_at IS NULL
        UNION ALL
        SELECT
            option_value.uid,
            option_value.code,
            option_value.name,
            option_value.name::text
        FROM intervention_element element
        JOIN public.option_set option_set
            ON option_set.uid = element.option_set_uid
        JOIN public.option_value option_value
            ON option_value.option_set_id = option_set.id
           AND option_value.deleted_at IS NULL
        UNION ALL
        SELECT
            option_value.uid,
            option_value.code,
            option_value.name,
            translation.value ->> 'value'
        FROM intervention_element element
        JOIN public.option_set option_set
            ON option_set.uid = element.option_set_uid
        JOIN public.option_value option_value
            ON option_value.option_set_id = option_set.id
           AND option_value.deleted_at IS NULL
        CROSS JOIN LATERAL jsonb_array_elements(
            COALESCE(
                NULLIF(option_value.translations, '')::jsonb,
                '[]'::jsonb
            )
        ) translation(value)
        WHERE translation.value ->> 'property' = 'name'
    )
    SELECT
        lower(trim(accepted_label)) AS normalized_label,
        min(option_uid) AS option_uid,
        min(option_code) AS option_code,
        min(option_name) AS option_name,
        count(DISTINCT option_uid) AS option_match_count
    FROM candidate
    WHERE NULLIF(trim(accepted_label), '') IS NOT NULL
    GROUP BY lower(trim(accepted_label))
),
field_detail AS MATERIALIZED (
    SELECT
        md5(
            'lsm_field_risk_response_workday:' ||
            COALESCE(detail.workday_option_uid, 'missing_workday') || ':' ||
            COALESCE(
                detail.operational_supervisor_team_uid,
                'missing_supervisor'
            ) || ':' ||
            COALESCE(
                detail.submitting_field_team_uid,
                'missing_field_team'
            ) || ':' ||
            COALESCE(
                detail.recorded_target_org_unit_uid,
                'missing_target'
            ) || ':' ||
            COALESCE(detail.governorate_uid, 'missing_governorate') || ':' ||
            COALESCE(detail.district_uid, 'missing_district') || ':' ||
            COALESCE(detail.subdistrict_uid, 'missing_subdistrict') || ':' ||
            COALESCE(
                detail.breeding_habitat_type_option_uid,
                'unresolved_source_type'
            )
        ) AS field_risk_response_key,
        detail.activity_uid,
        detail.template_uid,
        detail.detail_event_id,
        detail.submission_uid,
        detail.workday_option_uid,
        COALESCE(detail.workday_code, workday.workday_code)
            AS workday_code,
        workday.workday_name,
        workday.workday_sort_order,
        CASE
            WHEN workday.workday_sort_order IS NOT NULL
                THEN activity.start_date::date
                     + workday.workday_sort_order::integer - 1
        END AS workday_date,
        detail.operational_supervisor_team_uid,
        detail.operational_supervisor_team_code,
        detail.operational_supervisor_team_name,
        detail.submitting_field_team_uid AS field_team_uid,
        detail.submitting_field_team_code AS field_team_code,
        detail.submitting_field_team_name AS field_team_name,
        detail.recorded_target_org_unit_uid AS target_org_unit_uid,
        detail.recorded_target_org_unit_code AS target_org_unit_code,
        detail.recorded_target_org_unit_name AS target_org_unit_name,
        detail.governorate_uid,
        detail.governorate_code,
        detail.governorate_name,
        detail.district_uid,
        detail.district_code,
        detail.district_name,
        detail.subdistrict_uid,
        detail.subdistrict_code,
        detail.subdistrict_name,
        detail.breeding_habitat_type_option_uid
            AS breeding_source_type_option_uid,
        COALESCE(
            detail.breeding_habitat_type_code,
            'unresolved_source_type'
        ) AS breeding_source_type_code,
        COALESCE(
            detail.breeding_habitat_type_name,
            'Unresolved breeding-source type'
        ) AS breeding_source_type_name,
        CASE
            WHEN detail.breeding_habitat_type_option_uid IS NULL
                THEN 'unresolved_source_type'
            ELSE 'resolved_source_type'
        END AS breeding_source_type_status,
        detail.breeding_habitats_count,
        detail.larval_stage_presence,
        detail.lsm_type_json,
        CASE
            WHEN left(trim(COALESCE(detail.lsm_type_json, '')), 1) = '['
                THEN jsonb_array_length(detail.lsm_type_json::jsonb) > 0
            ELSE false
        END AS intervention_selected_flag,
        COALESCE(detail.temphos_ml, 0) > 0 AS temphos_applied_flag,
        COALESCE(detail.growth_regulator_grams, 0) > 0
            AS growth_regulator_applied_flag,
        detail.temphos_ml,
        detail.growth_regulator_grams,
        detail.source_date,
        detail.submission_created_date,
        detail.start_entry_time,
        detail.finished_entry_time,
        detail.authority_quality_status
    FROM lsm_work.lsm_field_authority_projection detail
    LEFT JOIN workday_option workday
        ON workday.workday_option_uid = detail.workday_option_uid
    CROSS JOIN public.activity activity
    WHERE detail.production_classification = 'production'
      AND activity.uid = 'GipTtuKF85W'
),
base AS (
    SELECT
        detail.field_risk_response_key,
        min(detail.activity_uid) AS activity_uid,
        min(detail.template_uid) AS template_uid,
        detail.workday_option_uid,
        min(detail.workday_code) AS workday_code,
        min(detail.workday_name) AS workday_name,
        min(detail.workday_sort_order) AS workday_sort_order,
        min(detail.workday_date) AS workday_date,
        detail.operational_supervisor_team_uid,
        min(detail.operational_supervisor_team_code)
            AS operational_supervisor_team_code,
        min(detail.operational_supervisor_team_name)
            AS operational_supervisor_team_name,
        detail.field_team_uid,
        min(detail.field_team_code) AS field_team_code,
        min(detail.field_team_name) AS field_team_name,
        detail.target_org_unit_uid,
        min(detail.target_org_unit_code) AS target_org_unit_code,
        min(detail.target_org_unit_name) AS target_org_unit_name,
        detail.governorate_uid,
        min(detail.governorate_code) AS governorate_code,
        min(detail.governorate_name) AS governorate_name,
        detail.district_uid,
        min(detail.district_code) AS district_code,
        min(detail.district_name) AS district_name,
        detail.subdistrict_uid,
        min(detail.subdistrict_code) AS subdistrict_code,
        min(detail.subdistrict_name) AS subdistrict_name,
        detail.breeding_source_type_option_uid,
        min(detail.breeding_source_type_code)
            AS breeding_source_type_code,
        min(detail.breeding_source_type_name)
            AS breeding_source_type_name,
        min(detail.breeding_source_type_status)
            AS breeding_source_type_status,
        count(*) AS inspected_detail_count,
        count(detail.breeding_habitats_count)
            AS reported_habitat_answered_detail_count,
        sum(detail.breeding_habitats_count)
            AS reported_breeding_habitat_count,
        count(detail.larval_stage_presence)
            AS larval_presence_answered_detail_count,
        count(*) FILTER (WHERE detail.larval_stage_presence)
            AS larval_positive_detail_count,
        count(*) FILTER (WHERE detail.intervention_selected_flag)
            AS intervention_selected_detail_count,
        count(*) FILTER (
            WHERE detail.intervention_selected_flag
               OR detail.temphos_applied_flag
               OR detail.growth_regulator_applied_flag
        ) AS intervention_recorded_detail_count,
        count(*) FILTER (
            WHERE detail.larval_stage_presence
              AND (
                  detail.intervention_selected_flag
                  OR detail.temphos_applied_flag
                  OR detail.growth_regulator_applied_flag
              )
        ) AS positive_with_intervention_detail_count,
        count(*) FILTER (WHERE detail.temphos_applied_flag)
            AS temphos_applied_detail_count,
        sum(detail.temphos_ml) AS reported_temphos_ml,
        count(*) FILTER (WHERE detail.growth_regulator_applied_flag)
            AS growth_regulator_applied_detail_count,
        sum(detail.growth_regulator_grams)
            AS reported_growth_regulator_grams,
        count(DISTINCT detail.submission_uid) AS production_submission_count,
        max(detail.source_date) AS latest_source_date,
        max(detail.submission_created_date)
            AS latest_submission_created_date,
        max(detail.start_entry_time) AS latest_start_entry_time,
        max(detail.finished_entry_time) AS latest_finished_entry_time,
        count(*) FILTER (
            WHERE detail.temphos_ml < 0
               OR detail.growth_regulator_grams < 0
        ) AS negative_product_quantity_detail_count,
        count(*) FILTER (
            WHERE detail.authority_quality_status <> 'valid'
        ) AS authority_warning_detail_count
    FROM field_detail detail
    GROUP BY
        detail.field_risk_response_key,
        detail.workday_option_uid,
        detail.operational_supervisor_team_uid,
        detail.field_team_uid,
        detail.target_org_unit_uid,
        detail.governorate_uid,
        detail.district_uid,
        detail.subdistrict_uid,
        detail.breeding_source_type_option_uid
),
intervention_item AS (
    SELECT
        detail.field_risk_response_key,
        detail.detail_event_id,
        detail.larval_stage_presence,
        CASE jsonb_typeof(item.value)
            WHEN 'string' THEN item.value #>> '{}'
            WHEN 'object' THEN COALESCE(
                item.value ->> 'uid',
                item.value ->> 'code',
                item.value ->> 'value',
                item.value ->> 'name'
            )
        END AS raw_value
    FROM field_detail detail
    CROSS JOIN LATERAL jsonb_array_elements(
        CASE
            WHEN left(trim(COALESCE(detail.lsm_type_json, '')), 1) = '['
                THEN detail.lsm_type_json::jsonb
            ELSE '[]'::jsonb
        END
    ) item(value)
),
intervention_resolved AS (
    SELECT
        item.*,
        CASE
            WHEN label.option_match_count = 1 THEN label.option_uid
        END AS intervention_category_option_uid,
        CASE
            WHEN label.option_match_count = 1 THEN label.option_code
            ELSE 'unresolved_' || substr(md5(item.raw_value), 1, 12)
        END AS intervention_category_code,
        CASE
            WHEN label.option_match_count = 1 THEN label.option_name
            ELSE COALESCE(item.raw_value, 'Unresolved intervention')
        END AS intervention_category_name,
        CASE
            WHEN label.option_match_count = 1 THEN 'resolved_category'
            ELSE 'unresolved_category'
        END AS intervention_category_status
    FROM intervention_item item
    LEFT JOIN intervention_label label
        ON label.normalized_label = lower(trim(item.raw_value))
),
intervention_category AS (
    SELECT
        item.field_risk_response_key,
        item.intervention_category_option_uid,
        item.intervention_category_code,
        min(item.intervention_category_name)
            AS intervention_category_name,
        min(item.intervention_category_status)
            AS intervention_category_status,
        string_agg(
            DISTINCT item.raw_value,
            ' / '
            ORDER BY item.raw_value
        ) AS intervention_raw_values,
        count(DISTINCT item.detail_event_id)
            AS intervention_detail_count,
        count(DISTINCT item.detail_event_id) FILTER (
            WHERE item.larval_stage_presence
        ) AS larval_positive_intervention_detail_count
    FROM intervention_resolved item
    GROUP BY
        item.field_risk_response_key,
        item.intervention_category_option_uid,
        item.intervention_category_code
),
intervention_rollup AS (
    SELECT
        category.field_risk_response_key,
        jsonb_object_agg(
            category.intervention_category_code,
            jsonb_build_object(
                'option_uid', category.intervention_category_option_uid,
                'name', category.intervention_category_name,
                'status', category.intervention_category_status,
                'raw_values', category.intervention_raw_values,
                'detail_count', category.intervention_detail_count,
                'larval_positive_detail_count',
                    category.larval_positive_intervention_detail_count
            )
            ORDER BY category.intervention_category_code
        ) AS intervention_category_counts_json,
        count(*) FILTER (
            WHERE category.intervention_category_status =
                  'unresolved_category'
        ) AS unresolved_intervention_category_count
    FROM intervention_category category
    GROUP BY category.field_risk_response_key
)
SELECT
    base.*,
    COALESCE(
        intervention.intervention_category_counts_json,
        '{}'::jsonb
    ) AS intervention_category_counts_json,
    COALESCE(intervention.unresolved_intervention_category_count, 0)
        AS unresolved_intervention_category_count,
    CASE
        WHEN base.workday_option_uid IS NULL
          OR base.operational_supervisor_team_uid IS NULL
          OR base.field_team_uid IS NULL
          OR base.target_org_unit_uid IS NULL
          OR base.breeding_source_type_option_uid IS NULL
          OR base.negative_product_quantity_detail_count > 0
          OR base.authority_warning_detail_count > 0
          OR COALESCE(
                 intervention.unresolved_intervention_category_count,
                 0
             ) > 0
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS metric_quality_status
FROM base
LEFT JOIN intervention_rollup intervention
    ON intervention.field_risk_response_key = base.field_risk_response_key;

COMMENT ON VIEW lsm_work.lsm_field_risk_response_workday_source IS
    'One production workday/supervisor/field-team/target/geography/breeding-source-type field-risk row with aggregation-safe positivity inputs, intervention coverage, unit-separated field application, and nonmultiplying intervention type counts.';

CREATE MATERIALIZED VIEW lsm_work.lsm_field_risk_response_workday AS
SELECT *
FROM lsm_work.lsm_field_risk_response_workday_source;

CREATE UNIQUE INDEX lsm_field_risk_response_workday_key_uidx
    ON lsm_work.lsm_field_risk_response_workday (
        field_risk_response_key
    );
CREATE INDEX lsm_field_risk_response_workday_scope_idx
    ON lsm_work.lsm_field_risk_response_workday (
        workday_date,
        operational_supervisor_team_uid,
        field_team_uid,
        breeding_source_type_code
    );
ANALYZE lsm_work.lsm_field_risk_response_workday;

COMMENT ON MATERIALIZED VIEW
lsm_work.lsm_field_risk_response_workday IS
    'Exact materialized serving projection of lsm_field_risk_response_workday_source; refreshed manually after a completed canonical source advance.';

CREATE OR REPLACE VIEW
lsm_work.lsm_field_risk_response_workday_dashboard AS
SELECT
    base.*,
    template.code AS template_code,
    supervisor.occupant_first_names
        AS operational_supervisor_occupant_first_names,
    supervisor.occupant_logins
        AS operational_supervisor_occupant_logins,
    supervisor.occupant_user_uids
        AS operational_supervisor_occupant_user_uids,
    supervisor.person_filter_label
        AS operational_supervisor_person_filter_label,
    field_team.occupant_first_names AS field_team_occupant_first_names,
    field_team.occupant_logins AS field_team_occupant_logins,
    field_team.occupant_user_uids AS field_team_occupant_user_uids,
    field_team.person_filter_label AS field_team_person_filter_label
FROM lsm_work.lsm_field_risk_response_workday base
LEFT JOIN public.data_template template
    ON template.uid = base.template_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup supervisor
    ON supervisor.team_uid = base.operational_supervisor_team_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup field_team
    ON field_team.team_uid = base.field_team_uid;

COMMENT ON VIEW lsm_work.lsm_field_risk_response_workday_dashboard IS
    'Row-preserving management composition over the materialized LSM field-risk/intervention grain with current person-readable supervisor and field-team filter labels.';

CREATE OR REPLACE VIEW
lsm_work.lsm_field_intervention_category_workday_dashboard AS
SELECT
    risk.field_risk_response_key,
    risk.activity_uid,
    risk.template_uid,
    risk.template_code,
    risk.workday_option_uid,
    risk.workday_code,
    risk.workday_name,
    risk.workday_sort_order,
    risk.workday_date,
    risk.operational_supervisor_team_uid,
    risk.operational_supervisor_team_code,
    risk.operational_supervisor_team_name,
    risk.operational_supervisor_occupant_first_names,
    risk.operational_supervisor_occupant_logins,
    risk.operational_supervisor_occupant_user_uids,
    risk.operational_supervisor_person_filter_label,
    risk.field_team_uid,
    risk.field_team_code,
    risk.field_team_name,
    risk.field_team_occupant_first_names,
    risk.field_team_occupant_logins,
    risk.field_team_occupant_user_uids,
    risk.field_team_person_filter_label,
    risk.target_org_unit_uid,
    risk.target_org_unit_code,
    risk.target_org_unit_name,
    risk.governorate_uid,
    risk.governorate_code,
    risk.governorate_name,
    risk.district_uid,
    risk.district_code,
    risk.district_name,
    risk.subdistrict_uid,
    risk.subdistrict_code,
    risk.subdistrict_name,
    risk.breeding_source_type_option_uid,
    risk.breeding_source_type_code,
    risk.breeding_source_type_name,
    category.key AS intervention_category_code,
    category.value ->> 'option_uid' AS intervention_category_option_uid,
    category.value ->> 'name' AS intervention_category_name,
    CASE category.key
        WHEN 'temporary' THEN 'Temporary Source Management (Drainage)'
        WHEN 'permanent' THEN
            'Permanent Source Management (Filling/Removal)'
        WHEN 'larviciding' THEN 'Larvicide Application'
        ELSE COALESCE(
            category.value ->> 'name',
            category.key
        )
    END AS intervention_type_display_name,
    category.value ->> 'status' AS intervention_category_status,
    category.value ->> 'raw_values' AS intervention_raw_values,
    (category.value ->> 'detail_count')::bigint
        AS intervention_detail_count,
    (category.value ->> 'larval_positive_detail_count')::bigint
        AS larval_positive_intervention_detail_count
FROM lsm_work.lsm_field_risk_response_workday_dashboard risk
CROSS JOIN LATERAL jsonb_each(
    risk.intervention_category_counts_json
) category;

COMMENT ON VIEW
lsm_work.lsm_field_intervention_category_workday_dashboard IS
    'Thin intervention-type companion over materialized LSM field-risk rows; it exposes distinct-inspection type counts and deliberately excludes habitat, positivity-denominator, and product-quantity measures.';

CREATE OR REPLACE VIEW lsm_work.lsm_campaign_pulse_workday_dashboard AS
WITH campaign_workday AS (
    SELECT
        progress.workday_option_uid,
        bool_or(progress.production_submission_count > 0)
            AS campaign_observed_workday_flag
    FROM lsm_work.lsm_field_progress_workday progress
    GROUP BY progress.workday_option_uid
),
supervision AS (
    SELECT
        report.operational_supervisor_team_uid,
        report.field_team_uid,
        report.workday_option_uid,
        bool_or(report.observation_status = 'observed')
            AS supervisor_reported_team_flag,
        max(report.latest_report_source_date)
            AS latest_supervision_source_date,
        max(report.latest_report_submission_created_date)
            AS latest_supervision_submission_created_date,
        max(report.latest_report_finished_entry_time)
            AS latest_supervision_finished_entry_time,
        count(*) FILTER (
            WHERE report.metric_quality_status <> 'valid'
        ) AS supervision_warning_row_count
    FROM lsm_work.lsm_supervision_progress_workday report
    GROUP BY
        report.operational_supervisor_team_uid,
        report.field_team_uid,
        report.workday_option_uid
)
SELECT
    field.field_progress_workday_key AS campaign_pulse_workday_key,
    field.activity_uid,
    field.template_uid,
    field.template_code,
    field.workday_option_uid,
    field.workday_code,
    field.workday_name,
    field.workday_sort_order,
    field.workday_date,
    field.operational_supervisor_team_uid,
    field.operational_supervisor_team_code,
    field.operational_supervisor_team_name,
    field.operational_supervisor_occupant_first_names,
    field.operational_supervisor_occupant_logins,
    field.operational_supervisor_occupant_user_uids,
    field.operational_supervisor_person_filter_label,
    field.field_team_uid,
    field.field_team_code,
    field.field_team_name,
    field.field_team_occupant_first_names,
    field.field_team_occupant_logins,
    field.field_team_occupant_user_uids,
    field.field_team_person_filter_label,
    field.governorate_uid,
    field.governorate_code,
    field.governorate_name,
    field.district_uid,
    field.district_code,
    field.district_name,
    field.configured_current_team_flag,
    field.go_live_target_count,
    field.live_target_count,
    field.production_submission_count,
    field.daily_distinct_target_count,
    field.daily_snapshot_target_count,
    field.daily_live_target_count,
    field.cumulative_snapshot_target_count,
    field.cumulative_live_target_count,
    field.breeding_source_detail_count,
    field.reported_breeding_habitat_count,
    field.larval_presence_answered_detail_count,
    field.larval_positive_detail_count,
    field.latest_source_date AS latest_field_source_date,
    field.latest_submission_created_date
        AS latest_field_submission_created_date,
    field.latest_finished_entry_time AS latest_field_finished_entry_time,
    field.production_submission_count > 0 AS field_reporting_team_flag,
    COALESCE(supervision.supervisor_reported_team_flag, false)
        AS supervisor_reported_team_flag,
    workday.campaign_observed_workday_flag,
    supervision.latest_supervision_source_date,
    supervision.latest_supervision_submission_created_date,
    supervision.latest_supervision_finished_entry_time,
    GREATEST(
        field.latest_submission_created_date,
        supervision.latest_supervision_submission_created_date
    ) AS latest_progress_reporting_time,
    field.readiness_warning_count
        + field.submission_warning_count
        + field.form_entry_time_issue_count
        + field.negative_quantity_detail_count
        + field.detail_warning_count
        + COALESCE(supervision.supervision_warning_row_count, 0)
        AS progress_reporting_warning_count,
    CASE
        WHEN field.metric_quality_status <> 'valid'
          OR COALESCE(supervision.supervision_warning_row_count, 0) > 0
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS metric_quality_status
FROM lsm_work.lsm_field_progress_workday_dashboard field
JOIN campaign_workday workday
    ON workday.workday_option_uid = field.workday_option_uid
LEFT JOIN supervision
    ON supervision.operational_supervisor_team_uid =
       field.operational_supervisor_team_uid
   AND supervision.field_team_uid = field.field_team_uid
   AND supervision.workday_option_uid = field.workday_option_uid;

COMMENT ON VIEW lsm_work.lsm_campaign_pulse_workday_dashboard IS
    'One checked field-progress row enriched with campaign-started-workday and supervisor-reporting flags for aggregate-safe campaign-to-date KPI trendlines. It preserves all zero-state denominator rows and the existing common filter dimensions.';

COMMIT;
