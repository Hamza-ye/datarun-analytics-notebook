-- Check the July 2026 LSM authority projections after running
-- 05_build_lsm_authority_projections.sql.

\pset null 'NULL'

BEGIN;

CREATE TEMPORARY TABLE lsm_authority_check_result (
    check_name text PRIMARY KEY,
    blocking_flag boolean NOT NULL,
    issue_count bigint NOT NULL,
    check_detail text NOT NULL
) ON COMMIT DROP;

-- Materialize each layered input once. This preserves the same assertions while
-- avoiding repeated expansion of the observed/readiness views on the remote
-- deployment database.
CREATE TEMPORARY TABLE authority_check_observed_submission ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_observed_submission;

CREATE TEMPORARY TABLE authority_check_readiness ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_scope_readiness_projection;

CREATE TEMPORARY TABLE authority_check_field_detail ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_field_work_observed_detail;

CREATE TEMPORARY TABLE authority_check_supervision_detail ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_supervision_observed_detail;

CREATE TEMPORARY TABLE authority_check_larvicide_detail ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_larvicide_movement_observed_detail;

CREATE TEMPORARY TABLE authority_check_entomology_detail ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_entomology_observed_detail;

CREATE TEMPORARY TABLE authority_check_field ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_field_authority_projection;

CREATE TEMPORARY TABLE authority_check_supervision ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_supervision_authority_projection;

CREATE TEMPORARY TABLE authority_check_larvicide ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_larvicide_authority_projection;

CREATE TEMPORARY TABLE authority_check_entomology ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_entomology_authority_projection;

