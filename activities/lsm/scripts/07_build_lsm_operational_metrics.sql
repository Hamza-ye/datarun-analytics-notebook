-- Build aggregation-safe July 2026 LSM operational metric and quality views.
--
-- Workday options are read from current metadata, not hardcoded. Readiness
-- drives zero states. Operational time is limited to submission creation,
-- form start/finish, and team-selected workday/source date.

BEGIN;

CREATE SCHEMA IF NOT EXISTS lsm_work;

CREATE OR REPLACE VIEW lsm_work.lsm_submission_status_workday_source AS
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
    WHERE element.template_uid IN (
        'Eelt7ZePvz0', 'QIMwgBqVsqW', 'gGyX1CVnOaw'
    )
      AND lower(element.safe_name) = 'workdays'
      AND option_value.deleted_at IS NULL
),
readiness_team AS (
    SELECT
        readiness.operational_role,
        readiness.template_uid,
        min(readiness.template_code) AS template_code,
        readiness.team_uid,
        min(readiness.team_code) AS team_code,
        min(readiness.team_name) AS team_name,
        readiness.operational_supervisor_team_uid,
        min(readiness.operational_supervisor_team_code)
            AS operational_supervisor_team_code,
        min(readiness.operational_supervisor_team_name)
            AS operational_supervisor_team_name,
        count(DISTINCT readiness.assignment_uid)
            AS configured_assignment_count,
        count(DISTINCT readiness.target_org_unit_uid)
            AS configured_target_count,
        count(DISTINCT readiness.target_org_unit_uid) FILTER (
            WHERE readiness.go_live_denominator_eligible_flag
        ) AS go_live_target_count,
        count(DISTINCT readiness.target_org_unit_uid) FILTER (
            WHERE readiness.live_denominator_eligible_flag
        ) AS live_target_count,
        count(*) FILTER (
            WHERE readiness.readiness_quality_status <> 'valid'
        ) AS readiness_warning_count
    FROM lsm_work.lsm_scope_readiness_projection readiness
    WHERE readiness.operational_role IN (
        'field_work', 'supervision', 'larvicide_movement'
    )
    GROUP BY
        readiness.operational_role,
        readiness.template_uid,
        readiness.team_uid,
        readiness.operational_supervisor_team_uid
),
expected_axis AS (
    SELECT
        readiness.*,
        workday.workday_option_uid,
        workday.workday_code,
        workday.workday_name,
        workday.workday_sort_order
    FROM readiness_team readiness
    CROSS JOIN workday_option workday
),
production_submission AS (
    SELECT
        submission.*,
        workday.workday_sort_order
    FROM lsm_work.lsm_observed_submission submission
    LEFT JOIN workday_option workday
        ON workday.workday_option_uid = submission.workday_option_uid
    WHERE submission.production_classification = 'production'
      AND submission.operational_role IN (
          'field_work', 'supervision', 'larvicide_movement'
      )
),
duplicate_target_group AS (
    SELECT
        operational_role,
        template_uid,
        recorded_team_uid,
        workday_option_uid,
        recorded_target_org_unit_uid,
        count(*) AS submission_count
    FROM production_submission
    GROUP BY
        operational_role,
        template_uid,
        recorded_team_uid,
        workday_option_uid,
        recorded_target_org_unit_uid
    HAVING count(*) > 1
),
observation AS (
    SELECT
        submission.operational_role,
        submission.template_uid,
        min(submission.template_code) AS template_code,
        submission.recorded_team_uid AS team_uid,
        min(submission.recorded_team_code) AS team_code,
        min(submission.recorded_team_name) AS team_name,
        submission.operational_supervisor_team_uid,
        min(submission.operational_supervisor_team_code)
            AS operational_supervisor_team_code,
        min(submission.operational_supervisor_team_name)
            AS operational_supervisor_team_name,
        submission.workday_option_uid,
        min(submission.workday_code) AS workday_code,
        min(submission.workday_name) AS workday_name,
        min(submission.workday_sort_order) AS workday_sort_order,
        count(*) AS production_submission_count,
        count(DISTINCT submission.recorded_target_org_unit_uid)
            AS distinct_reported_target_count,
        count(*) FILTER (
            WHERE submission.time_field_status <> 'valid'
        ) AS time_warning_submission_count,
        count(*) FILTER (
            WHERE submission.observed_quality_status <> 'valid'
        ) AS quality_warning_submission_count,
        max(submission.source_date) AS latest_source_date,
        max(submission.submission_created_date)
            AS latest_submission_created_date,
        max(submission.start_entry_time) AS latest_start_entry_time,
        max(submission.finished_entry_time) AS latest_finished_entry_time
    FROM production_submission submission
    GROUP BY
        submission.operational_role,
        submission.template_uid,
        submission.recorded_team_uid,
        submission.operational_supervisor_team_uid,
        submission.workday_option_uid
),
duplicate_rollup AS (
    SELECT
        operational_role,
        template_uid,
        recorded_team_uid AS team_uid,
        workday_option_uid,
        count(*) AS duplicate_team_target_workday_group_count,
        sum(submission_count - 1) AS duplicate_submission_count
    FROM duplicate_target_group
    GROUP BY
        operational_role,
        template_uid,
        recorded_team_uid,
        workday_option_uid
)
SELECT
    md5(
        'lsm_submission_status_workday:' ||
        COALESCE(expected.template_uid, observed.template_uid) || ':' ||
        COALESCE(expected.team_uid, observed.team_uid) || ':' ||
        COALESCE(
            expected.workday_option_uid,
            observed.workday_option_uid,
            'missing_workday'
        )
    ) AS submission_status_workday_key,
    'GipTtuKF85W'::text AS activity_uid,
    COALESCE(expected.operational_role, observed.operational_role)
        AS operational_role,
    COALESCE(expected.template_uid, observed.template_uid) AS template_uid,
    COALESCE(expected.template_code, observed.template_code) AS template_code,
    COALESCE(expected.team_uid, observed.team_uid) AS reporting_team_uid,
    COALESCE(expected.team_code, observed.team_code) AS reporting_team_code,
    COALESCE(expected.team_name, observed.team_name) AS reporting_team_name,
    COALESCE(
        expected.operational_supervisor_team_uid,
        observed.operational_supervisor_team_uid
    ) AS operational_supervisor_team_uid,
    COALESCE(
        expected.operational_supervisor_team_code,
        observed.operational_supervisor_team_code
    ) AS operational_supervisor_team_code,
    COALESCE(
        expected.operational_supervisor_team_name,
        observed.operational_supervisor_team_name
    ) AS operational_supervisor_team_name,
    COALESCE(expected.workday_option_uid, observed.workday_option_uid)
        AS workday_option_uid,
    COALESCE(expected.workday_code, observed.workday_code) AS workday_code,
    COALESCE(expected.workday_name, observed.workday_name) AS workday_name,
    COALESCE(expected.workday_sort_order, observed.workday_sort_order)
        AS workday_sort_order,
    expected.team_uid IS NOT NULL AS configured_current_team_flag,
    COALESCE(expected.configured_assignment_count, 0)
        AS configured_assignment_count,
    COALESCE(expected.configured_target_count, 0)
        AS configured_target_count,
    COALESCE(expected.go_live_target_count, 0) AS go_live_target_count,
    COALESCE(expected.live_target_count, 0) AS live_target_count,
    COALESCE(expected.readiness_warning_count, 0)
        AS readiness_warning_count,
    COALESCE(observed.production_submission_count, 0)
        AS production_submission_count,
    COALESCE(observed.distinct_reported_target_count, 0)
        AS distinct_reported_target_count,
    COALESCE(duplicate.duplicate_team_target_workday_group_count, 0)
        AS duplicate_team_target_workday_group_count,
    COALESCE(duplicate.duplicate_submission_count, 0)
        AS duplicate_submission_count,
    COALESCE(observed.time_warning_submission_count, 0)
        AS time_warning_submission_count,
    COALESCE(observed.quality_warning_submission_count, 0)
        AS quality_warning_submission_count,
    observed.latest_source_date,
    observed.latest_submission_created_date,
    observed.latest_start_entry_time,
    observed.latest_finished_entry_time,
    CASE
        WHEN COALESCE(observed.production_submission_count, 0) = 0
            THEN 'not_yet_observed'
        WHEN expected.team_uid IS NULL THEN 'observed_outside_current_team_scope'
        ELSE 'observed'
    END AS reporting_status,
    CASE
        WHEN expected.team_uid IS NULL
          OR (
              observed.workday_option_uid IS NULL
              AND COALESCE(observed.production_submission_count, 0) > 0
          )
          OR COALESCE(expected.readiness_warning_count, 0) > 0
          OR COALESCE(observed.time_warning_submission_count, 0) > 0
          OR COALESCE(observed.quality_warning_submission_count, 0) > 0
          OR COALESCE(duplicate.duplicate_submission_count, 0) > 0
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS metric_quality_status,
    CASE
        WHEN COALESCE(
            expected.workday_sort_order,
            observed.workday_sort_order
        ) IS NOT NULL
            THEN (
                     SELECT activity.start_date::date
                     FROM public.activity activity
                     WHERE activity.uid = 'GipTtuKF85W'
                 )
                 + COALESCE(
                       expected.workday_sort_order,
                       observed.workday_sort_order
                   )::integer - 1
    END AS workday_date
FROM expected_axis expected
FULL JOIN observation observed
    ON observed.operational_role = expected.operational_role
   AND observed.template_uid = expected.template_uid
   AND observed.team_uid = expected.team_uid
   AND observed.workday_option_uid = expected.workday_option_uid
LEFT JOIN duplicate_rollup duplicate
    ON duplicate.operational_role = observed.operational_role
   AND duplicate.template_uid = observed.template_uid
   AND duplicate.team_uid = observed.team_uid
   AND duplicate.workday_option_uid IS NOT DISTINCT FROM
       observed.workday_option_uid;

COMMENT ON VIEW lsm_work.lsm_submission_status_workday_source IS
    'Internal exact calculation view for one configured or observed field/supervision/movement team and current metadata workday, with truthful zero-state reporting, operational recency fields, duplicate target-group diagnostics, current scope counts, and responsibility axes.';

