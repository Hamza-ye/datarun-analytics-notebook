-- Profile the installed LSM serving surfaces for shared dimensional filtering
-- and current team-occupant identity composition.
--
-- This is a rollback-only evidence script. It does not change serving objects.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

BEGIN;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '2min';

\echo 'LSM14-00 target identity'
SELECT
    current_database() AS database_name,
    current_user AS database_user,
    clock_timestamp() AS checked_at;

\echo 'LSM14-01 serving rows and shared anchored dimensions'
SELECT *
FROM (
    SELECT
        'lsm_submission_status_workday'::text AS dataset_name,
        count(*)::bigint AS row_count,
        count(*) FILTER (WHERE workday_code IS NOT NULL)::bigint AS workday_rows,
        0::bigint AS geography_rows,
        count(*) FILTER (
            WHERE operational_supervisor_team_uid IS NOT NULL
        )::bigint AS supervisor_rows,
        0::bigint AS field_team_rows,
        count(*) FILTER (
            WHERE reporting_team_uid IS NOT NULL
        )::bigint AS reporting_team_rows,
        0::bigint AS submitting_team_rows,
        count(*) FILTER (WHERE template_uid IS NOT NULL)::bigint AS template_rows
    FROM lsm_work.lsm_submission_status_workday

    UNION ALL

    SELECT
        'lsm_field_progress_workday',
        count(*)::bigint,
        count(*) FILTER (WHERE workday_code IS NOT NULL)::bigint,
        count(*) FILTER (
            WHERE governorate_uid IS NOT NULL OR district_uid IS NOT NULL
        )::bigint,
        count(*) FILTER (
            WHERE operational_supervisor_team_uid IS NOT NULL
        )::bigint,
        count(*) FILTER (WHERE field_team_uid IS NOT NULL)::bigint,
        0::bigint,
        0::bigint,
        count(*) FILTER (WHERE template_uid IS NOT NULL)::bigint
    FROM lsm_work.lsm_field_progress_workday

    UNION ALL

    SELECT
        'lsm_supervision_progress_workday',
        count(*)::bigint,
        count(*) FILTER (WHERE workday_code IS NOT NULL)::bigint,
        0::bigint,
        count(*) FILTER (
            WHERE operational_supervisor_team_uid IS NOT NULL
        )::bigint,
        count(*) FILTER (WHERE field_team_uid IS NOT NULL)::bigint,
        0::bigint,
        0::bigint,
        count(*) FILTER (WHERE template_uid IS NOT NULL)::bigint
    FROM lsm_work.lsm_supervision_progress_workday

    UNION ALL

    SELECT
        'lsm_larvicide_reported_workday',
        count(*)::bigint,
        count(*) FILTER (WHERE workday_code IS NOT NULL)::bigint,
        0::bigint,
        count(*) FILTER (
            WHERE operational_supervisor_team_uid IS NOT NULL
        )::bigint,
        count(*) FILTER (WHERE field_team_uid IS NOT NULL)::bigint,
        0::bigint,
        0::bigint,
        count(*) FILTER (WHERE template_uid IS NOT NULL)::bigint
    FROM lsm_work.lsm_larvicide_reported_workday

    UNION ALL

    SELECT
        'lsm_entomology_observation_summary',
        count(*)::bigint,
        0::bigint,
        count(*) FILTER (
            WHERE governorate_uid IS NOT NULL OR district_uid IS NOT NULL
        )::bigint,
        count(*) FILTER (
            WHERE operational_supervisor_team_uid IS NOT NULL
        )::bigint,
        0::bigint,
        0::bigint,
        count(*) FILTER (WHERE submitting_team_uid IS NOT NULL)::bigint,
        count(*) FILTER (WHERE template_uid IS NOT NULL)::bigint
    FROM lsm_work.lsm_entomology_observation_summary

    UNION ALL

    SELECT
        'lsm_data_quality_issue',
        count(*)::bigint,
        count(*) FILTER (WHERE workday_code IS NOT NULL)::bigint,
        0::bigint,
        count(*) FILTER (WHERE supervisor_team_uid IS NOT NULL)::bigint,
        count(*) FILTER (WHERE selected_team_uid IS NOT NULL)::bigint,
        0::bigint,
        count(*) FILTER (WHERE submitting_team_uid IS NOT NULL)::bigint,
        count(*) FILTER (WHERE template_uid IS NOT NULL)::bigint
    FROM lsm_work.lsm_data_quality_issue
) surface
ORDER BY dataset_name;

