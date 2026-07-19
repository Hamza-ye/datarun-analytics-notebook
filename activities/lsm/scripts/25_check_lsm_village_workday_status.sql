-- Accept the complete July 2026 LSM field target/workday status.
--
-- This check reads only materialized field events plus the accepted target
-- lists and current workday options. It contains no live observed-view replay.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '5min';

CREATE TEMP TABLE lsm25_workday ON COMMIT DROP AS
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
  AND lower(element.safe_name) = 'workdays';

CREATE UNIQUE INDEX lsm25_workday_uidx
    ON lsm25_workday (workday_option_uid);

CREATE TEMP TABLE lsm25_expected_target ON COMMIT DROP AS
WITH campaign AS (
    SELECT
        target.target_list_key,
        target.assignment_uid,
        target.team_uid,
        target.target_org_unit_uid
    FROM ref_core.target_list target
    WHERE target.source_authority_key = 'lsm_2026_field_go_live_scope'
      AND target.denominator_eligible_flag
),
current_scope AS (
    SELECT
        target.target_list_key,
        target.assignment_uid,
        target.team_uid,
        target.target_org_unit_uid
    FROM ref_core.target_list target
    WHERE target.source_authority_key = 'lsm_2026_field_live_scope'
      AND target.denominator_eligible_flag
),
membership AS (
    SELECT
        current_scope.assignment_uid,
        current_scope.team_uid AS field_team_uid,
        current_scope.target_org_unit_uid,
        campaign.target_list_key AS campaign_start_target_list_key,
        current_scope.target_list_key AS current_target_list_key,
        CASE
            WHEN campaign.target_list_key IS NOT NULL
                THEN 'campaign_start_and_current_target'
            ELSE 'added_after_campaign_start'
        END AS target_membership_status
    FROM current_scope
    LEFT JOIN campaign
        ON campaign.assignment_uid = current_scope.assignment_uid
)
SELECT
    membership.*,
    assignment.start_day AS planned_workday_order,
    planned_workday.workday_name AS planned_workday_name,
    planned_workday.workday_date AS planned_workday_date,
    workday.*,
    workday.workday_sort_order = assignment.start_day
        AS is_planned_workday
FROM membership
JOIN public.assignment assignment
    ON assignment.uid = membership.assignment_uid
LEFT JOIN lsm25_workday planned_workday
    ON planned_workday.workday_sort_order = assignment.start_day
CROSS JOIN lsm25_workday workday;

CREATE UNIQUE INDEX lsm25_expected_target_uidx
    ON lsm25_expected_target (
        assignment_uid,
        workday_option_uid
    );
ANALYZE lsm25_expected_target;

CREATE TEMP TABLE lsm25_observed ON COMMIT DROP AS
SELECT
    fact.recorded_assignment_uid AS assignment_uid,
    min(fact.field_team_uid) AS field_team_uid,
    min(fact.target_org_unit_uid) AS target_org_unit_uid,
    fact.workday_option_uid,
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
    fact.workday_option_uid;

CREATE UNIQUE INDEX lsm25_observed_uidx
    ON lsm25_observed (
        assignment_uid,
        workday_option_uid
    );
ANALYZE lsm25_observed;

CREATE TEMP TABLE lsm25_failure (
    check_name text PRIMARY KEY,
    failure_count bigint NOT NULL
) ON COMMIT DROP;

