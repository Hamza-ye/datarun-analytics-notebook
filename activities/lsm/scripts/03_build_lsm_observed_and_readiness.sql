-- Build the zero-row-safe July 2026 LSM observed and readiness foundation.
--
-- This script uses active platform submissions/events/tall values for observed
-- work and accepted ref_core relationships/target lists for planned context.
-- Previous LSM activities and pivot/raw-JSON paths are intentionally absent.

BEGIN;

CREATE SCHEMA IF NOT EXISTS lsm_work;

CREATE OR REPLACE VIEW lsm_work.lsm_observed_submission AS
WITH template_role AS (
    SELECT *
    FROM (
        VALUES
            ('Eelt7ZePvz0', 'field_work'),
            ('QIMwgBqVsqW', 'supervision'),
            ('gGyX1CVnOaw', 'larvicide_movement'),
            ('Ls9TW9eSlYH', 'outdoor_entomology'),
            ('ONIaOpzoYAe', 'indoor_entomology')
    ) AS configured(template_uid, operational_role)
),
active_submission AS (
    SELECT
        submission.id,
        submission.uid,
        submission.serial_number,
        submission.submission_version,
        submission.status,
        submission.created_date,
        submission.last_modified_date,
        submission.start_entry_time,
        submission.finished_entry_time,
        submission.created_by,
        submission.last_modified_by,
        submission.activity_uid,
        submission.template_uid,
        submission.template_version_uid,
        submission.template_version_no,
        submission.assignment_uid,
        submission.team_uid,
        submission.team_code,
        submission.org_unit_uid,
        submission.org_unit_code,
        submission.org_unit_name,
        role.operational_role
    FROM public.data_submission submission
    JOIN template_role role
        ON role.template_uid = submission.template_uid
    WHERE submission.activity_uid = 'GipTtuKF85W'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
),
active_event AS (
    SELECT
        event.event_id,
        event.submission_uid,
        event.parent_event_id
    FROM public.events event
    JOIN active_submission submission
        ON submission.uid = event.submission_uid
    WHERE event.deleted_at IS NULL
),
event_summary AS (
    SELECT
        submission.uid AS submission_uid,
        count(DISTINCT event.event_id) AS active_event_count,
        count(DISTINCT event.event_id) FILTER (
            WHERE event.parent_event_id IS NULL
        ) AS root_event_count,
        count(DISTINCT event.event_id) FILTER (
            WHERE event.parent_event_id IS NOT NULL
        ) AS detail_event_count,
        min(event.event_id) FILTER (
            WHERE event.parent_event_id IS NULL
        ) AS root_event_id,
        count(value.tall_id) AS canonical_value_count
    FROM active_submission submission
    LEFT JOIN active_event event
        ON event.submission_uid = submission.uid
    LEFT JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    GROUP BY submission.uid
),
root_context AS (
    SELECT
        submission.uid AS submission_uid,
        max(value.value_ref_uid) FILTER (
            WHERE lower(element.safe_name) = 'workdays'
        ) AS workday_option_uid,
        max(option_value.code) FILTER (
            WHERE lower(element.safe_name) = 'workdays'
        ) AS workday_code,
        max(option_value.name) FILTER (
            WHERE lower(element.safe_name) = 'workdays'
        ) AS workday_name,
        max(value.value_text) FILTER (
            WHERE lower(element.safe_name) IN ('visitdate', 'executiondate')
        ) AS source_date_text
    FROM active_submission submission
    LEFT JOIN active_event event
        ON event.submission_uid = submission.uid
       AND event.parent_event_id IS NULL
    LEFT JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    LEFT JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
    LEFT JOIN public.option_value option_value
        ON option_value.uid = value.value_ref_uid
       AND option_value.deleted_at IS NULL
    GROUP BY submission.uid
),
larvicide_movement_context AS (
    SELECT
        submission.uid AS submission_uid,
        count(DISTINCT lower(option_value.code)) FILTER (
            WHERE lower(element.safe_name) = 'larvicidemovement'
              AND option_value.code IS NOT NULL
        ) AS movement_code_count,
        count(DISTINCT lower(option_value.code)) FILTER (
            WHERE lower(element.safe_name) = 'larvicidemovement'
              AND lower(option_value.code) IN ('opening', 'closing')
        ) AS warehouse_balance_movement_code_count,
        count(DISTINCT lower(option_value.code)) FILTER (
            WHERE lower(element.safe_name) = 'larvicidemovement'
              AND lower(option_value.code) NOT IN ('opening', 'closing')
        ) AS field_team_movement_code_count
    FROM active_submission submission
    LEFT JOIN active_event event
        ON event.submission_uid = submission.uid
    LEFT JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    LEFT JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
    LEFT JOIN public.option_value option_value
        ON option_value.uid = value.value_ref_uid
       AND option_value.deleted_at IS NULL
    WHERE submission.operational_role = 'larvicide_movement'
    GROUP BY submission.uid
),
current_assignment AS (
    SELECT
        relationship.assignment_uid,
        relationship.relationship_key,
        relationship.relationship_status,
        relationship.quality_status,
        relationship.team_uid,
        relationship.team_code,
        relationship.target_org_unit_uid,
        relationship.target_org_unit_code,
        relationship.target_org_unit_name,
        relationship.target_org_unit_level
    FROM ref_core.relationship relationship
    WHERE relationship.relationship_type = 'assignment_scope'
      AND relationship.current_flag
      AND relationship.activity_uid = 'GipTtuKF85W'
),
manager_rollup AS (
    SELECT
        managed_team.uid AS managed_team_uid,
        count(*) AS current_manager_count,
        min(manager_team.uid) AS current_supervisor_team_uid,
        min(manager_team.code) AS current_supervisor_team_code,
        min(manager_team.name) AS current_supervisor_team_name
    FROM public.team_managed_teams relationship
    JOIN public.team manager_team
        ON manager_team.id = relationship.team_id
    JOIN public.team managed_team
        ON managed_team.id = relationship.managed_team_id
    JOIN public.activity activity
        ON activity.id = manager_team.activity_id
    WHERE activity.uid = 'GipTtuKF85W'
      AND NOT COALESCE(manager_team.disabled, false)
      AND NOT COALESCE(managed_team.disabled, false)
    GROUP BY managed_team.uid
),
submission_context AS (
    SELECT
        submission.*,
        activity.start_date AS activity_start_date,
        activity.end_date AS activity_end_date,
        template.code AS template_code,
        template.name AS template_name,
        template.version_uid AS current_template_version_uid,
        template.version_number AS current_template_version_no,
        scope.activity_template_scope_key,
        scope.activity_template_scope_status,
        scope.quality_status AS activity_template_scope_quality_status,
        summary.active_event_count,
        summary.root_event_count,
        summary.detail_event_count,
        summary.root_event_id,
        summary.canonical_value_count,
        root.workday_option_uid,
        root.workday_code,
        root.workday_name,
        root.source_date_text,
        COALESCE(movement.movement_code_count, 0)
            AS larvicide_movement_code_count,
        COALESCE(movement.warehouse_balance_movement_code_count, 0)
            AS larvicide_warehouse_balance_movement_code_count,
        COALESCE(movement.field_team_movement_code_count, 0)
            AS larvicide_field_team_movement_code_count,
        CASE
            WHEN root.source_date_text ~
                 '^[0-9]{4}-[0-9]{2}-[0-9]{2}([ T].*)?$'
                THEN root.source_date_text::timestamp without time zone
        END AS source_date,
        recorded_assignment.id AS recorded_assignment_source_id,
        COALESCE(recorded_assignment.deleted, false)
            AS recorded_assignment_deleted_flag,
        recorded_assignment.deleted_at AS recorded_assignment_deleted_at,
        recorded_team.id AS recorded_team_source_id,
        recorded_team.name AS recorded_team_name,
        COALESCE(recorded_team.disabled, false)
            AS recorded_team_disabled_flag,
        recorded_target.id AS recorded_target_source_id,
        recorded_target.path AS recorded_target_org_unit_path,
        recorded_target.level AS recorded_target_org_unit_level,
        current_assignment.relationship_key
            AS current_assignment_relationship_key,
        current_assignment.relationship_status
            AS current_assignment_relationship_status,
        current_assignment.quality_status
            AS current_assignment_quality_status,
        current_assignment.team_uid AS current_assignment_team_uid,
        current_assignment.team_code AS current_assignment_team_code,
        current_assignment.target_org_unit_uid
            AS current_assignment_target_org_unit_uid,
        current_assignment.target_org_unit_code
            AS current_assignment_target_org_unit_code,
        current_assignment.target_org_unit_name
            AS current_assignment_target_org_unit_name,
        current_assignment.target_org_unit_level
            AS current_assignment_target_org_unit_level,
        manager.current_manager_count,
        CASE
            WHEN submission.operational_role = 'field_work'
                THEN manager.current_supervisor_team_uid
            ELSE submission.team_uid
        END AS operational_supervisor_team_uid,
        CASE
            WHEN submission.operational_role = 'field_work'
                THEN manager.current_supervisor_team_code
            ELSE submission.team_code
        END AS operational_supervisor_team_code,
        CASE
            WHEN submission.operational_role = 'field_work'
                THEN manager.current_supervisor_team_name
            ELSE recorded_team.name
        END AS operational_supervisor_team_name,
        geography.governorate_uid,
        geography.governorate_code,
        geography.governorate_name,
        geography.district_uid,
        geography.district_code,
        geography.district_name,
        geography.subdistrict_uid,
        geography.subdistrict_code,
        geography.subdistrict_name
    FROM active_submission submission
    JOIN public.activity activity
        ON activity.uid = submission.activity_uid
    JOIN public.data_template template
        ON template.uid = submission.template_uid
    LEFT JOIN ref_core.activity_template_scope scope
        ON scope.activity_uid = submission.activity_uid
       AND scope.template_uid = submission.template_uid
    LEFT JOIN event_summary summary
        ON summary.submission_uid = submission.uid
    LEFT JOIN root_context root
        ON root.submission_uid = submission.uid
    LEFT JOIN larvicide_movement_context movement
        ON movement.submission_uid = submission.uid
    LEFT JOIN public.assignment recorded_assignment
        ON recorded_assignment.uid = submission.assignment_uid
    LEFT JOIN public.team recorded_team
        ON recorded_team.uid = submission.team_uid
    LEFT JOIN public.org_unit recorded_target
        ON recorded_target.uid = submission.org_unit_uid
    LEFT JOIN current_assignment
        ON current_assignment.assignment_uid = submission.assignment_uid
    LEFT JOIN manager_rollup manager
        ON manager.managed_team_uid = submission.team_uid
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
                trim(both ',' from recorded_target.path),
                ','
            )
        ) AS path_uid(org_unit_uid)
        JOIN public.org_unit ancestor
            ON ancestor.uid = path_uid.org_unit_uid
    ) geography ON true
)
SELECT
    md5('lsm_observed_submission:' || context.uid) AS observed_submission_key,
    context.activity_uid,
    context.operational_role,
    context.template_uid,
    context.template_code,
    context.template_name,
    context.template_version_uid,
    context.template_version_no,
    context.current_template_version_uid,
    context.current_template_version_no,
    context.template_version_uid = context.current_template_version_uid
        AS current_template_version_flag,
    context.uid AS submission_uid,
    context.id AS submission_source_id,
    context.serial_number AS submission_serial_number,
    context.submission_version,
    context.status AS submission_status,
    context.created_date AS submission_created_date,
    context.last_modified_date AS submission_last_modified_date,
    context.start_entry_time,
    context.finished_entry_time,
    context.created_by,
    context.last_modified_by,
    context.activity_start_date,
    context.activity_end_date,
    context.root_event_id,
    COALESCE(context.active_event_count, 0) AS active_event_count,
    COALESCE(context.root_event_count, 0) AS root_event_count,
    COALESCE(context.detail_event_count, 0) AS detail_event_count,
    COALESCE(context.canonical_value_count, 0) AS canonical_value_count,
    context.workday_option_uid,
    context.workday_code,
    context.workday_name,
    context.source_date_text,
    context.source_date,
    context.assignment_uid AS recorded_assignment_uid,
    context.recorded_assignment_source_id,
    context.recorded_assignment_deleted_flag,
    context.recorded_assignment_deleted_at,
    context.team_uid AS recorded_team_uid,
    context.team_code AS recorded_team_code,
    context.recorded_team_name,
    context.recorded_team_source_id,
    context.recorded_team_disabled_flag,
    context.org_unit_uid AS recorded_target_org_unit_uid,
    context.org_unit_code AS recorded_target_org_unit_code,
    context.org_unit_name AS recorded_target_org_unit_name,
    context.recorded_target_source_id,
    context.recorded_target_org_unit_path,
    context.recorded_target_org_unit_level,
    context.current_assignment_relationship_key,
    context.current_assignment_relationship_status,
    context.current_assignment_quality_status,
    context.current_assignment_team_uid,
    context.current_assignment_team_code,
    context.current_assignment_target_org_unit_uid,
    context.current_assignment_target_org_unit_code,
    context.current_assignment_target_org_unit_name,
    context.current_assignment_target_org_unit_level,
    context.current_manager_count,
    context.operational_supervisor_team_uid,
    context.operational_supervisor_team_code,
    context.operational_supervisor_team_name,
    context.governorate_uid,
    context.governorate_code,
    context.governorate_name,
    context.district_uid,
    context.district_code,
    context.district_name,
    context.subdistrict_uid,
    context.subdistrict_code,
    context.subdistrict_name,
    CASE
        WHEN context.operational_role IN (
            'indoor_entomology',
            'outdoor_entomology'
        ) THEN
            CASE
                WHEN context.source_date IS NULL
                    THEN 'unclassified_missing_source_date'
                WHEN context.source_date >= timestamp '2026-07-12 00:00:00'
                 AND context.source_date < context.activity_start_date::date
                    THEN 'production'
                WHEN context.source_date >= context.activity_start_date::date
                    THEN 'production'
                ELSE 'training_test'
            END
        WHEN context.operational_role IN ('field_work', 'supervision') THEN
            CASE
                WHEN COALESCE(
                         context.source_date::date,
                         context.created_date::date
                     ) >= context.activity_start_date::date
                    THEN 'production'
                ELSE 'training_test'
            END
        WHEN context.operational_role = 'larvicide_movement' THEN
            CASE
                WHEN context.larvicide_movement_code_count = 0
                    THEN 'unclassified_missing_movement'
                WHEN context.larvicide_warehouse_balance_movement_code_count > 0
                    THEN 'production'
                WHEN context.workday_option_uid IS NOT NULL
                 AND COALESCE(
                         context.source_date::date,
                         context.created_date::date
                     ) >= context.activity_start_date::date
                    THEN 'production'
                ELSE 'training_test'
            END
        ELSE 'training_test'
    END AS production_classification,
    CASE
        WHEN context.operational_role NOT IN (
            'indoor_entomology',
            'outdoor_entomology'
        ) THEN 'not_applicable'
        WHEN context.source_date IS NULL THEN 'unclassified_missing_source_date'
        WHEN context.source_date >= timestamp '2026-07-12 00:00:00'
         AND context.source_date < context.activity_start_date::date
            THEN 'pre_campaign'
        WHEN context.source_date >= context.activity_start_date::date
            THEN 'during_or_unclassified'
        ELSE 'training_test'
    END AS entomology_phase,
    context.activity_template_scope_key,
    context.activity_template_scope_status,
    context.activity_template_scope_quality_status,
    CASE
        WHEN context.root_event_count = 1 THEN 'valid'
        WHEN context.root_event_count = 0 THEN 'missing_root_event'
        ELSE 'multiple_root_events'
    END AS root_integrity_status,
    CASE
        WHEN context.recorded_assignment_source_id IS NULL
            THEN 'recorded_assignment_missing'
        WHEN context.recorded_assignment_deleted_flag
          OR context.recorded_assignment_deleted_at IS NOT NULL
            THEN 'recorded_assignment_now_deleted'
        ELSE 'recorded_assignment_resolved'
    END AS recorded_assignment_status,
    CASE
        WHEN context.current_assignment_relationship_key IS NULL
            THEN 'current_assignment_missing'
        WHEN context.team_uid IS DISTINCT FROM
             context.current_assignment_team_uid
            THEN 'recorded_team_differs_from_current'
        WHEN context.org_unit_uid IS DISTINCT FROM
             context.current_assignment_target_org_unit_uid
            THEN 'recorded_target_differs_from_current'
        ELSE 'recorded_matches_current'
    END AS recorded_current_context_status,
    CASE
        WHEN context.operational_role = 'field_work'
         AND COALESCE(context.current_manager_count, 0) = 0
            THEN 'current_supervisor_missing'
        WHEN context.operational_role = 'field_work'
         AND context.current_manager_count > 1
            THEN 'multiple_current_supervisors'
        ELSE 'current_responsibility_resolved'
    END AS current_responsibility_status,
    CASE
        WHEN context.operational_role IN (
            'field_work',
            'supervision',
            'larvicide_movement'
        ) AND context.workday_option_uid IS NULL
            THEN 'missing_applicable_workday'
        WHEN context.operational_role IN (
            'field_work',
            'supervision',
            'indoor_entomology',
            'outdoor_entomology'
        ) AND context.source_date IS NULL
            THEN 'missing_applicable_source_date'
        ELSE 'valid'
    END AS time_field_status,
    CASE
        WHEN context.activity_template_scope_key IS NULL
          OR context.recorded_assignment_source_id IS NULL
          OR context.root_event_count <> 1
            THEN 'unresolved'
        WHEN context.template_version_uid IS DISTINCT FROM
             context.current_template_version_uid
          OR context.current_assignment_relationship_key IS NULL
          OR context.team_uid IS DISTINCT FROM
             context.current_assignment_team_uid
          OR context.org_unit_uid IS DISTINCT FROM
             context.current_assignment_target_org_unit_uid
          OR (
              context.operational_role = 'field_work'
              AND COALESCE(context.current_manager_count, 0) <> 1
          )
          OR (
              context.operational_role IN (
                  'field_work',
                  'supervision',
                  'larvicide_movement'
              )
              AND context.workday_option_uid IS NULL
          )
          OR (
              context.operational_role IN (
                  'field_work',
                  'supervision',
                  'indoor_entomology',
                  'outdoor_entomology'
              )
              AND context.source_date IS NULL
          ) THEN 'valid_with_warning'
        ELSE 'valid'
    END AS observed_quality_status,
    context.larvicide_movement_code_count,
    context.larvicide_warehouse_balance_movement_code_count,
    context.larvicide_field_team_movement_code_count