\echo 'LSM14-02 expected selector and label columns on installed serving surfaces'
WITH expected(dataset_name, semantic_axis, selector_column, label_column) AS (
    VALUES
        ('lsm_submission_status_workday', 'workday', 'workday_option_uid', 'workday_name'),
        ('lsm_submission_status_workday', 'operational_supervisor', 'operational_supervisor_team_uid', 'operational_supervisor_team_name'),
        ('lsm_submission_status_workday', 'reporting_team', 'reporting_team_uid', 'reporting_team_name'),
        ('lsm_submission_status_workday', 'template', 'template_uid', 'template_code'),
        ('lsm_field_progress_workday', 'workday', 'workday_option_uid', 'workday_name'),
        ('lsm_field_progress_workday', 'governorate', 'governorate_uid', 'governorate_name'),
        ('lsm_field_progress_workday', 'district', 'district_uid', 'district_name'),
        ('lsm_field_progress_workday', 'operational_supervisor', 'operational_supervisor_team_uid', 'operational_supervisor_team_name'),
        ('lsm_field_progress_workday', 'field_team', 'field_team_uid', 'field_team_name'),
        ('lsm_field_progress_workday', 'template', 'template_uid', NULL),
        ('lsm_supervision_progress_workday', 'workday', 'workday_option_uid', 'workday_name'),
        ('lsm_supervision_progress_workday', 'operational_supervisor', 'operational_supervisor_team_uid', 'operational_supervisor_team_name'),
        ('lsm_supervision_progress_workday', 'field_team', 'field_team_uid', 'field_team_name'),
        ('lsm_supervision_progress_workday', 'template', 'template_uid', NULL),
        ('lsm_larvicide_reported_workday', 'workday', 'workday_option_uid', 'workday_name'),
        ('lsm_larvicide_reported_workday', 'operational_supervisor', 'operational_supervisor_team_uid', 'operational_supervisor_team_name'),
        ('lsm_larvicide_reported_workday', 'field_team', 'field_team_uid', 'field_team_name'),
        ('lsm_larvicide_reported_workday', 'template', 'template_uid', NULL),
        ('lsm_entomology_observation_summary', 'governorate', 'governorate_uid', 'governorate_name'),
        ('lsm_entomology_observation_summary', 'district', 'district_uid', 'district_name'),
        ('lsm_entomology_observation_summary', 'operational_supervisor', 'operational_supervisor_team_uid', 'operational_supervisor_team_name'),
        ('lsm_entomology_observation_summary', 'submitting_team', 'submitting_team_uid', 'submitting_team_name'),
        ('lsm_entomology_observation_summary', 'template', 'template_uid', 'template_code'),
        ('lsm_data_quality_issue', 'workday', 'workday_code', NULL),
        ('lsm_data_quality_issue', 'operational_supervisor', 'supervisor_team_uid', NULL),
        ('lsm_data_quality_issue', 'selected_team', 'selected_team_uid', NULL),
        ('lsm_data_quality_issue', 'submitting_team', 'submitting_team_uid', NULL),
        ('lsm_data_quality_issue', 'template', 'template_uid', NULL)
), installed AS (
    SELECT
        relation.relname AS dataset_name,
        attribute.attname AS column_name
    FROM pg_catalog.pg_class relation
    JOIN pg_catalog.pg_namespace namespace
        ON namespace.oid = relation.relnamespace
    JOIN pg_catalog.pg_attribute attribute
        ON attribute.attrelid = relation.oid
       AND attribute.attnum > 0
       AND NOT attribute.attisdropped
    WHERE namespace.nspname = 'lsm_work'
)
SELECT
    expected.dataset_name,
    expected.semantic_axis,
    expected.selector_column,
    expected.label_column,
    selector.column_name IS NOT NULL AS selector_present,
    expected.label_column IS NULL
        OR label.column_name IS NOT NULL AS label_present
FROM expected
LEFT JOIN installed selector
    ON selector.dataset_name = expected.dataset_name
   AND selector.column_name = expected.selector_column
LEFT JOIN installed label
    ON label.dataset_name = expected.dataset_name
   AND label.column_name = expected.label_column
ORDER BY expected.semantic_axis, expected.dataset_name;