INSERT INTO lsm25_failure
WITH eligible_source AS (
    SELECT
        assignment.uid AS assignment_uid,
        team.uid AS team_uid,
        org_unit.uid AS target_org_unit_uid
    FROM public.assignment assignment
    JOIN public.team team
        ON team.id = assignment.team_id
    JOIN public.activity activity
        ON activity.id = team.activity_id
    JOIN public.org_unit org_unit
        ON org_unit.id = assignment.org_unit_id
    WHERE activity.uid = 'GipTtuKF85W'
      AND NOT COALESCE(assignment.deleted, false)
      AND assignment.deleted_at IS NULL
      AND NOT COALESCE(team.disabled, false)
      AND COALESCE(NULLIF(assignment.forms, '')::jsonb, '[]'::jsonb)
          ? 'Eelt7ZePvz0'
      AND EXISTS (
          SELECT 1
          FROM jsonb_array_elements(
              COALESCE(
                  NULLIF(team.form_permissions, '')::jsonb,
                  '[]'::jsonb
              )
          ) permission(value)
          WHERE permission.value ->> 'form' = 'Eelt7ZePvz0'
            AND COALESCE(
                    permission.value -> 'permissions',
                    '[]'::jsonb
                ) ? 'ADD_SUBMISSIONS'
      )
),
current_reference AS (
    SELECT
        target.assignment_uid,
        target.team_uid,
        target.target_org_unit_uid
    FROM ref_core.target_list target
    WHERE target.source_authority_key = 'lsm_2026_field_live_scope'
      AND target.denominator_eligible_flag
)
SELECT
    'live_target_list_eligible_source_parity',
    (
        SELECT count(*)
        FROM eligible_source source
        LEFT JOIN current_reference target
            USING (assignment_uid, team_uid, target_org_unit_uid)
        WHERE target.assignment_uid IS NULL
    ) + (
        SELECT count(*)
        FROM current_reference target
        LEFT JOIN eligible_source source
            USING (assignment_uid, team_uid, target_org_unit_uid)
        WHERE source.assignment_uid IS NULL
    );

INSERT INTO lsm25_failure
SELECT
    'active_field_event_source_conservation',
    abs(source.source_rows - fact.fact_rows)
FROM (
    SELECT count(*) AS source_rows
    FROM public.data_submission submission
    JOIN public.events event
        ON event.submission_uid = submission.uid
       AND event.deleted_at IS NULL
    WHERE submission.activity_uid = 'GipTtuKF85W'
      AND submission.template_uid = 'Eelt7ZePvz0'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
) source
CROSS JOIN (
    SELECT count(*) AS fact_rows
    FROM lsm_work.lsm_field_event_fact
) fact;

INSERT INTO lsm25_failure
SELECT
    'unique_village_workday_key',
    count(*)
FROM (
    SELECT village_workday_status_key
    FROM lsm_work.lsm_village_workday_status
    GROUP BY village_workday_status_key
    HAVING count(*) <> 1
) duplicate;

INSERT INTO lsm25_failure
SELECT
    'unique_assignment_workday_grain',
    count(*)
FROM (
    SELECT
        assignment_uid,
        workday_option_uid
    FROM lsm_work.lsm_village_workday_status
    GROUP BY
        assignment_uid,
        workday_option_uid
    HAVING count(*) <> 1
) duplicate;

INSERT INTO lsm25_failure
SELECT
    'target_workday_population_conservation',
    (
        SELECT count(*)
        FROM lsm25_expected_target expected
        LEFT JOIN lsm_work.lsm_village_workday_status actual
            ON actual.assignment_uid = expected.assignment_uid
           AND actual.workday_option_uid = expected.workday_option_uid
        WHERE actual.village_workday_status_key IS NULL
           OR actual.field_team_uid IS DISTINCT FROM expected.field_team_uid
           OR actual.target_org_unit_uid
                IS DISTINCT FROM expected.target_org_unit_uid
           OR actual.campaign_start_target_list_key
                IS DISTINCT FROM expected.campaign_start_target_list_key
           OR actual.current_target_list_key
                IS DISTINCT FROM expected.current_target_list_key
           OR actual.target_membership_status
                IS DISTINCT FROM expected.target_membership_status
           OR actual.workday_code IS DISTINCT FROM expected.workday_code
           OR actual.workday_sort_order
                IS DISTINCT FROM expected.workday_sort_order
           OR actual.workday_date IS DISTINCT FROM expected.workday_date
           OR actual.planned_workday_order
                IS DISTINCT FROM expected.planned_workday_order
           OR actual.planned_workday_name
                IS DISTINCT FROM expected.planned_workday_name
           OR actual.planned_workday_date
                IS DISTINCT FROM expected.planned_workday_date
           OR actual.is_planned_workday
                IS DISTINCT FROM expected.is_planned_workday
    ) + (
        SELECT count(*)
        FROM lsm_work.lsm_village_workday_status actual
        LEFT JOIN lsm25_expected_target expected
            ON expected.assignment_uid = actual.assignment_uid
           AND expected.workday_option_uid = actual.workday_option_uid
        WHERE expected.assignment_uid IS NULL
          AND actual.submission_count = 0
    );