FROM submission_context context;

COMMENT ON VIEW lsm_work.lsm_observed_submission IS
    'One active July 2026 LSM submission with recorded/current context, root time fields, production/phase classification, source counts, and lineage.';

CREATE OR REPLACE VIEW lsm_work.lsm_observed_value AS
WITH current_configured_element AS (
    SELECT DISTINCT
        element.id AS canonical_element_id
    FROM public.data_template template
    JOIN public.data_template_version version
        ON version.uid = template.version_uid
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(NULLIF(version.fields, '')::jsonb, '[]'::jsonb)
    ) AS configured(field)
    JOIN public.canonical_element element
        ON element.template_uid = template.uid
       AND lower(element.safe_name) = regexp_replace(
               lower(configured.field ->> 'code'),
               '^de_',
               ''
           )
    WHERE template.uid IN (
        'Eelt7ZePvz0',
        'QIMwgBqVsqW',
        'gGyX1CVnOaw',
        'Ls9TW9eSlYH',
        'ONIaOpzoYAe'
    )
),
current_model_element AS (
    SELECT canonical_element_id
    FROM current_configured_element
    UNION
    SELECT DISTINCT repeat_element.id
    FROM public.canonical_element repeat_element
    JOIN public.canonical_element child
        ON child.parent_repeat_id = repeat_element.id
    JOIN current_configured_element current_child
        ON current_child.canonical_element_id = child.id
    WHERE repeat_element.semantic_type = 'Repeat'
),
active_event AS (
    SELECT
        event.event_id,
        event.submission_uid,
        event.parent_event_id,
        event.event_ce_id
    FROM public.events event
    JOIN lsm_work.lsm_observed_submission submission
        ON submission.submission_uid = event.submission_uid
    WHERE event.deleted_at IS NULL
)
SELECT
    md5(
        'lsm_observed_value:' ||
        value.submission_uid || ':' ||
        value.canonical_element_id || ':' ||
        value.instance_key || ':' ||
        value.tall_id::text
    ) AS observed_value_key,
    value.tall_id,
    submission.observed_submission_key,
    submission.activity_uid,
    submission.operational_role,
    submission.template_uid,
    submission.template_code,
    submission.template_version_uid,
    submission.template_version_no,
    submission.current_template_version_uid,
    submission.current_template_version_no,
    submission.current_template_version_flag,
    submission.submission_uid,
    submission.submission_created_date,
    submission.submission_last_modified_date,
    submission.production_classification,
    submission.entomology_phase,
    submission.workday_option_uid,
    submission.workday_code,
    submission.source_date,
    submission.recorded_assignment_uid,
    submission.recorded_team_uid,
    submission.recorded_team_code,
    submission.recorded_target_org_unit_uid,
    submission.recorded_target_org_unit_code,
    submission.operational_supervisor_team_uid,
    submission.operational_supervisor_team_code,
    submission.governorate_uid,
    submission.governorate_code,
    submission.governorate_name,
    submission.district_uid,
    submission.district_code,
    submission.district_name,
    event.event_id,
    event.parent_event_id,
    event.event_ce_id,
    event.parent_event_id IS NULL AS root_event_flag,
    COALESCE(parent.canonical_path, event_element.canonical_path)
        AS repeat_family,
    value.instance_key,
    value.parent_instance_id,
    value.repeat_instance_id,
    value.repeat_index AS value_repeat_index,
    value.canonical_element_id,
    element.canonical_path,
    element.safe_name,
    element.display_label,
    element.preferred_name,
    element.data_type,
    element.semantic_type,
    element.option_set_id,
    element.option_set_uid,
    element.parent_repeat_id,
    current_model.canonical_element_id IS NOT NULL
        AS current_model_element_flag,
    value.value_text,
    value.value_number,
    value.value_bool,
    value.value_json,
    value.value_ref_uid,
    value.value_ref_type,
    option_value.code AS resolved_option_code,
    option_value.name AS resolved_option_name,
    referenced_team.code AS resolved_team_code,
    referenced_team.name AS resolved_team_name,
    referenced_org_unit.code AS resolved_org_unit_code,
    referenced_org_unit.name AS resolved_org_unit_name,
    referenced_org_unit.level AS resolved_org_unit_level,
    CASE
        WHEN value.value_ref_uid IS NULL THEN 'not_applicable'
        WHEN element.semantic_type = 'Team'
         AND referenced_team.uid IS NULL THEN 'unresolved_team_reference'
        WHEN element.semantic_type = 'OrgUnit'
         AND referenced_org_unit.uid IS NULL
            THEN 'unresolved_org_unit_reference'
        WHEN element.semantic_type IN (
            'Option',
            'MultiSelectOption'
        ) AND option_value.uid IS NULL THEN 'unresolved_option_reference'
        ELSE 'resolved_or_raw_reference'
    END AS reference_resolution_status