\echo 'LSM14-03 workday key/date consistency across compatible datasets'
CREATE TEMP TABLE lsm14_workday_axis ON COMMIT DROP AS
SELECT
    'lsm_submission_status_workday'::text AS dataset_name,
    workday_option_uid,
    workday_code,
    workday_name,
    workday_sort_order,
    workday_date
FROM lsm_work.lsm_submission_status_workday
UNION ALL
SELECT
    'lsm_field_progress_workday',
    workday_option_uid,
    workday_code,
    workday_name,
    workday_sort_order,
    workday_date
FROM lsm_work.lsm_field_progress_workday
UNION ALL
SELECT
    'lsm_supervision_progress_workday',
    workday_option_uid,
    workday_code,
    workday_name,
    workday_sort_order,
    workday_date
FROM lsm_work.lsm_supervision_progress_workday
UNION ALL
SELECT
    'lsm_larvicide_reported_workday',
    workday_option_uid,
    workday_code,
    workday_name,
    workday_sort_order,
    workday_date
FROM lsm_work.lsm_larvicide_reported_workday;

WITH option_mapping AS (
    SELECT
        workday_option_uid,
        count(DISTINCT workday_date) AS option_date_count,
        count(DISTINCT workday_code) AS option_code_count,
        count(DISTINCT workday_sort_order) AS option_order_count
    FROM lsm14_workday_axis
    GROUP BY workday_option_uid
)
SELECT
    count(*) AS workday_options,
    count(*) FILTER (
        WHERE option_date_count > 1
           OR option_code_count > 1
           OR option_order_count > 1
    ) AS conflicting_option_mappings,
    (
        SELECT count(*)
        FROM lsm14_workday_axis axis
        CROSS JOIN public.activity activity
        WHERE activity.uid = 'GipTtuKF85W'
          AND axis.workday_sort_order IS NOT NULL
          AND axis.workday_date IS DISTINCT FROM
              (
                  activity.start_date::date
                  + axis.workday_sort_order::integer - 1
              )
    ) AS activity_date_derivation_mismatches
FROM option_mapping;

\echo 'LSM14-04 geography hierarchy consistency'
CREATE TEMP TABLE lsm14_geography_axis ON COMMIT DROP AS
SELECT DISTINCT
    governorate_uid,
    governorate_code,
    governorate_name,
    district_uid,
    district_code,
    district_name
FROM lsm_work.lsm_field_progress_workday
WHERE governorate_uid IS NOT NULL OR district_uid IS NOT NULL
UNION
SELECT DISTINCT
    governorate_uid,
    governorate_code,
    governorate_name,
    district_uid,
    district_code,
    district_name
FROM lsm_work.lsm_entomology_observation_summary
WHERE governorate_uid IS NOT NULL OR district_uid IS NOT NULL;

SELECT
    count(*) AS geography_pairs,
    count(*) FILTER (
        WHERE district_uid IS NOT NULL AND governorate_uid IS NULL
    ) AS district_without_governorate,
    count(*) FILTER (
        WHERE district_uid IS NULL AND governorate_uid IS NOT NULL
    ) AS governorate_without_district,
    count(*) FILTER (WHERE governorate_name IS NULL) AS missing_governorate_label,
    count(*) FILTER (
        WHERE district_uid IS NOT NULL AND district_name IS NULL
    ) AS missing_district_label
FROM lsm14_geography_axis;

SELECT count(*) AS districts_with_multiple_governorates
FROM (
    SELECT district_uid
    FROM lsm14_geography_axis
    WHERE district_uid IS NOT NULL
    GROUP BY district_uid
    HAVING count(DISTINCT governorate_uid) > 1
) conflict;

\echo 'LSM14-05 responsibility hierarchy consistency'
CREATE TEMP TABLE lsm14_responsibility_axis ON COMMIT DROP AS
SELECT DISTINCT
    operational_supervisor_team_uid AS supervisor_team_uid,
    operational_supervisor_team_name AS supervisor_team_name,
    field_team_uid,
    field_team_name
FROM lsm_work.lsm_field_progress_workday
WHERE field_team_uid IS NOT NULL
UNION
SELECT DISTINCT
    operational_supervisor_team_uid,
    operational_supervisor_team_name,
    field_team_uid,
    field_team_name
FROM lsm_work.lsm_supervision_progress_workday
WHERE field_team_uid IS NOT NULL
UNION
SELECT DISTINCT
    operational_supervisor_team_uid,
    operational_supervisor_team_name,
    field_team_uid,
    field_team_name