INSERT INTO lsm25_failure
SELECT
    'accepted_target_planned_workday',
    count(*)
FROM lsm_work.lsm_village_workday_status
WHERE target_membership_status <> 'reported_outside_target_scope'
  AND (
      planned_workday_order NOT BETWEEN 1 AND 6
      OR planned_workday_name IS NULL
      OR planned_workday_date IS DISTINCT FROM
          (
              (
                  SELECT activity.start_date::date
                  FROM public.activity activity
                  WHERE activity.uid = 'GipTtuKF85W'
              ) + planned_workday_order::integer - 1
          )
      OR is_planned_workday IS DISTINCT FROM
          (workday_sort_order = planned_workday_order)
  );

INSERT INTO lsm25_failure
SELECT
    'campaign_observed_workday',
    count(*)
FROM lsm_work.lsm_village_workday_status target
WHERE target.campaign_observed_workday_flag IS DISTINCT FROM (
    EXISTS (
        SELECT 1
        FROM lsm_work.lsm_village_workday_status peer
        WHERE peer.workday_option_uid = target.workday_option_uid
          AND peer.submission_count > 0
    )
);

INSERT INTO lsm25_failure
SELECT
    'observed_group_conservation',
    (
        SELECT count(*)
        FROM lsm25_observed expected
        LEFT JOIN lsm_work.lsm_village_workday_status actual
            ON actual.assignment_uid = expected.assignment_uid
           AND actual.workday_option_uid = expected.workday_option_uid
        WHERE actual.village_workday_status_key IS NULL
           OR actual.field_team_uid IS DISTINCT FROM expected.field_team_uid
           OR actual.target_org_unit_uid
                IS DISTINCT FROM expected.target_org_unit_uid
           OR actual.submission_count
                IS DISTINCT FROM expected.submission_count
           OR actual.sources_present_report_count
                IS DISTINCT FROM expected.sources_present_report_count
           OR actual.no_sources_report_count
                IS DISTINCT FROM expected.no_sources_report_count
           OR actual.breeding_source_inspection_count
                IS DISTINCT FROM expected.breeding_source_inspection_count
           OR actual.reported_breeding_source_count
                IS DISTINCT FROM
                   COALESCE(expected.reported_breeding_source_count, 0)
           OR actual.larval_answered_inspection_count
                IS DISTINCT FROM expected.larval_answered_inspection_count
           OR actual.larval_positive_inspection_count
                IS DISTINCT FROM expected.larval_positive_inspection_count
           OR actual.intervention_recorded_inspection_count
                IS DISTINCT FROM
                   expected.intervention_recorded_inspection_count
           OR actual.positive_with_intervention_inspection_count
                IS DISTINCT FROM
                   expected.positive_with_intervention_inspection_count
           OR actual.temphos_applied_inspection_count
                IS DISTINCT FROM expected.temphos_applied_inspection_count
           OR actual.reported_temphos_ml
                IS DISTINCT FROM COALESCE(expected.reported_temphos_ml, 0)
           OR actual.growth_regulator_applied_inspection_count
                IS DISTINCT FROM
                   expected.growth_regulator_applied_inspection_count
           OR actual.reported_growth_regulator_grams
                IS DISTINCT FROM
                   COALESCE(expected.reported_growth_regulator_grams, 0)
           OR actual.first_source_date
                IS DISTINCT FROM expected.first_source_date
           OR actual.latest_source_date
                IS DISTINCT FROM expected.latest_source_date
           OR actual.first_submission_created_date
                IS DISTINCT FROM expected.first_submission_created_date
           OR actual.latest_submission_created_date
                IS DISTINCT FROM expected.latest_submission_created_date
           OR actual.latest_form_start_time
                IS DISTINCT FROM expected.latest_form_start_time
           OR actual.latest_form_finish_time
                IS DISTINCT FROM expected.latest_form_finish_time
           OR actual.latest_submitter_first_name
                IS DISTINCT FROM expected.latest_submitter_first_name
           OR actual.latest_submitter_login
                IS DISTINCT FROM expected.latest_submitter_login
    ) + (
        SELECT count(*)
        FROM lsm_work.lsm_village_workday_status actual
        LEFT JOIN lsm25_observed expected
            ON expected.assignment_uid = actual.assignment_uid
           AND expected.workday_option_uid = actual.workday_option_uid
        WHERE actual.submission_count > 0
          AND expected.assignment_uid IS NULL
    );