CREATE OR REPLACE VIEW lsm_work.lsm_field_progress_workday_source AS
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
    WHERE element.template_uid = 'Eelt7ZePvz0'
      AND lower(element.safe_name) = 'workdays'
      AND option_value.deleted_at IS NULL
),
readiness_team AS (
    SELECT
        readiness.team_uid,
        min(readiness.team_code) AS team_code,
        min(readiness.team_name) AS team_name,
        readiness.operational_supervisor_team_uid,
        min(readiness.operational_supervisor_team_code)
            AS operational_supervisor_team_code,
        min(readiness.operational_supervisor_team_name)
            AS operational_supervisor_team_name,
        readiness.governorate_uid,
        readiness.governorate_code,
        readiness.governorate_name,
        readiness.district_uid,
        readiness.district_code,
        readiness.district_name,
        count(DISTINCT readiness.assignment_uid)
            AS configured_assignment_count,
        count(DISTINCT readiness.target_org_unit_uid)
            AS configured_target_count,
        count(DISTINCT readiness.target_org_unit_uid) FILTER (
            WHERE readiness.go_live_denominator_eligible_flag
        ) AS go_live_target_count,
        count(DISTINCT readiness.target_org_unit_uid) FILTER (
            WHERE readiness.live_denominator_eligible_flag
        ) AS live_target_count,
        count(*) FILTER (
            WHERE readiness.readiness_quality_status <> 'valid'
        ) AS readiness_warning_count
    FROM lsm_work.lsm_scope_readiness_projection readiness
    WHERE readiness.operational_role = 'field_work'
    GROUP BY
        readiness.team_uid,
        readiness.operational_supervisor_team_uid,
        readiness.governorate_uid,
        readiness.governorate_code,
        readiness.governorate_name,
        readiness.district_uid,
        readiness.district_code,
        readiness.district_name
),
expected_axis AS (
    SELECT
        readiness.*,
        workday.workday_option_uid,
        workday.workday_code,
        workday.workday_name,
        workday.workday_sort_order
    FROM readiness_team readiness
    CROSS JOIN workday_option workday
),
production_submission AS (
    SELECT
        submission.*,
        workday.workday_sort_order,
        snapshot.target_list_key AS go_live_target_list_key,
        live.target_list_key AS live_target_list_key
    FROM lsm_work.lsm_observed_submission submission
    LEFT JOIN workday_option workday
        ON workday.workday_option_uid = submission.workday_option_uid
    LEFT JOIN ref_core.target_list snapshot
        ON snapshot.source_authority_key = 'lsm_2026_field_go_live_scope'
       AND snapshot.target_org_unit_uid =
           submission.recorded_target_org_unit_uid
    LEFT JOIN ref_core.target_list live
        ON live.source_authority_key = 'lsm_2026_field_live_scope'
       AND live.target_org_unit_uid = submission.recorded_target_org_unit_uid
    WHERE submission.operational_role = 'field_work'
      AND submission.production_classification = 'production'
),
daily_submission AS (
    SELECT
        submission.recorded_team_uid AS team_uid,
        min(submission.recorded_team_code) AS team_code,
        min(submission.recorded_team_name) AS team_name,
        submission.operational_supervisor_team_uid,
        min(submission.operational_supervisor_team_code)
            AS operational_supervisor_team_code,
        min(submission.operational_supervisor_team_name)
            AS operational_supervisor_team_name,
        submission.governorate_uid,
        submission.governorate_code,
        submission.governorate_name,
        submission.district_uid,
        submission.district_code,
        submission.district_name,
        submission.workday_option_uid,
        min(submission.workday_code) AS workday_code,
        min(submission.workday_name) AS workday_name,
        min(submission.workday_sort_order) AS workday_sort_order,
        count(*) AS production_submission_count,
        count(DISTINCT submission.recorded_target_org_unit_uid)
            AS daily_distinct_target_count,
        count(DISTINCT submission.recorded_target_org_unit_uid) FILTER (
            WHERE submission.go_live_target_list_key IS NOT NULL
        ) AS daily_snapshot_target_count,
        count(DISTINCT submission.recorded_target_org_unit_uid) FILTER (
            WHERE submission.live_target_list_key IS NOT NULL
        ) AS daily_live_target_count,
        count(DISTINCT submission.recorded_target_org_unit_uid) FILTER (
            WHERE submission.go_live_target_list_key IS NULL
        ) AS daily_out_of_snapshot_target_count,
        count(*) FILTER (
            WHERE submission.observed_quality_status <> 'valid'
        ) AS submission_warning_count,
        max(submission.source_date) AS latest_source_date,
        max(submission.submission_created_date)
            AS latest_submission_created_date,
        max(submission.start_entry_time) AS latest_start_entry_time,
        max(submission.finished_entry_time) AS latest_finished_entry_time,
        percentile_cont(0.5) WITHIN GROUP (
            ORDER BY extract(
                epoch FROM (
                    submission.finished_entry_time
                    - submission.start_entry_time
                )
            )
        ) FILTER (
            WHERE submission.finished_entry_time >=
                  submission.start_entry_time
        ) AS median_form_entry_seconds,
        min(
            extract(
                epoch FROM (
                    submission.finished_entry_time
                    - submission.start_entry_time
                )
            )
        ) FILTER (
            WHERE submission.finished_entry_time >=
                  submission.start_entry_time
        ) AS minimum_form_entry_seconds,
        max(
            extract(
                epoch FROM (
                    submission.finished_entry_time
                    - submission.start_entry_time
                )
            )
        ) FILTER (
            WHERE submission.finished_entry_time >=
                  submission.start_entry_time
        ) AS maximum_form_entry_seconds,
        count(*) FILTER (
            WHERE submission.start_entry_time IS NULL
               OR submission.finished_entry_time IS NULL
               OR submission.finished_entry_time <
                  submission.start_entry_time
        ) AS form_entry_time_issue_count
    FROM production_submission submission
    GROUP BY
        submission.recorded_team_uid,
        submission.operational_supervisor_team_uid,
        submission.workday_option_uid,
        submission.governorate_uid,
        submission.governorate_code,
        submission.governorate_name,
        submission.district_uid,
        submission.district_code,
        submission.district_name
),
daily_detail AS (
    SELECT
        detail.submitting_field_team_uid AS team_uid,
        detail.workday_option_uid,
        detail.governorate_uid,
        detail.governorate_code,
        detail.governorate_name,
        detail.district_uid,
        detail.district_code,
        detail.district_name,
        count(*) AS breeding_source_detail_count,
        sum(detail.breeding_habitats_count)
            AS reported_breeding_habitat_count,
        count(detail.larval_stage_presence)
            AS larval_presence_answered_detail_count,
        count(*) FILTER (WHERE detail.larval_stage_presence)
            AS larval_positive_detail_count,
        count(*) FILTER (WHERE detail.indoor_lsm_flag)
            AS indoor_lsm_detail_count,
        count(*) FILTER (WHERE detail.larval_sample_collected_flag)
            AS sample_collected_detail_count,
        count(*) FILTER (WHERE detail.other_parties_participated_flag)
            AS other_participation_detail_count,
        sum(detail.temphos_ml) AS reported_temphos_ml,
        sum(detail.growth_regulator_grams)
            AS reported_growth_regulator_grams,
        count(*) FILTER (
            WHERE detail.breeding_habitats_count < 0
               OR detail.temphos_ml < 0
               OR detail.growth_regulator_grams < 0
        ) AS negative_quantity_detail_count,
        count(*) FILTER (
            WHERE detail.authority_quality_status <> 'valid'
        ) AS detail_warning_count
    FROM lsm_work.lsm_field_authority_projection detail
    WHERE detail.production_classification = 'production'
    GROUP BY
        detail.submitting_field_team_uid,
        detail.workday_option_uid,
        detail.governorate_uid,
        detail.governorate_code,
        detail.governorate_name,
        detail.district_uid,
        detail.district_code,
        detail.district_name
),
intervention_item AS (
    SELECT
        detail.submitting_field_team_uid AS team_uid,
        detail.workday_option_uid,
        detail.governorate_uid,
        detail.district_uid,
        detail.detail_event_id,
        COALESCE(
            option_value.code,
            CASE jsonb_typeof(item.value)
                WHEN 'string' THEN item.value #>> '{}'
                WHEN 'object' THEN COALESCE(
                    item.value ->> 'uid',
                    item.value ->> 'code',
                    item.value ->> 'value'
                )
            END,
            'unresolved_intervention'
        ) AS intervention_code
    FROM lsm_work.lsm_field_authority_projection detail
    CROSS JOIN LATERAL jsonb_array_elements(
        CASE
            WHEN left(trim(detail.lsm_type_json), 1) = '['
                THEN detail.lsm_type_json::jsonb
            ELSE '[]'::jsonb
        END
    ) AS item(value)
    LEFT JOIN public.option_value option_value
        ON option_value.uid = CASE jsonb_typeof(item.value)
            WHEN 'string' THEN item.value #>> '{}'
            WHEN 'object' THEN item.value ->> 'uid'
        END
       AND option_value.deleted_at IS NULL
    WHERE detail.production_classification = 'production'
),
intervention_category AS (
    SELECT
        team_uid,
        workday_option_uid,
        governorate_uid,
        district_uid,
        intervention_code,
        count(DISTINCT detail_event_id) AS intervention_detail_count
    FROM intervention_item
    GROUP BY
        team_uid,
        workday_option_uid,
        governorate_uid,
        district_uid,
        intervention_code
),
intervention_rollup AS (
    SELECT
        team_uid,
        workday_option_uid,
        governorate_uid,
        district_uid,
        sum(intervention_detail_count) AS intervention_category_detail_count,
        jsonb_object_agg(
            intervention_code,
            intervention_detail_count
            ORDER BY intervention_code
        ) AS intervention_category_counts_json
    FROM intervention_category
    GROUP BY team_uid, workday_option_uid, governorate_uid, district_uid
),
cumulative_progress AS (
    SELECT
        axis.team_uid,
        axis.workday_option_uid,
        axis.governorate_uid,
        axis.district_uid,
        count(DISTINCT submission.recorded_target_org_unit_uid) FILTER (
            WHERE submission.go_live_target_list_key IS NOT NULL
        ) AS cumulative_snapshot_target_count,
        count(DISTINCT submission.recorded_target_org_unit_uid) FILTER (
            WHERE submission.live_target_list_key IS NOT NULL
        ) AS cumulative_live_target_count
    FROM expected_axis axis
    LEFT JOIN production_submission submission
        ON submission.recorded_team_uid = axis.team_uid
       AND submission.workday_sort_order <= axis.workday_sort_order
       AND submission.governorate_uid IS NOT DISTINCT FROM axis.governorate_uid
       AND submission.district_uid IS NOT DISTINCT FROM axis.district_uid
    GROUP BY
        axis.team_uid,
        axis.workday_option_uid,
        axis.governorate_uid,
        axis.district_uid
)
SELECT
    md5(
        'lsm_field_progress_workday:' ||
        COALESCE(axis.team_uid, daily.team_uid) || ':' ||
        COALESCE(axis.governorate_uid, daily.governorate_uid, 'no_governorate')
        || ':' ||
        COALESCE(axis.district_uid, daily.district_uid, 'no_district') || ':' ||
        COALESCE(
            axis.workday_option_uid,
            daily.workday_option_uid,
            'missing_workday'
        )
    ) AS field_progress_workday_key,
    'GipTtuKF85W'::text AS activity_uid,
    'Eelt7ZePvz0'::text AS template_uid,
    COALESCE(axis.team_uid, daily.team_uid) AS field_team_uid,
    COALESCE(axis.team_code, daily.team_code) AS field_team_code,
    COALESCE(axis.team_name, daily.team_name) AS field_team_name,
    COALESCE(
        axis.operational_supervisor_team_uid,
        daily.operational_supervisor_team_uid
    ) AS operational_supervisor_team_uid,
    COALESCE(
        axis.operational_supervisor_team_code,
        daily.operational_supervisor_team_code
    ) AS operational_supervisor_team_code,
    COALESCE(
        axis.operational_supervisor_team_name,
        daily.operational_supervisor_team_name
    ) AS operational_supervisor_team_name,
    COALESCE(axis.governorate_uid, daily.governorate_uid) AS governorate_uid,
    COALESCE(axis.governorate_code, daily.governorate_code)
        AS governorate_code,
    COALESCE(axis.governorate_name, daily.governorate_name)
        AS governorate_name,
    COALESCE(axis.district_uid, daily.district_uid) AS district_uid,
    COALESCE(axis.district_code, daily.district_code) AS district_code,
    COALESCE(axis.district_name, daily.district_name) AS district_name,
    COALESCE(axis.workday_option_uid, daily.workday_option_uid)
        AS workday_option_uid,
    COALESCE(axis.workday_code, daily.workday_code) AS workday_code,
    COALESCE(axis.workday_name, daily.workday_name) AS workday_name,
    COALESCE(axis.workday_sort_order, daily.workday_sort_order)
        AS workday_sort_order,
    axis.team_uid IS NOT NULL AS configured_current_team_flag,
    COALESCE(axis.configured_assignment_count, 0)
        AS configured_assignment_count,
    COALESCE(axis.configured_target_count, 0) AS configured_target_count,
    COALESCE(axis.go_live_target_count, 0) AS go_live_target_count,
    COALESCE(axis.live_target_count, 0) AS live_target_count,
    COALESCE(daily.production_submission_count, 0)
        AS production_submission_count,
    COALESCE(daily.daily_distinct_target_count, 0)
        AS daily_distinct_target_count,
    COALESCE(daily.daily_snapshot_target_count, 0)
        AS daily_snapshot_target_count,
    COALESCE(daily.daily_live_target_count, 0) AS daily_live_target_count,
    COALESCE(daily.daily_out_of_snapshot_target_count, 0)
        AS daily_out_of_snapshot_target_count,
    COALESCE(cumulative.cumulative_snapshot_target_count, 0)
        AS cumulative_snapshot_target_count,
    COALESCE(cumulative.cumulative_live_target_count, 0)
        AS cumulative_live_target_count,
    CASE
        WHEN COALESCE(axis.go_live_target_count, 0) = 0 THEN NULL
        ELSE COALESCE(cumulative.cumulative_snapshot_target_count, 0)::numeric
             / axis.go_live_target_count
    END AS cumulative_snapshot_progress_ratio,
    COALESCE(detail.breeding_source_detail_count, 0)
        AS breeding_source_detail_count,
    COALESCE(detail.reported_breeding_habitat_count, 0)
        AS reported_breeding_habitat_count,
    COALESCE(detail.larval_presence_answered_detail_count, 0)
        AS larval_presence_answered_detail_count,
    COALESCE(detail.larval_positive_detail_count, 0)
        AS larval_positive_detail_count,
    CASE
        WHEN COALESCE(detail.larval_presence_answered_detail_count, 0) = 0
            THEN NULL
        ELSE detail.larval_positive_detail_count::numeric
             / detail.larval_presence_answered_detail_count
    END AS larval_positivity_ratio,
    COALESCE(detail.indoor_lsm_detail_count, 0) AS indoor_lsm_detail_count,
    COALESCE(detail.sample_collected_detail_count, 0)
        AS sample_collected_detail_count,
    COALESCE(detail.other_participation_detail_count, 0)
        AS other_participation_detail_count,
    COALESCE(intervention.intervention_category_detail_count, 0)
        AS intervention_category_detail_count,
    COALESCE(
        intervention.intervention_category_counts_json,
        '{}'::jsonb
    ) AS intervention_category_counts_json,
    COALESCE(detail.reported_temphos_ml, 0) AS reported_temphos_ml,
    COALESCE(detail.reported_growth_regulator_grams, 0)
        AS reported_growth_regulator_grams,
    daily.median_form_entry_seconds,
    daily.minimum_form_entry_seconds,
    daily.maximum_form_entry_seconds,
    daily.latest_source_date,
    daily.latest_submission_created_date,
    daily.latest_start_entry_time,
    daily.latest_finished_entry_time,
    COALESCE(axis.readiness_warning_count, 0) AS readiness_warning_count,
    COALESCE(daily.submission_warning_count, 0) AS submission_warning_count,
    COALESCE(daily.form_entry_time_issue_count, 0)
        AS form_entry_time_issue_count,
    COALESCE(detail.negative_quantity_detail_count, 0)
        AS negative_quantity_detail_count,
    COALESCE(detail.detail_warning_count, 0) AS detail_warning_count,
    CASE
        WHEN COALESCE(daily.production_submission_count, 0) = 0
            THEN 'not_yet_observed'
        ELSE 'observed'
    END AS observation_status,
    CASE
        WHEN axis.team_uid IS NULL
          OR (
              daily.workday_option_uid IS NULL
              AND COALESCE(daily.production_submission_count, 0) > 0
          )
          OR COALESCE(axis.readiness_warning_count, 0) > 0
          OR COALESCE(daily.daily_out_of_snapshot_target_count, 0) > 0
          OR COALESCE(daily.submission_warning_count, 0) > 0
          OR COALESCE(daily.form_entry_time_issue_count, 0) > 0
          OR COALESCE(detail.negative_quantity_detail_count, 0) > 0
          OR COALESCE(detail.detail_warning_count, 0) > 0
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS metric_quality_status,
    CASE
        WHEN COALESCE(axis.workday_sort_order, daily.workday_sort_order)
             IS NOT NULL
            THEN (
                     SELECT activity.start_date::date
                     FROM public.activity activity
                     WHERE activity.uid = 'GipTtuKF85W'
                 )
                 + COALESCE(
                       axis.workday_sort_order,
                       daily.workday_sort_order
                   )::integer - 1
    END AS workday_date
