-- Accept the three direct LSM field-management sources for Superset.
--
-- This check proves direct materialization, common dimension compatibility,
-- exact target/export rollup, null-safe ratios, and representative grouped
-- query execution. It changes no persistent database state.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '30s';

CREATE TEMP TABLE lsm29_failure (
    check_name text PRIMARY KEY,
    failure_count bigint NOT NULL
) ON COMMIT DROP;

INSERT INTO lsm29_failure
SELECT
    'three_direct_materialized_sources',
    3 - count(*)
FROM pg_catalog.pg_class relation
JOIN pg_catalog.pg_namespace namespace
    ON namespace.oid = relation.relnamespace
WHERE namespace.nspname = 'lsm_work'
  AND relation.relname IN (
      'lsm_field_event_fact',
      'lsm_village_workday_status',
      'lsm_field_intervention_selection'
  )
  AND relation.relkind = 'm';

INSERT INTO lsm29_failure
WITH fact AS (
    SELECT
        count(*) FILTER (
            WHERE event_role = 'submission_root'
        ) AS submission_count,
        count(*) FILTER (
            WHERE event_role = 'breeding_source_inspection'
        ) AS inspection_count,
        COALESCE(
            sum(reported_breeding_source_count) FILTER (
                WHERE event_role = 'breeding_source_inspection'
            ),
            0
        ) AS reported_source_count,
        count(larval_presence_flag) FILTER (
            WHERE event_role = 'breeding_source_inspection'
        ) AS larval_answered_count,
        count(*) FILTER (
            WHERE event_role = 'breeding_source_inspection'
              AND larval_presence_flag
        ) AS larval_positive_count,
        count(*) FILTER (
            WHERE event_role = 'breeding_source_inspection'
              AND (
                  intervention_type_item_count > 0
                  OR COALESCE(temphos_ml, 0) > 0
                  OR COALESCE(growth_regulator_grams, 0) > 0
              )
        ) AS intervention_count,
        count(*) FILTER (
            WHERE event_role = 'breeding_source_inspection'
              AND larval_presence_flag
              AND (
                  intervention_type_item_count > 0
                  OR COALESCE(temphos_ml, 0) > 0
                  OR COALESCE(growth_regulator_grams, 0) > 0
              )
        ) AS positive_intervention_count,
        count(*) FILTER (
            WHERE event_role = 'breeding_source_inspection'
              AND COALESCE(temphos_ml, 0) > 0
        ) AS temphos_inspection_count,
        COALESCE(
            sum(temphos_ml) FILTER (
                WHERE event_role = 'breeding_source_inspection'
            ),
            0
        ) AS temphos_ml,
        count(*) FILTER (
            WHERE event_role = 'breeding_source_inspection'
              AND COALESCE(growth_regulator_grams, 0) > 0
        ) AS growth_regulator_inspection_count,
        COALESCE(
            sum(growth_regulator_grams) FILTER (
                WHERE event_role = 'breeding_source_inspection'
            ),
            0
        ) AS growth_regulator_grams
    FROM lsm_work.lsm_field_event_fact
    WHERE production_classification = 'production'
      AND workday_option_uid IS NOT NULL
),
target AS (
    SELECT
        sum(submission_count) AS submission_count,
        sum(breeding_source_inspection_count) AS inspection_count,
        sum(reported_breeding_source_count) AS reported_source_count,
        sum(larval_answered_inspection_count) AS larval_answered_count,
        sum(larval_positive_inspection_count) AS larval_positive_count,
        sum(intervention_recorded_inspection_count) AS intervention_count,
        sum(positive_with_intervention_inspection_count)
            AS positive_intervention_count,
        sum(temphos_applied_inspection_count)
            AS temphos_inspection_count,
        sum(reported_temphos_ml) AS temphos_ml,
        sum(growth_regulator_applied_inspection_count)
            AS growth_regulator_inspection_count,
        sum(reported_growth_regulator_grams) AS growth_regulator_grams
    FROM lsm_work.lsm_village_workday_status
)
SELECT
    'target_export_additive_conservation',
    (
        CASE WHEN fact.submission_count
            IS DISTINCT FROM target.submission_count THEN 1 ELSE 0 END
        + CASE WHEN fact.inspection_count
            IS DISTINCT FROM target.inspection_count THEN 1 ELSE 0 END
        + CASE WHEN fact.reported_source_count
            IS DISTINCT FROM target.reported_source_count THEN 1 ELSE 0 END
        + CASE WHEN fact.larval_answered_count
            IS DISTINCT FROM target.larval_answered_count THEN 1 ELSE 0 END
        + CASE WHEN fact.larval_positive_count
            IS DISTINCT FROM target.larval_positive_count THEN 1 ELSE 0 END
        + CASE WHEN fact.intervention_count
            IS DISTINCT FROM target.intervention_count THEN 1 ELSE 0 END
        + CASE WHEN fact.positive_intervention_count
            IS DISTINCT FROM target.positive_intervention_count
            THEN 1 ELSE 0 END
        + CASE WHEN fact.temphos_inspection_count
            IS DISTINCT FROM target.temphos_inspection_count
            THEN 1 ELSE 0 END
        + CASE WHEN fact.temphos_ml
            IS DISTINCT FROM target.temphos_ml THEN 1 ELSE 0 END
        + CASE WHEN fact.growth_regulator_inspection_count
            IS DISTINCT FROM target.growth_regulator_inspection_count
            THEN 1 ELSE 0 END
        + CASE WHEN fact.growth_regulator_grams
            IS DISTINCT FROM target.growth_regulator_grams
            THEN 1 ELSE 0 END
    )::bigint
FROM fact
CROSS JOIN target;