FROM lsm_work.lsm_observed_submission submission
JOIN active_event event
    ON event.submission_uid = submission.submission_uid
JOIN public.tall_canonical value
    ON value.submission_uid = submission.submission_uid
   AND value.instance_key = event.event_id
JOIN public.canonical_element element
    ON element.id = value.canonical_element_id
LEFT JOIN public.canonical_element parent
    ON parent.id = element.parent_repeat_id
LEFT JOIN public.canonical_element event_element
    ON event_element.id = event.event_ce_id
LEFT JOIN current_model_element current_model
    ON current_model.canonical_element_id = element.id
LEFT JOIN public.option_value option_value
    ON option_value.uid = value.value_ref_uid
   AND option_value.deleted_at IS NULL
LEFT JOIN public.team referenced_team
    ON referenced_team.uid = value.value_ref_uid
   AND element.semantic_type = 'Team'
LEFT JOIN public.org_unit referenced_org_unit
    ON referenced_org_unit.uid = value.value_ref_uid
   AND element.semantic_type = 'OrgUnit';

COMMENT ON VIEW lsm_work.lsm_observed_value IS
    'One active July 2026 LSM submission/canonical-element/instance value with typed source values, repeat context, current-model status, resolved references, and lineage.';

CREATE OR REPLACE VIEW lsm_work.lsm_field_work_observed_detail AS
WITH detail_event AS (
    SELECT DISTINCT
        submission.*,
        event.event_id AS detail_event_id,
        event.parent_event_id,
        event.event_ce_id,
        (
            SELECT min(value.repeat_index)
            FROM public.tall_canonical value
            WHERE value.submission_uid = submission.submission_uid
              AND value.instance_key = event.event_id
        ) AS detail_repeat_index
    FROM lsm_work.lsm_observed_submission submission
    JOIN public.events event
        ON event.submission_uid = submission.submission_uid
       AND event.parent_event_id IS NOT NULL
       AND event.deleted_at IS NULL
    WHERE submission.operational_role = 'field_work'
)
SELECT
    md5(
        'lsm_field_work_observed_detail:' ||
        detail.submission_uid || ':' || detail.detail_event_id
    ) AS field_detail_key,
    detail.observed_submission_key,
    detail.activity_uid,
    detail.template_uid,
    detail.template_code,
    detail.template_version_uid,
    detail.template_version_no,
    detail.current_template_version_flag,
    detail.submission_uid,
    detail.production_classification,
    detail.submission_created_date,
    detail.submission_last_modified_date,
    detail.workday_option_uid,
    detail.workday_code,
    detail.source_date,
    detail.recorded_assignment_uid,
    detail.recorded_team_uid,
    detail.recorded_team_code,
    detail.recorded_team_name,
    detail.recorded_target_org_unit_uid,
    detail.recorded_target_org_unit_code,
    detail.recorded_target_org_unit_name,
    detail.operational_supervisor_team_uid,
    detail.operational_supervisor_team_code,
    detail.operational_supervisor_team_name,
    detail.governorate_uid,
    detail.governorate_code,
    detail.governorate_name,
    detail.district_uid,
    detail.district_code,
    detail.district_name,
    detail.subdistrict_uid,
    detail.subdistrict_code,
    detail.subdistrict_name,
    detail.detail_event_id,
    detail.parent_event_id,
    detail.event_ce_id,
    detail.detail_repeat_index,
    max(value.value_text) FILTER (
        WHERE lower(value.safe_name) = 'breeding_habitat_description'
    ) AS breeding_habitat_description,
    max(value.value_ref_uid) FILTER (
        WHERE lower(value.safe_name) = 'breeding_habitat_type'
    ) AS breeding_habitat_type_option_uid,
    max(value.resolved_option_code) FILTER (
        WHERE lower(value.safe_name) = 'breeding_habitat_type'
    ) AS breeding_habitat_type_code,
    max(value.resolved_option_name) FILTER (
        WHERE lower(value.safe_name) = 'breeding_habitat_type'
    ) AS breeding_habitat_type_name,
    max(value.value_ref_uid) FILTER (
        WHERE lower(value.safe_name) = 'breeding_habitat_length_meter'
    ) AS breeding_habitat_length_option_uid,
    max(value.resolved_option_code) FILTER (
        WHERE lower(value.safe_name) = 'breeding_habitat_length_meter'
    ) AS breeding_habitat_length_code,
    max(value.value_ref_uid) FILTER (
        WHERE lower(value.safe_name) = 'breeding_habitat_width_meter'
    ) AS breeding_habitat_width_option_uid,
    max(value.resolved_option_code) FILTER (
        WHERE lower(value.safe_name) = 'breeding_habitat_width_meter'
    ) AS breeding_habitat_width_code,
    max(value.value_ref_uid) FILTER (
        WHERE lower(value.safe_name) = 'breeding_habitat_depth_meter'
    ) AS breeding_habitat_depth_option_uid,
    max(value.resolved_option_code) FILTER (
        WHERE lower(value.safe_name) = 'breeding_habitat_depth_meter'
    ) AS breeding_habitat_depth_code,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'breeding_habitats_count'
    ) AS breeding_habitats_count,
    bool_or(value.value_bool) FILTER (
        WHERE lower(value.safe_name) = 'larval_stage_presence'
    ) AS larval_stage_presence,
    max(value.value_json) FILTER (
        WHERE lower(value.safe_name) = 'lsm_type'
    ) AS lsm_type_json,
    bool_or(value.value_bool) FILTER (
        WHERE lower(value.safe_name) = 'indoor_lsm_yesno'
    ) AS indoor_lsm_flag,
    bool_or(value.value_bool) FILTER (
        WHERE lower(value.safe_name) = 'larval_sample_collected'
    ) AS larval_sample_collected_flag,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'larval_sample_id'
    ) AS larval_sample_id,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'temphos_ml'
    ) AS temphos_ml,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'growth_regulator_grams'
    ) AS growth_regulator_grams,
    max(value.value_text) FILTER (
        WHERE lower(value.safe_name) = 'householdname'
    ) AS household_name,
    max(value.value_text) FILTER (
        WHERE lower(value.safe_name) = 'other_breeding_habitat'
    ) AS other_breeding_habitat,
    bool_or(value.value_bool) FILTER (
        WHERE lower(value.safe_name) = 'other_parties_participated'
    ) AS other_parties_participated_flag,
    count(value.tall_id) AS detail_value_count,
    bool_and(value.current_model_element_flag)
        FILTER (WHERE value.tall_id IS NOT NULL)
        AS all_values_in_current_model_flag,
    detail.observed_quality_status AS submission_quality_status