FROM expected_axis axis
FULL JOIN daily_submission daily
    ON daily.team_uid = axis.team_uid
   AND daily.workday_option_uid = axis.workday_option_uid
   AND daily.governorate_uid IS NOT DISTINCT FROM axis.governorate_uid
   AND daily.district_uid IS NOT DISTINCT FROM axis.district_uid
LEFT JOIN daily_detail detail
    ON detail.team_uid = COALESCE(axis.team_uid, daily.team_uid)
   AND detail.workday_option_uid IS NOT DISTINCT FROM
       COALESCE(axis.workday_option_uid, daily.workday_option_uid)
   AND detail.governorate_uid IS NOT DISTINCT FROM
       COALESCE(axis.governorate_uid, daily.governorate_uid)
   AND detail.district_uid IS NOT DISTINCT FROM
       COALESCE(axis.district_uid, daily.district_uid)
LEFT JOIN intervention_rollup intervention
    ON intervention.team_uid = COALESCE(axis.team_uid, daily.team_uid)
   AND intervention.workday_option_uid IS NOT DISTINCT FROM
       COALESCE(axis.workday_option_uid, daily.workday_option_uid)
   AND intervention.governorate_uid IS NOT DISTINCT FROM
       COALESCE(axis.governorate_uid, daily.governorate_uid)
   AND intervention.district_uid IS NOT DISTINCT FROM
       COALESCE(axis.district_uid, daily.district_uid)
LEFT JOIN cumulative_progress cumulative
    ON cumulative.team_uid = axis.team_uid
   AND cumulative.workday_option_uid = axis.workday_option_uid
   AND cumulative.governorate_uid IS NOT DISTINCT FROM axis.governorate_uid
   AND cumulative.district_uid IS NOT DISTINCT FROM axis.district_uid;

COMMENT ON VIEW lsm_work.lsm_field_progress_workday_source IS
    'Internal exact calculation view for one current or observed field team/target-governorate/target-district/workday with zero-safe readiness, stable snapshot/current live scope, daily and cumulative distinct target progress, detail/output measures, intervention category counts, operational entry-duration diagnostics, and responsibility axes.';

CREATE OR REPLACE VIEW lsm_work.lsm_supervision_progress_workday_source AS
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
    WHERE element.template_uid = 'QIMwgBqVsqW'
      AND lower(element.safe_name) = 'workdays'
      AND option_value.deleted_at IS NULL
),
current_management AS (
    SELECT DISTINCT
        manager.uid AS supervisor_team_uid,
        manager.code AS supervisor_team_code,
        manager.name AS supervisor_team_name,
        managed.uid AS field_team_uid,
        managed.code AS field_team_code,
        managed.name AS field_team_name
    FROM public.team_managed_teams relationship
    JOIN public.team manager
        ON manager.id = relationship.team_id
    JOIN public.team managed
        ON managed.id = relationship.managed_team_id
    JOIN public.activity activity
        ON activity.id = manager.activity_id
    WHERE activity.uid = 'GipTtuKF85W'
      AND NOT COALESCE(manager.disabled, false)
      AND NOT COALESCE(managed.disabled, false)
),
expected_axis AS (
    SELECT management.*, workday.*
    FROM current_management management
    CROSS JOIN workday_option workday
),
expected_count AS (
    SELECT
        supervisor_team_uid,
        workday_option_uid,
        count(DISTINCT field_team_uid) AS expected_managed_team_count
    FROM expected_axis
    GROUP BY supervisor_team_uid, workday_option_uid
),
ranked_report AS (
    SELECT
        report.*,
        count(*) OVER (
            PARTITION BY
                report.operational_supervisor_team_uid,
                report.selected_team_uid,
                report.workday_option_uid
        ) AS report_detail_count,
        row_number() OVER (
            PARTITION BY
                report.operational_supervisor_team_uid,
                report.selected_team_uid,
                report.workday_option_uid
            ORDER BY
                report.source_date DESC NULLS LAST,
                report.finished_entry_time DESC NULLS LAST,
                report.submission_created_date DESC NULLS LAST,
                report.submission_uid DESC,
                report.detail_event_id DESC
        ) AS latest_report_rank
    FROM lsm_work.lsm_supervision_authority_projection report
    WHERE report.production_classification = 'production'
),
latest_report AS (
    SELECT *
    FROM ranked_report
    WHERE latest_report_rank = 1
),
reported_count AS (
    SELECT
        operational_supervisor_team_uid AS supervisor_team_uid,
        workday_option_uid,
        count(DISTINCT selected_team_uid) FILTER (
            WHERE selected_team_uid IS NOT NULL
              AND selected_team_management_status =
                  'selected_team_currently_managed'
        ) AS selected_team_reported_count
    FROM ranked_report
    GROUP BY operational_supervisor_team_uid, workday_option_uid
),
direct_progress AS (
    SELECT
        field_team_uid,
        workday_option_uid,
        sum(go_live_target_count) AS go_live_target_count,
        sum(live_target_count) AS live_target_count,
        sum(cumulative_snapshot_target_count)
            AS cumulative_snapshot_target_count,
        sum(cumulative_live_target_count) AS cumulative_live_target_count,
        sum(production_submission_count) AS production_submission_count,
        sum(breeding_source_detail_count) AS breeding_source_detail_count,
        max(latest_source_date) AS latest_direct_source_date,
        max(latest_submission_created_date)
            AS latest_direct_submission_created_date
    FROM lsm_work.lsm_field_progress_workday_source
    GROUP BY field_team_uid, workday_option_uid
)
SELECT
    md5(
        'lsm_supervision_progress_workday:' ||
        COALESCE(axis.supervisor_team_uid, report.operational_supervisor_team_uid)
        || ':' ||
        COALESCE(axis.field_team_uid, report.selected_team_uid, 'missing_team')
        || ':' ||
        COALESCE(
            axis.workday_option_uid,
            report.workday_option_uid,
            'missing_workday'
        )
    ) AS supervision_progress_workday_key,
    'GipTtuKF85W'::text AS activity_uid,
    'QIMwgBqVsqW'::text AS template_uid,
    COALESCE(
        axis.supervisor_team_uid,
        report.operational_supervisor_team_uid
    ) AS operational_supervisor_team_uid,
    COALESCE(
        axis.supervisor_team_code,
        report.operational_supervisor_team_code
    ) AS operational_supervisor_team_code,
    COALESCE(
        axis.supervisor_team_name,
        report.operational_supervisor_team_name
    ) AS operational_supervisor_team_name,
    COALESCE(axis.field_team_uid, report.selected_team_uid) AS field_team_uid,
    COALESCE(axis.field_team_code, report.selected_team_code)
        AS field_team_code,
    COALESCE(axis.field_team_name, report.selected_team_name)
        AS field_team_name,
    COALESCE(axis.workday_option_uid, report.workday_option_uid)
        AS workday_option_uid,
    COALESCE(axis.workday_code, report.workday_code) AS workday_code,
    COALESCE(axis.workday_name, report.workday_code) AS workday_name,
    COALESCE(axis.workday_sort_order, resolved_workday.workday_sort_order)
        AS workday_sort_order,
    axis.field_team_uid IS NOT NULL AS current_managed_team_flag,
    COALESCE(expected.expected_managed_team_count, 0)
        AS expected_managed_team_count,
    COALESCE(reported.selected_team_reported_count, 0)
        AS selected_team_reported_count,
    greatest(
        COALESCE(expected.expected_managed_team_count, 0)
        - COALESCE(reported.selected_team_reported_count, 0),
        0
    ) AS missing_managed_team_report_count,
    COALESCE(report.report_detail_count, 0) AS report_detail_count,
    greatest(COALESCE(report.report_detail_count, 0) - 1, 0)
        AS duplicate_report_detail_count,
    report.submission_uid AS latest_report_submission_uid,
    report.detail_event_id AS latest_report_detail_event_id,
    report.source_date AS latest_report_source_date,
    report.submission_created_date AS latest_report_submission_created_date,
    report.finished_entry_time AS latest_report_finished_entry_time,
    report.cumulative_covered_villages AS reported_cumulative_covered_villages,
    report.cumulative_remaining_villages
        AS reported_cumulative_remaining_villages,
    report.cumulative_performance_ratio AS source_reported_performance_ratio,
    report.derived_covered_ratio AS derived_reported_covered_ratio,
    CASE
        WHEN report.cumulative_performance_ratio IS NULL
          OR report.derived_covered_ratio IS NULL THEN NULL
        ELSE report.cumulative_performance_ratio
             - report.derived_covered_ratio
    END AS source_minus_derived_reported_ratio,
    direct.go_live_target_count AS direct_go_live_target_count,
    direct.live_target_count AS direct_live_target_count,
    direct.cumulative_snapshot_target_count
        AS direct_cumulative_snapshot_target_count,
    direct.cumulative_live_target_count AS direct_cumulative_live_target_count,
    CASE
        WHEN COALESCE(direct.go_live_target_count, 0) = 0 THEN NULL
        ELSE direct.cumulative_snapshot_target_count::numeric
             / direct.go_live_target_count * 100
    END AS direct_cumulative_snapshot_progress_percent,
    CASE
        WHEN report.cumulative_covered_villages IS NULL
          OR direct.cumulative_snapshot_target_count IS NULL THEN NULL
        ELSE report.cumulative_covered_villages
             - direct.cumulative_snapshot_target_count
    END AS reported_covered_minus_direct_snapshot_targets,
    COALESCE(direct.production_submission_count, 0)
        AS direct_production_submission_count,
    COALESCE(direct.breeding_source_detail_count, 0)
        AS direct_breeding_source_detail_count,
    direct.latest_direct_source_date,
    direct.latest_direct_submission_created_date,
    report.temporarily_managed_habitats,
    report.permanently_managed_habitats,
    report.habitats_requiring_heavy_equipment,
    report.initiatively_managed_habitats,
    report.local_authorities_managed_habitats,
    report.total_tires_collected,
    report.community_initiative_teams,
    report.community_initiative_team_members,
    report.official_initiative_parties_json,
    CASE
        WHEN report.supervision_authority_key IS NULL
            THEN 'supervisor_not_reported'
        WHEN direct.field_team_uid IS NULL THEN 'direct_side_not_available'
        ELSE 'both_sources_present'
    END AS reconciliation_status,
    CASE
        WHEN report.supervision_authority_key IS NULL
            THEN 'not_yet_observed'
        ELSE 'observed'
    END AS observation_status,
    CASE
        WHEN axis.field_team_uid IS NULL
          OR (
              report.workday_option_uid IS NULL
              AND report.supervision_authority_key IS NOT NULL
          )
          OR COALESCE(report.report_detail_count, 0) > 1
          OR report.authority_quality_status IS NOT NULL
             AND report.authority_quality_status <> 'valid'
          OR (
              report.cumulative_performance_ratio IS NOT NULL
              AND report.derived_covered_ratio IS NOT NULL
              AND round(report.cumulative_performance_ratio, 2) <>
                  round(report.derived_covered_ratio, 2)
          ) THEN 'valid_with_warning'
        ELSE 'valid'
    END AS metric_quality_status,
    CASE
        WHEN resolved_workday.workday_sort_order IS NOT NULL
            THEN (
                     SELECT activity.start_date::date
                     FROM public.activity activity
                     WHERE activity.uid = 'GipTtuKF85W'
                 )
                 + resolved_workday.workday_sort_order::integer - 1
    END AS workday_date