INSERT INTO lsm25_failure
SELECT
    'root_and_inspection_total_conservation',
    abs(
        (
            SELECT count(*)
            FROM lsm_work.lsm_field_event_fact
            WHERE production_classification = 'production'
              AND workday_option_uid IS NOT NULL
              AND event_role = 'submission_root'
        ) - (
            SELECT sum(submission_count)
            FROM lsm_work.lsm_village_workday_status
        )
    ) + abs(
        (
            SELECT count(*)
            FROM lsm_work.lsm_field_event_fact
            WHERE production_classification = 'production'
              AND workday_option_uid IS NOT NULL
              AND event_role = 'breeding_source_inspection'
        ) - (
            SELECT sum(breeding_source_inspection_count)
            FROM lsm_work.lsm_village_workday_status
        )
    );

INSERT INTO lsm25_failure
SELECT
    'reporting_status_truth_table',
    count(*)
FROM lsm_work.lsm_village_workday_status
WHERE reporting_status IS DISTINCT FROM CASE
    WHEN submission_count = 0
        THEN 'not_reported'
    WHEN sources_present_report_count > 0
     AND no_sources_report_count > 0
        THEN 'multiple_reports_mixed_source_answers'
    WHEN breeding_source_inspection_count > 0
        THEN 'reported_sources_with_inspections'
    WHEN sources_present_report_count > 0
        THEN 'reported_sources_without_inspection_details'
    WHEN no_sources_report_count > 0
        THEN 'reported_no_breeding_sources'
    ELSE NULL::text
END;

INSERT INTO lsm25_failure
SELECT
    'mandatory_source_presence_for_reported_assignment_workday',
    count(*)
FROM lsm_work.lsm_village_workday_status
WHERE submission_count > 0
  AND sources_present_report_count = 0
  AND no_sources_report_count = 0;

INSERT INTO lsm25_failure
SELECT
    'no_source_and_zero_state_semantics',
    count(*)
FROM lsm_work.lsm_village_workday_status
WHERE (
        reporting_status = 'reported_no_breeding_sources'
        AND (
            breeding_source_inspection_count <> 0
            OR reported_breeding_source_count <> 0
            OR larval_answered_inspection_count <> 0
            OR larval_positive_inspection_count <> 0
            OR intervention_recorded_inspection_count <> 0
            OR positive_with_intervention_inspection_count <> 0
            OR temphos_applied_inspection_count <> 0
            OR reported_temphos_ml <> 0
            OR growth_regulator_applied_inspection_count <> 0
            OR reported_growth_regulator_grams <> 0
        )
    )
   OR (
        reporting_status = 'not_reported'
        AND (
            submission_count <> 0
            OR breeding_source_inspection_count <> 0
            OR reported_breeding_source_count <> 0
            OR larval_answered_inspection_count <> 0
            OR larval_positive_inspection_count <> 0
            OR intervention_recorded_inspection_count <> 0
            OR positive_with_intervention_inspection_count <> 0
            OR temphos_applied_inspection_count <> 0
            OR reported_temphos_ml <> 0
            OR growth_regulator_applied_inspection_count <> 0
            OR reported_growth_regulator_grams <> 0
            OR assignment_daily_reported_flag <> 0
        )
    );

