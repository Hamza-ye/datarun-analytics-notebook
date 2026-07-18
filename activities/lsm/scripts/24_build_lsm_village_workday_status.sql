-- Build the complete July 2026 LSM target/workday operational status.
--
-- One row is one field assignment + target location + configured workday.
-- Accepted target-list rows create the zero-report population; production
-- field events add observed work, including repeated submissions.

\set ON_ERROR_STOP on
\pset pager off
\timing on

BEGIN;
SET LOCAL statement_timeout = '5min';

CREATE SCHEMA IF NOT EXISTS lsm_work;

DROP MATERIALIZED VIEW IF EXISTS lsm_work.lsm_village_workday_status;
DROP VIEW IF EXISTS lsm_work.lsm_village_workday_status_source;

CREATE OR REPLACE VIEW lsm_work.lsm_village_workday_status_source AS
WITH workday AS (
    SELECT DISTINCT
        option_value.uid AS workday_option_uid,
        option_value.code AS workday_code,
        option_value.name AS workday_name,
        option_value.sort_order AS workday_sort_order,
        activity.start_date::date
            + option_value.sort_order::integer - 1 AS workday_date
    FROM public.canonical_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
       AND option_value.deleted_at IS NULL
    JOIN public.activity activity
        ON activity.uid = 'GipTtuKF85W'
    WHERE element.template_uid = 'Eelt7ZePvz0'
      AND lower(element.safe_name) = 'workdays'
),
campaign_start_target AS (
    SELECT
        target.target_list_key,
        target.assignment_uid,
        target.team_uid,
        target.team_code,
        target.target_org_unit_uid,
        target.target_org_unit_code,
        target.target_org_unit_name,
        target.target_org_unit_level
    FROM ref_core.target_list target
    WHERE target.source_authority_key = 'lsm_2026_field_go_live_scope'
),
current_target AS (
    SELECT
        target.target_list_key,
        target.assignment_uid,
        target.team_uid,
        target.team_code,
        target.target_org_unit_uid,
        target.target_org_unit_code,
        target.target_org_unit_name,
        target.target_org_unit_level
    FROM ref_core.target_list target
    WHERE target.source_authority_key = 'lsm_2026_field_live_scope'
),
target_membership AS (
    SELECT
        COALESCE(
            campaign.assignment_uid,
            current_scope.assignment_uid
        ) AS assignment_uid,
        COALESCE(campaign.team_uid, current_scope.team_uid) AS field_team_uid,
        COALESCE(campaign.team_code, current_scope.team_code)
            AS field_team_code,
        COALESCE(
            campaign.target_org_unit_uid,
            current_scope.target_org_unit_uid
        ) AS target_org_unit_uid,
        COALESCE(
            campaign.target_org_unit_code,
            current_scope.target_org_unit_code
        ) AS target_org_unit_code,
        COALESCE(
            campaign.target_org_unit_name,
            current_scope.target_org_unit_name
        ) AS target_org_unit_name,
        COALESCE(
            campaign.target_org_unit_level,
            current_scope.target_org_unit_level
        ) AS target_org_unit_level,
        campaign.target_list_key AS campaign_start_target_list_key,
        current_scope.target_list_key AS current_target_list_key,
        CASE
            WHEN campaign.target_list_key IS NOT NULL
             AND current_scope.target_list_key IS NOT NULL
                THEN 'campaign_start_and_current_target'
            WHEN campaign.target_list_key IS NOT NULL
                THEN 'removed_after_campaign_start'
            ELSE 'added_after_campaign_start'
        END AS target_membership_status
    FROM campaign_start_target campaign
    FULL JOIN current_target current_scope
        ON current_scope.assignment_uid = campaign.assignment_uid
       AND current_scope.team_uid = campaign.team_uid
       AND current_scope.target_org_unit_uid =
           campaign.target_org_unit_uid
),
manager_rollup AS (
    SELECT
        managed.uid AS field_team_uid,
        min(manager.uid) AS operational_supervisor_team_uid,
        min(manager.code) AS operational_supervisor_team_code,
        min(manager.name) AS operational_supervisor_team_name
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
    GROUP BY managed.uid
),
target_context AS (
    SELECT
        target.*,
        team.team_name AS field_team_name,
        field_team.occupant_count AS field_team_occupant_count,
        field_team.occupant_first_names AS field_team_occupant_first_names,
        field_team.occupant_logins AS field_team_occupant_logins,
        field_team.occupant_user_uids AS field_team_occupant_user_uids,
        field_team.person_filter_label AS field_team_person_filter_label,
        manager.operational_supervisor_team_uid,
        manager.operational_supervisor_team_code,
        manager.operational_supervisor_team_name,
        supervisor.occupant_count
            AS operational_supervisor_occupant_count,
        supervisor.occupant_first_names
            AS operational_supervisor_occupant_first_names,
        supervisor.occupant_logins
            AS operational_supervisor_occupant_logins,
        supervisor.occupant_user_uids
            AS operational_supervisor_occupant_user_uids,
        supervisor.person_filter_label
            AS operational_supervisor_person_filter_label,
        assignment.start_day AS planned_workday_order,
        planned_workday.workday_name AS planned_workday_name,
        planned_workday.workday_date AS planned_workday_date,
        org_unit.path AS target_org_unit_path,
        geography.governorate_uid,
        geography.governorate_code,
        geography.governorate_name,
        geography.district_uid,
        geography.district_code,
        geography.district_name,
        geography.subdistrict_uid,
        geography.subdistrict_code,
        geography.subdistrict_name
    FROM target_membership target
    LEFT JOIN ref_core.team_position team
        ON team.team_uid = target.field_team_uid
    LEFT JOIN lsm_work.lsm_team_identity_rollup field_team
        ON field_team.team_uid = target.field_team_uid
    LEFT JOIN manager_rollup manager
        ON manager.field_team_uid = target.field_team_uid
    LEFT JOIN lsm_work.lsm_team_identity_rollup supervisor
        ON supervisor.team_uid =
           manager.operational_supervisor_team_uid
    LEFT JOIN public.assignment assignment
        ON assignment.uid = target.assignment_uid
    LEFT JOIN workday planned_workday
        ON planned_workday.workday_sort_order = assignment.start_day
    LEFT JOIN public.org_unit org_unit
        ON org_unit.uid = target.target_org_unit_uid
    LEFT JOIN LATERAL (
        SELECT
            max(ancestor.uid) FILTER (WHERE ancestor.level = 2)
                AS governorate_uid,
            max(ancestor.code) FILTER (WHERE ancestor.level = 2)
                AS governorate_code,
            max(ancestor.name) FILTER (WHERE ancestor.level = 2)
                AS governorate_name,
            max(ancestor.uid) FILTER (WHERE ancestor.level = 3)
                AS district_uid,
            max(ancestor.code) FILTER (WHERE ancestor.level = 3)
                AS district_code,
            max(ancestor.name) FILTER (WHERE ancestor.level = 3)
                AS district_name,
            max(ancestor.uid) FILTER (WHERE ancestor.level = 4)
                AS subdistrict_uid,
            max(ancestor.code) FILTER (WHERE ancestor.level = 4)
                AS subdistrict_code,
            max(ancestor.name) FILTER (WHERE ancestor.level = 4)
                AS subdistrict_name
        FROM unnest(
            string_to_array(
                trim(both ',' from org_unit.path),
                ','
            )
        ) AS path_uid(org_unit_uid)
        JOIN public.org_unit ancestor
            ON ancestor.uid = path_uid.org_unit_uid
    ) geography ON true
),
target_workday AS (
    SELECT
        target.*,
        workday.workday_option_uid,
        workday.workday_code,
        workday.workday_name,
        workday.workday_sort_order,
        workday.workday_date,
        workday.workday_sort_order = target.planned_workday_order
            AS is_planned_workday
    FROM target_context target
    CROSS JOIN workday
),
observed AS (
    SELECT
        fact.recorded_assignment_uid AS assignment_uid,
        fact.field_team_uid,
        min(fact.field_team_code) AS field_team_code,
        min(fact.field_team_name) AS field_team_name,
        min(fact.field_team_occupant_count)
            AS field_team_occupant_count,
        min(fact.field_team_occupant_first_names)
            AS field_team_occupant_first_names,
        min(fact.field_team_occupant_logins)
            AS field_team_occupant_logins,
        min(fact.field_team_occupant_user_uids)
            AS field_team_occupant_user_uids,
        min(fact.field_team_person_filter_label)
            AS field_team_person_filter_label,
        fact.target_org_unit_uid,
        min(fact.target_org_unit_code) AS target_org_unit_code,
        min(fact.target_org_unit_name) AS target_org_unit_name,
        min(fact.target_org_unit_level) AS target_org_unit_level,
        min(fact.target_org_unit_path) AS target_org_unit_path,
        min(fact.campaign_start_target_list_key)
            AS campaign_start_target_list_key,
        min(fact.current_target_list_key) AS current_target_list_key,
        min(fact.target_membership_status) AS target_membership_status,
        fact.workday_option_uid,
        min(fact.workday_code) AS workday_code,
        min(fact.workday_name) AS workday_name,
        min(fact.workday_sort_order) AS workday_sort_order,
        min(fact.workday_date) AS workday_date,
        min(fact.planned_workday_order) AS planned_workday_order,
        min(fact.planned_workday_name) AS planned_workday_name,
        min(fact.planned_workday_date) AS planned_workday_date,
        bool_or(
            fact.workday_sort_order = fact.planned_workday_order
        ) AS is_planned_workday,
        fact.operational_supervisor_team_uid,
        min(fact.operational_supervisor_team_code)
            AS operational_supervisor_team_code,
        min(fact.operational_supervisor_team_name)
            AS operational_supervisor_team_name,
        min(fact.operational_supervisor_occupant_count)
            AS operational_supervisor_occupant_count,
        min(fact.operational_supervisor_occupant_first_names)
            AS operational_supervisor_occupant_first_names,
        min(fact.operational_supervisor_occupant_logins)
            AS operational_supervisor_occupant_logins,
        min(fact.operational_supervisor_occupant_user_uids)
            AS operational_supervisor_occupant_user_uids,
        min(fact.operational_supervisor_person_filter_label)
            AS operational_supervisor_person_filter_label,
        min(fact.governorate_uid) AS governorate_uid,
        min(fact.governorate_code) AS governorate_code,
        min(fact.governorate_name) AS governorate_name,
        min(fact.district_uid) AS district_uid,
        min(fact.district_code) AS district_code,
        min(fact.district_name) AS district_name,
        min(fact.subdistrict_uid) AS subdistrict_uid,
        min(fact.subdistrict_code) AS subdistrict_code,
        min(fact.subdistrict_name) AS subdistrict_name,
        count(*) FILTER (
            WHERE fact.event_role = 'submission_root'
        ) AS submission_count,
        count(*) FILTER (
            WHERE fact.event_role = 'submission_root'
              AND fact.breeding_source_presence_flag
        ) AS sources_present_report_count,
        count(*) FILTER (
            WHERE fact.event_role = 'submission_root'
              AND fact.breeding_source_presence_flag IS FALSE
        ) AS no_sources_report_count,
        count(*) FILTER (
            WHERE fact.event_role = 'breeding_source_inspection'
        ) AS breeding_source_inspection_count,
        sum(fact.reported_breeding_source_count) FILTER (
            WHERE fact.event_role = 'breeding_source_inspection'
        ) AS reported_breeding_source_count,
        count(fact.larval_presence_flag) FILTER (
            WHERE fact.event_role = 'breeding_source_inspection'
        ) AS larval_answered_inspection_count,
        count(*) FILTER (
            WHERE fact.event_role = 'breeding_source_inspection'
              AND fact.larval_presence_flag
        ) AS larval_positive_inspection_count,
        count(*) FILTER (
            WHERE fact.event_role = 'breeding_source_inspection'
              AND (
                  fact.intervention_type_item_count > 0
                  OR COALESCE(fact.temphos_ml, 0) > 0
                  OR COALESCE(fact.growth_regulator_grams, 0) > 0
              )
        ) AS intervention_recorded_inspection_count,
        count(*) FILTER (
            WHERE fact.event_role = 'breeding_source_inspection'
              AND fact.larval_presence_flag
              AND (
                  fact.intervention_type_item_count > 0
                  OR COALESCE(fact.temphos_ml, 0) > 0
                  OR COALESCE(fact.growth_regulator_grams, 0) > 0
              )
        ) AS positive_with_intervention_inspection_count,
        count(*) FILTER (
            WHERE fact.event_role = 'breeding_source_inspection'
              AND COALESCE(fact.temphos_ml, 0) > 0
        ) AS temphos_applied_inspection_count,
        sum(fact.temphos_ml) FILTER (
            WHERE fact.event_role = 'breeding_source_inspection'
        ) AS reported_temphos_ml,
        count(*) FILTER (
            WHERE fact.event_role = 'breeding_source_inspection'
              AND COALESCE(fact.growth_regulator_grams, 0) > 0
        ) AS growth_regulator_applied_inspection_count,
        sum(fact.growth_regulator_grams) FILTER (
            WHERE fact.event_role = 'breeding_source_inspection'
        ) AS reported_growth_regulator_grams,
        min(fact.source_date) FILTER (
            WHERE fact.event_role = 'submission_root'
        ) AS first_source_date,
        max(fact.source_date) FILTER (
            WHERE fact.event_role = 'submission_root'
        ) AS latest_source_date,
        min(fact.submission_created_date) FILTER (
            WHERE fact.event_role = 'submission_root'
        ) AS first_submission_created_date,
        max(fact.submission_created_date) FILTER (
            WHERE fact.event_role = 'submission_root'
        ) AS latest_submission_created_date,
        max(fact.start_entry_time) FILTER (
            WHERE fact.event_role = 'submission_root'
        ) AS latest_form_start_time,
        max(fact.finished_entry_time) FILTER (
            WHERE fact.event_role = 'submission_root'
        ) AS latest_form_finish_time,
        (
            array_agg(
                fact.recorded_creator_first_name
                ORDER BY
                    fact.submission_created_date DESC,
                    fact.submission_uid DESC
            ) FILTER (WHERE fact.event_role = 'submission_root')
        )[1] AS latest_submitter_first_name,
        (
            array_agg(
                fact.recorded_creator_login
                ORDER BY
                    fact.submission_created_date DESC,
                    fact.submission_uid DESC
            ) FILTER (WHERE fact.event_role = 'submission_root')
        )[1] AS latest_submitter_login
    FROM lsm_work.lsm_field_event_fact fact
    WHERE fact.production_classification = 'production'
      AND fact.workday_option_uid IS NOT NULL
    GROUP BY
        fact.recorded_assignment_uid,
        fact.field_team_uid,
        fact.target_org_unit_uid,
        fact.workday_option_uid,
        fact.operational_supervisor_team_uid
),
outside_target_workday AS (
    SELECT observed.*
    FROM observed
    WHERE NOT EXISTS (
        SELECT 1
        FROM target_workday target
        WHERE target.assignment_uid = observed.assignment_uid
          AND target.field_team_uid = observed.field_team_uid
          AND target.target_org_unit_uid = observed.target_org_unit_uid
          AND target.workday_option_uid = observed.workday_option_uid
    )
),
population AS (
    SELECT
        target.assignment_uid,
        target.field_team_uid,
        target.field_team_code,
        target.field_team_name,
        target.field_team_occupant_count,
        target.field_team_occupant_first_names,
        target.field_team_occupant_logins,
        target.field_team_occupant_user_uids,
        target.field_team_person_filter_label,
        target.target_org_unit_uid,
        target.target_org_unit_code,
        target.target_org_unit_name,
        target.target_org_unit_level,
        target.target_org_unit_path,
        target.campaign_start_target_list_key,
        target.current_target_list_key,
        target.target_membership_status,
        target.workday_option_uid,
        target.workday_code,
        target.workday_name,
        target.workday_sort_order,
        target.workday_date,
        target.planned_workday_order,
        target.planned_workday_name,
        target.planned_workday_date,
        target.is_planned_workday,
        target.operational_supervisor_team_uid,
        target.operational_supervisor_team_code,
        target.operational_supervisor_team_name,
        target.operational_supervisor_occupant_count,
        target.operational_supervisor_occupant_first_names,
        target.operational_supervisor_occupant_logins,
        target.operational_supervisor_occupant_user_uids,
        target.operational_supervisor_person_filter_label,
        target.governorate_uid,
        target.governorate_code,
        target.governorate_name,
        target.district_uid,
        target.district_code,
        target.district_name,
        target.subdistrict_uid,
        target.subdistrict_code,
        target.subdistrict_name
    FROM target_workday target
    UNION ALL
    SELECT
        outside.assignment_uid,
        outside.field_team_uid,
        outside.field_team_code,
        outside.field_team_name,
        outside.field_team_occupant_count,
        outside.field_team_occupant_first_names,
        outside.field_team_occupant_logins,
        outside.field_team_occupant_user_uids,
        outside.field_team_person_filter_label,
        outside.target_org_unit_uid,
        outside.target_org_unit_code,
        outside.target_org_unit_name,
        outside.target_org_unit_level,
        outside.target_org_unit_path,
        outside.campaign_start_target_list_key,
        outside.current_target_list_key,
        'reported_outside_target_scope'::text,
        outside.workday_option_uid,
        outside.workday_code,
        outside.workday_name,
        outside.workday_sort_order,
        outside.workday_date,
        outside.planned_workday_order,
        outside.planned_workday_name,
        outside.planned_workday_date,
        outside.is_planned_workday,
        outside.operational_supervisor_team_uid,
        outside.operational_supervisor_team_code,
        outside.operational_supervisor_team_name,
        outside.operational_supervisor_occupant_count,
        outside.operational_supervisor_occupant_first_names,
        outside.operational_supervisor_occupant_logins,
        outside.operational_supervisor_occupant_user_uids,
        outside.operational_supervisor_person_filter_label,
        outside.governorate_uid,
        outside.governorate_code,
        outside.governorate_name,
        outside.district_uid,
        outside.district_code,
        outside.district_name,
        outside.subdistrict_uid,
        outside.subdistrict_code,
        outside.subdistrict_name
    FROM outside_target_workday outside
),
composed AS (
    SELECT
        md5(
            'lsm_village_workday_status:' ||
            COALESCE(population.assignment_uid, 'missing_assignment') || ':' ||
            COALESCE(population.field_team_uid, 'missing_team') || ':' ||
            COALESCE(population.target_org_unit_uid, 'missing_target') || ':' ||
            COALESCE(population.workday_option_uid, 'missing_workday')
        ) AS village_workday_status_key,
        'GipTtuKF85W'::text AS activity_uid,
        'Eelt7ZePvz0'::text AS template_uid,
        population.*,
        COALESCE(observed.submission_count, 0) AS submission_count,
        COALESCE(observed.sources_present_report_count, 0)
            AS sources_present_report_count,
        COALESCE(observed.no_sources_report_count, 0)
            AS no_sources_report_count,
        COALESCE(observed.breeding_source_inspection_count, 0)
            AS breeding_source_inspection_count,
        observed.reported_breeding_source_count,
        COALESCE(observed.larval_answered_inspection_count, 0)
            AS larval_answered_inspection_count,
        COALESCE(observed.larval_positive_inspection_count, 0)
            AS larval_positive_inspection_count,
        CASE
            WHEN COALESCE(
                observed.larval_answered_inspection_count,
                0
            ) = 0 THEN NULL
            ELSE observed.larval_positive_inspection_count::numeric
                 / observed.larval_answered_inspection_count * 100
        END AS larval_positivity_percent,
        COALESCE(observed.intervention_recorded_inspection_count, 0)
            AS intervention_recorded_inspection_count,
        CASE
            WHEN COALESCE(
                observed.breeding_source_inspection_count,
                0
            ) = 0 THEN NULL
            ELSE observed.intervention_recorded_inspection_count::numeric
                 / observed.breeding_source_inspection_count * 100
        END AS inspection_intervention_coverage_percent,
        COALESCE(
            observed.positive_with_intervention_inspection_count,
            0
        ) AS positive_with_intervention_inspection_count,
        CASE
            WHEN COALESCE(
                observed.larval_positive_inspection_count,
                0
            ) = 0 THEN NULL
            ELSE
                observed.positive_with_intervention_inspection_count::numeric
                / observed.larval_positive_inspection_count * 100
        END AS positive_source_intervention_coverage_percent,
        COALESCE(observed.temphos_applied_inspection_count, 0)
            AS temphos_applied_inspection_count,
        COALESCE(observed.reported_temphos_ml, 0)
            AS reported_temphos_ml,
        COALESCE(
            observed.growth_regulator_applied_inspection_count,
            0
        ) AS growth_regulator_applied_inspection_count,
        COALESCE(observed.reported_growth_regulator_grams, 0)
            AS reported_growth_regulator_grams,
        observed.first_source_date,
        observed.latest_source_date,
        observed.first_submission_created_date,
        observed.latest_submission_created_date,
        observed.latest_form_start_time,
        observed.latest_form_finish_time,
        observed.latest_submitter_first_name,
        observed.latest_submitter_login,
        CASE
            WHEN COALESCE(observed.submission_count, 0) = 0
                THEN 'not_reported'
            WHEN observed.sources_present_report_count > 0
             AND observed.no_sources_report_count > 0
                THEN 'multiple_reports_mixed_source_answers'
            WHEN observed.breeding_source_inspection_count > 0
                THEN 'reported_sources_with_inspections'
            WHEN observed.sources_present_report_count > 0
                THEN 'reported_sources_without_inspection_details'
            WHEN observed.no_sources_report_count > 0
                THEN 'reported_no_breeding_sources'
            ELSE 'reported_source_presence_not_recorded'
        END AS reporting_status,
        CASE
            WHEN COALESCE(observed.submission_count, 0) = 0
                THEN 'Not Reported'
            WHEN observed.sources_present_report_count > 0
             AND observed.no_sources_report_count > 0
                THEN 'Multiple Reports — Mixed Source Answers'
            WHEN observed.breeding_source_inspection_count > 0
                THEN 'Reported — Sources With Inspections'
            WHEN observed.sources_present_report_count > 0
                THEN 'Reported — Sources Without Inspection Details'
            WHEN observed.no_sources_report_count > 0
                THEN 'Reported — No Breeding Sources'
            ELSE 'Reported — Source Presence Not Recorded'
        END AS reporting_status_label,
        CASE population.target_membership_status
            WHEN 'campaign_start_and_current_target'
                THEN 'Campaign Start And Current Target'
            WHEN 'removed_after_campaign_start'
                THEN 'Removed After Campaign Start'
            WHEN 'added_after_campaign_start'
                THEN 'Added After Campaign Start'
            ELSE 'Reported Outside Target Scope'
        END AS target_membership_label,
        CASE
            WHEN COALESCE(observed.submission_count, 0) > 0
                THEN 1::bigint
            ELSE 0::bigint
        END AS daily_reached_location_count
    FROM population
    LEFT JOIN observed
        ON observed.assignment_uid = population.assignment_uid
       AND observed.field_team_uid = population.field_team_uid
       AND observed.target_org_unit_uid = population.target_org_unit_uid
       AND observed.workday_option_uid = population.workday_option_uid
)
SELECT
    composed.*,
    max(composed.daily_reached_location_count) OVER (
        PARTITION BY
            composed.assignment_uid,
            composed.field_team_uid,
            composed.target_org_unit_uid
        ORDER BY composed.workday_sort_order
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_reached_location_count
FROM composed;

COMMENT ON VIEW lsm_work.lsm_village_workday_status_source IS
    'One July 2026 field assignment, target location, and configured workday with complete target-list zero state, all repeated production reports, operational reporting status, target membership, field outputs, responsibility, target-derived geography, and report times.';

CREATE MATERIALIZED VIEW lsm_work.lsm_village_workday_status AS
SELECT *
FROM lsm_work.lsm_village_workday_status_source;

CREATE UNIQUE INDEX lsm_village_workday_status_key_uidx
    ON lsm_work.lsm_village_workday_status (
        village_workday_status_key
    );
CREATE UNIQUE INDEX lsm_village_workday_status_grain_uidx
    ON lsm_work.lsm_village_workday_status (
        assignment_uid,
        field_team_uid,
        target_org_unit_uid,
        workday_option_uid
    );
CREATE INDEX lsm_village_workday_status_filter_idx
    ON lsm_work.lsm_village_workday_status (
        workday_date,
        planned_workday_date,
        governorate_uid,
        district_uid,
        operational_supervisor_team_uid,
        field_team_uid
    );
CREATE INDEX lsm_village_workday_status_target_idx
    ON lsm_work.lsm_village_workday_status (
        target_org_unit_uid,
        workday_sort_order
    );
CREATE INDEX lsm_village_workday_status_reporting_idx
    ON lsm_work.lsm_village_workday_status (
        reporting_status,
        target_membership_status
    );

ANALYZE lsm_work.lsm_village_workday_status;

COMMENT ON MATERIALIZED VIEW lsm_work.lsm_village_workday_status IS
    'Materialized LSM field target/workday operational status; complete zero-report population plus all accepted repeated production reports and target-level management measures.';

COMMIT;
\timing off
