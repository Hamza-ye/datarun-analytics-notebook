-- Compact acceptance checks for the atomic dengue event fact.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '5min';

CREATE TEMP TABLE dengue_fact_failure (
    check_name text PRIMARY KEY,
    failure_count bigint NOT NULL
) ON COMMIT DROP;

WITH selected_template(template_uid) AS (
    VALUES
        ('YJ1Gc0rxZty'::text),
        ('Jz1s5O9J5CF'::text),
        ('ONIaOpzoYAe'::text),
        ('Ls9TW9eSlYH'::text),
        ('BoEmHvJUEpb'::text)
),
excluded_test_submission(submission_uid) AS (
    VALUES
        ('BLaj6WKwCHg'::text),
        ('Pw6IPUIMllh'::text),
        ('g0QfrZYgkMu'::text),
        ('lqO2r2vk0tM'::text),
        ('doaQ6bHMDQV'::text),
        ('PvPrsNg54va'::text),
        -- exclude submissions deleted from 1st day
        ('P9RXApc0bVo'::text),
        ('OFBmNodbt12'::text),
        ('rDjBCbT9s0b'::text)
),
source_event AS (
    SELECT event.submission_uid, event.event_id
    FROM public.data_submission submission
    JOIN selected_template selected
        ON selected.template_uid = submission.template_uid
    JOIN public.events event
        ON event.submission_uid = submission.uid
       AND event.deleted_at IS NULL
    LEFT JOIN excluded_test_submission excluded
        ON excluded.submission_uid = submission.uid
    WHERE submission.activity_uid = 'VtTAdEjwDOb'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
      AND excluded.submission_uid IS NULL
)
INSERT INTO dengue_fact_failure
SELECT
    'active_non_test_event_conservation',
    abs(
        (SELECT count(*) FROM source_event)
        - (SELECT count(*) FROM dengue_work.dengue_event_fact)
    );

INSERT INTO dengue_fact_failure
SELECT
    'unique_submission_event',
    count(*)
FROM (
    SELECT submission_uid, event_id
    FROM dengue_work.dengue_event_fact
    GROUP BY submission_uid, event_id
    HAVING count(*) <> 1
) duplicate;

INSERT INTO dengue_fact_failure
SELECT
    'one_root_per_submission',
    count(*)
FROM (
    SELECT
        submission_uid,
        count(*) FILTER (WHERE event_type = 'root') AS root_rows
    FROM dengue_work.dengue_event_fact
    GROUP BY submission_uid
    HAVING count(*) FILTER (WHERE event_type = 'root') <> 1
) invalid;

INSERT INTO dengue_fact_failure
SELECT
    'event_role_matches_source_tree',
    count(*)
FROM dengue_work.dengue_event_fact fact
JOIN public.events event
    ON event.submission_uid = fact.submission_uid
   AND event.event_id = fact.event_id
WHERE fact.parent_event_id IS DISTINCT FROM event.parent_event_id
   OR fact.event_ce_id IS DISTINCT FROM event.event_ce_id
   OR fact.event_type IS DISTINCT FROM CASE
       WHEN event.parent_event_id IS NULL THEN 'root'
       ELSE 'repeat'
   END
   OR fact.event_role = 'unclassified_repeat';

INSERT INTO dengue_fact_failure
SELECT
    'declared_test_submission_exclusion',
    count(*)
FROM dengue_work.dengue_event_fact
WHERE submission_uid IN (
    'BLaj6WKwCHg',
    'Pw6IPUIMllh',
    'g0QfrZYgkMu',
    'lqO2r2vk0tM',
    'doaQ6bHMDQV',
    'PvPrsNg54va'
);

INSERT INTO dengue_fact_failure
SELECT
    'root_context_propagation',
    count(*)
FROM dengue_work.dengue_event_fact repeat
JOIN dengue_work.dengue_event_fact root
    ON root.submission_uid = repeat.submission_uid
   AND root.event_type = 'root'