FROM detail_event detail
LEFT JOIN lsm_work.lsm_observed_value value
    ON value.submission_uid = detail.submission_uid
   AND value.event_id = detail.detail_event_id
GROUP BY
    detail.observed_submission_key,
    detail.activity_uid,
    detail.template_uid,
    detail.template_code,
    detail.template_version_uid,
    detail.template_version_no,
    detail.current_template_version_flag,
    detail.submission_uid,
    detail.production_classification,
    detail.submission_created_date,
    detail.submission_last_modified_date,
    detail.workday_option_uid,
    detail.workday_code,
    detail.source_date,
    detail.recorded_assignment_uid,
    detail.recorded_team_uid,
    detail.recorded_team_code,
    detail.recorded_team_name,
    detail.recorded_target_org_unit_uid,
    detail.recorded_target_org_unit_code,
    detail.recorded_target_org_unit_name,
    detail.operational_supervisor_team_uid,
    detail.operational_supervisor_team_code,
    detail.operational_supervisor_team_name,
    detail.governorate_uid,
    detail.governorate_code,
    detail.governorate_name,
    detail.district_uid,
    detail.district_code,
    detail.district_name,
    detail.subdistrict_uid,
    detail.subdistrict_code,
    detail.subdistrict_name,
    detail.detail_event_id,
    detail.parent_event_id,
    detail.event_ce_id,
    detail.detail_repeat_index,
    detail.observed_quality_status;

