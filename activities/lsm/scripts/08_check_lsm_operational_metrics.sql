-- Check the July 2026 LSM operational metric and quality surfaces after
-- running 07_build_lsm_operational_metrics.sql.
--
-- Current counts and issue distributions are evidence, not thresholds. The
-- blocking checks cover reproducibility, grain, zero states, derivations,
-- operational time semantics, normalization, and issue lineage.

\pset null 'NULL'

BEGIN;

CREATE TEMPORARY TABLE lsm_metric_check_result (
    check_name text PRIMARY KEY,
    blocking_flag boolean NOT NULL,
    issue_count bigint NOT NULL,
    check_detail text NOT NULL
) ON COMMIT DROP;

-- Each complex source is evaluated once so the acceptance suite remains
-- practical on the local mirror and the remote deployment target.
CREATE TEMPORARY TABLE check_observed_submission ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_observed_submission;

CREATE TEMPORARY TABLE check_readiness ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_scope_readiness_projection;

CREATE TEMPORARY TABLE check_supervision_authority ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_supervision_authority_projection;

CREATE TEMPORARY TABLE check_larvicide_authority ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_larvicide_authority_projection;

CREATE TEMPORARY TABLE check_submission_status ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_submission_status_workday;

CREATE TEMPORARY TABLE check_field_progress ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_field_progress_workday;

CREATE TEMPORARY TABLE check_supervision_progress ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_supervision_progress_workday;

CREATE TEMPORARY TABLE check_larvicide_reported ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_larvicide_reported_workday;

CREATE TEMPORARY TABLE check_entomology_summary ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_entomology_observation_summary;

CREATE TEMPORARY TABLE check_quality_issue ON COMMIT DROP AS
SELECT * FROM lsm_work.lsm_data_quality_issue;