FROM lsm_work.lsm_larvicide_reported_workday
WHERE field_team_uid IS NOT NULL;

SELECT
    count(DISTINCT field_team_uid) AS field_teams,
    count(*) FILTER (WHERE supervisor_team_uid IS NULL) AS pairs_without_supervisor,
    count(*) FILTER (WHERE field_team_name IS NULL) AS pairs_without_team_label,
    count(*) FILTER (WHERE supervisor_team_name IS NULL) AS pairs_without_supervisor_label
FROM lsm14_responsibility_axis;

SELECT count(*) AS field_teams_with_multiple_operational_supervisors
FROM (
    SELECT field_team_uid
    FROM lsm14_responsibility_axis
    GROUP BY field_team_uid
    HAVING count(DISTINCT supervisor_team_uid) > 1
) conflict;

\echo 'LSM14-06 larvicide selected-team applicability is movement-specific'
SELECT
    movement_code,
    movement_name,
    count(*) AS serving_rows,
    count(*) FILTER (WHERE field_team_uid IS NULL) AS null_field_team_rows,
    count(*) FILTER (WHERE field_team_uid IS NOT NULL) AS selected_field_team_rows
FROM lsm_work.lsm_larvicide_reported_workday
GROUP BY movement_code, movement_name
ORDER BY movement_code;

\echo 'LSM14-07 current occupant composition for every serving team axis'
CREATE TEMP TABLE lsm14_team_scope ON COMMIT DROP AS
SELECT DISTINCT semantic_role, team_uid
FROM (
    SELECT
        'operational_supervisor'::text AS semantic_role,
        operational_supervisor_team_uid AS team_uid
    FROM lsm_work.lsm_submission_status_workday
    UNION ALL
    SELECT 'reporting_team', reporting_team_uid
    FROM lsm_work.lsm_submission_status_workday
    UNION ALL
    SELECT 'operational_supervisor', operational_supervisor_team_uid
    FROM lsm_work.lsm_field_progress_workday
    UNION ALL
    SELECT 'field_team', field_team_uid
    FROM lsm_work.lsm_field_progress_workday
    UNION ALL
    SELECT 'operational_supervisor', operational_supervisor_team_uid
    FROM lsm_work.lsm_supervision_progress_workday
    UNION ALL
    SELECT 'field_team', field_team_uid
    FROM lsm_work.lsm_supervision_progress_workday
    UNION ALL
    SELECT 'operational_supervisor', operational_supervisor_team_uid
    FROM lsm_work.lsm_larvicide_reported_workday
    UNION ALL
    SELECT 'field_team', field_team_uid
    FROM lsm_work.lsm_larvicide_reported_workday
    UNION ALL
    SELECT 'operational_supervisor', operational_supervisor_team_uid
    FROM lsm_work.lsm_entomology_observation_summary
    UNION ALL
    SELECT 'submitting_team', submitting_team_uid
    FROM lsm_work.lsm_entomology_observation_summary
    UNION ALL
    SELECT 'operational_supervisor', supervisor_team_uid
    FROM lsm_work.lsm_data_quality_issue
    UNION ALL
    SELECT 'selected_team', selected_team_uid
    FROM lsm_work.lsm_data_quality_issue
    UNION ALL
    SELECT 'submitting_team', submitting_team_uid
    FROM lsm_work.lsm_data_quality_issue
) scope
WHERE team_uid IS NOT NULL;

CREATE TEMP TABLE lsm14_team_occupant_rollup ON COMMIT DROP AS
SELECT
    scope.semantic_role,
    scope.team_uid,
    count(occupancy.app_user_uid) AS occupant_count,
    count(occupancy.app_user_uid) FILTER (
        WHERE NULLIF(btrim(occupancy.app_user_first_name), '') IS NULL
    ) AS occupants_without_first_name,
    count(occupancy.app_user_uid) FILTER (
        WHERE NULLIF(btrim(occupancy.app_user_login), '') IS NULL
    ) AS occupants_without_login,
    count(DISTINCT NULLIF(btrim(occupancy.app_user_first_name), ''))
        AS distinct_first_name_count,
    string_agg(
        occupancy.app_user_first_name,
        ' / '
        ORDER BY occupancy.app_user_uid
    ) AS occupant_first_names,
    string_agg(
        occupancy.app_user_login,
        ' / '
        ORDER BY occupancy.app_user_uid
    ) AS occupant_logins,
    string_agg(
        occupancy.app_user_uid,
        ' / '
        ORDER BY occupancy.app_user_uid
    ) AS occupant_user_uids