COMMENT ON VIEW lsm_work.lsm_field_work_observed_detail IS
    'One active field-work breeding-source detail event with current canonical values, root context, recorded scope, current supervisor context, and lineage.';

CREATE OR REPLACE VIEW lsm_work.lsm_supervision_observed_detail AS
WITH detail_event AS (
    SELECT DISTINCT
        submission.*,
        event.event_id AS detail_event_id,
        event.parent_event_id,
        event.event_ce_id,
        (
            SELECT min(value.repeat_index)
            FROM public.tall_canonical value
            WHERE value.submission_uid = submission.submission_uid
              AND value.instance_key = event.event_id
        ) AS detail_repeat_index
    FROM lsm_work.lsm_observed_submission submission
    JOIN public.events event
        ON event.submission_uid = submission.submission_uid
       AND event.parent_event_id IS NOT NULL
       AND event.deleted_at IS NULL
    WHERE submission.operational_role = 'supervision'
)
SELECT
    md5(
        'lsm_supervision_observed_detail:' ||
        detail.submission_uid || ':' || detail.detail_event_id
    ) AS supervision_detail_key,
    detail.observed_submission_key,
    detail.activity_uid,
    detail.template_uid,
    detail.template_code,
    detail.template_version_uid,
    detail.template_version_no,
    detail.current_template_version_flag,
    detail.submission_uid,
    detail.production_classification,
    detail.submission_created_date,
    detail.submission_last_modified_date,
    detail.workday_option_uid,
    detail.workday_code,
    detail.source_date,
    detail.recorded_assignment_uid,
    detail.recorded_team_uid AS submitting_supervisor_team_uid,
    detail.recorded_team_code AS submitting_supervisor_team_code,
    detail.recorded_team_name AS submitting_supervisor_team_name,
    detail.recorded_target_org_unit_uid,
    detail.recorded_target_org_unit_code,
    detail.recorded_target_org_unit_name,
    detail.governorate_uid,
    detail.governorate_code,
    detail.governorate_name,
    detail.detail_event_id,
    detail.parent_event_id,
    detail.event_ce_id,
    detail.detail_repeat_index,
    max(value.value_ref_uid) FILTER (
        WHERE lower(value.safe_name) = 'team'
    ) AS selected_team_uid,
    max(value.resolved_team_code) FILTER (
        WHERE lower(value.safe_name) = 'team'
    ) AS selected_team_code,
    max(value.resolved_team_name) FILTER (
        WHERE lower(value.safe_name) = 'team'
    ) AS selected_team_name,
    max(value.reference_resolution_status) FILTER (
        WHERE lower(value.safe_name) = 'team'
    ) AS selected_team_resolution_status,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'cumulative_covered_villages'
    ) AS cumulative_covered_villages,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'cumulative_remaining_villages'
    ) AS cumulative_remaining_villages,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'cumulative_performance_ratio'
    ) AS cumulative_performance_ratio,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'temporarily_managed_habitats'
    ) AS temporarily_managed_habitats,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'permanently_managed_habitats'
    ) AS permanently_managed_habitats,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) =
              'habitats_requiring_heavy_equipment'
    ) AS habitats_requiring_heavy_equipment,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'initiatively_managed_habitats'
    ) AS initiatively_managed_habitats,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) =
              'local_authorities_managed_habitats'
    ) AS local_authorities_managed_habitats,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'total_tires_collected'
    ) AS total_tires_collected,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'community_initiative_teams'
    ) AS community_initiative_teams,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) =
              'community_initiative_teams_members'
    ) AS community_initiative_team_members,
    max(value.value_json) FILTER (
        WHERE lower(value.safe_name) = 'official_initiative_parties'
    ) AS official_initiative_parties_json,
    count(value.tall_id) AS detail_value_count,
    detail.observed_quality_status AS submission_quality_status