WITH expected_object(object_name) AS (
    VALUES
        ('lsm_field_authority_projection'),
        ('lsm_supervision_authority_projection'),
        ('lsm_larvicide_authority_projection'),
        ('lsm_entomology_authority_projection')
),
source_row(surface_name, source_key) AS (
    SELECT 'field', field_detail_key
    FROM authority_check_field_detail
    UNION ALL
    SELECT 'supervision', supervision_detail_key
    FROM authority_check_supervision_detail
    UNION ALL
    SELECT 'larvicide', larvicide_movement_detail_key
    FROM authority_check_larvicide_detail
    UNION ALL
    SELECT 'entomology', entomology_detail_key
    FROM authority_check_entomology_detail
),
authority_row(surface_name, source_key, authority_key) AS (
    SELECT 'field', field_detail_key, field_authority_key
    FROM authority_check_field
    UNION ALL
    SELECT
        'supervision', supervision_detail_key, supervision_authority_key
    FROM authority_check_supervision
    UNION ALL
    SELECT 'larvicide', larvicide_movement_detail_key,
           larvicide_authority_key
    FROM authority_check_larvicide
    UNION ALL
    SELECT 'entomology', entomology_detail_key, entomology_authority_key
    FROM authority_check_entomology
),
current_management AS (
    SELECT
        manager.uid AS supervisor_team_uid,
        managed.uid AS selected_team_uid,
        count(*) AS current_relationship_count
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
    GROUP BY manager.uid, managed.uid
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
          SELECT object_name FROM expected_object
      )
      AND source_class.oid <> view_class.oid
),
allowed_dependency(source_schema, source_object) AS (
    VALUES
        ('public', 'activity'),
        ('public', 'team'),
        ('public', 'team_managed_teams'),
        ('lsm_work', 'lsm_observed_submission'),
        ('lsm_work', 'lsm_scope_readiness_projection'),
        ('lsm_work', 'lsm_field_work_observed_detail'),
        ('lsm_work', 'lsm_supervision_observed_detail'),
        ('lsm_work', 'lsm_larvicide_movement_observed_detail'),
        ('lsm_work', 'lsm_entomology_observed_detail')
),
check_result AS (
    SELECT
        'missing_expected_objects'::text AS check_name,
        true AS blocking_flag,
        count(*) AS issue_count,
        'all four declared authority views exist'::text AS check_detail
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
        'detail_row_conservation', true, count(*),
        'every observed detail appears once in its authority projection'
    FROM (
        SELECT
            COALESCE(source.surface_name, authority.surface_name),
            COALESCE(source.source_key, authority.source_key)
        FROM source_row source
        FULL JOIN authority_row authority
            ON authority.surface_name = source.surface_name
           AND authority.source_key = source.source_key
        WHERE source.source_key IS NULL OR authority.source_key IS NULL
    ) issue

    UNION ALL
    SELECT
        'duplicate_authority_grain', true, count(*),
        'source detail and declared authority keys are unique per surface'
    FROM (
        SELECT surface_name, source_key
        FROM authority_row
        GROUP BY surface_name, source_key
        HAVING count(*) > 1
        UNION ALL
        SELECT surface_name, authority_key
        FROM authority_row
        GROUP BY surface_name, authority_key
        HAVING count(*) > 1
    ) issue

    UNION ALL
    SELECT
        'field_context_projection_mismatch', true, count(*),
        'field recorded/current/supervisor/scope context matches lower layers'
    FROM authority_check_field authority
    JOIN authority_check_field_detail detail
        ON detail.field_detail_key = authority.field_detail_key
    JOIN authority_check_observed_submission submission
        ON submission.submission_uid = detail.submission_uid
    LEFT JOIN authority_check_readiness readiness
        ON readiness.assignment_uid = detail.recorded_assignment_uid
       AND readiness.template_uid = detail.template_uid
    WHERE authority.recorded_assignment_uid IS DISTINCT FROM
          detail.recorded_assignment_uid
       OR authority.submitting_field_team_uid IS DISTINCT FROM
          detail.recorded_team_uid
       OR authority.recorded_target_org_unit_uid IS DISTINCT FROM
          detail.recorded_target_org_unit_uid
       OR authority.current_assignment_relationship_key IS DISTINCT FROM
          submission.current_assignment_relationship_key
       OR authority.operational_supervisor_team_uid IS DISTINCT FROM
          detail.operational_supervisor_team_uid
       OR authority.go_live_target_list_key IS DISTINCT FROM
          readiness.go_live_target_list_key
       OR authority.live_target_list_key IS DISTINCT FROM
          readiness.live_target_list_key
       OR authority.scope_change_status IS DISTINCT FROM
          readiness.scope_change_status

    UNION ALL
    SELECT
        'field_manager_status_mismatch', true, count(*),
        'field current-manager status is derived without changing detail grain'
    FROM authority_check_field
    WHERE current_manager_relationship_status IS DISTINCT FROM CASE
        WHEN COALESCE(current_manager_count, 0) = 0
            THEN 'current_supervisor_missing'
        WHEN current_manager_count > 1 THEN 'multiple_current_supervisors'
        ELSE 'one_current_supervisor'
    END

    UNION ALL
    SELECT
        'field_authority_quality_status_mismatch', true, count(*),
        'field authority quality composes source/current/scope warnings'
    FROM authority_check_field
    WHERE authority_quality_status IS DISTINCT FROM CASE
        WHEN submission_quality_status = 'unresolved' THEN 'unresolved'
        WHEN submission_quality_status <> 'valid'
          OR current_assignment_relationship_key IS NULL
          OR COALESCE(current_manager_count, 0) <> 1
          OR live_target_list_key IS NULL
            THEN 'valid_with_warning'
        ELSE 'valid'
    END

    UNION ALL
    SELECT
        'supervision_management_projection_mismatch', true, count(*),
        'supervision submitting/selected teams retain current reachability'
    FROM authority_check_supervision authority
    LEFT JOIN current_management management
        ON management.supervisor_team_uid =
           authority.operational_supervisor_team_uid
       AND management.selected_team_uid = authority.selected_team_uid
    WHERE authority.selected_team_current_manager_relationship_count
          IS DISTINCT FROM
          COALESCE(management.current_relationship_count, 0)
       OR authority.selected_team_management_status IS DISTINCT FROM CASE
           WHEN authority.selected_team_uid IS NULL
               THEN 'selected_team_missing'
           WHEN authority.selected_team_resolution_status <>
                'resolved_or_raw_reference' THEN 'selected_team_unresolved'
           WHEN COALESCE(management.current_relationship_count, 0) = 0
               THEN 'selected_team_outside_current_supervisor_reach'
           WHEN management.current_relationship_count > 1
               THEN 'duplicate_current_management_relationship'
           ELSE 'selected_team_currently_managed'
       END

    UNION ALL
    SELECT
        'larvicide_management_projection_mismatch', true, count(*),
        'movement submitting/selected teams retain current reachability'
    FROM authority_check_larvicide authority
    LEFT JOIN current_management management
        ON management.supervisor_team_uid =
           authority.operational_supervisor_team_uid
       AND management.selected_team_uid = authority.selected_team_uid
    WHERE authority.selected_team_current_manager_relationship_count
          IS DISTINCT FROM
          COALESCE(management.current_relationship_count, 0)
       OR authority.selected_team_management_status IS DISTINCT FROM CASE
           WHEN lower(authority.movement_code) IN ('opening', 'closing')
               THEN 'selected_team_not_applicable_for_movement'
           WHEN authority.selected_team_uid IS NULL
               THEN 'selected_team_missing'
           WHEN authority.selected_team_resolution_status <>
                'resolved_or_raw_reference' THEN 'selected_team_unresolved'
           WHEN COALESCE(management.current_relationship_count, 0) = 0
               THEN 'selected_team_outside_current_supervisor_reach'
           WHEN management.current_relationship_count > 1
               THEN 'duplicate_current_management_relationship'
           ELSE 'selected_team_currently_managed'
       END

    UNION ALL
    SELECT
        'supervision_derived_ratio_mismatch', true, count(*),
        'derived ratio uses covered/(covered+remaining), independently'
    FROM authority_check_supervision
    WHERE derived_covered_ratio IS DISTINCT FROM CASE
        WHEN cumulative_covered_villages IS NULL
          OR cumulative_remaining_villages IS NULL
          OR cumulative_covered_villages + cumulative_remaining_villages = 0
            THEN NULL
        ELSE cumulative_covered_villages
             / (
                 cumulative_covered_villages
                 + cumulative_remaining_villages
             ) * 100
    END

    UNION ALL
    SELECT
        'supervision_authority_quality_status_mismatch', true, count(*),
        'supervision quality composes source, selected-team, and reachability'
    FROM authority_check_supervision
    WHERE authority_quality_status IS DISTINCT FROM CASE
        WHEN submission_quality_status = 'unresolved'
          OR selected_team_uid IS NULL
          OR selected_team_resolution_status <>
             'resolved_or_raw_reference' THEN 'unresolved'
        WHEN submission_quality_status <> 'valid'
          OR current_assignment_relationship_key IS NULL
          OR COALESCE(
              selected_team_current_manager_relationship_count,
              0
          ) <> 1 THEN 'valid_with_warning'
        ELSE 'valid'
    END

    UNION ALL
    SELECT
        'larvicide_product_unit_normalization_mismatch', true, count(*),
        'product-specific base unit and multiplier follow accepted mapping'
    FROM authority_check_larvicide
    WHERE base_unit_code IS DISTINCT FROM CASE
        WHEN lower(larvicide_code) = 'limitor'
         AND lower(submitted_unit_code) IN ('gram', 'kg') THEN 'gram'
        WHEN lower(larvicide_code) = 'temphos'
         AND lower(submitted_unit_code) IN ('ml', 'litre') THEN 'ml'
    END
       OR unit_multiplier IS DISTINCT FROM CASE
           WHEN lower(larvicide_code) = 'limitor'
            AND lower(submitted_unit_code) = 'gram' THEN 1::numeric
           WHEN lower(larvicide_code) = 'limitor'
            AND lower(submitted_unit_code) = 'kg' THEN 1000::numeric
           WHEN lower(larvicide_code) = 'temphos'
            AND lower(submitted_unit_code) = 'ml' THEN 1::numeric
           WHEN lower(larvicide_code) = 'temphos'
            AND lower(submitted_unit_code) = 'litre' THEN 1000::numeric
       END

    UNION ALL
    SELECT
        'larvicide_product_unit_status_mismatch', true, count(*),
        'missing, mapped, and unexpected product/unit pairs remain explicit'
    FROM authority_check_larvicide
    WHERE product_unit_status IS DISTINCT FROM CASE
        WHEN larvicide_code IS NULL OR submitted_unit_code IS NULL
            THEN 'missing_product_or_unit'
        WHEN (
            lower(larvicide_code), lower(submitted_unit_code)
        ) IN (
            ('limitor', 'gram'), ('limitor', 'kg'),
            ('temphos', 'ml'), ('temphos', 'litre')
        ) THEN 'mapped_product_unit'
        ELSE 'unmapped_product_unit'
    END

    UNION ALL
    SELECT
        'larvicide_normalized_quantity_mismatch', true, count(*),
        'native applicable quantities remain visible beside normalization'
    FROM authority_check_larvicide
    WHERE native_single_field_quantity IS DISTINCT FROM CASE
              WHEN lower(movement_code) = 'opening' THEN opening_quantity
              WHEN lower(movement_code) = 'returned' THEN returned_quantity
              WHEN lower(movement_code) = 'closing' THEN closing_quantity
          END
       OR normalized_single_field_quantity IS DISTINCT FROM
          native_single_field_quantity * unit_multiplier
       OR normalized_delivered_quantity IS DISTINCT FROM
          native_delivered_quantity * unit_multiplier
       OR normalized_consumed_quantity IS DISTINCT FROM
          native_consumed_quantity * unit_multiplier
       OR normalized_remaining_quantity IS DISTINCT FROM
          native_remaining_quantity * unit_multiplier

    UNION ALL
    SELECT
        'larvicide_authority_quality_status_mismatch', true, count(*),
        'larvicide quality composes source, team, reachability, and mapping'
    FROM authority_check_larvicide
    WHERE authority_quality_status IS DISTINCT FROM CASE
        WHEN submission_quality_status = 'unresolved'
          OR (
              lower(movement_code) IN ('journal', 'returned')
              AND (
                  selected_team_uid IS NULL
                  OR selected_team_resolution_status <>
                     'resolved_or_raw_reference'
              )
          ) THEN 'unresolved'
        WHEN submission_quality_status <> 'valid'
          OR current_assignment_relationship_key IS NULL
          OR (
              lower(movement_code) IN ('journal', 'returned')
              AND COALESCE(
                  selected_team_current_manager_relationship_count,
                  0
              ) <> 1
          )
          OR product_unit_status <> 'mapped_product_unit'
          OR movement_code IS NULL THEN 'valid_with_warning'
        ELSE 'valid'
    END

    UNION ALL
    SELECT
        'entomology_authority_quality_status_mismatch', true, count(*),
        'entomology quality composes source/current-field/current assignment'
    FROM authority_check_entomology
    WHERE authority_quality_status IS DISTINCT FROM CASE
        WHEN submission_quality_status = 'unresolved' THEN 'unresolved'
        WHEN submission_quality_status <> 'valid'
          OR current_assignment_relationship_key IS NULL
          OR NOT COALESCE(all_values_in_current_model_flag, false)
            THEN 'valid_with_warning'
        ELSE 'valid'
    END

    UNION ALL
    SELECT
        'out_of_boundary_authority_rows', true, count(*),
        'all authority rows stay inside the accepted July 2026 activity'
    FROM (
        SELECT activity_uid FROM authority_check_field
        UNION ALL
        SELECT activity_uid FROM authority_check_supervision
        UNION ALL
        SELECT activity_uid FROM authority_check_larvicide
        UNION ALL
        SELECT activity_uid FROM authority_check_entomology
    ) authority
    WHERE activity_uid <> 'GipTtuKF85W'

    UNION ALL
    SELECT
        'forbidden_technical_time_columns', true, count(*),
        'authority outputs omit Airbyte/event/tall transformation times'
    FROM information_schema.columns
    WHERE table_schema = 'lsm_work'
      AND table_name IN (SELECT object_name FROM expected_object)
      AND (
          lower(column_name) LIKE '%airbyte%'
          OR lower(column_name) IN (
              'event_created_at', 'event_updated_at',
              'event_submission_creation_time',
              'tall_created_at', 'tall_updated_at',
              'tall_submission_creation_time'
          )
      )

    UNION ALL
    SELECT
        'unapproved_view_dependency', true, count(*),
        'authority dependencies are limited to accepted lower/current inputs'
    FROM view_dependency dependency
    LEFT JOIN allowed_dependency allowed
        ON allowed.source_schema = dependency.source_schema
       AND allowed.source_object = dependency.source_object
    WHERE allowed.source_object IS NULL

    UNION ALL
    SELECT
        'authority_warning_rows', false, count(*),
        'authority rows retaining visible warning or unresolved context'
    FROM (
        SELECT authority_quality_status
        FROM authority_check_field
        UNION ALL
        SELECT authority_quality_status
        FROM authority_check_supervision
        UNION ALL
        SELECT authority_quality_status
        FROM authority_check_larvicide
        UNION ALL
        SELECT authority_quality_status
        FROM authority_check_entomology
    ) authority
    WHERE authority_quality_status <> 'valid'
)
INSERT INTO lsm_authority_check_result (
    check_name,
    blocking_flag,
    issue_count,
    check_detail
)
SELECT check_name, blocking_flag, issue_count, check_detail
FROM check_result;