WHERE repeat.event_type = 'repeat'
  AND ROW(
      repeat.operation_timestamp,
      repeat.operation_date,
      repeat.campaign_day,
      repeat.fogging_cycle_option_uid,
      repeat.submitted_spray_day_option_uid,
      repeat.notification_number,
      repeat.entomological_control_type_option_uid,
      repeat.location_name,
      repeat.entomological_surveillance_type_option_uid,
      repeat.fixed_station_name,
      repeat.indoor_root_comments,
      repeat.building_number,
      repeat.building_owner_name,
      repeat.building_type_option_uid,
      repeat.rooms_number,
      repeat.people_slept,
      repeat.indoor_surveillance_type_option_uid
  ) IS DISTINCT FROM ROW(
      root.operation_timestamp,
      root.operation_date,
      root.campaign_day,
      root.fogging_cycle_option_uid,
      root.submitted_spray_day_option_uid,
      root.notification_number,
      root.entomological_control_type_option_uid,
      root.location_name,
      root.entomological_surveillance_type_option_uid,
      root.fixed_station_name,
      root.indoor_root_comments,
      root.building_number,
      root.building_owner_name,
      root.building_type_option_uid,
      root.rooms_number,
      root.people_slept,
      root.indoor_surveillance_type_option_uid
  );

WITH expected(template_uid) AS (
    VALUES
        ('YJ1Gc0rxZty'::text),
        ('Jz1s5O9J5CF'::text),
        ('ONIaOpzoYAe'::text),
        ('Ls9TW9eSlYH'::text),
        ('BoEmHvJUEpb'::text)
),
actual AS (
    SELECT template_uid
    FROM ref_core.activity_template_scope
    WHERE activity_uid = 'VtTAdEjwDOb'
      AND activity_template_scope_status =
          'assignment_and_permission_eligible'
      AND quality_status = 'valid'
),
difference AS (
    (SELECT template_uid FROM expected
     EXCEPT
     SELECT template_uid FROM actual)
    UNION ALL
    (SELECT template_uid FROM actual
     EXCEPT
     SELECT template_uid FROM expected)
)
INSERT INTO dengue_fact_failure
SELECT 'current_template_topology', count(*)
FROM difference;

INSERT INTO dengue_fact_failure
SELECT
    'concurrent_refresh_unique_index',
    CASE WHEN EXISTS (
        SELECT 1
        FROM pg_class relation
        JOIN pg_namespace namespace
            ON namespace.oid = relation.relnamespace
        JOIN pg_index index_definition
            ON index_definition.indrelid = relation.oid
        WHERE namespace.nspname = 'dengue_work'
          AND relation.relname = 'dengue_event_fact'
          AND relation.relkind = 'm'
          AND index_definition.indisunique
          AND index_definition.indisvalid
          AND index_definition.indpred IS NULL
          AND index_definition.indexprs IS NULL
    ) THEN 0 ELSE 1 END;

INSERT INTO dengue_fact_failure
SELECT
    'campaign_audit_columns_absent',
    count(*)
FROM pg_attribute column_definition
JOIN pg_class relation
    ON relation.oid = column_definition.attrelid
JOIN pg_namespace namespace
    ON namespace.oid = relation.relnamespace
WHERE namespace.nspname = 'dengue_work'
  AND relation.relname = 'dengue_event_fact'
  AND column_definition.attnum > 0
  AND NOT column_definition.attisdropped
  AND (
      left(column_definition.attname, 9) = '_airbyte_'
      OR column_definition.attname IN (
          'created_by',
          'created_date',
          'last_modified_by',
          'last_modified_date',
          'submission_status',
          'quality_status'
      )
  );

DO $$
DECLARE
    failure_summary text;
BEGIN
    SELECT string_agg(
        check_name || '=' || failure_count,
        ', ' ORDER BY check_name
    )
    INTO failure_summary
    FROM dengue_fact_failure
    WHERE failure_count <> 0;

    IF failure_summary IS NOT NULL THEN
        RAISE EXCEPTION
            'Dengue event fact acceptance failed: %',
            failure_summary;
    END IF;
END
$$;

SELECT
    operation_lane,
    event_role,
    count(*) AS event_rows,
    count(DISTINCT submission_uid) AS submissions
FROM dengue_work.dengue_event_fact
GROUP BY operation_lane, event_role
ORDER BY operation_lane, event_role;

SELECT
    (SELECT count(*) FROM dengue_work.dengue_event_fact) AS fact_rows,
    (SELECT count(*) FROM dengue_work.dengue_event_fact
     WHERE event_type = 'root') AS root_rows,
    (SELECT count(*) FROM dengue_work.dengue_event_fact
     WHERE event_type = 'repeat') AS repeat_rows,
    (SELECT count(*) FROM dengue_fact_failure
     WHERE failure_count <> 0) AS failed_checks;

COMMIT;