FROM expected_axis axis
FULL JOIN latest_report report
    ON report.operational_supervisor_team_uid = axis.supervisor_team_uid
   AND report.selected_team_uid = axis.field_team_uid
   AND report.workday_option_uid = axis.workday_option_uid
LEFT JOIN workday_option resolved_workday
    ON resolved_workday.workday_option_uid = COALESCE(
        axis.workday_option_uid,
        report.workday_option_uid
    )
LEFT JOIN expected_count expected
    ON expected.supervisor_team_uid = COALESCE(
        axis.supervisor_team_uid,
        report.operational_supervisor_team_uid
    )
   AND expected.workday_option_uid IS NOT DISTINCT FROM COALESCE(
       axis.workday_option_uid,
       report.workday_option_uid
   )
LEFT JOIN reported_count reported
    ON reported.supervisor_team_uid = COALESCE(
        axis.supervisor_team_uid,
        report.operational_supervisor_team_uid
    )
   AND reported.workday_option_uid IS NOT DISTINCT FROM COALESCE(
       axis.workday_option_uid,
       report.workday_option_uid
   )
LEFT JOIN direct_progress direct
    ON direct.field_team_uid = COALESCE(
        axis.field_team_uid,
        report.selected_team_uid
    )
   AND direct.workday_option_uid IS NOT DISTINCT FROM COALESCE(
       axis.workday_option_uid,
       report.workday_option_uid
   );

COMMENT ON VIEW lsm_work.lsm_supervision_progress_workday_source IS
    'Internal exact calculation view for one current managed or observed selected field team/supervisor/workday with zero-safe coverage, deterministic latest supervisor report using operational business times, separate source/derived ratios, direct-field comparison, raw management-output fields, and warnings; cumulative reports are never summed across workdays.';

CREATE OR REPLACE VIEW lsm_work.lsm_larvicide_reported_workday_source AS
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
    WHERE element.template_uid = 'gGyX1CVnOaw'
      AND lower(element.safe_name) = 'workdays'
      AND option_value.deleted_at IS NULL
),
current_management AS (
    SELECT DISTINCT
        manager.uid AS supervisor_team_uid,
        manager.code AS supervisor_team_code,
        manager.name AS supervisor_team_name,
        managed.uid AS field_team_uid,
        managed.code AS field_team_code,
        managed.name AS field_team_name
    FROM public.team_managed_teams relationship
    JOIN public.team manager
        ON manager.id = relationship.team_id
    JOIN public.team managed
        ON managed.id = relationship.managed_team_id
    JOIN public.activity activity
        ON activity.id = manager.activity_id
    WHERE activity.uid = 'GipTtuKF85W'
      AND NOT COALESCE(manager.disabled, false)
      AND NOT COALESCE(managed.disabled, false)
),
expected_axis AS (
    SELECT management.*, workday.*
    FROM current_management management
    CROSS JOIN workday_option workday
),
reported AS (
    SELECT
        detail.operational_supervisor_team_uid,
        min(detail.operational_supervisor_team_code)
            AS operational_supervisor_team_code,
        min(detail.operational_supervisor_team_name)
            AS operational_supervisor_team_name,
        detail.selected_team_uid,
        min(detail.selected_team_code) AS selected_team_code,
        min(detail.selected_team_name) AS selected_team_name,
        detail.workday_option_uid,
        min(detail.workday_code) AS workday_code,
        detail.larvicide_option_uid,
        min(detail.larvicide_code) AS larvicide_code,
        min(detail.larvicide_name) AS larvicide_name,
        detail.submitted_unit_option_uid,
        min(detail.submitted_unit_code) AS submitted_unit_code,
        min(detail.submitted_unit_name) AS submitted_unit_name,
        detail.base_unit_code,
        min(detail.unit_multiplier) AS unit_multiplier,
        detail.movement_option_uid,
        min(detail.movement_code) AS movement_code,
        min(detail.movement_name) AS movement_name,
        min(detail.product_unit_status) AS product_unit_status,
        count(*) AS movement_detail_count,
        count(DISTINCT detail.submission_uid) AS movement_submission_count,
        sum(detail.opening_quantity) AS reported_opening_native_quantity,
        sum(detail.delivered_quantity) AS reported_delivered_native_quantity,
        sum(detail.consumed_quantity) AS reported_consumed_native_quantity,
        sum(detail.remaining_quantity) AS reported_remaining_native_quantity,
        sum(detail.returned_quantity) AS reported_returned_native_quantity,
        sum(detail.closing_quantity) AS reported_closing_native_quantity,
        sum(detail.native_single_field_quantity)
            AS reported_single_field_native_quantity,
        sum(detail.normalized_single_field_quantity)
            AS reported_single_field_normalized_quantity,
        sum(detail.normalized_delivered_quantity)
            AS reported_delivered_normalized_quantity,
        sum(detail.normalized_consumed_quantity)
            AS reported_consumed_normalized_quantity,
        sum(detail.normalized_remaining_quantity)
            AS reported_remaining_normalized_quantity,
        count(*) FILTER (
            WHERE detail.movement_code IS NULL
               OR lower(detail.movement_code) = 'opening'
                  AND detail.opening_quantity IS NULL
               OR lower(detail.movement_code) = 'journal'
                  AND (
                      detail.delivered_quantity IS NULL
                      OR detail.consumed_quantity IS NULL
                      OR detail.remaining_quantity IS NULL
                  )
               OR lower(detail.movement_code) = 'returned'
                  AND detail.returned_quantity IS NULL
               OR lower(detail.movement_code) = 'closing'
                  AND detail.closing_quantity IS NULL
        ) AS missing_applicable_quantity_row_count,
        count(*) FILTER (
            WHERE lower(detail.movement_code) = 'opening'
                  AND (
                      detail.delivered_quantity IS NOT NULL
                      OR detail.consumed_quantity IS NOT NULL
                      OR detail.remaining_quantity IS NOT NULL
                      OR detail.returned_quantity IS NOT NULL
                      OR detail.closing_quantity IS NOT NULL
                  )
               OR lower(detail.movement_code) = 'journal'
                  AND (
                      detail.opening_quantity IS NOT NULL
                      OR detail.returned_quantity IS NOT NULL
                      OR detail.closing_quantity IS NOT NULL
                  )
               OR lower(detail.movement_code) = 'returned'
                  AND (
                      detail.opening_quantity IS NOT NULL
                      OR detail.delivered_quantity IS NOT NULL
                      OR detail.consumed_quantity IS NOT NULL
                      OR detail.remaining_quantity IS NOT NULL
                      OR detail.closing_quantity IS NOT NULL
                  )
               OR lower(detail.movement_code) = 'closing'
                  AND (
                      detail.opening_quantity IS NOT NULL
                      OR detail.delivered_quantity IS NOT NULL
                      OR detail.consumed_quantity IS NOT NULL
                      OR detail.remaining_quantity IS NOT NULL
                      OR detail.returned_quantity IS NOT NULL
                  )
        ) AS nonapplicable_quantity_row_count,
        count(*) FILTER (
            WHERE COALESCE(detail.opening_quantity, 0) < 0
               OR COALESCE(detail.delivered_quantity, 0) < 0
               OR COALESCE(detail.consumed_quantity, 0) < 0
               OR COALESCE(detail.remaining_quantity, 0) < 0
               OR COALESCE(detail.returned_quantity, 0) < 0
               OR COALESCE(detail.closing_quantity, 0) < 0
        ) AS negative_quantity_row_count,
        count(*) FILTER (
            WHERE lower(detail.movement_code) = 'journal'
              AND detail.delivered_quantity IS NOT NULL
              AND detail.consumed_quantity IS NOT NULL
              AND detail.remaining_quantity IS NOT NULL
              AND detail.remaining_quantity <>
                  detail.delivered_quantity - detail.consumed_quantity
        ) AS journal_candidate_delta_row_count,
        count(*) FILTER (
            WHERE detail.authority_quality_status <> 'valid'
        ) AS authority_warning_row_count,
        max(detail.source_date) AS latest_source_date,
        max(detail.submission_created_date)
            AS latest_submission_created_date,
        max(detail.finished_entry_time) AS latest_finished_entry_time
    FROM lsm_work.lsm_larvicide_authority_projection detail
    WHERE detail.production_classification = 'production'
    GROUP BY
        detail.operational_supervisor_team_uid,
        detail.selected_team_uid,
        detail.workday_option_uid,
        detail.larvicide_option_uid,
        detail.submitted_unit_option_uid,
        detail.base_unit_code,
        detail.movement_option_uid
)
SELECT
    md5(
        'lsm_larvicide_reported_workday:' ||
        COALESCE(axis.supervisor_team_uid, report.operational_supervisor_team_uid)
        || ':' ||
        COALESCE(axis.field_team_uid, report.selected_team_uid, 'missing_team')
        || ':' ||
        COALESCE(
            axis.workday_option_uid,
            report.workday_option_uid,
            'missing_workday'
        ) || ':' ||
        COALESCE(report.larvicide_option_uid, 'no_product') || ':' ||
        COALESCE(report.submitted_unit_option_uid, 'no_unit') || ':' ||
        COALESCE(report.movement_option_uid, 'no_movement')
    ) AS larvicide_reported_workday_key,
    'GipTtuKF85W'::text AS activity_uid,
    'gGyX1CVnOaw'::text AS template_uid,
    COALESCE(
        axis.supervisor_team_uid,
        report.operational_supervisor_team_uid
    ) AS operational_supervisor_team_uid,
    COALESCE(
        axis.supervisor_team_code,
        report.operational_supervisor_team_code
    ) AS operational_supervisor_team_code,
    COALESCE(
        axis.supervisor_team_name,
        report.operational_supervisor_team_name
    ) AS operational_supervisor_team_name,
    COALESCE(axis.field_team_uid, report.selected_team_uid) AS field_team_uid,
    COALESCE(axis.field_team_code, report.selected_team_code)
        AS field_team_code,
    COALESCE(axis.field_team_name, report.selected_team_name)
        AS field_team_name,
    COALESCE(axis.workday_option_uid, report.workday_option_uid)
        AS workday_option_uid,
    COALESCE(axis.workday_code, report.workday_code) AS workday_code,
    COALESCE(axis.workday_name, report.workday_code) AS workday_name,
    COALESCE(axis.workday_sort_order, resolved_workday.workday_sort_order)
        AS workday_sort_order,
    axis.field_team_uid IS NOT NULL AS current_managed_team_flag,
    report.larvicide_option_uid,
    report.larvicide_code,
    report.larvicide_name,
    report.submitted_unit_option_uid,
    report.submitted_unit_code,
    report.submitted_unit_name,
    report.base_unit_code,
    report.unit_multiplier,
    report.movement_option_uid,
    report.movement_code,
    report.movement_name,
    report.product_unit_status,
    COALESCE(report.movement_detail_count, 0) AS movement_detail_count,
    COALESCE(report.movement_submission_count, 0) AS movement_submission_count,
    report.reported_opening_native_quantity,
    report.reported_delivered_native_quantity,
    report.reported_consumed_native_quantity,
    report.reported_remaining_native_quantity,
    report.reported_returned_native_quantity,
    report.reported_closing_native_quantity,
    report.reported_single_field_native_quantity,
    report.reported_single_field_normalized_quantity,
    report.reported_delivered_normalized_quantity,
    report.reported_consumed_normalized_quantity,
    report.reported_remaining_normalized_quantity,
    COALESCE(report.missing_applicable_quantity_row_count, 0)
        AS missing_applicable_quantity_row_count,
    COALESCE(report.nonapplicable_quantity_row_count, 0)
        AS nonapplicable_quantity_row_count,
    COALESCE(report.negative_quantity_row_count, 0)
        AS negative_quantity_row_count,
    COALESCE(report.journal_candidate_delta_row_count, 0)
        AS journal_candidate_delta_row_count,
    COALESCE(report.authority_warning_row_count, 0)
        AS authority_warning_row_count,
    report.latest_source_date,
    report.latest_submission_created_date,
    report.latest_finished_entry_time,
    CASE
        WHEN report.movement_detail_count IS NULL THEN 'not_yet_observed'
        ELSE 'observed'
    END AS observation_status,
    CASE
        WHEN (
              axis.field_team_uid IS NULL
              AND (
                  report.movement_code IS NULL
                  OR lower(report.movement_code) NOT IN ('opening', 'closing')
              )
          )
          OR (
              report.workday_option_uid IS NULL
              AND report.movement_detail_count IS NOT NULL
          )
          OR (
              report.product_unit_status IS NOT NULL
              AND report.product_unit_status <> 'mapped_product_unit'
          )
          OR COALESCE(report.missing_applicable_quantity_row_count, 0) > 0
          OR COALESCE(report.nonapplicable_quantity_row_count, 0) > 0
          OR COALESCE(report.negative_quantity_row_count, 0) > 0
          OR COALESCE(report.journal_candidate_delta_row_count, 0) > 0
          OR COALESCE(report.authority_warning_row_count, 0) > 0
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS metric_quality_status,
    CASE
        WHEN resolved_workday.workday_sort_order IS NOT NULL
            THEN (
                     SELECT activity.start_date::date
                     FROM public.activity activity
                     WHERE activity.uid = 'GipTtuKF85W'
                 )
                 + resolved_workday.workday_sort_order::integer - 1
    END AS workday_date
