-- Check the July 2026 LSM observed/readiness foundation after running
-- 03_build_lsm_observed_and_readiness.sql.
--
-- All conservation checks are dynamic. Current row counts are reported but
-- are not embedded as acceptance thresholds.

\pset null 'NULL'

BEGIN;

CREATE TEMPORARY TABLE lsm_observed_readiness_check_result (
    check_name text PRIMARY KEY,
    blocking_flag boolean NOT NULL,
    issue_count bigint NOT NULL,
    check_detail text NOT NULL
) ON COMMIT DROP;

WITH template_role(template_uid, operational_role) AS (
    VALUES
        ('Eelt7ZePvz0', 'field_work'),
        ('QIMwgBqVsqW', 'supervision'),
        ('gGyX1CVnOaw', 'larvicide_movement'),
        ('Ls9TW9eSlYH', 'outdoor_entomology'),
        ('ONIaOpzoYAe', 'indoor_entomology')
),
expected_object(object_name) AS (
    VALUES
        ('lsm_observed_submission'),
        ('lsm_observed_value'),
        ('lsm_field_work_observed_detail'),
        ('lsm_supervision_observed_detail'),
        ('lsm_larvicide_movement_observed_detail'),
        ('lsm_entomology_observed_detail'),
        ('lsm_scope_readiness_projection')
),
active_submission AS (
    SELECT submission.*, role.operational_role
    FROM public.data_submission submission
    JOIN template_role role
        ON role.template_uid = submission.template_uid
    WHERE submission.activity_uid = 'GipTtuKF85W'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
),
active_event AS (
    SELECT event.*
    FROM public.events event
    JOIN active_submission submission
        ON submission.uid = event.submission_uid
    WHERE event.deleted_at IS NULL
),
source_value AS (
    SELECT value.*
    FROM public.tall_canonical value
    JOIN active_event event
        ON event.submission_uid = value.submission_uid
       AND event.event_id = value.instance_key
),
active_submission_value AS (
    SELECT value.*
    FROM public.tall_canonical value
    JOIN active_submission submission
        ON submission.uid = value.submission_uid
),
source_event_rollup AS (
    SELECT
        submission.uid AS submission_uid,
        count(DISTINCT event.event_id) AS active_event_count,
        count(DISTINCT event.event_id) FILTER (
            WHERE event.parent_event_id IS NULL
        ) AS root_event_count,
        count(DISTINCT event.event_id) FILTER (
            WHERE event.parent_event_id IS NOT NULL
        ) AS detail_event_count,
        count(value.tall_id) AS canonical_value_count
    FROM active_submission submission
    LEFT JOIN active_event event
        ON event.submission_uid = submission.uid
    LEFT JOIN source_value value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    GROUP BY submission.uid
),
expected_detail AS (
    SELECT
        submission.operational_role,
        event.submission_uid,
        event.event_id AS detail_event_id
    FROM active_event event
    JOIN active_submission submission
        ON submission.uid = event.submission_uid
    WHERE event.parent_event_id IS NOT NULL
),
actual_detail AS (
    SELECT
        'field_work'::text AS operational_role,
        submission_uid,
        detail_event_id
    FROM lsm_work.lsm_field_work_observed_detail
    UNION ALL
    SELECT
        'supervision', submission_uid, detail_event_id
    FROM lsm_work.lsm_supervision_observed_detail
    UNION ALL
    SELECT
        'larvicide_movement', submission_uid, detail_event_id
    FROM lsm_work.lsm_larvicide_movement_observed_detail
    UNION ALL
    SELECT
        entomology_form_role, submission_uid, detail_event_id
    FROM lsm_work.lsm_entomology_observed_detail
),
eligible_assignment AS (
    SELECT
        relationship.assignment_uid,
        role.template_uid,
        role.operational_role
    FROM ref_core.relationship relationship
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(relationship.assignment_forms_json, '[]'::jsonb)
    ) AS form(template_uid)
    JOIN template_role role
        ON role.template_uid = form.template_uid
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
expected_observation AS (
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
),
view_dependency AS (
    SELECT DISTINCT
        view_class.relname AS view_name,
        source_namespace.nspname AS source_schema,
        source_class.relname AS source_object
    FROM pg_class view_class
    JOIN pg_namespace view_namespace
        ON view_namespace.oid = view_class.relnamespace
    JOIN pg_rewrite rewrite
        ON rewrite.ev_class = view_class.oid
    JOIN pg_depend dependency
        ON dependency.classid = 'pg_rewrite'::regclass
       AND dependency.objid = rewrite.oid
       AND dependency.refclassid = 'pg_class'::regclass
    JOIN pg_class source_class
        ON source_class.oid = dependency.refobjid
    JOIN pg_namespace source_namespace
        ON source_namespace.oid = source_class.relnamespace
    WHERE view_namespace.nspname = 'lsm_work'
      AND view_class.relname IN (
          SELECT expected.object_name FROM expected_object expected
      )
      AND source_class.oid <> view_class.oid
),
allowed_dependency(source_schema, source_object) AS (
    VALUES
        ('public', 'activity'),
        ('public', 'assignment'),
        ('public', 'canonical_element'),
        ('public', 'data_submission'),
        ('public', 'data_template'),
        ('public', 'data_template_version'),
        ('public', 'events'),
        ('public', 'option_value'),
        ('public', 'org_unit'),
        ('public', 'tall_canonical'),
        ('public', 'team'),
        ('public', 'team_managed_teams'),
        ('ref_core', 'activity_template_scope'),
        ('ref_core', 'relationship'),
        ('ref_core', 'target_list'),
        ('lsm_work', 'lsm_observed_submission'),
        ('lsm_work', 'lsm_observed_value')
),
check_result AS (
    SELECT
        'missing_expected_objects'::text AS check_name,
        true AS blocking_flag,
        count(*) AS issue_count,
        'all seven declared foundation views exist'::text AS check_detail
    FROM expected_object expected
    WHERE NOT EXISTS (
        SELECT 1
        FROM pg_class object
        JOIN pg_namespace namespace
            ON namespace.oid = object.relnamespace
        WHERE namespace.nspname = 'lsm_work'
          AND object.relname = expected.object_name
          AND object.relkind IN ('v', 'm', 'r', 'p')
    )

    UNION ALL
    SELECT
        'active_submission_conservation', true, count(*),
        'each active in-boundary source submission appears exactly once'
    FROM (
        SELECT
            COALESCE(source.uid, observed.submission_uid) AS submission_uid
        FROM active_submission source
        FULL JOIN lsm_work.lsm_observed_submission observed
            ON observed.submission_uid = source.uid
        WHERE source.uid IS NULL OR observed.submission_uid IS NULL
    ) issue

    UNION ALL
    SELECT
        'duplicate_observed_submission_grain', true, count(*),
        'submission UID and declared key are unique'
    FROM (
        SELECT submission_uid
        FROM lsm_work.lsm_observed_submission
        GROUP BY submission_uid
        HAVING count(*) <> 1
        UNION ALL
        SELECT observed_submission_key
        FROM lsm_work.lsm_observed_submission
        GROUP BY observed_submission_key
        HAVING count(*) <> 1
    ) issue

    UNION ALL
    SELECT
        'submission_event_value_rollup_conservation', true, count(*),
        'submission event/root/detail/value counts match active sources'
    FROM source_event_rollup source
    JOIN lsm_work.lsm_observed_submission observed
        ON observed.submission_uid = source.submission_uid
    WHERE observed.active_event_count IS DISTINCT FROM source.active_event_count
       OR observed.root_event_count IS DISTINCT FROM source.root_event_count
       OR observed.detail_event_count IS DISTINCT FROM source.detail_event_count
       OR observed.canonical_value_count IS DISTINCT FROM
          source.canonical_value_count

    UNION ALL
    SELECT
        'root_integrity_status_mismatch', true, count(*),
        'root integrity issues remain visible through the declared status'
    FROM lsm_work.lsm_observed_submission observed
    WHERE observed.root_integrity_status IS DISTINCT FROM CASE
        WHEN observed.root_event_count = 1 THEN 'valid'
        WHEN observed.root_event_count = 0 THEN 'missing_root_event'
        ELSE 'multiple_root_events'
    END

    UNION ALL
    SELECT
        'canonical_value_conservation', true, count(*),
        'each active canonical tall row appears exactly once by tall ID'
    FROM (
        SELECT COALESCE(source.tall_id, observed.tall_id) AS tall_id
        FROM source_value source
        FULL JOIN lsm_work.lsm_observed_value observed
            ON observed.tall_id = source.tall_id
        WHERE source.tall_id IS NULL OR observed.tall_id IS NULL
    ) issue

    UNION ALL
    SELECT
        'canonical_value_without_active_event', true, count(*),
        'every active-submission canonical row resolves to an active event'
    FROM active_submission_value value
    LEFT JOIN active_event event
        ON event.submission_uid = value.submission_uid
       AND event.event_id = value.instance_key
    WHERE event.event_id IS NULL

    UNION ALL
    SELECT
        'duplicate_source_canonical_value_grain', true, count(*),
        'source has no duplicate submission/element/instance values'
    FROM (
        SELECT submission_uid, canonical_element_id, instance_key
        FROM source_value
        GROUP BY submission_uid, canonical_element_id, instance_key
        HAVING count(*) > 1
    ) issue

    UNION ALL
    SELECT
        'duplicate_observed_value_grain', true, count(*),
        'observed canonical grain, tall ID, and declared key are unique'
    FROM (
        SELECT submission_uid, canonical_element_id, instance_key
        FROM lsm_work.lsm_observed_value
        GROUP BY submission_uid, canonical_element_id, instance_key
        HAVING count(*) > 1
        UNION ALL
        SELECT NULL, NULL, tall_id::text
        FROM lsm_work.lsm_observed_value
        GROUP BY tall_id
        HAVING count(*) > 1
        UNION ALL
        SELECT NULL, NULL, observed_value_key
        FROM lsm_work.lsm_observed_value
        GROUP BY observed_value_key
        HAVING count(*) > 1
    ) issue

    UNION ALL
    SELECT
        'current_version_value_missing_current_field_identity', true,
        count(*),
        'values submitted on current form versions map to current fields'
    FROM lsm_work.lsm_observed_value
    WHERE current_template_version_flag
      AND NOT current_model_element_flag

    UNION ALL
    SELECT
        'detail_event_conservation', true, count(*),
        'each active detail event appears once in its role projection'
    FROM (
        SELECT
            COALESCE(expected.operational_role, actual.operational_role),
            COALESCE(expected.submission_uid, actual.submission_uid),
            COALESCE(expected.detail_event_id, actual.detail_event_id)
        FROM expected_detail expected
        FULL JOIN actual_detail actual
            ON actual.operational_role = expected.operational_role
           AND actual.submission_uid = expected.submission_uid
           AND actual.detail_event_id = expected.detail_event_id
        WHERE expected.detail_event_id IS NULL
           OR actual.detail_event_id IS NULL
    ) issue

    UNION ALL
    SELECT
        'duplicate_observed_detail_grain', true, count(*),
        'each role detail event and declared detail key are unique'
    FROM (
        SELECT operational_role, submission_uid, detail_event_id
        FROM actual_detail
        GROUP BY operational_role, submission_uid, detail_event_id
        HAVING count(*) > 1
    ) issue

    UNION ALL
    SELECT
        'readiness_assignment_template_conservation', true, count(*),
        'each currently eligible assignment/template has one readiness row'
    FROM (
        SELECT
            COALESCE(expected.assignment_uid, actual.assignment_uid),
            COALESCE(expected.template_uid, actual.template_uid)
        FROM eligible_assignment expected
        FULL JOIN lsm_work.lsm_scope_readiness_projection actual
            ON actual.assignment_uid = expected.assignment_uid
           AND actual.template_uid = expected.template_uid
        WHERE expected.assignment_uid IS NULL
           OR actual.assignment_uid IS NULL
    ) issue

    UNION ALL
    SELECT
        'duplicate_readiness_grain', true, count(*),
        'assignment/template and declared readiness keys are unique'
    FROM (
        SELECT assignment_uid, template_uid
        FROM lsm_work.lsm_scope_readiness_projection
        GROUP BY assignment_uid, template_uid
        HAVING count(*) > 1
        UNION ALL
        SELECT readiness_key, NULL
        FROM lsm_work.lsm_scope_readiness_projection
        GROUP BY readiness_key
        HAVING count(*) > 1
    ) issue

    UNION ALL
    SELECT
        'readiness_observation_rollup_mismatch', true, count(*),
        'zero-safe readiness counts and operational times match observations'
    FROM lsm_work.lsm_scope_readiness_projection readiness
    LEFT JOIN expected_observation expected
        ON expected.assignment_uid = readiness.assignment_uid
       AND expected.template_uid = readiness.template_uid
    WHERE readiness.active_submission_count IS DISTINCT FROM
          COALESCE(expected.active_submission_count, 0)
       OR readiness.production_submission_count IS DISTINCT FROM
          COALESCE(expected.production_submission_count, 0)
       OR readiness.training_test_submission_count IS DISTINCT FROM
          COALESCE(expected.training_test_submission_count, 0)
       OR readiness.observed_production_workdays IS DISTINCT FROM
          COALESCE(expected.observed_production_workdays, 0)
       OR readiness.first_production_source_date IS DISTINCT FROM
          expected.first_production_source_date
       OR readiness.latest_production_source_date IS DISTINCT FROM
          expected.latest_production_source_date
       OR readiness.latest_production_submission_created_date IS DISTINCT FROM
          expected.latest_production_submission_created_date
       OR readiness.latest_production_finished_entry_time IS DISTINCT FROM
          expected.latest_production_finished_entry_time

    UNION ALL
    SELECT
        'readiness_zero_state_status_mismatch', true, count(*),
        'eligible rows remain visible as not_yet_observed at zero production'
    FROM lsm_work.lsm_scope_readiness_projection
    WHERE (production_submission_count = 0
           AND observation_status <> 'not_yet_observed')
       OR (production_submission_count > 0
           AND observation_status <> 'observed')

    UNION ALL
    SELECT
        'readiness_quality_status_mismatch', true, count(*),
        'readiness quality labels expose unresolved scope and warning states'
    FROM lsm_work.lsm_scope_readiness_projection
    WHERE readiness_quality_status IS DISTINCT FROM CASE
        WHEN activity_template_scope_key IS NULL THEN 'unresolved'
        WHEN operational_role = 'field_work'
         AND COALESCE(current_manager_count, 0) <> 1
            THEN 'valid_with_warning'
        WHEN operational_role = 'field_work'
         AND (
             go_live_target_list_key IS NULL
             OR live_target_list_key IS NULL
         ) THEN 'valid_with_warning'
        ELSE 'valid'
    END

    UNION ALL
    SELECT
        'missing_role_readiness_interface', true, count(*),
        'every configured role with eligible scope has a readiness interface'
    FROM (
        SELECT role.operational_role
        FROM template_role role
        WHERE EXISTS (
            SELECT 1
            FROM eligible_assignment eligible
            WHERE eligible.operational_role = role.operational_role
        )
          AND NOT EXISTS (
              SELECT 1
              FROM lsm_work.lsm_scope_readiness_projection readiness
              WHERE readiness.operational_role = role.operational_role
          )
    ) issue

    UNION ALL
    SELECT
        'field_scope_membership_status_mismatch', true, count(*),
        'current field rows label snapshot/live membership without hiding changes'
    FROM lsm_work.lsm_scope_readiness_projection
    WHERE operational_role = 'field_work'
      AND scope_change_status IS DISTINCT FROM CASE
          WHEN go_live_target_list_key IS NOT NULL
           AND live_target_list_key IS NOT NULL
              THEN 'in_snapshot_and_live'
          WHEN go_live_target_list_key IS NOT NULL
              THEN 'snapshot_removed_from_live'
          ELSE 'live_added_after_snapshot'
      END

    UNION ALL
    SELECT
        'field_live_membership_missing', true, count(*),
        'every current eligible field assignment is in current live scope'
    FROM lsm_work.lsm_scope_readiness_projection
    WHERE operational_role = 'field_work'
      AND live_target_list_key IS NULL

    UNION ALL
    SELECT
        'named_field_scope_source_missing', true, count(*),
        'go-live snapshot and current live target-list authorities both exist'
    FROM (
        VALUES
            ('lsm_2026_field_go_live_scope'),
            ('lsm_2026_field_live_scope')
    ) expected(source_authority_key)
    WHERE NOT EXISTS (
        SELECT 1
        FROM ref_core.target_list target
        WHERE target.source_authority_key = expected.source_authority_key
    )

    UNION ALL
    SELECT
        'non_field_scope_status_mismatch', true, count(*),
        'non-field readiness does not claim field denominator membership'
    FROM lsm_work.lsm_scope_readiness_projection
    WHERE operational_role <> 'field_work'
      AND (
          go_live_target_list_key IS NOT NULL
          OR live_target_list_key IS NOT NULL
          OR scope_change_status <> 'not_applicable'
      )

    UNION ALL
    SELECT
        'snapshot_capture_not_uniform', true,
        CASE WHEN count(DISTINCT go_live_snapshot_captured_at) > 1
             THEN count(DISTINCT go_live_snapshot_captured_at) - 1
             ELSE 0 END,
        'all go-live memberships share one insert-once capture timestamp'
    FROM lsm_work.lsm_scope_readiness_projection
    WHERE operational_role = 'field_work'

    UNION ALL
    SELECT
        'production_classification_mismatch', true, count(*),
        'production/training classification follows the accepted time rule'
    FROM lsm_work.lsm_observed_submission submission
    WHERE submission.production_classification IS DISTINCT FROM CASE
        WHEN submission.operational_role IN (
            'indoor_entomology', 'outdoor_entomology'
        ) THEN CASE
            WHEN submission.source_date IS NULL
                THEN 'unclassified_missing_source_date'
            WHEN submission.source_date >= timestamp '2026-07-12 00:00:00'
             AND submission.source_date < submission.activity_start_date::date
                THEN 'production'
            WHEN submission.source_date >= submission.activity_start_date::date
                THEN 'production'
            ELSE 'training_test'
        END
        WHEN submission.operational_role IN ('field_work', 'supervision')
            THEN CASE
                WHEN COALESCE(
                         submission.source_date::date,
                         submission.submission_created_date::date
                     ) >= submission.activity_start_date::date
                    THEN 'production'
                ELSE 'training_test'
            END
        WHEN submission.operational_role = 'larvicide_movement'
            THEN CASE
                WHEN submission.larvicide_movement_code_count = 0
                    THEN 'unclassified_missing_movement'
                WHEN submission.larvicide_warehouse_balance_movement_code_count > 0
                    THEN 'production'
                WHEN submission.workday_option_uid IS NOT NULL
                 AND COALESCE(
                         submission.source_date::date,
                         submission.submission_created_date::date
                     ) >= submission.activity_start_date::date
                    THEN 'production'
                ELSE 'training_test'
            END
        ELSE 'training_test'
    END

    UNION ALL
    SELECT
        'entomology_phase_mismatch', true, count(*),
        'entomology phase follows baseline/source-date boundaries'
    FROM lsm_work.lsm_observed_submission submission
    WHERE submission.entomology_phase IS DISTINCT FROM CASE
        WHEN submission.operational_role NOT IN (
            'indoor_entomology', 'outdoor_entomology'
        ) THEN 'not_applicable'
        WHEN submission.source_date IS NULL
            THEN 'unclassified_missing_source_date'
        WHEN submission.source_date >= timestamp '2026-07-12 00:00:00'
         AND submission.source_date < submission.activity_start_date::date
            THEN 'pre_campaign'
        WHEN submission.source_date >= submission.activity_start_date::date
            THEN 'during_or_unclassified'
        ELSE 'training_test'
    END

    UNION ALL
    SELECT
        'out_of_boundary_activity_or_template_rows', true, count(*),
        'all foundation rows stay inside the accepted July 2026 LSM boundary'
    FROM (
        SELECT activity_uid, template_uid
        FROM lsm_work.lsm_observed_submission
        UNION ALL
        SELECT activity_uid, template_uid
        FROM lsm_work.lsm_observed_value
        UNION ALL
        SELECT activity_uid, template_uid
        FROM lsm_work.lsm_scope_readiness_projection
    ) row_scope
    WHERE row_scope.activity_uid <> 'GipTtuKF85W'
       OR NOT EXISTS (
           SELECT 1
           FROM template_role role
           WHERE role.template_uid = row_scope.template_uid
       )

    UNION ALL
    SELECT
        'forbidden_technical_time_columns', true, count(*),
        'Airbyte/event/tall transformation times are absent from LSM outputs'
    FROM information_schema.columns
    WHERE table_schema = 'lsm_work'
      AND (
          lower(column_name) LIKE '%airbyte%'
          OR lower(column_name) IN (
              'event_created_at',
              'event_updated_at',
              'event_submission_creation_time',
              'tall_created_at',
              'tall_updated_at',
              'tall_submission_creation_time'
          )
      )

    UNION ALL
    SELECT
        'forbidden_technical_time_dependencies', true, count(*),
        'view definitions do not use Airbyte/event/tall technical time fields'
    FROM pg_class object
    JOIN pg_namespace namespace
        ON namespace.oid = object.relnamespace
    WHERE namespace.nspname = 'lsm_work'
      AND object.relkind IN ('v', 'm')
      AND object.relname IN (
          SELECT expected.object_name FROM expected_object expected
      )
      AND lower(pg_get_viewdef(object.oid, true)) ~
          '(_airbyte|event\.(created_at|updated_at|submission_creation_time)|value\.(created_at|updated_at|submission_creation_time))'

    UNION ALL
    SELECT
        'unapproved_view_dependency', true, count(*),
        'dependencies are limited to approved public/ref_core/LSM surfaces'
    FROM view_dependency dependency
    LEFT JOIN allowed_dependency allowed
        ON allowed.source_schema = dependency.source_schema
       AND allowed.source_object = dependency.source_object
    WHERE allowed.source_object IS NULL

    UNION ALL
    SELECT
        'observed_quality_warning_rows', false, count(*),
        'visible observed rows carrying a quality warning or unresolved status'
    FROM lsm_work.lsm_observed_submission
    WHERE observed_quality_status <> 'valid'

    UNION ALL
    SELECT
        'readiness_quality_warning_rows', false, count(*),
        'visible readiness rows carrying a quality warning or unresolved status'
    FROM lsm_work.lsm_scope_readiness_projection
    WHERE readiness_quality_status <> 'valid'
)
INSERT INTO lsm_observed_readiness_check_result (
    check_name,
    blocking_flag,
    issue_count,
    check_detail
)
SELECT check_name, blocking_flag, issue_count, check_detail
FROM check_result;

