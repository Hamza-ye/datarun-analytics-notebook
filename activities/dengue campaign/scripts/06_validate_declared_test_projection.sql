-- One-time projection validation against the six owner-declared test forms.
--
-- This reuses the installed materialized-view definition in a temporary table,
-- reverses only its exact test-exclusion predicate, and validates known source
-- measures. It creates no persistent object and is not part of routine refresh.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

BEGIN;
SET LOCAL statement_timeout = '5min';

DO $$
DECLARE
    fact_definition text;
BEGIN
    SELECT pg_get_viewdef(
        'dengue_work.dengue_event_fact'::regclass,
        true
    )
    INTO fact_definition;

    IF strpos(
        fact_definition,
        'excluded.submission_uid IS NULL'
    ) = 0 THEN
        RAISE EXCEPTION
            'Installed fact no longer has the declared exact test exclusion';
    END IF;

    fact_definition := replace(
        fact_definition,
        'excluded.submission_uid IS NULL',
        'excluded.submission_uid IS NOT NULL'
    );

    EXECUTE
        'CREATE TEMP TABLE dengue_declared_test_projection '
        || 'ON COMMIT DROP AS '
        || fact_definition;
END
$$;

CREATE TEMP TABLE dengue_test_failure (
    check_name text PRIMARY KEY,
    failure_count bigint NOT NULL
) ON COMMIT DROP;

INSERT INTO dengue_test_failure
SELECT
    'declared_test_event_shape',
    abs(count(*) - 20)
        + abs(count(*) FILTER (WHERE event_type = 'root') - 6)
        + abs(count(*) FILTER (WHERE event_type = 'repeat') - 14)
FROM dengue_declared_test_projection;

WITH expected(event_role, expected_rows) AS (
    VALUES
        ('submission_root'::text, 6::bigint),
        ('spray_worker'::text, 2::bigint),
        ('fogged_area'::text, 2::bigint),
        ('larval_habitat'::text, 4::bigint),
        ('indoor_habitat'::text, 2::bigint),
        ('adult_classification'::text, 2::bigint),
        ('outdoor_habitat'::text, 2::bigint)
),
actual AS (
    SELECT event_role, count(*) AS actual_rows
    FROM dengue_declared_test_projection
    GROUP BY event_role
)
INSERT INTO dengue_test_failure
SELECT
    'declared_test_event_roles',
    count(*)
FROM expected
FULL JOIN actual
    USING (event_role)
WHERE expected.expected_rows IS DISTINCT FROM actual.actual_rows;

INSERT INTO dengue_test_failure
SELECT
    'declared_test_parent_context',
    count(*)
FROM dengue_declared_test_projection repeat
JOIN dengue_declared_test_projection root
    ON root.submission_uid = repeat.submission_uid
   AND root.event_type = 'root'
WHERE repeat.event_type = 'repeat'
  AND ROW(
      repeat.activity_uid,
      repeat.template_uid,
      repeat.assignment_uid,
      repeat.team_uid,
      repeat.target_org_unit_uid,
      repeat.operation_timestamp,
      repeat.operation_date,
      repeat.campaign_day,
      repeat.fogging_cycle_option_uid,
      repeat.submitted_spray_day_option_uid,
      repeat.notification_number,
      repeat.entomological_control_type_option_uid,
      repeat.location_name,
      repeat.entomological_surveillance_type_option_uid,
      repeat.building_number,
      repeat.building_owner_name,
      repeat.rooms_number
  ) IS DISTINCT FROM ROW(
      root.activity_uid,
      root.template_uid,
      root.assignment_uid,
      root.team_uid,
      root.target_org_unit_uid,
      root.operation_timestamp,
      root.operation_date,
      root.campaign_day,
      root.fogging_cycle_option_uid,
      root.submitted_spray_day_option_uid,
      root.notification_number,
      root.entomological_control_type_option_uid,
      root.location_name,
      root.entomological_surveillance_type_option_uid,
      root.building_number,
      root.building_owner_name,
      root.rooms_number
  );

INSERT INTO dengue_test_failure
SELECT
    'declared_test_common_dimensions',
    count(*)
FROM dengue_declared_test_projection
WHERE team_uid IS NULL
   OR team_code IS NULL
   OR target_org_unit_uid IS NULL
   OR target_org_unit_code IS NULL
   OR local_area_uid IS NULL
   OR district_uid IS NULL
   OR governorate_uid IS NULL;

WITH observed AS (
    SELECT
        sum(indoor_houses_sprayed) AS indoor_houses_sprayed,
        sum(indoor_fogger_units_used) AS indoor_fogger_units_used,
        sum(outdoor_reported_area_m2) AS outdoor_reported_area_m2,
        sum(larval_habitat_count) AS larval_habitat_count,
        sum(indoor_habitats_explored) AS indoor_habitats_explored,
        sum(indoor_habitats_positive_any_mosquito)
            AS indoor_habitats_positive,
        sum(adult_mosquitoes_collected) AS adult_mosquitoes_collected,
        sum(outdoor_habitat_count) AS outdoor_habitat_count
    FROM dengue_declared_test_projection
)
INSERT INTO dengue_test_failure
SELECT
    'declared_test_known_measures',
    CASE
        WHEN indoor_houses_sprayed = 3
         AND indoor_fogger_units_used = 2
         AND outdoor_reported_area_m2 = 57120
         AND larval_habitat_count = 8
         AND indoor_habitats_explored = 7
         AND indoor_habitats_positive = 3
         AND adult_mosquitoes_collected = 11
         AND outdoor_habitat_count = 3
            THEN 0
        ELSE 1
    END
FROM observed;

DO $$
DECLARE
    failure_summary text;
BEGIN
    SELECT string_agg(
        check_name || '=' || failure_count,
        ', ' ORDER BY check_name
    )
    INTO failure_summary
    FROM dengue_test_failure
    WHERE failure_count <> 0;

    IF failure_summary IS NOT NULL THEN
        RAISE EXCEPTION
            'Declared dengue test projection failed: %',
            failure_summary;
    END IF;
END
$$;

SELECT
    operation_lane,
    event_role,
    count(*) AS event_rows
FROM dengue_declared_test_projection
GROUP BY operation_lane, event_role
ORDER BY operation_lane, event_role;

SELECT
    sum(indoor_houses_sprayed) AS indoor_test_houses_sprayed,
    sum(outdoor_reported_area_m2) AS outdoor_test_area_m2,
    sum(larval_habitat_count) AS larval_test_habitat_count,
    sum(indoor_habitats_explored) AS indoor_test_habitats_explored,
    sum(indoor_habitats_positive_any_mosquito)
        AS indoor_test_habitats_positive,
    sum(adult_mosquitoes_collected) AS indoor_test_adults_collected,
    sum(outdoor_habitat_count) AS outdoor_test_habitat_count
FROM dengue_declared_test_projection;

COMMIT;