INSERT INTO lsm25_failure
WITH assignment_expected AS (
    SELECT
        village_workday_status_key,
        max(assignment_daily_reported_flag) OVER (
            PARTITION BY assignment_uid
            ORDER BY workday_sort_order
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS expected_assignment_cumulative
    FROM lsm_work.lsm_village_workday_status
),
target_daily AS (
    SELECT
        target_org_unit_uid,
        workday_sort_order,
        max(assignment_daily_reported_flag)
            AS expected_target_daily_reached
    FROM lsm_work.lsm_village_workday_status
    GROUP BY target_org_unit_uid, workday_sort_order
),
target_expected AS (
    SELECT
        target_org_unit_uid,
        workday_sort_order,
        max(expected_target_daily_reached) OVER (
            PARTITION BY target_org_unit_uid
            ORDER BY workday_sort_order
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS expected_target_cumulative
    FROM target_daily
)
SELECT
    'assignment_reporting_and_target_reach_flags',
    count(*)
FROM assignment_expected expected
JOIN lsm_work.lsm_village_workday_status actual
    USING (village_workday_status_key)
JOIN target_expected target
    ON target.target_org_unit_uid = actual.target_org_unit_uid
   AND target.workday_sort_order = actual.workday_sort_order
WHERE actual.assignment_daily_reported_flag IS DISTINCT FROM CASE
          WHEN actual.submission_count > 0 THEN 1::bigint
          ELSE 0::bigint
      END
   OR actual.assignment_cumulative_reported_flag
          IS DISTINCT FROM expected.expected_assignment_cumulative
   OR actual.target_cumulative_reached_flag
          IS DISTINCT FROM target.expected_target_cumulative;

INSERT INTO lsm25_failure
SELECT
    'target_geography_and_filter_dimensions',
    count(*)
FROM lsm_work.lsm_village_workday_status status
LEFT JOIN public.org_unit target
    ON target.uid = status.target_org_unit_uid
LEFT JOIN LATERAL (
    SELECT
        max(ancestor.uid) FILTER (WHERE ancestor.level = 2)
            AS governorate_uid,
        max(ancestor.uid) FILTER (WHERE ancestor.level = 3)
            AS district_uid
    FROM unnest(
        string_to_array(trim(both ',' from target.path), ',')
    ) AS path_uid(org_unit_uid)
    JOIN public.org_unit ancestor
        ON ancestor.uid = path_uid.org_unit_uid
) geography ON true
WHERE status.target_membership_status <>
          'reported_outside_target_scope'
  AND (
      status.workday_date IS NULL
      OR status.governorate_uid IS DISTINCT FROM geography.governorate_uid
      OR status.district_uid IS DISTINCT FROM geography.district_uid
      OR status.operational_supervisor_team_uid IS NULL
      OR status.field_team_uid IS NULL
      OR status.target_org_unit_uid IS NULL
  );

INSERT INTO lsm25_failure
SELECT
    'assignment_determines_team_and_target',
    count(*)
FROM lsm_work.lsm_village_workday_status status
LEFT JOIN public.assignment assignment
    ON assignment.uid = status.assignment_uid
LEFT JOIN public.team team
    ON team.id = assignment.team_id
LEFT JOIN public.org_unit target
    ON target.id = assignment.org_unit_id
WHERE assignment.uid IS NULL
   OR status.field_team_uid IS DISTINCT FROM team.uid
   OR status.target_org_unit_uid IS DISTINCT FROM target.uid
   OR status.target_org_unit_code IS DISTINCT FROM target.code
   OR status.target_org_unit_name IS DISTINCT FROM target.name;

INSERT INTO lsm25_failure
SELECT
    'non_operational_audit_columns',
    count(*)
FROM pg_catalog.pg_attribute attribute
JOIN pg_catalog.pg_class relation
    ON relation.oid = attribute.attrelid
JOIN pg_catalog.pg_namespace namespace
    ON namespace.oid = relation.relnamespace
WHERE namespace.nspname = 'lsm_work'
  AND relation.relname = 'lsm_village_workday_status'
  AND attribute.attnum > 0
  AND NOT attribute.attisdropped
  AND lower(attribute.attname) ~
      '(quality|warning|issue|audit|compatib|error)';

INSERT INTO lsm25_failure
SELECT
    'stored_ratio_columns',
    count(*)
FROM pg_catalog.pg_attribute attribute
JOIN pg_catalog.pg_class relation
    ON relation.oid = attribute.attrelid
JOIN pg_catalog.pg_namespace namespace
    ON namespace.oid = relation.relnamespace
WHERE namespace.nspname = 'lsm_work'
  AND relation.relname = 'lsm_village_workday_status'
  AND attribute.attnum > 0
  AND NOT attribute.attisdropped
  AND attribute.attname IN (
      'larval_positivity_percent',
      'inspection_intervention_coverage_percent',
      'positive_source_intervention_coverage_percent'
  );

INSERT INTO lsm25_failure
SELECT
    'missing_target_export_measure_columns',
    9 - count(*)
FROM pg_catalog.pg_attribute attribute
JOIN pg_catalog.pg_class relation
    ON relation.oid = attribute.attrelid
JOIN pg_catalog.pg_namespace namespace
    ON namespace.oid = relation.relnamespace
WHERE namespace.nspname = 'lsm_work'
  AND relation.relname = 'lsm_village_workday_status'
  AND attribute.attnum > 0
  AND NOT attribute.attisdropped
  AND attribute.attname IN (
      'reported_breeding_source_count',
      'larval_answered_inspection_count',
      'larval_positive_inspection_count',
      'intervention_recorded_inspection_count',
      'positive_with_intervention_inspection_count',
      'temphos_applied_inspection_count',
      'reported_temphos_ml',
      'growth_regulator_applied_inspection_count',
      'reported_growth_regulator_grams'
  );

INSERT INTO lsm25_failure
SELECT
    'forbidden_source_dependency',
    count(*)
FROM (
    SELECT pg_get_viewdef(
        'lsm_work.lsm_village_workday_status_source'::regclass,
        true
    ) AS definition
) source
WHERE lower(source.definition) ~
      '(pivot\\.|supply_work\\.|iccm_work\\.)';

\echo 'LSM25-01 target/workday population'
SELECT
    count(*) AS village_workday_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_org_unit_uid) AS target_locations,
    count(DISTINCT field_team_uid) AS field_teams,
    count(DISTINCT operational_supervisor_team_uid) AS supervisors,
    count(DISTINCT workday_option_uid) AS workdays,
    count(DISTINCT planned_workday_order) AS planned_workdays
FROM lsm_work.lsm_village_workday_status;

\echo 'LSM25-02 reporting status by workday'
SELECT
    workday_name,
    workday_sort_order,
    reporting_status_label,
    count(*) AS assignments,
    count(DISTINCT target_org_unit_uid) AS target_locations,
    sum(submission_count) AS submissions,
    sum(breeding_source_inspection_count) AS inspections
FROM lsm_work.lsm_village_workday_status
GROUP BY
    workday_name,
    workday_sort_order,
    reporting_status_label
ORDER BY workday_sort_order, reporting_status_label;

\echo 'LSM25-03 campaign target reporting summary'
SELECT
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE target_cumulative_reached_flag = 1
          AND workday_sort_order = (
              SELECT max(workday_sort_order)
              FROM lsm25_workday
          )
    ) AS campaign_locations_reached,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE target_cumulative_reached_flag = 0
          AND workday_sort_order = (
              SELECT max(workday_sort_order)
              FROM lsm25_workday
          )
    ) AS campaign_locations_not_yet_reached,
    sum(submission_count) AS production_submissions,
    sum(breeding_source_inspection_count) AS inspections,
    sum(larval_positive_inspection_count) AS positive_inspections,
    sum(intervention_recorded_inspection_count)
        AS inspections_with_intervention
FROM lsm_work.lsm_village_workday_status;

\echo 'LSM25-04 target membership'
SELECT
    target_membership_label,
    count(*) AS village_workday_rows,
    count(DISTINCT target_org_unit_uid) AS target_locations
FROM lsm_work.lsm_village_workday_status
GROUP BY target_membership_label
ORDER BY target_membership_label;

\echo 'LSM25-05 blocking acceptance results'
SELECT check_name, failure_count
FROM lsm25_failure
ORDER BY check_name;

DO $accept$
DECLARE
    failed_checks text;
BEGIN
    SELECT string_agg(
        check_name || '=' || failure_count::text,
        ', '
        ORDER BY check_name
    )
    INTO failed_checks
    FROM lsm25_failure
    WHERE failure_count <> 0;

    IF failed_checks IS NOT NULL THEN
        RAISE EXCEPTION
            'LSM village/workday status acceptance failed: %',
            failed_checks;
    END IF;
END
$accept$;

ROLLBACK;
\timing off