FROM expected_axis axis
FULL JOIN reported report
    ON report.operational_supervisor_team_uid = axis.supervisor_team_uid
   AND report.selected_team_uid = axis.field_team_uid
   AND report.workday_option_uid = axis.workday_option_uid
LEFT JOIN workday_option resolved_workday
    ON resolved_workday.workday_option_uid = COALESCE(
        axis.workday_option_uid,
        report.workday_option_uid
    );

COMMENT ON VIEW lsm_work.lsm_larvicide_reported_workday_source IS
    'Internal exact calculation view for one current managed or observed applicable selected field team/supervisor/workday/product/native-unit/base-unit/movement group, with supervisor-level opening/closing rows retaining null selected team as not applicable, zero state, raw reported components, product-specific normalized quantities beside native values, field-level consistency diagnostics, and no inventory-balance claim.';

CREATE OR REPLACE VIEW lsm_work.lsm_entomology_observation_summary_source AS
WITH production_submission AS (
    SELECT *
    FROM lsm_work.lsm_observed_submission
    WHERE operational_role IN (
        'indoor_entomology', 'outdoor_entomology'
    )
      AND production_classification = 'production'
),
root_context AS (
    SELECT
        submission.submission_uid,
        submission.operational_role AS entomology_form_role,
        submission.template_uid,
        submission.template_code,
        submission.entomology_phase,
        submission.source_date,
        submission.submission_created_date,
        submission.start_entry_time,
        submission.finished_entry_time,
        submission.recorded_assignment_uid,
        submission.recorded_team_uid AS submitting_team_uid,
        submission.recorded_team_code AS submitting_team_code,
        submission.recorded_team_name AS submitting_team_name,
        submission.operational_supervisor_team_uid,
        submission.operational_supervisor_team_code,
        submission.operational_supervisor_team_name,
        submission.recorded_target_org_unit_uid,
        submission.recorded_target_org_unit_code,
        submission.recorded_target_org_unit_name,
        submission.governorate_uid,
        submission.governorate_code,
        submission.governorate_name,
        submission.district_uid,
        submission.district_code,
        submission.district_name,
        max(value.resolved_option_code) FILTER (
            WHERE lower(value.safe_name) =
                  'entomologicalsurveillancetype'
        ) AS surveillance_type_code,
        max(value.resolved_option_name) FILTER (
            WHERE lower(value.safe_name) =
                  'entomologicalsurveillancetype'
        ) AS surveillance_type_name,
        max(value.value_text) FILTER (
            WHERE lower(value.safe_name) = 'fixedstationname'
        ) AS fixed_station_name,
        max(value.resolved_option_code) FILTER (
            WHERE lower(value.safe_name) = 'indoor_surveillance_type'
        ) AS indoor_surveillance_mode_code,
        max(value.resolved_option_name) FILTER (
            WHERE lower(value.safe_name) = 'indoor_surveillance_type'
        ) AS indoor_surveillance_mode_name,
        max(value.resolved_option_code) FILTER (
            WHERE lower(value.safe_name) = 'mosquitocollectionmethod'
        ) AS mosquito_collection_method_code,
        max(value.resolved_option_name) FILTER (
            WHERE lower(value.safe_name) = 'mosquitocollectionmethod'
        ) AS mosquito_collection_method_name,
        max(value.resolved_option_code) FILTER (
            WHERE lower(value.safe_name) = 'adult_mosquito_present'
        ) AS adult_mosquito_present_code,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'buildingnumber'
        ) AS building_number,
        submission.observed_quality_status AS submission_quality_status
    FROM production_submission submission
    LEFT JOIN lsm_work.lsm_observed_value value
        ON value.submission_uid = submission.submission_uid
       AND value.root_event_flag
    GROUP BY
        submission.submission_uid,
        submission.operational_role,
        submission.template_uid,
        submission.template_code,
        submission.entomology_phase,
        submission.source_date,
        submission.submission_created_date,
        submission.start_entry_time,
        submission.finished_entry_time,
        submission.recorded_assignment_uid,
        submission.recorded_team_uid,
        submission.recorded_team_code,
        submission.recorded_team_name,
        submission.operational_supervisor_team_uid,
        submission.operational_supervisor_team_code,
        submission.operational_supervisor_team_name,
        submission.recorded_target_org_unit_uid,
        submission.recorded_target_org_unit_code,
        submission.recorded_target_org_unit_name,
        submission.governorate_uid,
        submission.governorate_code,
        submission.governorate_name,
        submission.district_uid,
        submission.district_code,
        submission.district_name,
        submission.observed_quality_status
),
detail_measure AS (
    SELECT
        detail.submission_uid,
        detail.detail_event_id,
        detail.repeat_family,
        (
            detail.detail_value_map #>>
            '{habitats.HabitatsExplored,value_number}'
        )::numeric AS habitats_explored,
        (
            detail.detail_value_map #>>
            '{habitats.HabitatsPositive,value_number}'
        )::numeric AS habitats_positive,
        (
            detail.detail_value_map #>>
            '{habitats.breeding_habitats_count,value_number}'
        )::numeric AS reported_breeding_habitats,
        (
            detail.detail_value_map #>>
            '{habitats.Larval_stage_presence,value_bool}'
        )::boolean AS larval_stage_presence,
        (
            detail.detail_value_map #>>
            '{habitats.SampleSentToReferenceLab,value_bool}'
        )::boolean AS sample_sent_to_reference_lab,
        detail.detail_value_map #>>
            '{habitats.sample_collected,resolved_option_code}'
            AS sample_collected_code,
        (
            detail.detail_value_map #>>
            '{adultClassification.NumberOfMosquitoesCollected,value_number}'
        )::numeric AS adult_mosquitoes_collected,
        (
            detail.detail_value_map #>>
            '{adultClassification.FeedMosquitoesNumber,value_number}'
        )::numeric AS fed_mosquitoes,
        (
            detail.detail_value_map #>>
            '{adultClassification.GravidMosquitosNumber,value_number}'
        )::numeric AS gravid_mosquitoes,
        (
            detail.detail_value_map #>>
            '{habitats.L4DensityPerDip,value_number}'
        )::numeric AS l4_density_per_dip,
        (
            detail.detail_value_map #>>
            '{habitats.PupaDensityPerDip,value_number}'
        )::numeric AS pupa_density_per_dip,
        COALESCE(
            detail.detail_value_map #>>
                '{adultClassification.AdultMosquitoSpecies,value_ref_uid}',
            detail.detail_value_map #>>
                '{adultClassification.OtherAdultMosquitoSpecies,value_text}',
            detail.detail_value_map #>>
                '{habitats.MosquitoSpeciesMulti,value_json}',
            detail.detail_value_map #>>
                '{habitats.MultiLarvalMosquitoSpecies,value_json}'
        ) IS NOT NULL AS species_observed_flag,
        detail.authority_quality_status
    FROM lsm_work.lsm_entomology_authority_projection detail
    WHERE detail.production_classification = 'production'
)
SELECT
    md5(
        'lsm_entomology_observation_summary:' ||
        root.entomology_form_role || ':' ||
        root.entomology_phase || ':' ||
        COALESCE(root.surveillance_type_code, 'no_surveillance_type') || ':' ||
        COALESCE(root.indoor_surveillance_mode_code, 'no_indoor_mode') || ':' ||
        COALESCE(
            root.mosquito_collection_method_code,
            'no_collection_method'
        ) || ':' ||
        COALESCE(root.fixed_station_name, 'no_station') || ':' ||
        COALESCE(root.recorded_target_org_unit_uid, 'no_target')
    ) AS entomology_observation_summary_key,
    'GipTtuKF85W'::text AS activity_uid,
    root.entomology_form_role,
    root.template_uid,
    min(root.template_code) AS template_code,
    root.entomology_phase,
    root.surveillance_type_code,
    root.surveillance_type_name,
    root.indoor_surveillance_mode_code,
    root.indoor_surveillance_mode_name,
    root.mosquito_collection_method_code,
    root.mosquito_collection_method_name,
    root.fixed_station_name,
    root.recorded_target_org_unit_uid AS target_org_unit_uid,
    min(root.recorded_target_org_unit_code) AS target_org_unit_code,
    min(root.recorded_target_org_unit_name) AS target_org_unit_name,
    root.governorate_uid,
    min(root.governorate_code) AS governorate_code,
    min(root.governorate_name) AS governorate_name,
    root.district_uid,
    min(root.district_code) AS district_code,
    min(root.district_name) AS district_name,
    root.operational_supervisor_team_uid,
    min(root.operational_supervisor_team_code)
        AS operational_supervisor_team_code,
    min(root.operational_supervisor_team_name)
        AS operational_supervisor_team_name,
    root.submitting_team_uid,
    min(root.submitting_team_code) AS submitting_team_code,
    min(root.submitting_team_name) AS submitting_team_name,
    min(root.source_date) AS first_source_date,
    max(root.source_date) AS latest_source_date,
    max(root.submission_created_date) AS latest_submission_created_date,
    max(root.finished_entry_time) AS latest_finished_entry_time,
    count(DISTINCT root.submission_uid) AS visit_count,
    count(DISTINCT root.recorded_target_org_unit_uid) AS observed_target_count,
    count(DISTINCT detail.detail_event_id) AS total_detail_count,
    count(DISTINCT detail.detail_event_id) FILTER (
        WHERE lower(detail.repeat_family) = 'habitats'
    ) AS habitat_detail_count,
    count(DISTINCT detail.detail_event_id) FILTER (
        WHERE lower(detail.repeat_family) = 'adultclassification'
    ) AS adult_classification_detail_count,
    sum(detail.reported_breeding_habitats)
        AS reported_breeding_habitat_count,
    sum(detail.habitats_explored) AS habitats_explored_count,
    sum(detail.habitats_positive) AS habitats_positive_count,
    CASE
        WHEN COALESCE(sum(detail.habitats_explored), 0) = 0 THEN NULL
        ELSE sum(detail.habitats_positive)
             / sum(detail.habitats_explored)
    END AS habitat_positivity_ratio,
    count(detail.larval_stage_presence)
        AS larval_presence_answered_detail_count,
    count(*) FILTER (WHERE detail.larval_stage_presence)
        AS larval_positive_detail_count,
    CASE
        WHEN count(detail.larval_stage_presence) = 0 THEN NULL
        ELSE count(*) FILTER (
                 WHERE detail.larval_stage_presence
             )::numeric / count(detail.larval_stage_presence)
    END AS larval_positivity_ratio,
    count(DISTINCT root.submission_uid) FILTER (
        WHERE root.adult_mosquito_present_code IS NOT NULL
    )
        AS adult_presence_answered_visit_count,
    count(DISTINCT root.submission_uid) FILTER (
        WHERE lower(root.adult_mosquito_present_code) = 'yes'
    ) AS adult_positive_visit_count,
    CASE
        WHEN count(DISTINCT root.submission_uid) FILTER (
                 WHERE root.adult_mosquito_present_code IS NOT NULL
             ) = 0 THEN NULL
        ELSE count(DISTINCT root.submission_uid) FILTER (
                 WHERE lower(root.adult_mosquito_present_code) = 'yes'
             )::numeric
             / count(DISTINCT root.submission_uid) FILTER (
                 WHERE root.adult_mosquito_present_code IS NOT NULL
             )
    END AS adult_positivity_ratio,
    count(*) FILTER (
        WHERE detail.sample_sent_to_reference_lab
           OR lower(detail.sample_collected_code) = 'yes'
    ) AS sample_collected_or_sent_detail_count,
    sum(detail.adult_mosquitoes_collected) AS adult_mosquitoes_collected,
    sum(detail.fed_mosquitoes) AS fed_mosquitoes,
    sum(detail.gravid_mosquitoes) AS gravid_mosquitoes,
    sum(detail.l4_density_per_dip) AS l4_density_per_dip_sum,
    sum(detail.pupa_density_per_dip) AS pupa_density_per_dip_sum,
    count(*) FILTER (WHERE detail.species_observed_flag)
        AS species_observation_detail_count,
    count(DISTINCT root.submission_uid) FILTER (
        WHERE root.submission_quality_status <> 'valid'
    ) AS submission_warning_count,
    count(DISTINCT detail.detail_event_id) FILTER (
        WHERE detail.authority_quality_status <> 'valid'
    ) AS detail_warning_count,
    CASE
        WHEN count(DISTINCT root.submission_uid) FILTER (
                 WHERE root.submission_quality_status <> 'valid'
             ) > 0
          OR count(DISTINCT detail.detail_event_id) FILTER (
                 WHERE detail.authority_quality_status <> 'valid'
             ) > 0 THEN 'valid_with_warning'
        ELSE 'valid'
    END AS metric_quality_status