\echo '1) Blocking invariants and visible quality counts'
SELECT
    check_name,
    CASE WHEN blocking_flag THEN 'blocking' ELSE 'information' END AS class,
    issue_count,
    check_detail
FROM lsm_observed_readiness_check_result
ORDER BY blocking_flag DESC, check_name;

\echo '2) Current observed source shape (evidence, not thresholds)'
SELECT
    operational_role,
    production_classification,
    entomology_phase,
    count(*) AS submissions,
    sum(active_event_count) AS active_events,
    sum(detail_event_count) AS detail_events,
    sum(canonical_value_count) AS canonical_values,
    min(source_date) AS first_source_date,
    max(source_date) AS latest_source_date,
    max(submission_created_date) AS latest_submission_created_date,
    max(finished_entry_time) AS latest_finished_entry_time
FROM lsm_work.lsm_observed_submission
GROUP BY operational_role, production_classification, entomology_phase
ORDER BY operational_role, production_classification, entomology_phase;

\echo '3) Current detail projection shape'
SELECT 'field_work' AS operational_role, count(*) AS detail_rows
FROM lsm_work.lsm_field_work_observed_detail
UNION ALL
SELECT 'supervision', count(*)
FROM lsm_work.lsm_supervision_observed_detail
UNION ALL
SELECT 'larvicide_movement', count(*)
FROM lsm_work.lsm_larvicide_movement_observed_detail
UNION ALL
SELECT entomology_form_role, count(*)
FROM lsm_work.lsm_entomology_observed_detail
GROUP BY entomology_form_role
ORDER BY operational_role;