WITH expected_object(object_name, unique_index_name) AS (
    VALUES
        (
            'lsm_submission_status_workday',
            'lsm_submission_status_workday_key_uq'
        ),
        ('lsm_field_progress_workday', 'lsm_field_progress_workday_key_uq'),
        (
            'lsm_supervision_progress_workday',
            'lsm_supervision_progress_workday_key_uq'
        ),
        (
            'lsm_larvicide_reported_workday',
            'lsm_larvicide_reported_workday_key_uq'
        ),
        (
            'lsm_entomology_observation_summary',
            'lsm_entomology_observation_summary_key_uq'
        ),
        ('lsm_data_quality_issue', 'lsm_data_quality_issue_key_uq')
),
workday_option AS (
    SELECT DISTINCT
        element.template_uid,
        option_value.uid AS workday_option_uid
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
    SELECT DISTINCT
        operational_role,
        template_uid,
        team_uid,
        operational_supervisor_team_uid
    FROM check_readiness
    WHERE operational_role IN (
        'field_work', 'supervision', 'larvicide_movement'
    )
),
expected_submission_axis AS (
    SELECT readiness.*, workday.workday_option_uid
    FROM readiness_team readiness
    JOIN workday_option workday
        ON workday.template_uid = readiness.template_uid
),
readiness_field_geography AS (
    SELECT DISTINCT
        team_uid,
        operational_supervisor_team_uid,
        governorate_uid,
        district_uid
    FROM check_readiness
    WHERE operational_role = 'field_work'
),
expected_field_axis AS (
    SELECT readiness.*, workday.workday_option_uid
    FROM readiness_field_geography readiness
    JOIN workday_option workday
        ON workday.template_uid = 'Eelt7ZePvz0'
),
current_management AS (
    SELECT DISTINCT
        manager.uid AS supervisor_team_uid,
        managed.uid AS field_team_uid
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
expected_management_axis AS (
    SELECT
        workday.template_uid,
        management.supervisor_team_uid,
        management.field_team_uid,
        workday.workday_option_uid
    FROM current_management management
    JOIN workday_option workday
        ON workday.template_uid IN ('QIMwgBqVsqW', 'gGyX1CVnOaw')
),
metric_key AS (
    SELECT
        'submission_status'::text AS surface_name,
        submission_status_workday_key AS metric_key
    FROM check_submission_status
    UNION ALL
    SELECT 'field_progress', field_progress_workday_key
    FROM check_field_progress
    UNION ALL
    SELECT 'supervision_progress', supervision_progress_workday_key
    FROM check_supervision_progress
    UNION ALL
    SELECT 'larvicide_reported', larvicide_reported_workday_key
    FROM check_larvicide_reported
    UNION ALL
    SELECT 'entomology_summary', entomology_observation_summary_key
    FROM check_entomology_summary
    UNION ALL
    SELECT 'quality_issue', data_quality_issue_key
    FROM check_quality_issue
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
      AND view_class.relname IN (SELECT object_name FROM expected_object)
      AND source_class.oid <> view_class.oid
),
allowed_dependency(source_schema, source_object) AS (
    VALUES
        ('public', 'activity'),
        ('public', 'canonical_element'),
        ('public', 'option_set'),
        ('public', 'option_value'),
        ('public', 'team'),
        ('public', 'team_managed_teams'),
        ('ref_core', 'target_list'),
        ('lsm_work', 'lsm_observed_submission'),
        ('lsm_work', 'lsm_observed_value'),
        ('lsm_work', 'lsm_scope_readiness_projection'),
        ('lsm_work', 'lsm_field_authority_projection'),
        ('lsm_work', 'lsm_supervision_authority_projection'),
        ('lsm_work', 'lsm_larvicide_authority_projection'),
        ('lsm_work', 'lsm_entomology_authority_projection'),
        ('lsm_work', 'lsm_submission_status_workday_source'),
        ('lsm_work', 'lsm_field_progress_workday_source'),
        ('lsm_work', 'lsm_supervision_progress_workday_source'),
        ('lsm_work', 'lsm_larvicide_reported_workday_source'),
        ('lsm_work', 'lsm_entomology_observation_summary_source'),
        ('lsm_work', 'lsm_data_quality_issue_source')
),
ranked_supervision AS (
    SELECT
        authority.*,
        row_number() OVER (
            PARTITION BY
                operational_supervisor_team_uid,
                selected_team_uid,
                workday_option_uid
            ORDER BY
                source_date DESC NULLS LAST,
                finished_entry_time DESC NULLS LAST,
                submission_created_date DESC NULLS LAST,
                submission_uid DESC,
                detail_event_id DESC
        ) AS latest_report_rank
    FROM check_supervision_authority authority
    WHERE production_classification = 'production'
),
latest_supervision AS (
    SELECT * FROM ranked_supervision WHERE latest_report_rank = 1
),
check_result AS (
    SELECT
        'missing_expected_objects'::text AS check_name,
        true AS blocking_flag,
        count(*) AS issue_count,
        'all six declared operational serving surfaces exist'::text
            AS check_detail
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
        'serving_projection_not_ready', true, count(*),
        'every public serving surface is a populated exact materialized projection'
    FROM expected_object expected
    WHERE NOT EXISTS (
        SELECT 1
        FROM pg_class object
        JOIN pg_namespace namespace
            ON namespace.oid = object.relnamespace
        WHERE namespace.nspname = 'lsm_work'
          AND object.relname = expected.object_name
          AND object.relkind = 'm'
          AND object.relispopulated
    )

    UNION ALL
    SELECT
        'serving_unique_key_missing', true, count(*),
        'every serving projection has its valid unique key index for concurrent refresh'
    FROM expected_object expected
    WHERE NOT EXISTS (
        SELECT 1
        FROM pg_index index_definition
        JOIN pg_class index_relation
            ON index_relation.oid = index_definition.indexrelid
        JOIN pg_class table_relation
            ON table_relation.oid = index_definition.indrelid
        JOIN pg_namespace namespace
            ON namespace.oid = table_relation.relnamespace
        WHERE namespace.nspname = 'lsm_work'
          AND table_relation.relname = expected.object_name
          AND index_relation.relname = expected.unique_index_name
          AND index_definition.indisunique
          AND index_definition.indisvalid
    )

    UNION ALL
    SELECT
        'null_metric_keys', true, count(*),
        'every metric and issue row has a stable key'
    FROM metric_key
    WHERE metric_key IS NULL

    UNION ALL
    SELECT
        'duplicate_metric_keys', true, count(*),
        'declared metric and issue keys are unique within each surface'
    FROM (
        SELECT surface_name, metric_key
        FROM metric_key
        GROUP BY surface_name, metric_key
        HAVING count(*) > 1
    ) issue

    UNION ALL
    SELECT
        'unexpected_view_dependencies', true, count(*),
        'operational views depend only on accepted source, reference, and lower LSM surfaces'
    FROM view_dependency dependency
    LEFT JOIN allowed_dependency allowed
        ON allowed.source_schema = dependency.source_schema
       AND allowed.source_object = dependency.source_object
    WHERE allowed.source_schema IS NULL

    UNION ALL
    SELECT
        'technical_time_output_columns', true, count(*),
        'outputs omit Airbyte and event/tall transformation timestamps'
    FROM information_schema.columns column_definition
    WHERE column_definition.table_schema = 'lsm_work'
      AND column_definition.table_name IN (
          SELECT object_name FROM expected_object
      )
      AND (
          lower(column_definition.column_name) LIKE '%airbyte%'
          OR lower(column_definition.column_name) IN (
              'event_created_at', 'event_updated_at',
              'event_submission_creation_time',
              'tall_created_at', 'tall_updated_at',
              'tall_submission_creation_time'
          )
      )

    UNION ALL
    SELECT
        'technical_time_definition_use', true, count(*),
        'definitions do not use Airbyte or event/tall transformation times'
    FROM pg_class view_class
    JOIN pg_namespace view_namespace
        ON view_namespace.oid = view_class.relnamespace
    WHERE view_namespace.nspname = 'lsm_work'
      AND view_class.relname IN (SELECT object_name FROM expected_object)
      AND lower(pg_get_viewdef(view_class.oid, true)) ~
          '(_airbyte|event\.(created_at|updated_at|submission_creation_time)|value\.(created_at|updated_at|submission_creation_time))'

    UNION ALL
    SELECT
        'missing_submission_zero_state', true, count(*),
        'every readiness team/form has every current metadata workday row'
    FROM expected_submission_axis expected
    LEFT JOIN check_submission_status metric
        ON metric.operational_role = expected.operational_role
       AND metric.template_uid = expected.template_uid
       AND metric.reporting_team_uid = expected.team_uid
       AND metric.operational_supervisor_team_uid IS NOT DISTINCT FROM
           expected.operational_supervisor_team_uid
       AND metric.workday_option_uid = expected.workday_option_uid
       AND metric.configured_current_team_flag
    WHERE metric.submission_status_workday_key IS NULL

    UNION ALL
    SELECT
        'missing_field_progress_zero_state', true, count(*),
        'every current field team/geography has every current metadata workday row'
    FROM expected_field_axis expected
    LEFT JOIN check_field_progress metric
        ON metric.field_team_uid = expected.team_uid
       AND metric.operational_supervisor_team_uid IS NOT DISTINCT FROM
           expected.operational_supervisor_team_uid
       AND metric.governorate_uid IS NOT DISTINCT FROM expected.governorate_uid
       AND metric.district_uid IS NOT DISTINCT FROM expected.district_uid
       AND metric.workday_option_uid = expected.workday_option_uid
       AND metric.configured_current_team_flag
    WHERE metric.field_progress_workday_key IS NULL

    UNION ALL
    SELECT
        'missing_supervision_zero_state', true, count(*),
        'every current supervisor/managed-team/workday is visible'
    FROM expected_management_axis expected
    LEFT JOIN check_supervision_progress metric
        ON metric.operational_supervisor_team_uid =
           expected.supervisor_team_uid
       AND metric.field_team_uid = expected.field_team_uid
       AND metric.workday_option_uid = expected.workday_option_uid
       AND metric.current_managed_team_flag
    WHERE expected.template_uid = 'QIMwgBqVsqW'
      AND metric.supervision_progress_workday_key IS NULL

    UNION ALL
    SELECT
        'missing_larvicide_zero_state', true, count(*),
        'every current supervisor/managed-team/workday is visible before movement data arrives'
    FROM expected_management_axis expected
    LEFT JOIN check_larvicide_reported metric
        ON metric.operational_supervisor_team_uid =
           expected.supervisor_team_uid
       AND metric.field_team_uid = expected.field_team_uid
       AND metric.workday_option_uid = expected.workday_option_uid
       AND metric.current_managed_team_flag
    WHERE expected.template_uid = 'gGyX1CVnOaw'
      AND metric.larvicide_reported_workday_key IS NULL

    UNION ALL
    SELECT
        'negative_derived_counts', true, count(*),
        'zero-safe counts and diagnostics are never negative'
    FROM (
        SELECT submission_status_workday_key AS row_key
        FROM check_submission_status
        WHERE configured_assignment_count < 0
           OR configured_target_count < 0
           OR go_live_target_count < 0
           OR live_target_count < 0
           OR production_submission_count < 0
           OR distinct_reported_target_count < 0
           OR duplicate_team_target_workday_group_count < 0
           OR duplicate_submission_count < 0
        UNION ALL
        SELECT field_progress_workday_key
        FROM check_field_progress
        WHERE configured_target_count < 0
           OR go_live_target_count < 0
           OR live_target_count < 0
           OR production_submission_count < 0
           OR daily_distinct_target_count < 0
           OR cumulative_snapshot_target_count < 0
           OR cumulative_live_target_count < 0
           OR breeding_source_detail_count < 0
        UNION ALL
        SELECT supervision_progress_workday_key
        FROM check_supervision_progress
        WHERE expected_managed_team_count < 0
           OR selected_team_reported_count < 0
           OR missing_managed_team_report_count < 0
           OR report_detail_count < 0
           OR duplicate_report_detail_count < 0
        UNION ALL
        SELECT larvicide_reported_workday_key
        FROM check_larvicide_reported
        WHERE movement_detail_count < 0
           OR movement_submission_count < 0
           OR missing_applicable_quantity_row_count < 0
           OR nonapplicable_quantity_row_count < 0
           OR negative_quantity_row_count < 0
        UNION ALL
        SELECT entomology_observation_summary_key
        FROM check_entomology_summary
        WHERE visit_count < 0
           OR total_detail_count < 0
           OR habitat_detail_count < 0
           OR adult_classification_detail_count < 0
    ) issue

    UNION ALL
    SELECT
        'field_ratio_derivation_mismatch', true, count(*),
        'snapshot and larval ratios retain explicit numerators and denominators'
    FROM check_field_progress metric
    WHERE metric.cumulative_snapshot_progress_ratio IS DISTINCT FROM CASE
              WHEN metric.go_live_target_count = 0 THEN NULL
              ELSE metric.cumulative_snapshot_target_count::numeric
                   / metric.go_live_target_count
          END
       OR metric.larval_positivity_ratio IS DISTINCT FROM CASE
              WHEN metric.larval_presence_answered_detail_count = 0 THEN NULL
              ELSE metric.larval_positive_detail_count::numeric
                   / metric.larval_presence_answered_detail_count
          END

    UNION ALL
    SELECT
        'field_snapshot_progress_out_of_bounds', true, count(*),
        'snapshot numerator does not exceed its stable target denominator'
    FROM check_field_progress
    WHERE configured_current_team_flag
      AND cumulative_snapshot_target_count > go_live_target_count

    UNION ALL
    SELECT
        'field_cumulative_progress_decrease', true, count(*),
        'cumulative snapshot/live distinct-target counts do not decrease by workday'
    FROM (
        SELECT
            metric.*,
            lag(cumulative_snapshot_target_count) OVER (
                PARTITION BY field_team_uid, governorate_uid, district_uid
                ORDER BY workday_sort_order, workday_option_uid
            ) AS prior_snapshot_count,
            lag(cumulative_live_target_count) OVER (
                PARTITION BY field_team_uid, governorate_uid, district_uid
                ORDER BY workday_sort_order, workday_option_uid
            ) AS prior_live_count
        FROM check_field_progress metric
        WHERE configured_current_team_flag
    ) progress
    WHERE cumulative_snapshot_target_count < prior_snapshot_count
       OR cumulative_live_target_count < prior_live_count

    UNION ALL
    SELECT
        'supervision_latest_selection_mismatch', true, count(*),
        'latest reports use source date, finish, submission creation, and stable IDs only'
    FROM latest_supervision expected
    LEFT JOIN check_supervision_progress metric
        ON metric.operational_supervisor_team_uid =
           expected.operational_supervisor_team_uid
       AND metric.field_team_uid IS NOT DISTINCT FROM expected.selected_team_uid
       AND metric.workday_option_uid IS NOT DISTINCT FROM
           expected.workday_option_uid
    WHERE metric.supervision_progress_workday_key IS NULL
       OR metric.latest_report_submission_uid IS DISTINCT FROM
          expected.submission_uid
       OR metric.latest_report_detail_event_id IS DISTINCT FROM
          expected.detail_event_id

    UNION ALL
    SELECT
        'supervision_ratio_derivation_mismatch', true, count(*),
        'source, derived, delta, and direct progress remain separate and reproducible'
    FROM check_supervision_progress metric
    WHERE metric.derived_reported_covered_ratio IS DISTINCT FROM CASE
              WHEN COALESCE(metric.reported_cumulative_covered_villages, 0)
                   + COALESCE(
                       metric.reported_cumulative_remaining_villages, 0
                   ) = 0 THEN NULL
              ELSE metric.reported_cumulative_covered_villages
                   / (
                       metric.reported_cumulative_covered_villages
                       + metric.reported_cumulative_remaining_villages
                   )
          END
       OR metric.source_minus_derived_reported_ratio IS DISTINCT FROM CASE
              WHEN metric.source_reported_performance_ratio IS NULL
                OR metric.derived_reported_covered_ratio IS NULL THEN NULL
              ELSE metric.source_reported_performance_ratio
                   - metric.derived_reported_covered_ratio
          END
       OR metric.direct_cumulative_snapshot_progress_percent IS DISTINCT FROM
          CASE
              WHEN COALESCE(metric.direct_go_live_target_count, 0) = 0
                  THEN NULL
              ELSE metric.direct_cumulative_snapshot_target_count
                   / metric.direct_go_live_target_count * 100
          END

    UNION ALL
    SELECT
        'supervision_coverage_count_mismatch', true, count(*),
        'missing managed-team reports equal expected minus reported, floored at zero'
    FROM check_supervision_progress
    WHERE missing_managed_team_report_count <>
          greatest(
              expected_managed_team_count - selected_team_reported_count,
              0
          )

    UNION ALL
    SELECT
        'larvicide_normalization_mismatch', true, count(*),
        'normalized quantities equal native values times the accepted product/unit multiplier'
    FROM check_larvicide_reported metric
    WHERE metric.product_unit_status = 'mapped_product_unit'
      AND (
          metric.reported_single_field_normalized_quantity IS DISTINCT FROM
              metric.reported_single_field_native_quantity
              * metric.unit_multiplier
          OR metric.reported_delivered_normalized_quantity IS DISTINCT FROM
              metric.reported_delivered_native_quantity * metric.unit_multiplier
          OR metric.reported_consumed_normalized_quantity IS DISTINCT FROM
              metric.reported_consumed_native_quantity * metric.unit_multiplier
          OR metric.reported_remaining_normalized_quantity IS DISTINCT FROM
              metric.reported_remaining_native_quantity * metric.unit_multiplier
      )

    UNION ALL
    SELECT
        'larvicide_zero_state_payload', true, count(*),
        'not-yet-observed rows carry zero counts and no fabricated product or quantity'
    FROM check_larvicide_reported
    WHERE observation_status = 'not_yet_observed'
      AND (
          movement_detail_count <> 0
          OR movement_submission_count <> 0
          OR larvicide_option_uid IS NOT NULL
          OR submitted_unit_option_uid IS NOT NULL
          OR movement_option_uid IS NOT NULL
          OR reported_single_field_native_quantity IS NOT NULL
          OR reported_single_field_normalized_quantity IS NOT NULL
      )

    UNION ALL
    SELECT
        'entomology_ratio_derivation_mismatch', true, count(*),
        'entomology positivity ratios retain explicit numerators and denominators'
    FROM check_entomology_summary metric
    WHERE metric.habitat_positivity_ratio IS DISTINCT FROM CASE
              WHEN COALESCE(metric.habitats_explored_count, 0) = 0 THEN NULL
              ELSE metric.habitats_positive_count
                   / metric.habitats_explored_count
          END
       OR metric.larval_positivity_ratio IS DISTINCT FROM CASE
              WHEN metric.larval_presence_answered_detail_count = 0 THEN NULL
              ELSE metric.larval_positive_detail_count::numeric
                   / metric.larval_presence_answered_detail_count
          END
       OR metric.adult_positivity_ratio IS DISTINCT FROM CASE
              WHEN metric.adult_presence_answered_visit_count = 0 THEN NULL
              ELSE metric.adult_positive_visit_count::numeric
                   / metric.adult_presence_answered_visit_count
          END

    UNION ALL
    SELECT
        'entomology_count_relationship_mismatch', true, count(*),
        'positive counts cannot exceed answered counts or visits'
    FROM check_entomology_summary
    WHERE larval_positive_detail_count > larval_presence_answered_detail_count
       OR adult_positive_visit_count > adult_presence_answered_visit_count
       OR adult_presence_answered_visit_count > visit_count
       OR habitat_detail_count > total_detail_count
       OR adult_classification_detail_count > total_detail_count

    UNION ALL
    SELECT
        'quality_issue_lineage_problem', true, count(*),
        'each issue is open, classified, explained, and tied to one lineage key'
    FROM check_quality_issue
    WHERE issue_code IS NULL
       OR issue_family IS NULL
       OR issue_severity NOT IN ('warning', 'unresolved')
       OR issue_status <> 'open'
       OR affected_surface IS NULL
       OR lineage_type IS NULL
       OR lineage_key IS NULL
       OR issue_detail IS NULL

    UNION ALL
    SELECT
        'workday_date_mapping_mismatch', true, count(*),
        'selected workday dates equal activity start date plus metadata sort order minus one'
    FROM (
        SELECT workday_code, workday_sort_order, workday_date
        FROM check_submission_status
        UNION ALL
        SELECT workday_code, workday_sort_order, workday_date
        FROM check_field_progress
        UNION ALL
        SELECT workday_code, workday_sort_order, workday_date
        FROM check_supervision_progress
        UNION ALL
        SELECT workday_code, workday_sort_order, workday_date
        FROM check_larvicide_reported
    ) metric
    WHERE (
              metric.workday_code IS NOT NULL
              AND (
                  metric.workday_sort_order IS NULL
                  OR metric.workday_date IS NULL
              )
          )
       OR metric.workday_date IS DISTINCT FROM CASE
              WHEN metric.workday_sort_order IS NOT NULL
                  THEN (
                           SELECT activity.start_date::date
                           FROM public.activity activity
                           WHERE activity.uid = 'GipTtuKF85W'
                       )
                       + metric.workday_sort_order::integer - 1
          END

    UNION ALL
    SELECT
        'current_visible_quality_issues', false, count(*),
        'current warnings/unresolved issues stay visible without blocking surface deployment'
    FROM check_quality_issue
)
INSERT INTO lsm_metric_check_result (
    check_name,
    blocking_flag,
    issue_count,
    check_detail
)
SELECT check_name, blocking_flag, issue_count, check_detail
FROM check_result;

\echo '1) Operational metric blocking invariants and visible issues'
SELECT
    check_name,
    CASE WHEN blocking_flag THEN 'blocking' ELSE 'information' END AS class,
    issue_count,
    check_detail
FROM lsm_metric_check_result
ORDER BY blocking_flag DESC, check_name;

\echo '2) Current metric surface shape (evidence, not thresholds)'
SELECT 'submission_status' AS surface_name, count(*) AS rows
FROM check_submission_status
UNION ALL
SELECT 'field_progress', count(*) FROM check_field_progress
UNION ALL
SELECT 'supervision_progress', count(*) FROM check_supervision_progress
UNION ALL
SELECT 'larvicide_reported', count(*) FROM check_larvicide_reported
UNION ALL
SELECT 'entomology_summary', count(*) FROM check_entomology_summary
UNION ALL
SELECT 'quality_issue', count(*) FROM check_quality_issue
ORDER BY surface_name;

\echo '3) Current zero-state/observed shape'
SELECT 'submission_status' AS surface_name, reporting_status AS status,
       count(*) AS rows
FROM check_submission_status
GROUP BY reporting_status
UNION ALL
SELECT 'field_progress', observation_status, count(*)
FROM check_field_progress
GROUP BY observation_status
UNION ALL
SELECT 'supervision_progress', observation_status, count(*)
FROM check_supervision_progress
GROUP BY observation_status
UNION ALL
SELECT 'larvicide_reported', observation_status, count(*)
FROM check_larvicide_reported
GROUP BY observation_status
ORDER BY surface_name, status;

\echo '4) Current quality issue distribution'
SELECT issue_family, issue_code, issue_severity, count(*) AS issue_count
FROM check_quality_issue
GROUP BY issue_family, issue_code, issue_severity
ORDER BY issue_family, issue_code, issue_severity;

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
    FROM lsm_metric_check_result
    WHERE blocking_flag;

    IF blocking_issue_count > 0 THEN
        RAISE EXCEPTION
            'LSM operational metric checks failed (% issues): %',
            blocking_issue_count,
            blocking_summary;
    END IF;
END
$check$;

ROLLBACK;