FROM root_context root
LEFT JOIN detail_measure detail
    ON detail.submission_uid = root.submission_uid
GROUP BY
    root.entomology_form_role,
    root.template_uid,
    root.entomology_phase,
    root.surveillance_type_code,
    root.surveillance_type_name,
    root.indoor_surveillance_mode_code,
    root.indoor_surveillance_mode_name,
    root.mosquito_collection_method_code,
    root.mosquito_collection_method_name,
    root.fixed_station_name,
    root.recorded_target_org_unit_uid,
    root.governorate_uid,
    root.district_uid,
    root.operational_supervisor_team_uid,
    root.submitting_team_uid;

COMMENT ON VIEW lsm_work.lsm_entomology_observation_summary_source IS
    'Internal exact calculation view for the phase/form/surveillance-type/mode/method/station/target/team entomology summary with visits, habitat/adult detail counts, summed applicable numerators and denominators, larval/adult positivity, samples, collected adults, density and species signals; baseline/current phases remain explicit and no causal effect is claimed.';

CREATE OR REPLACE VIEW lsm_work.lsm_data_quality_issue_source AS
WITH observed_submission_source AS MATERIALIZED (
    SELECT * FROM lsm_work.lsm_observed_submission
),
observed_value_source AS MATERIALIZED (
    SELECT * FROM lsm_work.lsm_observed_value
),
readiness_source AS MATERIALIZED (
    SELECT * FROM lsm_work.lsm_scope_readiness_projection
),
field_authority_source AS MATERIALIZED (
    SELECT * FROM lsm_work.lsm_field_authority_projection
),
supervision_authority_source AS MATERIALIZED (
    SELECT * FROM lsm_work.lsm_supervision_authority_projection
),
larvicide_authority_source AS MATERIALIZED (
    SELECT * FROM lsm_work.lsm_larvicide_authority_projection
),
entomology_authority_source AS MATERIALIZED (
    SELECT * FROM lsm_work.lsm_entomology_authority_projection
),
submission_issue AS (
    SELECT
        issue.issue_family,
        issue.issue_code,
        issue.issue_severity,
        'lsm_observed_submission'::text AS affected_surface,
        'submission_uid'::text AS lineage_type,
        submission.submission_uid::text AS lineage_key,
        submission.activity_uid,
        submission.operational_role,
        submission.template_uid,
        submission.production_classification,
        submission.entomology_phase,
        submission.workday_code,
        submission.source_date,
        submission.recorded_assignment_uid AS assignment_uid,
        submission.recorded_team_uid AS submitting_team_uid,
        NULL::text AS selected_team_uid,
        submission.recorded_target_org_unit_uid AS target_org_unit_uid,
        submission.operational_supervisor_team_uid AS supervisor_team_uid,
        submission.submission_uid,
        NULL::text AS detail_event_id,
        issue.issue_value_text,
        NULL::numeric AS issue_value_number,
        submission.submission_created_date,
        submission.submission_last_modified_date,
        issue.issue_detail
    FROM observed_submission_source submission
    CROSS JOIN LATERAL (
        VALUES
            (
                'version',
                'noncurrent_template_version',
                'warning',
                NOT submission.current_template_version_flag,
                submission.template_version_no::text,
                'Recorded template version differs from the current live model.'
            ),
            (
                'time',
                submission.time_field_status,
                'warning',
                submission.time_field_status <> 'valid',
                submission.time_field_status,
                'An applicable team-selected workday or source date is missing.'
            ),
            (
                'event_integrity',
                submission.root_integrity_status,
                'unresolved',
                submission.root_integrity_status <> 'valid',
                submission.root_event_count::text,
                'Active root-event count does not equal one.'
            ),
            (
                'recorded_context',
                submission.recorded_assignment_status,
                CASE
                    WHEN submission.recorded_assignment_status =
                         'recorded_assignment_missing' THEN 'unresolved'
                    ELSE 'warning'
                END,
                submission.recorded_assignment_status <>
                    'recorded_assignment_resolved',
                submission.recorded_assignment_status,
                'Recorded assignment is missing or no longer active.'
            ),
            (
                'current_context',
                submission.recorded_current_context_status,
                'warning',
                submission.recorded_current_context_status <>
                    'recorded_matches_current',
                submission.recorded_current_context_status,
                'Recorded assignment/team/target differs from current context.'
            ),
            (
                'responsibility',
                submission.current_responsibility_status,
                'warning',
                submission.current_responsibility_status <>
                    'current_responsibility_resolved',
                submission.current_responsibility_status,
                'Current operational responsibility is missing or ambiguous.'
            ),
            (
                'eligibility',
                'activity_template_scope_unresolved',
                'unresolved',
                submission.activity_template_scope_key IS NULL,
                submission.activity_template_scope_status,
                'Accepted activity/template eligibility did not resolve.'
            )
    ) AS issue(
        issue_family,
        issue_code,
        issue_severity,
        issue_triggered,
        issue_value_text,
        issue_detail
    )
    WHERE issue.issue_triggered
),
duplicate_submission_issue AS (
    SELECT
        'duplicate_observation'::text AS issue_family,
        'duplicate_team_target_form_workday'::text AS issue_code,
        'warning'::text AS issue_severity,
        'lsm_observed_submission'::text AS affected_surface,
        'team_target_form_workday'::text AS lineage_type,
        md5(
            submission.template_uid || ':' ||
            COALESCE(submission.recorded_team_uid, 'missing_team') || ':' ||
            COALESCE(
                submission.recorded_target_org_unit_uid,
                'missing_target'
            ) || ':' ||
            COALESCE(submission.workday_option_uid, 'missing_workday')
        ) AS lineage_key,
        min(submission.activity_uid) AS activity_uid,
        min(submission.operational_role) AS operational_role,
        submission.template_uid,
        min(submission.production_classification)
            AS production_classification,
        min(submission.entomology_phase) AS entomology_phase,
        min(submission.workday_code) AS workday_code,
        max(submission.source_date) AS source_date,
        NULL::text AS assignment_uid,
        submission.recorded_team_uid AS submitting_team_uid,
        NULL::text AS selected_team_uid,
        submission.recorded_target_org_unit_uid AS target_org_unit_uid,
        min(submission.operational_supervisor_team_uid)
            AS supervisor_team_uid,
        NULL::text AS submission_uid,
        NULL::text AS detail_event_id,
        count(*)::text AS issue_value_text,
        count(*)::numeric AS issue_value_number,
        min(submission.submission_created_date) AS submission_created_date,
        max(submission.submission_last_modified_date)
            AS submission_last_modified_date,
        'More than one production submission exists for the same team, target, form, and workday.'::text
            AS issue_detail
    FROM observed_submission_source submission
    WHERE submission.production_classification = 'production'
    GROUP BY
        submission.template_uid,
        submission.recorded_team_uid,
        submission.recorded_target_org_unit_uid,
        submission.workday_option_uid
    HAVING count(*) > 1
),
readiness_issue AS (
    SELECT
        'readiness'::text AS issue_family,
        readiness.readiness_quality_status AS issue_code,
        CASE
            WHEN readiness.readiness_quality_status = 'unresolved'
                THEN 'unresolved'
            ELSE 'warning'
        END AS issue_severity,
        'lsm_scope_readiness_projection'::text AS affected_surface,
        'assignment_template'::text AS lineage_type,
        readiness.readiness_key AS lineage_key,
        readiness.activity_uid,
        readiness.operational_role,
        readiness.template_uid,
        NULL::text AS production_classification,
        NULL::text AS entomology_phase,
        NULL::text AS workday_code,
        NULL::timestamp AS source_date,
        readiness.assignment_uid,
        readiness.team_uid AS submitting_team_uid,
        NULL::text AS selected_team_uid,
        readiness.target_org_unit_uid,
        readiness.operational_supervisor_team_uid AS supervisor_team_uid,
        NULL::text AS submission_uid,
        NULL::text AS detail_event_id,
        readiness.scope_change_status AS issue_value_text,
        NULL::numeric AS issue_value_number,
        NULL::timestamp AS submission_created_date,
        NULL::timestamp AS submission_last_modified_date,
        'Current assignment/form readiness contains unresolved or warning context.'::text
            AS issue_detail
    FROM readiness_source readiness
    WHERE readiness.readiness_quality_status <> 'valid'
),
field_detail_issue AS (
    SELECT
        issue.issue_family,
        issue.issue_code,
        'warning'::text AS issue_severity,
        'lsm_field_authority_projection'::text AS affected_surface,
        'detail_event_id'::text AS lineage_type,
        detail.detail_event_id::text AS lineage_key,
        detail.activity_uid,
        'field_work'::text AS operational_role,
        detail.template_uid,
        detail.production_classification,
        'not_applicable'::text AS entomology_phase,
        detail.workday_code,
        detail.source_date,
        detail.recorded_assignment_uid AS assignment_uid,
        detail.submitting_field_team_uid AS submitting_team_uid,
        NULL::text AS selected_team_uid,
        detail.recorded_target_org_unit_uid AS target_org_unit_uid,
        detail.operational_supervisor_team_uid AS supervisor_team_uid,
        detail.submission_uid,
        detail.detail_event_id,
        issue.issue_value_text,
        issue.issue_value_number,
        detail.submission_created_date,
        NULL::timestamp AS submission_last_modified_date,
        issue.issue_detail
    FROM field_authority_source detail
    CROSS JOIN LATERAL (
        VALUES
            (
                'current_field',
                'detail_contains_noncurrent_field',
                NOT COALESCE(detail.all_values_in_current_model_flag, false),
                detail.all_values_in_current_model_flag::text,
                NULL::numeric,
                'One or more detail values are outside the current field model.'
            ),
            (
                'readiness',
                'recorded_assignment_not_currently_ready',
                detail.live_target_list_key IS NULL,
                detail.scope_change_status,
                NULL::numeric,
                'Recorded field assignment does not resolve in current live readiness.'
            ),
            (
                'quantity',
                'negative_field_quantity',
                detail.breeding_habitats_count < 0
                OR detail.temphos_ml < 0
                OR detail.growth_regulator_grams < 0,
                NULL::text,
                least(
                    detail.breeding_habitats_count,
                    detail.temphos_ml,
                    detail.growth_regulator_grams
                ),
                'A reported field count or quantity is negative.'
            )
    ) AS issue(
        issue_family,
        issue_code,
        issue_triggered,
        issue_value_text,
        issue_value_number,
        issue_detail
    )
    WHERE issue.issue_triggered
),
field_root_context AS (
    SELECT
        submission.submission_uid,
        submission.activity_uid,
        submission.template_uid,
        submission.production_classification,
        submission.workday_code,
        submission.source_date,
        submission.recorded_assignment_uid,
        submission.recorded_team_uid,
        submission.recorded_target_org_unit_uid,
        submission.operational_supervisor_team_uid,
        submission.submission_created_date,
        submission.submission_last_modified_date,
        submission.detail_event_count,
        bool_or(value.value_bool) FILTER (
            WHERE lower(value.safe_name) = 'presence_of_breeding_sites'
        ) AS breeding_sites_present
    FROM observed_submission_source submission
    LEFT JOIN observed_value_source value
        ON value.submission_uid = submission.submission_uid
       AND value.root_event_flag
    WHERE submission.operational_role = 'field_work'
    GROUP BY
        submission.submission_uid,
        submission.activity_uid,
        submission.template_uid,
        submission.production_classification,
        submission.workday_code,
        submission.source_date,
        submission.recorded_assignment_uid,
        submission.recorded_team_uid,
        submission.recorded_target_org_unit_uid,
        submission.operational_supervisor_team_uid,
        submission.submission_created_date,
        submission.submission_last_modified_date,
        submission.detail_event_count
),
field_root_issue AS (
    SELECT
        'root_detail_consistency'::text AS issue_family,
        'field_root_detail_contradiction'::text AS issue_code,
        'warning'::text AS issue_severity,
        'lsm_observed_submission'::text AS affected_surface,
        'submission_uid'::text AS lineage_type,
        root.submission_uid::text AS lineage_key,
        root.activity_uid,
        'field_work'::text AS operational_role,
        root.template_uid,
        root.production_classification,
        'not_applicable'::text AS entomology_phase,
        root.workday_code,
        root.source_date,
        root.recorded_assignment_uid AS assignment_uid,
        root.recorded_team_uid AS submitting_team_uid,
        NULL::text AS selected_team_uid,
        root.recorded_target_org_unit_uid AS target_org_unit_uid,
        root.operational_supervisor_team_uid AS supervisor_team_uid,
        root.submission_uid,
        NULL::text AS detail_event_id,
        root.breeding_sites_present::text AS issue_value_text,
        root.detail_event_count::numeric AS issue_value_number,
        root.submission_created_date,
        root.submission_last_modified_date,
        'Root breeding-site answer contradicts the presence or absence of detail events.'::text
            AS issue_detail
    FROM field_root_context root
    WHERE (
        root.breeding_sites_present = false
        AND root.detail_event_count > 0
    ) OR (
        root.breeding_sites_present = true
        AND root.detail_event_count = 0
    )
),
selected_team_source AS (
    SELECT
        'supervision'::text AS operational_role,
        authority.activity_uid,
        authority.template_uid,
        authority.production_classification,
        'not_applicable'::text AS entomology_phase,
        authority.workday_code,
        authority.source_date,
        authority.recorded_assignment_uid AS assignment_uid,
        authority.submitting_team_uid,
        authority.selected_team_uid,
        authority.recorded_target_org_unit_uid AS target_org_unit_uid,
        authority.operational_supervisor_team_uid AS supervisor_team_uid,
        authority.submission_uid,
        authority.detail_event_id,
        authority.selected_team_management_status,
        authority.submission_created_date,
        NULL::timestamp AS submission_last_modified_date
    FROM supervision_authority_source authority
    UNION ALL
    SELECT
        'larvicide_movement',
        authority.activity_uid,
        authority.template_uid,
        authority.production_classification,
        'not_applicable',
        authority.workday_code,
        authority.source_date,
        authority.recorded_assignment_uid,
        authority.submitting_team_uid,
        authority.selected_team_uid,
        authority.recorded_target_org_unit_uid,
        authority.operational_supervisor_team_uid,
        authority.submission_uid,
        authority.detail_event_id,
        authority.selected_team_management_status,
        authority.submission_created_date,
        NULL::timestamp
    FROM larvicide_authority_source authority
),
selected_team_issue AS (
    SELECT
        'selected_team'::text AS issue_family,
        selected.selected_team_management_status AS issue_code,
        CASE
            WHEN selected.selected_team_management_status IN (
                'selected_team_missing', 'selected_team_unresolved'
            ) THEN 'unresolved'
            ELSE 'warning'
        END AS issue_severity,
        CASE selected.operational_role
            WHEN 'supervision' THEN 'lsm_supervision_authority_projection'
            ELSE 'lsm_larvicide_authority_projection'
        END AS affected_surface,
        'detail_event_id'::text AS lineage_type,
        selected.detail_event_id::text AS lineage_key,
        selected.activity_uid,
        selected.operational_role,
        selected.template_uid,
        selected.production_classification,
        selected.entomology_phase,
        selected.workday_code,
        selected.source_date,
        selected.assignment_uid,
        selected.submitting_team_uid,
        selected.selected_team_uid,
        selected.target_org_unit_uid,
        selected.supervisor_team_uid,
        selected.submission_uid,
        selected.detail_event_id,
        selected.selected_team_management_status AS issue_value_text,
        NULL::numeric AS issue_value_number,
        selected.submission_created_date,
        selected.submission_last_modified_date,
        'Applicable selected team is missing, unresolved, duplicated, or outside current supervisor reachability.'::text
            AS issue_detail
    FROM selected_team_source selected
    WHERE selected.selected_team_management_status NOT IN (
        'selected_team_currently_managed',
        'selected_team_not_applicable_for_movement'
    )
),
supervision_duplicate_issue AS (
    SELECT
        'supervision'::text AS issue_family,
        'duplicate_supervisor_team_workday_report'::text AS issue_code,
        'warning'::text AS issue_severity,
        'lsm_supervision_authority_projection'::text AS affected_surface,
        'supervisor_team_workday'::text AS lineage_type,
        md5(
            authority.operational_supervisor_team_uid || ':' ||
            COALESCE(authority.selected_team_uid, 'missing_team') || ':' ||
            COALESCE(authority.workday_option_uid, 'missing_workday')
        ) AS lineage_key,
        min(authority.activity_uid) AS activity_uid,
        'supervision'::text AS operational_role,
        min(authority.template_uid) AS template_uid,
        min(authority.production_classification)
            AS production_classification,
        'not_applicable'::text AS entomology_phase,
        min(authority.workday_code) AS workday_code,
        max(authority.source_date) AS source_date,
        NULL::text AS assignment_uid,
        authority.operational_supervisor_team_uid AS submitting_team_uid,
        authority.selected_team_uid,
        NULL::text AS target_org_unit_uid,
        authority.operational_supervisor_team_uid AS supervisor_team_uid,
        NULL::text AS submission_uid,
        NULL::text AS detail_event_id,
        count(*)::text AS issue_value_text,
        count(*)::numeric AS issue_value_number,
        min(authority.submission_created_date) AS submission_created_date,
        NULL::timestamp AS submission_last_modified_date,
        'More than one supervisor detail reports the same selected team and workday; the metric uses deterministic latest selection.'::text
            AS issue_detail
    FROM supervision_authority_source authority
    WHERE authority.production_classification = 'production'
    GROUP BY
        authority.operational_supervisor_team_uid,
        authority.selected_team_uid,
        authority.workday_option_uid
    HAVING count(*) > 1
),
supervision_ratio_issue AS (
    SELECT
        'supervision'::text AS issue_family,
        'source_derived_progress_ratio_mismatch'::text AS issue_code,
        'warning'::text AS issue_severity,
        'lsm_supervision_authority_projection'::text AS affected_surface,
        'detail_event_id'::text AS lineage_type,
        authority.detail_event_id::text AS lineage_key,
        authority.activity_uid,
        'supervision'::text AS operational_role,
        authority.template_uid,
        authority.production_classification,
        'not_applicable'::text AS entomology_phase,
        authority.workday_code,
        authority.source_date,
        authority.recorded_assignment_uid AS assignment_uid,
        authority.submitting_team_uid,
        authority.selected_team_uid,
        authority.recorded_target_org_unit_uid AS target_org_unit_uid,
        authority.operational_supervisor_team_uid AS supervisor_team_uid,
        authority.submission_uid,
        authority.detail_event_id,
        authority.cumulative_performance_ratio::text AS issue_value_text,
        authority.cumulative_performance_ratio
            - authority.derived_covered_ratio AS issue_value_number,
        authority.submission_created_date,
        NULL::timestamp AS submission_last_modified_date,
        'Source-reported cumulative ratio differs from covered/(covered+remaining) at two-decimal precision.'::text
            AS issue_detail
    FROM supervision_authority_source authority
    WHERE authority.cumulative_performance_ratio IS NOT NULL
      AND authority.derived_covered_ratio IS NOT NULL
      AND round(authority.cumulative_performance_ratio, 2) <>
          round(authority.derived_covered_ratio, 2)
),
larvicide_issue AS (
    SELECT
        'larvicide'::text AS issue_family,
        issue.issue_code,
        'warning'::text AS issue_severity,
        'lsm_larvicide_authority_projection'::text AS affected_surface,
        'detail_event_id'::text AS lineage_type,
        detail.detail_event_id::text AS lineage_key,
        detail.activity_uid,
        'larvicide_movement'::text AS operational_role,
        detail.template_uid,
        detail.production_classification,
        'not_applicable'::text AS entomology_phase,
        detail.workday_code,
        detail.source_date,
        detail.recorded_assignment_uid AS assignment_uid,
        detail.submitting_team_uid,
        detail.selected_team_uid,
        detail.recorded_target_org_unit_uid AS target_org_unit_uid,
        detail.operational_supervisor_team_uid AS supervisor_team_uid,
        detail.submission_uid,
        detail.detail_event_id,
        issue.issue_value_text,
        issue.issue_value_number,
        detail.submission_created_date,
        NULL::timestamp AS submission_last_modified_date,
        issue.issue_detail
    FROM larvicide_authority_source detail
    CROSS JOIN LATERAL (
        VALUES
            (
                'larvicide_product_unit_problem',
                detail.product_unit_status <>
                    'mapped_product_unit',
                detail.product_unit_status,
                NULL::numeric,
                'Product/native-unit combination is missing or unmapped.'
            ),
            (
                'larvicide_movement_missing',
                detail.movement_code IS NULL,
                NULL::text,
                NULL::numeric,
                'Movement type is missing.'
            ),
            (
                'larvicide_applicable_quantity_missing',
                detail.movement_code IS NULL
                OR lower(detail.movement_code) = 'opening'
                   AND detail.opening_quantity IS NULL
                OR lower(detail.movement_code) = 'journal'
                   AND (
                       detail.delivered_quantity IS NULL
                       OR detail.consumed_quantity IS NULL
                       OR detail.remaining_quantity IS NULL
                   )
                OR lower(detail.movement_code) = 'returned'
                   AND detail.returned_quantity IS NULL
                OR lower(detail.movement_code) = 'closing'
                   AND detail.closing_quantity IS NULL,
                detail.movement_code,
                NULL::numeric,
                'The quantity field applicable to the reported movement is missing.'
            ),
            (
                'larvicide_nonapplicable_quantity_populated',
                lower(detail.movement_code) = 'opening'
                   AND (
                       detail.delivered_quantity IS NOT NULL
                       OR detail.consumed_quantity IS NOT NULL
                       OR detail.remaining_quantity IS NOT NULL
                       OR detail.returned_quantity IS NOT NULL
                       OR detail.closing_quantity IS NOT NULL
                   )
                OR lower(detail.movement_code) = 'journal'
                   AND (
                       detail.opening_quantity IS NOT NULL
                       OR detail.returned_quantity IS NOT NULL
                       OR detail.closing_quantity IS NOT NULL
                   )
                OR lower(detail.movement_code) = 'returned'
                   AND (
                       detail.opening_quantity IS NOT NULL
                       OR detail.delivered_quantity IS NOT NULL
                       OR detail.consumed_quantity IS NOT NULL
                       OR detail.remaining_quantity IS NOT NULL
                       OR detail.closing_quantity IS NOT NULL
                   )
                OR lower(detail.movement_code) = 'closing'
                   AND (
                       detail.opening_quantity IS NOT NULL
                       OR detail.delivered_quantity IS NOT NULL
                       OR detail.consumed_quantity IS NOT NULL
                       OR detail.remaining_quantity IS NOT NULL
                       OR detail.returned_quantity IS NOT NULL
                   ),
                detail.movement_code,
                NULL::numeric,
                'A quantity outside the reported movement type is populated.'
            ),
            (
                'negative_larvicide_quantity',
                COALESCE(detail.opening_quantity, 0) < 0
                OR COALESCE(detail.delivered_quantity, 0) < 0
                OR COALESCE(detail.consumed_quantity, 0) < 0
                OR COALESCE(detail.remaining_quantity, 0) < 0
                OR COALESCE(detail.returned_quantity, 0) < 0
                OR COALESCE(detail.closing_quantity, 0) < 0,
                NULL::text,
                least(
                    detail.opening_quantity,
                    detail.delivered_quantity,
                    detail.consumed_quantity,
                    detail.remaining_quantity,
                    detail.returned_quantity,
                    detail.closing_quantity
                ),
                'At least one reported larvicide quantity is negative.'
            ),
            (
                'journal_remaining_candidate_mismatch',
                lower(detail.movement_code) = 'journal'
                AND detail.delivered_quantity IS NOT NULL
                AND detail.consumed_quantity IS NOT NULL
                AND detail.remaining_quantity IS NOT NULL
                AND detail.remaining_quantity <>
                    detail.delivered_quantity - detail.consumed_quantity,
                NULL::text,
                detail.remaining_quantity
                    - (detail.delivered_quantity - detail.consumed_quantity),
                'Journal remaining differs from delivered minus consumed; this is a diagnostic, not an inventory correction.'
            )
    ) AS issue(
        issue_code,
        issue_triggered,
        issue_value_text,
        issue_value_number,
        issue_detail
    )
    WHERE issue.issue_triggered
),
entomology_root_adult_context AS (
    SELECT
        value.submission_uid,
        max(value.resolved_option_code) FILTER (
            WHERE lower(value.safe_name) = 'adult_mosquito_present'
        ) AS adult_mosquito_present_code
    FROM observed_value_source value
    WHERE value.root_event_flag
      AND lower(value.safe_name) = 'adult_mosquito_present'
    GROUP BY value.submission_uid
),
entomology_adult_detail_count AS (
    SELECT
        detail.submission_uid,
        count(*) FILTER (
            WHERE lower(detail.repeat_family) = 'adultclassification'
        ) AS adult_classification_detail_count
    FROM entomology_authority_source detail
    GROUP BY detail.submission_uid
),
entomology_root_status AS (
    SELECT
        submission.submission_uid,
        submission.activity_uid,
        submission.operational_role,
        submission.template_uid,
        submission.production_classification,
        submission.entomology_phase,
        submission.workday_code,
        submission.source_date,
        submission.recorded_assignment_uid,
        submission.recorded_team_uid,
        submission.recorded_target_org_unit_uid,
        submission.operational_supervisor_team_uid,
        submission.submission_created_date,
        submission.submission_last_modified_date,
        adult.adult_mosquito_present_code,
        COALESCE(detail.adult_classification_detail_count, 0)
            AS adult_classification_detail_count
    FROM observed_submission_source submission
    LEFT JOIN entomology_root_adult_context adult
        ON adult.submission_uid = submission.submission_uid
    LEFT JOIN entomology_adult_detail_count detail
        ON detail.submission_uid = submission.submission_uid
    WHERE submission.operational_role = 'indoor_entomology'
),
entomology_root_issue AS (
    SELECT
        'entomology_conditional'::text AS issue_family,
        'adult_presence_without_classification_detail'::text AS issue_code,
        'warning'::text AS issue_severity,
        'lsm_observed_submission'::text AS affected_surface,
        'submission_uid'::text AS lineage_type,
        submission.submission_uid::text AS lineage_key,
        submission.activity_uid,
        submission.operational_role,
        submission.template_uid,
        submission.production_classification,
        submission.entomology_phase,
        submission.workday_code,
        submission.source_date,
        submission.recorded_assignment_uid AS assignment_uid,
        submission.recorded_team_uid AS submitting_team_uid,
        NULL::text AS selected_team_uid,
        submission.recorded_target_org_unit_uid AS target_org_unit_uid,
        submission.operational_supervisor_team_uid AS supervisor_team_uid,
        submission.submission_uid,
        NULL::text AS detail_event_id,
        submission.adult_mosquito_present_code AS issue_value_text,
        submission.adult_classification_detail_count::numeric
            AS issue_value_number,
        submission.submission_created_date,
        submission.submission_last_modified_date,
        'Adult presence is yes but no adult-classification detail is present.'::text
            AS issue_detail
    FROM entomology_root_status submission
    WHERE lower(submission.adult_mosquito_present_code) = 'yes'
      AND submission.adult_classification_detail_count = 0
),
entomology_detail_status AS (
    SELECT
        detail.activity_uid,
        detail.entomology_form_role AS operational_role,
        detail.template_uid,
        detail.production_classification,
        detail.entomology_phase,
        detail.source_date,
        detail.recorded_assignment_uid AS assignment_uid,
        detail.submitting_team_uid,
        detail.recorded_target_org_unit_uid AS target_org_unit_uid,
        detail.operational_supervisor_team_uid AS supervisor_team_uid,
        detail.submission_uid,
        detail.detail_event_id,
        detail.submission_created_date,
        (
            detail.detail_value_map #>>
            '{habitats.Larval_stage_presence,value_bool}'
        )::boolean AS larval_stage_presence,
        detail.detail_value_map #>
            '{habitats.L4DensityPerDip,value_number}' IS NOT NULL
        OR detail.detail_value_map #>
            '{habitats.PupaDensityPerDip,value_number}' IS NOT NULL
        OR detail.detail_value_map #>
            '{habitats.SampleSentToReferenceLab,value_bool}' IS NOT NULL
        OR detail.detail_value_map #>
            '{habitats.MosquitoSpeciesMulti,value_json}' IS NOT NULL
        OR detail.detail_value_map #>
            '{habitats.MultiLarvalMosquitoSpecies,value_json}' IS NOT NULL
            AS larval_conditional_value_present
    FROM entomology_authority_source detail
    WHERE detail.entomology_form_role = 'outdoor_entomology'
),
entomology_detail_issue AS (
    SELECT
        'entomology_conditional'::text AS issue_family,
        'larval_negative_with_conditional_values'::text AS issue_code,
        'warning'::text AS issue_severity,
        'lsm_entomology_authority_projection'::text AS affected_surface,
        'detail_event_id'::text AS lineage_type,
        detail.detail_event_id::text AS lineage_key,
        detail.activity_uid,
        detail.operational_role,
        detail.template_uid,
        detail.production_classification,
        detail.entomology_phase,
        NULL::text AS workday_code,
        detail.source_date,
        detail.assignment_uid,
        detail.submitting_team_uid,
        NULL::text AS selected_team_uid,
        detail.target_org_unit_uid,
        detail.supervisor_team_uid,
        detail.submission_uid,
        detail.detail_event_id,
        detail.larval_stage_presence::text AS issue_value_text,
        NULL::numeric AS issue_value_number,
        detail.submission_created_date,
        NULL::timestamp AS submission_last_modified_date,
        'Larval presence is false while a larval density, sample, or species field is populated.'::text
            AS issue_detail
    FROM entomology_detail_status detail
    WHERE detail.larval_stage_presence = false
      AND detail.larval_conditional_value_present
),
issue AS (
    SELECT * FROM submission_issue
    UNION ALL SELECT * FROM duplicate_submission_issue
    UNION ALL SELECT * FROM readiness_issue
    UNION ALL SELECT * FROM field_detail_issue
    UNION ALL SELECT * FROM field_root_issue
    UNION ALL SELECT * FROM selected_team_issue
    UNION ALL SELECT * FROM supervision_duplicate_issue
    UNION ALL SELECT * FROM supervision_ratio_issue
    UNION ALL SELECT * FROM larvicide_issue
    UNION ALL SELECT * FROM entomology_root_issue
    UNION ALL SELECT * FROM entomology_detail_issue
)
SELECT
    md5('lsm_data_quality_issue:' || issue.issue_code || ':' ||
        issue.lineage_key) AS data_quality_issue_key,
    issue.issue_family,
    issue.issue_code,
    issue.issue_severity,
    'open'::text AS issue_status,
    issue.affected_surface,
    issue.lineage_type,
    issue.lineage_key,
    issue.activity_uid,
    issue.operational_role,
    issue.template_uid,
    issue.production_classification,
    issue.entomology_phase,
    issue.workday_code,
    issue.source_date,
    issue.assignment_uid,
    issue.submitting_team_uid,
    issue.selected_team_uid,
    issue.target_org_unit_uid,
    issue.supervisor_team_uid,
    issue.submission_uid,
    issue.detail_event_id,
    issue.issue_value_text,
    issue.issue_value_number,
    issue.submission_created_date,
    issue.submission_last_modified_date,
    issue.issue_detail