\echo '1) Authority blocking invariants and visible warnings'
SELECT
    check_name,
    CASE WHEN blocking_flag THEN 'blocking' ELSE 'information' END AS class,
    issue_count,
    check_detail
FROM lsm_authority_check_result
ORDER BY blocking_flag DESC, check_name;

\echo '2) Current authority shape (evidence, not thresholds)'
SELECT
    surface_name,
    count(*) AS authority_rows,
    count(*) FILTER (WHERE authority_quality_status = 'valid') AS valid_rows,
    count(*) FILTER (
        WHERE authority_quality_status = 'valid_with_warning'
    ) AS warning_rows,
    count(*) FILTER (
        WHERE authority_quality_status = 'unresolved'
    ) AS unresolved_rows
FROM (
    SELECT 'field' AS surface_name, authority_quality_status
    FROM authority_check_field
    UNION ALL
    SELECT 'supervision', authority_quality_status
    FROM authority_check_supervision
    UNION ALL
    SELECT 'larvicide', authority_quality_status
    FROM authority_check_larvicide
    UNION ALL
    SELECT 'entomology', authority_quality_status
    FROM authority_check_entomology
) authority
GROUP BY surface_name
ORDER BY surface_name;

\echo '3) Current selected-team reachability shape'
SELECT
    'supervision' AS surface_name,
    selected_team_management_status,
    count(*) AS rows
FROM authority_check_supervision
GROUP BY selected_team_management_status
UNION ALL
SELECT
    'larvicide', selected_team_management_status, count(*)
FROM authority_check_larvicide
GROUP BY selected_team_management_status
ORDER BY surface_name, selected_team_management_status;

\echo '4) Current product/unit normalization shape'
SELECT
    larvicide_code,
    submitted_unit_code,
    base_unit_code,
    unit_multiplier,
    product_unit_status,
    count(*) AS rows
FROM authority_check_larvicide
GROUP BY
    larvicide_code,
    submitted_unit_code,
    base_unit_code,
    unit_multiplier,
    product_unit_status
ORDER BY larvicide_code, submitted_unit_code;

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
    FROM lsm_authority_check_result
    WHERE blocking_flag;

    IF blocking_issue_count > 0 THEN
        RAISE EXCEPTION
            'LSM authority checks failed (% issues): %',
            blocking_issue_count,
            blocking_summary;
    END IF;
END
$check$;

ROLLBACK;