INSERT INTO lsm29_failure
WITH field_values AS (
    SELECT DISTINCT
        workday_date,
        governorate_name,
        district_name,
        operational_supervisor_person_filter_label,
        field_team_person_filter_label,
        target_org_unit_name
    FROM lsm_work.lsm_field_event_fact
    WHERE production_classification = 'production'
      AND workday_option_uid IS NOT NULL
),
target_values AS (
    SELECT DISTINCT
        workday_date,
        governorate_name,
        district_name,
        operational_supervisor_person_filter_label,
        field_team_person_filter_label,
        target_org_unit_name
    FROM lsm_work.lsm_village_workday_status
)
SELECT
    'field_to_target_common_dimensions',
    count(*)
FROM (
    SELECT * FROM field_values
    EXCEPT
    SELECT * FROM target_values
) missing;

INSERT INTO lsm29_failure
WITH selection_values AS (
    SELECT DISTINCT
        field_event_key,
        workday_date,
        governorate_name,
        district_name,
        operational_supervisor_person_filter_label,
        field_team_person_filter_label,
        target_org_unit_name
    FROM lsm_work.lsm_field_intervention_selection
),
field_values AS (
    SELECT DISTINCT
        field_event_key,
        workday_date,
        governorate_name,
        district_name,
        operational_supervisor_person_filter_label,
        field_team_person_filter_label,
        target_org_unit_name
    FROM lsm_work.lsm_field_event_fact
    WHERE production_classification = 'production'
      AND event_role = 'breeding_source_inspection'
)
SELECT
    'selection_to_field_common_dimensions',
    count(*)
FROM (
    SELECT * FROM selection_values
    EXCEPT
    SELECT * FROM field_values
) missing;

INSERT INTO lsm29_failure
SELECT
    'target_export_null_ratio_semantics',
    count(*)
FROM (
    SELECT
        village_workday_status_key,
        sum(larval_positive_inspection_count)::numeric
            / NULLIF(sum(larval_answered_inspection_count), 0)
            AS larval_positivity_ratio,
        sum(intervention_recorded_inspection_count)::numeric
            / NULLIF(sum(breeding_source_inspection_count), 0)
            AS intervention_coverage_ratio,
        sum(positive_with_intervention_inspection_count)::numeric
            / NULLIF(sum(larval_positive_inspection_count), 0)
            AS positive_intervention_ratio
    FROM lsm_work.lsm_village_workday_status
    GROUP BY village_workday_status_key
) ratio
JOIN lsm_work.lsm_village_workday_status target
    USING (village_workday_status_key)
WHERE (
        target.larval_answered_inspection_count = 0
        AND ratio.larval_positivity_ratio IS NOT NULL
    )
   OR (
        target.breeding_source_inspection_count = 0
        AND ratio.intervention_coverage_ratio IS NOT NULL
    )
   OR (
        target.larval_positive_inspection_count = 0
        AND ratio.positive_intervention_ratio IS NOT NULL
    );

INSERT INTO lsm29_failure
SELECT
    'stored_target_ratio_columns',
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

\echo 'LSM29-01 target management query'
SELECT
    workday_date,
    operational_supervisor_person_filter_label,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE campaign_start_target_list_key IS NOT NULL
    ) AS campaign_start_locations,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE campaign_start_target_list_key IS NOT NULL
          AND target_cumulative_reached_flag = 1
    ) AS campaign_locations_reached,
    count(DISTINCT target_org_unit_uid) FILTER (
        WHERE assignment_daily_reported_flag = 1
    ) AS daily_locations_reached,
    sum(larval_positive_inspection_count)::numeric
        / NULLIF(sum(larval_answered_inspection_count), 0)
        AS larval_positivity_ratio,
    sum(positive_with_intervention_inspection_count)::numeric
        / NULLIF(sum(larval_positive_inspection_count), 0)
        AS positive_intervention_ratio
FROM lsm_work.lsm_village_workday_status
GROUP BY
    workday_date,
    operational_supervisor_person_filter_label
ORDER BY workday_date, operational_supervisor_person_filter_label;

\echo 'LSM29-02 exact field query'
SELECT
    workday_date,
    breeding_source_type_name,
    count(*) AS breeding_source_inspections,
    count(*) FILTER (WHERE larval_presence_flag)
        AS larval_positive_inspections,
    count(*) FILTER (
        WHERE intervention_type_item_count > 0
           OR COALESCE(temphos_ml, 0) > 0
           OR COALESCE(growth_regulator_grams, 0) > 0
    ) AS intervention_recorded_inspections,
    sum(temphos_ml) AS reported_temphos_ml,
    sum(growth_regulator_grams) AS reported_growth_regulator_grams
FROM lsm_work.lsm_field_event_fact
WHERE production_classification = 'production'
  AND event_role = 'breeding_source_inspection'
GROUP BY workday_date, breeding_source_type_name
ORDER BY workday_date, breeding_source_type_name;

\echo 'LSM29-03 intervention-selection query'
SELECT
    workday_date,
    intervention_type_name_en,
    intervention_type_name_ar,
    sum(selected_inspection_count) AS intervention_type_selections
FROM lsm_work.lsm_field_intervention_selection
GROUP BY
    workday_date,
    intervention_type_name_en,
    intervention_type_name_ar
ORDER BY workday_date, intervention_type_name_en;

\echo 'LSM29-04 blocking acceptance'
SELECT check_name, failure_count
FROM lsm29_failure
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
    FROM lsm29_failure
    WHERE failure_count <> 0;

    IF failed_checks IS NOT NULL THEN
        RAISE EXCEPTION
            'LSM field-management source acceptance failed: %',
            failed_checks;
    END IF;
END
$accept$;

ROLLBACK;
\timing off