FROM issue;

COMMENT ON VIEW lsm_work.lsm_data_quality_issue_source IS
    'Internal exact calculation view for current LSM issue rows. The public lsm_data_quality_issue materialized serving projection is refreshed from this view without changing its grain, columns, or issue semantics.';

-- Browser acceptance showed that chart and native-filter queries over every
-- layered calculation view can exceed the synchronous request window. Convert
-- the original public views once, then retain their names as exact materialized
-- serving projections. Superset SQL, dataset metadata, columns, grains, keys,
-- filters, and chart presentation remain unchanged.
DO $migration$
DECLARE
    projection_name text;
    existing_kind "char";
BEGIN
    -- Supervision is the only public serving view that depended on another
    -- public serving view, so it is considered before field progress.
    FOREACH projection_name IN ARRAY ARRAY[
        'lsm_supervision_progress_workday',
        'lsm_field_progress_workday',
        'lsm_submission_status_workday',
        'lsm_larvicide_reported_workday',
        'lsm_entomology_observation_summary',
        'lsm_data_quality_issue'
    ] LOOP
        SELECT relation.relkind
        INTO existing_kind
        FROM pg_class relation
        JOIN pg_namespace namespace
            ON namespace.oid = relation.relnamespace
        WHERE namespace.nspname = 'lsm_work'
          AND relation.relname = projection_name;

        IF existing_kind = 'v' THEN
            EXECUTE format(
                'DROP VIEW lsm_work.%I',
                projection_name
            );
        ELSIF existing_kind IS NOT NULL AND existing_kind <> 'm' THEN
            RAISE EXCEPTION
                'lsm_work.% has unsupported relkind %',
                projection_name,
                existing_kind;
        END IF;
    END LOOP;