FROM detail_event detail
LEFT JOIN lsm_work.lsm_observed_value value
    ON value.submission_uid = detail.submission_uid
   AND value.event_id = detail.detail_event_id
GROUP BY
    detail.observed_submission_key,
    detail.activity_uid,
    detail.template_uid,
    detail.template_code,
    detail.template_version_uid,
    detail.template_version_no,
    detail.current_template_version_flag,
    detail.submission_uid,
    detail.production_classification,
    detail.submission_created_date,
    detail.submission_last_modified_date,
    detail.workday_option_uid,
    detail.workday_code,
    detail.source_date,
    detail.recorded_assignment_uid,
    detail.recorded_team_uid,
    detail.recorded_team_code,
    detail.recorded_team_name,
    detail.recorded_target_org_unit_uid,
    detail.recorded_target_org_unit_code,
    detail.recorded_target_org_unit_name,
    detail.governorate_uid,
    detail.governorate_code,
    detail.governorate_name,
    detail.detail_event_id,
    detail.parent_event_id,
    detail.event_ce_id,
    detail.detail_repeat_index,
    detail.observed_quality_status;

COMMENT ON VIEW lsm_work.lsm_supervision_observed_detail IS
    'One active supervision detail event with submitting supervisor, selected Team reference, raw reported progress/output values, root context, and lineage.';

CREATE OR REPLACE VIEW lsm_work.lsm_larvicide_movement_observed_detail AS
WITH detail_event AS (
    SELECT DISTINCT
        submission.*,
        event.event_id AS detail_event_id,
        event.parent_event_id,
        event.event_ce_id,
        (
            SELECT min(value.repeat_index)
            FROM public.tall_canonical value
            WHERE value.submission_uid = submission.submission_uid
              AND value.instance_key = event.event_id
        ) AS detail_repeat_index
    FROM lsm_work.lsm_observed_submission submission
    JOIN public.events event
        ON event.submission_uid = submission.submission_uid
       AND event.parent_event_id IS NOT NULL
       AND event.deleted_at IS NULL
    WHERE submission.operational_role = 'larvicide_movement'
)
SELECT
    md5(
        'lsm_larvicide_movement_observed_detail:' ||
        detail.submission_uid || ':' || detail.detail_event_id
    ) AS larvicide_movement_detail_key,
    detail.observed_submission_key,
    detail.activity_uid,
    detail.template_uid,
    detail.template_code,
    detail.template_version_uid,
    detail.template_version_no,
    detail.current_template_version_flag,
    detail.submission_uid,
    CASE
        WHEN lower(max(value.resolved_option_code) FILTER (
                 WHERE lower(value.safe_name) = 'larvicidemovement'
             )) IN ('opening', 'closing')
            THEN 'production'
        WHEN detail.workday_option_uid IS NOT NULL
         AND COALESCE(
                 detail.source_date::date,
                 detail.submission_created_date::date
             ) >= detail.activity_start_date::date
            THEN 'production'
        ELSE 'training_test'
    END AS production_classification,
    detail.submission_created_date,
    detail.submission_last_modified_date,
    detail.workday_option_uid,
    detail.workday_code,
    detail.recorded_assignment_uid,
    detail.recorded_team_uid AS submitting_supervisor_team_uid,
    detail.recorded_team_code AS submitting_supervisor_team_code,
    detail.recorded_team_name AS submitting_supervisor_team_name,
    detail.recorded_target_org_unit_uid,
    detail.recorded_target_org_unit_code,
    detail.recorded_target_org_unit_name,
    detail.governorate_uid,
    detail.governorate_code,
    detail.governorate_name,
    detail.detail_event_id,
    detail.parent_event_id,
    detail.event_ce_id,
    detail.detail_repeat_index,
    max(value.value_ref_uid) FILTER (
        WHERE lower(value.safe_name) = 'team'
    ) AS selected_team_uid,
    max(value.resolved_team_code) FILTER (
        WHERE lower(value.safe_name) = 'team'
    ) AS selected_team_code,
    max(value.resolved_team_name) FILTER (
        WHERE lower(value.safe_name) = 'team'
    ) AS selected_team_name,
    max(value.reference_resolution_status) FILTER (
        WHERE lower(value.safe_name) = 'team'
    ) AS selected_team_resolution_status,
    max(value.value_ref_uid) FILTER (
        WHERE lower(value.safe_name) = 'larvicide'
    ) AS larvicide_option_uid,
    max(value.resolved_option_code) FILTER (
        WHERE lower(value.safe_name) = 'larvicide'
    ) AS larvicide_code,
    max(value.resolved_option_name) FILTER (
        WHERE lower(value.safe_name) = 'larvicide'
    ) AS larvicide_name,
    max(value.value_ref_uid) FILTER (
        WHERE lower(value.safe_name) = 'larvicide_uom'
    ) AS submitted_unit_option_uid,
    max(value.resolved_option_code) FILTER (
        WHERE lower(value.safe_name) = 'larvicide_uom'
    ) AS submitted_unit_code,
    max(value.resolved_option_name) FILTER (
        WHERE lower(value.safe_name) = 'larvicide_uom'
    ) AS submitted_unit_name,
    max(value.value_ref_uid) FILTER (
        WHERE lower(value.safe_name) = 'larvicidemovement'
    ) AS movement_option_uid,
    max(value.resolved_option_code) FILTER (
        WHERE lower(value.safe_name) = 'larvicidemovement'
    ) AS movement_code,
    max(value.resolved_option_name) FILTER (
        WHERE lower(value.safe_name) = 'larvicidemovement'
    ) AS movement_name,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'opening'
    ) AS opening_quantity,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'delivered_to_team'
    ) AS delivered_quantity,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'consumed_by_team'
    ) AS consumed_quantity,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'remaiining_with_team'
    ) AS remaining_quantity,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'returned_from_team'
    ) AS returned_quantity,
    max(value.value_number) FILTER (
        WHERE lower(value.safe_name) = 'closing'
    ) AS closing_quantity,
    count(value.tall_id) AS detail_value_count,
    detail.observed_quality_status AS submission_quality_status
FROM detail_event detail
LEFT JOIN lsm_work.lsm_observed_value value
    ON value.submission_uid = detail.submission_uid
   AND value.event_id = detail.detail_event_id