\echo '4) Current readiness and zero-state shape'
SELECT
    operational_role,
    observation_status,
    readiness_quality_status,
    count(*) AS readiness_rows,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_org_unit_uid) AS targets,
    sum(active_submission_count) AS active_submissions,
    sum(production_submission_count) AS production_submissions,
    max(latest_production_source_date) AS latest_production_source_date,
    max(latest_production_submission_created_date)
        AS latest_production_submission_created_date,
    max(latest_production_finished_entry_time)
        AS latest_production_finished_entry_time
FROM lsm_work.lsm_scope_readiness_projection
GROUP BY operational_role, observation_status, readiness_quality_status
ORDER BY operational_role, observation_status, readiness_quality_status;

DO $check$
DECLARE
    blocking_issue_count bigint;
    blocking_summary text;
BEGIN
    SELECT
        COALESCE(sum(issue_count), 0),
        string_agg(
            check_name || '=' || issue_count::text,
            ', ' ORDER BY check_name
        ) FILTER (WHERE issue_count > 0)
    INTO blocking_issue_count, blocking_summary
    FROM lsm_observed_readiness_check_result
    WHERE blocking_flag;

    IF blocking_issue_count > 0 THEN
        RAISE EXCEPTION
            'LSM observed/readiness checks failed (% issues): %',
            blocking_issue_count,
            blocking_summary;
    END IF;
END
$check$;

ROLLBACK;