FROM lsm14_team_scope scope
LEFT JOIN ref_core.team_user_occupancy occupancy
    ON occupancy.team_uid = scope.team_uid
GROUP BY scope.semantic_role, scope.team_uid;

SELECT
    semantic_role,
    count(*) AS serving_teams,
    count(*) FILTER (WHERE occupant_count = 0) AS teams_without_occupant,
    count(*) FILTER (WHERE occupant_count = 1) AS teams_with_one_occupant,
    count(*) FILTER (WHERE occupant_count > 1) AS teams_with_multiple_occupants,
    max(occupant_count) AS maximum_occupants,
    sum(occupants_without_first_name) AS occupants_without_first_name,
    sum(occupants_without_login) AS occupants_without_login,
    count(*) FILTER (
        WHERE occupant_count > distinct_first_name_count
    ) AS teams_with_repeated_occupant_first_names,
    sum(GREATEST(occupant_count - 1, 0)) AS rows_raw_occupancy_join_would_add
FROM lsm14_team_occupant_rollup
GROUP BY semantic_role
ORDER BY semantic_role;

\echo 'LSM14-08 first-name display collisions within each semantic team axis'
SELECT
    semantic_role,
    count(*) AS colliding_first_name_display_groups,
    sum(team_count) AS teams_in_colliding_groups
FROM (
    SELECT
        semantic_role,
        occupant_first_names,
        count(*) AS team_count
    FROM lsm14_team_occupant_rollup
    WHERE occupant_first_names IS NOT NULL
    GROUP BY semantic_role, occupant_first_names
    HAVING count(*) > 1
) collision
GROUP BY semantic_role
ORDER BY semantic_role;

\echo 'LSM14-09 findings for database composition decisions'
WITH finding AS (
    SELECT
        'district_to_governorate_conflict'::text AS finding_code,
        count(*)::bigint AS finding_count,
        'A district selector maps to more than one governorate selector.'::text
            AS interpretation
    FROM (
        SELECT district_uid
        FROM lsm14_geography_axis
        WHERE district_uid IS NOT NULL
        GROUP BY district_uid
        HAVING count(DISTINCT governorate_uid) > 1
    ) issue

    UNION ALL

    SELECT
        'field_team_to_supervisor_conflict',
        count(*)::bigint,
        'A field-team selector maps to more than one operational supervisor in the serving surfaces.'
    FROM (
        SELECT field_team_uid
        FROM lsm14_responsibility_axis
        GROUP BY field_team_uid
        HAVING count(DISTINCT supervisor_team_uid) > 1
    ) issue

    UNION ALL

    SELECT
        'serving_team_without_current_occupant',
        count(*)::bigint,
        'A serving team has no current occupant; retain the team identity and an explicit unavailable-person label.'
    FROM lsm14_team_occupant_rollup
    WHERE occupant_count = 0

    UNION ALL

    SELECT
        'occupant_without_required_first_name_or_login',
        COALESCE(sum(
            occupants_without_first_name + occupants_without_login
        ), 0)::bigint,
        'A current occupant lacks a first name or login required by the management-facing composition.'
    FROM lsm14_team_occupant_rollup

    UNION ALL

    SELECT
        'multi_occupant_team',
        count(*)::bigint,
        'One-row-per-team composition must use an ordered occupant rollup; a raw occupancy join would duplicate metric rows.'
    FROM lsm14_team_occupant_rollup
    WHERE occupant_count > 1

    UNION ALL

    SELECT
        'first_name_display_collision',
        count(*)::bigint,
        'A first-name display is shared by multiple teams in one semantic role; filter labels need a stable team disambiguator.'
    FROM (
        SELECT semantic_role, occupant_first_names
        FROM lsm14_team_occupant_rollup
        WHERE occupant_first_names IS NOT NULL
        GROUP BY semantic_role, occupant_first_names
        HAVING count(*) > 1
    ) issue

    UNION ALL

    SELECT
        'larvicide_snapshot_without_field_team',
        count(*)::bigint,
        'Supervisor-level opening/closing rows intentionally have no field-team selector and must not be coalesced or duplicated.'
    FROM lsm_work.lsm_larvicide_reported_workday
    WHERE field_team_uid IS NULL
)
SELECT finding_code, finding_count, interpretation
FROM finding
ORDER BY finding_code;

ROLLBACK;