GROUP BY
    detail.observed_submission_key,
    detail.activity_uid,
    detail.template_uid,
    detail.template_code,
    detail.template_version_uid,
    detail.template_version_no,
    detail.current_template_version_flag,
    detail.submission_uid,
    detail.production_classification,
    detail.source_date,
    detail.activity_start_date,
    detail.submission_created_date,
    detail.submission_last_modified_date,
    detail.workday_option_uid,
    detail.workday_code,
    detail.recorded_assignment_uid,
    detail.recorded_team_uid,
    detail.recorded_team_code,
    detail.recorded_team_name,
    detail.recorded_target_org_unit_uid,
    detail.recorded_target_org_unit_code,
    detail.recorded_target_org_unit_name,
    detail.governorate_uid,
    detail.governorate_code,
    detail.governorate_name,
    detail.detail_event_id,
    detail.parent_event_id,
    detail.event_ce_id,
    detail.detail_repeat_index,
    detail.observed_quality_status;

COMMENT ON VIEW lsm_work.lsm_larvicide_movement_observed_detail IS
    'One active larvicide journal detail event with selected Team, product, submitted unit, movement type, all raw reported quantities, and lineage.';

CREATE OR REPLACE VIEW lsm_work.lsm_entomology_observed_detail AS
WITH detail_event AS (
    SELECT DISTINCT
        submission.*,
        event.event_id AS detail_event_id,
        event.parent_event_id,
        event.event_ce_id,
        (
            SELECT min(value.repeat_index)
            FROM public.tall_canonical value
            WHERE value.submission_uid = submission.submission_uid
              AND value.instance_key = event.event_id
        ) AS detail_repeat_index
    FROM lsm_work.lsm_observed_submission submission
    JOIN public.events event
        ON event.submission_uid = submission.submission_uid
       AND event.parent_event_id IS NOT NULL
       AND event.deleted_at IS NULL
    WHERE submission.operational_role IN (
        'indoor_entomology',
        'outdoor_entomology'
    )
),
value_payload AS (
    SELECT
        detail.submission_uid,
        detail.detail_event_id,
        min(value.repeat_family) AS repeat_family,
        count(value.tall_id) AS detail_value_count,
        bool_and(value.current_model_element_flag)
            AS all_values_in_current_model_flag,
        jsonb_object_agg(
            value.canonical_path,
            jsonb_strip_nulls(
                jsonb_build_object(
                    'canonical_element_id', value.canonical_element_id,
                    'data_type', value.data_type,
                    'semantic_type', value.semantic_type,
                    'value_text', value.value_text,
                    'value_number', value.value_number,
                    'value_bool', value.value_bool,
                    'value_json', value.value_json,
                    'value_ref_uid', value.value_ref_uid,
                    'resolved_option_code', value.resolved_option_code,
                    'resolved_option_name', value.resolved_option_name
                )
            )
            ORDER BY value.canonical_path
        ) AS detail_value_map
    FROM detail_event detail
    JOIN lsm_work.lsm_observed_value value
        ON value.submission_uid = detail.submission_uid
       AND value.event_id = detail.detail_event_id
    GROUP BY detail.submission_uid, detail.detail_event_id
)
SELECT
    md5(
        'lsm_entomology_observed_detail:' ||
        detail.submission_uid || ':' || detail.detail_event_id
    ) AS entomology_detail_key,
    detail.observed_submission_key,
    detail.activity_uid,
    detail.operational_role AS entomology_form_role,
    detail.template_uid,
    detail.template_code,
    detail.template_version_uid,
    detail.template_version_no,
    detail.current_template_version_flag,
    detail.submission_uid,
    detail.production_classification,
    detail.entomology_phase,
    detail.submission_created_date,
    detail.submission_last_modified_date,
    detail.source_date,
    detail.recorded_assignment_uid,
    detail.recorded_team_uid,
    detail.recorded_team_code,
    detail.recorded_team_name,
    detail.recorded_target_org_unit_uid,
    detail.recorded_target_org_unit_code,
    detail.recorded_target_org_unit_name,
    detail.operational_supervisor_team_uid,
    detail.operational_supervisor_team_code,
    detail.operational_supervisor_team_name,
    detail.governorate_uid,
    detail.governorate_code,
    detail.governorate_name,
    detail.district_uid,
    detail.district_code,
    detail.district_name,
    detail.subdistrict_uid,
    detail.subdistrict_code,
    detail.subdistrict_name,
    detail.detail_event_id,
    detail.parent_event_id,
    detail.event_ce_id,
    detail.detail_repeat_index,
    payload.repeat_family,
    payload.detail_value_count,
    payload.all_values_in_current_model_flag,
    payload.detail_value_map,
    detail.observed_quality_status AS submission_quality_status
FROM detail_event detail
LEFT JOIN value_payload payload
    ON payload.submission_uid = detail.submission_uid
   AND payload.detail_event_id = detail.detail_event_id;

COMMENT ON VIEW lsm_work.lsm_entomology_observed_detail IS
    'One active indoor/outdoor entomology detail event with explicit repeat family, typed canonical value map, phase, recorded context, and lineage.';