END
$migration$;

CREATE MATERIALIZED VIEW IF NOT EXISTS
    lsm_work.lsm_submission_status_workday AS
SELECT *
FROM lsm_work.lsm_submission_status_workday_source
WITH NO DATA;

REFRESH MATERIALIZED VIEW lsm_work.lsm_submission_status_workday;

CREATE UNIQUE INDEX IF NOT EXISTS lsm_submission_status_workday_key_uq
    ON lsm_work.lsm_submission_status_workday (
        submission_status_workday_key
    );

ANALYZE lsm_work.lsm_submission_status_workday;

COMMENT ON MATERIALIZED VIEW lsm_work.lsm_submission_status_workday IS
    'Exact materialized serving projection of lsm_submission_status_workday_source at configured-or-observed team/form/workday grain. Refresh after canonical source advance; zero-state and operational-time semantics are unchanged.';

CREATE MATERIALIZED VIEW IF NOT EXISTS
    lsm_work.lsm_field_progress_workday AS
SELECT *
FROM lsm_work.lsm_field_progress_workday_source
WITH NO DATA;

REFRESH MATERIALIZED VIEW lsm_work.lsm_field_progress_workday;

CREATE UNIQUE INDEX IF NOT EXISTS lsm_field_progress_workday_key_uq
    ON lsm_work.lsm_field_progress_workday (field_progress_workday_key);

ANALYZE lsm_work.lsm_field_progress_workday;

COMMENT ON MATERIALIZED VIEW lsm_work.lsm_field_progress_workday IS
    'Exact materialized serving projection of lsm_field_progress_workday_source at field team/geography/workday grain. Refresh after canonical source advance; snapshot/live, daily/cumulative, output, and time semantics are unchanged.';

CREATE MATERIALIZED VIEW IF NOT EXISTS
    lsm_work.lsm_supervision_progress_workday AS
SELECT *
FROM lsm_work.lsm_supervision_progress_workday_source
WITH NO DATA;

REFRESH MATERIALIZED VIEW lsm_work.lsm_supervision_progress_workday;

CREATE UNIQUE INDEX IF NOT EXISTS lsm_supervision_progress_workday_key_uq
    ON lsm_work.lsm_supervision_progress_workday (
        supervision_progress_workday_key
    );

ANALYZE lsm_work.lsm_supervision_progress_workday;

COMMENT ON MATERIALIZED VIEW lsm_work.lsm_supervision_progress_workday IS
    'Exact materialized serving projection of lsm_supervision_progress_workday_source at supervisor/selected-team/workday grain. Refresh after canonical source advance; source-reported, derived, and direct evidence remain separate.';

CREATE MATERIALIZED VIEW IF NOT EXISTS
    lsm_work.lsm_larvicide_reported_workday AS
SELECT *
FROM lsm_work.lsm_larvicide_reported_workday_source
WITH NO DATA;

REFRESH MATERIALIZED VIEW lsm_work.lsm_larvicide_reported_workday;

CREATE UNIQUE INDEX IF NOT EXISTS lsm_larvicide_reported_workday_key_uq
    ON lsm_work.lsm_larvicide_reported_workday (
        larvicide_reported_workday_key
    );

ANALYZE lsm_work.lsm_larvicide_reported_workday;

COMMENT ON MATERIALIZED VIEW lsm_work.lsm_larvicide_reported_workday IS
    'Exact materialized serving projection of lsm_larvicide_reported_workday_source at supervisor/applicable-team/workday/product/unit/movement grain. Refresh after canonical source advance; native/normalized reported quantities remain separate and no inventory claim is added.';

CREATE MATERIALIZED VIEW IF NOT EXISTS
    lsm_work.lsm_entomology_observation_summary AS
SELECT *
FROM lsm_work.lsm_entomology_observation_summary_source
WITH NO DATA;

REFRESH MATERIALIZED VIEW lsm_work.lsm_entomology_observation_summary;

CREATE UNIQUE INDEX IF NOT EXISTS lsm_entomology_observation_summary_key_uq
    ON lsm_work.lsm_entomology_observation_summary (
        entomology_observation_summary_key
    );

ANALYZE lsm_work.lsm_entomology_observation_summary;

COMMENT ON MATERIALIZED VIEW lsm_work.lsm_entomology_observation_summary IS
    'Exact materialized serving projection of lsm_entomology_observation_summary_source at phase/form/compatible-surveillance/target/team grain. Refresh after canonical source advance; phase and non-causal observation semantics are unchanged.';

CREATE MATERIALIZED VIEW IF NOT EXISTS lsm_work.lsm_data_quality_issue AS
SELECT *
FROM lsm_work.lsm_data_quality_issue_source
WITH NO DATA;

REFRESH MATERIALIZED VIEW lsm_work.lsm_data_quality_issue;

CREATE UNIQUE INDEX IF NOT EXISTS lsm_data_quality_issue_key_uq
    ON lsm_work.lsm_data_quality_issue (data_quality_issue_key);

ANALYZE lsm_work.lsm_data_quality_issue;

COMMENT ON MATERIALIZED VIEW lsm_work.lsm_data_quality_issue IS
    'Exact materialized serving projection of lsm_data_quality_issue_source at one current issue code and affected lineage key. Refresh after each source advance; issues remain visible diagnostics and no blended score is defined.';

COMMIT;