CREATE OR REPLACE VIEW lsm_work.lsm_scope_readiness_projection AS
WITH template_role AS (
    SELECT *
    FROM (
        VALUES
            ('Eelt7ZePvz0', 'field_work'),
            ('QIMwgBqVsqW', 'supervision'),
            ('gGyX1CVnOaw', 'larvicide_movement'),
            ('Ls9TW9eSlYH', 'outdoor_entomology'),
            ('ONIaOpzoYAe', 'indoor_entomology')
    ) AS configured(template_uid, operational_role)
),
eligible_assignment AS (
    SELECT
        relationship.relationship_key,
        relationship.assignment_uid,
        relationship.assignment_status,
        relationship.team_uid,
        relationship.team_code,
        team.name AS team_name,
        relationship.target_org_unit_uid,
        relationship.target_org_unit_code,
        relationship.target_org_unit_name,
        relationship.target_org_unit_level,
        target.path AS target_org_unit_path,
        role.template_uid,
        role.operational_role
    FROM ref_core.relationship relationship
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(relationship.assignment_forms_json, '[]'::jsonb)
    ) AS form(template_uid)
    JOIN template_role role
        ON role.template_uid = form.template_uid
    JOIN public.team team
        ON team.uid = relationship.team_uid
    JOIN public.org_unit target
        ON target.uid = relationship.target_org_unit_uid
    WHERE relationship.relationship_type = 'assignment_scope'
      AND relationship.current_flag
      AND relationship.activity_uid = 'GipTtuKF85W'
      AND EXISTS (
          SELECT 1
          FROM jsonb_array_elements(
              COALESCE(
                  relationship.team_form_permissions_json,
                  '[]'::jsonb
              )
          ) AS permission(form_permission)
          WHERE permission.form_permission ->> 'form' = role.template_uid
            AND COALESCE(
                    permission.form_permission -> 'permissions',
                    '[]'::jsonb
                ) ? 'ADD_SUBMISSIONS'
      )
),
manager_rollup AS (
    SELECT
        managed_team.uid AS managed_team_uid,
        count(*) AS current_manager_count,
        min(manager_team.uid) AS current_supervisor_team_uid,
        min(manager_team.code) AS current_supervisor_team_code,
        min(manager_team.name) AS current_supervisor_team_name
    FROM public.team_managed_teams relationship
    JOIN public.team manager_team
        ON manager_team.id = relationship.team_id
    JOIN public.team managed_team
        ON managed_team.id = relationship.managed_team_id
    JOIN public.activity activity
        ON activity.id = manager_team.activity_id
    WHERE activity.uid = 'GipTtuKF85W'
      AND NOT COALESCE(manager_team.disabled, false)
      AND NOT COALESCE(managed_team.disabled, false)
    GROUP BY managed_team.uid
),
observation AS (
    SELECT
        submission.recorded_assignment_uid AS assignment_uid,
        submission.template_uid,
        count(*) AS active_submission_count,
        count(*) FILTER (
            WHERE submission.production_classification = 'production'
        ) AS production_submission_count,
        count(*) FILTER (
            WHERE submission.production_classification = 'training_test'
        ) AS training_test_submission_count,
        count(DISTINCT submission.workday_code) FILTER (
            WHERE submission.production_classification = 'production'
        ) AS observed_production_workdays,
        min(submission.source_date) FILTER (
            WHERE submission.production_classification = 'production'
        ) AS first_production_source_date,
        max(submission.source_date) FILTER (
            WHERE submission.production_classification = 'production'
        ) AS latest_production_source_date,
        max(submission.submission_created_date) FILTER (
            WHERE submission.production_classification = 'production'
        ) AS latest_production_submission_created_date,
        max(submission.finished_entry_time) FILTER (
            WHERE submission.production_classification = 'production'
        ) AS latest_production_finished_entry_time
    FROM lsm_work.lsm_observed_submission submission
    GROUP BY submission.recorded_assignment_uid, submission.template_uid
)
SELECT
    md5(
        'lsm_scope_readiness_projection:' ||
        assignment.assignment_uid || ':' || assignment.template_uid
    ) AS readiness_key,
    'GipTtuKF85W'::text AS activity_uid,
    assignment.operational_role,
    assignment.template_uid,
    template.code AS template_code,
    template.name AS template_name,
    template.version_uid AS current_template_version_uid,
    template.version_number AS current_template_version_no,
    scope.activity_template_scope_key,
    scope.activity_template_scope_status,
    scope.quality_status AS activity_template_scope_quality_status,
    scope.activity_template_scope_build_timestamp,
    assignment.relationship_key AS assignment_relationship_key,
    assignment.assignment_uid,
    assignment.assignment_status,
    assignment.team_uid,
    assignment.team_code,
    assignment.team_name,
    assignment.target_org_unit_uid,
    assignment.target_org_unit_code,
    assignment.target_org_unit_name,
    assignment.target_org_unit_level,
    assignment.target_org_unit_path,
    CASE
        WHEN assignment.operational_role = 'field_work'
            THEN manager.current_supervisor_team_uid
        ELSE assignment.team_uid
    END AS operational_supervisor_team_uid,
    CASE
        WHEN assignment.operational_role = 'field_work'
            THEN manager.current_supervisor_team_code
        ELSE assignment.team_code
    END AS operational_supervisor_team_code,
    CASE
        WHEN assignment.operational_role = 'field_work'
            THEN manager.current_supervisor_team_name
        ELSE assignment.team_name
    END AS operational_supervisor_team_name,
    manager.current_manager_count,
    geography.governorate_uid,
    geography.governorate_code,
    geography.governorate_name,
    geography.district_uid,
    geography.district_code,
    geography.district_name,
    geography.subdistrict_uid,
    geography.subdistrict_code,
    geography.subdistrict_name,
    snapshot.target_list_key AS go_live_target_list_key,
    snapshot.snapshot_name AS go_live_snapshot_name,
    snapshot.snapshot_effective_at AS go_live_snapshot_effective_at,
    snapshot.snapshot_captured_at AS go_live_snapshot_captured_at,
    snapshot.denominator_eligible_flag
        AS go_live_denominator_eligible_flag,
    live.target_list_key AS live_target_list_key,
    live.denominator_eligible_flag AS live_denominator_eligible_flag,
    CASE
        WHEN assignment.operational_role <> 'field_work'
            THEN 'not_applicable'
        WHEN snapshot.target_list_key IS NOT NULL
         AND live.target_list_key IS NOT NULL THEN 'in_snapshot_and_live'
        WHEN snapshot.target_list_key IS NOT NULL
            THEN 'snapshot_removed_from_live'
        ELSE 'live_added_after_snapshot'
    END AS scope_change_status,
    COALESCE(observation.active_submission_count, 0)
        AS active_submission_count,
    COALESCE(observation.production_submission_count, 0)
        AS production_submission_count,
    COALESCE(observation.training_test_submission_count, 0)
        AS training_test_submission_count,
    COALESCE(observation.observed_production_workdays, 0)
        AS observed_production_workdays,
    observation.first_production_source_date,
    observation.latest_production_source_date,
    observation.latest_production_submission_created_date,
    observation.latest_production_finished_entry_time,
    CASE
        WHEN COALESCE(observation.production_submission_count, 0) = 0
            THEN 'not_yet_observed'
        ELSE 'observed'
    END AS observation_status,
    CASE
        WHEN scope.activity_template_scope_key IS NULL THEN 'unresolved'
        WHEN assignment.operational_role = 'field_work'
         AND COALESCE(manager.current_manager_count, 0) <> 1
            THEN 'valid_with_warning'
        WHEN assignment.operational_role = 'field_work'
         AND (
             snapshot.target_list_key IS NULL
             OR live.target_list_key IS NULL
         ) THEN 'valid_with_warning'
        ELSE 'valid'
    END AS readiness_quality_status
FROM eligible_assignment assignment
JOIN public.data_template template
    ON template.uid = assignment.template_uid
LEFT JOIN ref_core.activity_template_scope scope
    ON scope.activity_uid = 'GipTtuKF85W'
   AND scope.template_uid = assignment.template_uid
LEFT JOIN manager_rollup manager
    ON manager.managed_team_uid = assignment.team_uid
LEFT JOIN ref_core.target_list snapshot
    ON snapshot.source_authority_key = 'lsm_2026_field_go_live_scope'
   AND snapshot.assignment_uid = assignment.assignment_uid
LEFT JOIN ref_core.target_list live
    ON live.source_authority_key = 'lsm_2026_field_live_scope'
   AND live.assignment_uid = assignment.assignment_uid
LEFT JOIN observation
    ON observation.assignment_uid = assignment.assignment_uid
   AND observation.template_uid = assignment.template_uid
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
            trim(both ',' from assignment.target_org_unit_path),
            ','
        )
    ) AS path_uid(org_unit_uid)
    JOIN public.org_unit ancestor
        ON ancestor.uid = path_uid.org_unit_uid
) geography ON true;

COMMENT ON VIEW lsm_work.lsm_scope_readiness_projection IS
    'One eligible current July 2026 LSM assignment/template with accepted readiness context, go-live/live scope membership, supervisor/geography axes, zero-safe observation counts, and lineage.';

COMMIT;
