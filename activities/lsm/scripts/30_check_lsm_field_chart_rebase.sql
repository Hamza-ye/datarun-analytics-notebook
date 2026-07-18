-- Accept the direct-source replacement for the existing field dashboard charts.
--
-- This is a read-only migration gate. It compares every additive field-output
-- group used by F04, the exact field-risk grain used by FR01-FR04/FR06-FR10,
-- the intervention bridge used by FR05, and the categorical size cells used by
-- FR11. Zero-only rows from the old configured-team axis are ignored because
-- target zero-state reporting belongs to lsm_village_workday_status. Direct-
-- only groups are allowed: the accepted exact fact can be fresher than an old
-- materialization being replaced. Every old nonzero value must still exist and
-- match in the direct source.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '2min';

CREATE TEMP TABLE lsm30_failure (
    check_name text PRIMARY KEY,
    failure_count bigint NOT NULL
) ON COMMIT DROP;

INSERT INTO lsm30_failure
WITH old_output AS (
    SELECT
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        governorate_uid,
        district_uid,
        sum(breeding_source_detail_count)
            AS breeding_source_inspections,
        sum(reported_breeding_habitat_count)
            AS reported_breeding_sources,
        sum(indoor_lsm_detail_count) AS indoor_lsm_inspections,
        sum(sample_collected_detail_count)
            AS sample_collected_inspections,
        sum(larval_presence_answered_detail_count)
            AS larval_result_inspections,
        sum(larval_positive_detail_count)
            AS larval_positive_inspections
    FROM lsm_work.lsm_field_progress_workday
    GROUP BY
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        governorate_uid,
        district_uid
    HAVING
        sum(breeding_source_detail_count) <> 0
        OR sum(reported_breeding_habitat_count) <> 0
        OR sum(indoor_lsm_detail_count) <> 0
        OR sum(sample_collected_detail_count) <> 0
        OR sum(larval_presence_answered_detail_count) <> 0
        OR sum(larval_positive_detail_count) <> 0
),
direct_output AS (
    SELECT
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        governorate_uid,
        district_uid,
        count(*) AS breeding_source_inspections,
        COALESCE(sum(reported_breeding_source_count), 0)
            AS reported_breeding_sources,
        count(*) FILTER (WHERE indoor_lsm_flag)
            AS indoor_lsm_inspections,
        count(*) FILTER (WHERE larval_sample_collected_flag)
            AS sample_collected_inspections,
        count(larval_presence_flag) AS larval_result_inspections,
        count(*) FILTER (WHERE larval_presence_flag)
            AS larval_positive_inspections
    FROM lsm_work.lsm_field_event_fact
    WHERE production_classification = 'production'
      AND event_role = 'breeding_source_inspection'
    GROUP BY
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        governorate_uid,
        district_uid
),
comparison AS (
    SELECT
        old_output.workday_option_uid AS old_key,
        direct_output.workday_option_uid AS direct_key,
        old_output.breeding_source_inspections
            AS old_breeding_source_inspections,
        direct_output.breeding_source_inspections
            AS direct_breeding_source_inspections,
        old_output.reported_breeding_sources
            AS old_reported_breeding_sources,
        direct_output.reported_breeding_sources
            AS direct_reported_breeding_sources,
        old_output.indoor_lsm_inspections
            AS old_indoor_lsm_inspections,
        direct_output.indoor_lsm_inspections
            AS direct_indoor_lsm_inspections,
        old_output.sample_collected_inspections
            AS old_sample_collected_inspections,
        direct_output.sample_collected_inspections
            AS direct_sample_collected_inspections,
        old_output.larval_result_inspections
            AS old_larval_result_inspections,
        direct_output.larval_result_inspections
            AS direct_larval_result_inspections,
        old_output.larval_positive_inspections
            AS old_larval_positive_inspections,
        direct_output.larval_positive_inspections
            AS direct_larval_positive_inspections
    FROM old_output
    FULL JOIN direct_output
        ON concat_ws(
            '|',
            COALESCE(direct_output.workday_option_uid, '<NULL>'),
            COALESCE(
                direct_output.operational_supervisor_team_uid,
                '<NULL>'
            ),
            COALESCE(direct_output.field_team_uid, '<NULL>'),
            COALESCE(direct_output.governorate_uid, '<NULL>'),
            COALESCE(direct_output.district_uid, '<NULL>')
        ) = concat_ws(
            '|',
            COALESCE(old_output.workday_option_uid, '<NULL>'),
            COALESCE(
                old_output.operational_supervisor_team_uid,
                '<NULL>'
            ),
            COALESCE(old_output.field_team_uid, '<NULL>'),
            COALESCE(old_output.governorate_uid, '<NULL>'),
            COALESCE(old_output.district_uid, '<NULL>')
        )
)
SELECT
    'old_field_output_preserved_in_direct',
    count(*)
FROM comparison
WHERE old_key IS NOT NULL
  AND (
        direct_key IS NULL
     OR old_breeding_source_inspections
            IS DISTINCT FROM direct_breeding_source_inspections
     OR old_reported_breeding_sources
            IS DISTINCT FROM direct_reported_breeding_sources
     OR old_indoor_lsm_inspections
            IS DISTINCT FROM direct_indoor_lsm_inspections
     OR old_sample_collected_inspections
            IS DISTINCT FROM direct_sample_collected_inspections
     OR old_larval_result_inspections
            IS DISTINCT FROM direct_larval_result_inspections
     OR old_larval_positive_inspections
            IS DISTINCT FROM direct_larval_positive_inspections
  );

INSERT INTO lsm30_failure
WITH direct_risk AS (
    SELECT
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        breeding_source_type_option_uid,
        count(*) AS inspected_detail_count,
        count(reported_breeding_source_count)
            AS reported_habitat_answered_detail_count,
        sum(reported_breeding_source_count)
            AS reported_breeding_habitat_count,
        count(larval_presence_flag)
            AS larval_presence_answered_detail_count,
        count(*) FILTER (WHERE larval_presence_flag)
            AS larval_positive_detail_count,
        count(*) FILTER (WHERE intervention_type_item_count > 0)
            AS intervention_selected_detail_count,
        count(*) FILTER (
            WHERE intervention_type_item_count > 0
               OR COALESCE(temphos_ml, 0) > 0
               OR COALESCE(growth_regulator_grams, 0) > 0
        ) AS intervention_recorded_detail_count,
        count(*) FILTER (
            WHERE larval_presence_flag
              AND (
                  intervention_type_item_count > 0
                  OR COALESCE(temphos_ml, 0) > 0
                  OR COALESCE(growth_regulator_grams, 0) > 0
              )
        ) AS positive_with_intervention_detail_count,
        count(*) FILTER (WHERE COALESCE(temphos_ml, 0) > 0)
            AS temphos_applied_detail_count,
        sum(temphos_ml) AS reported_temphos_ml,
        count(*) FILTER (
            WHERE COALESCE(growth_regulator_grams, 0) > 0
        ) AS growth_regulator_applied_detail_count,
        sum(growth_regulator_grams)
            AS reported_growth_regulator_grams
    FROM lsm_work.lsm_field_event_fact
    WHERE production_classification = 'production'
      AND event_role = 'breeding_source_inspection'
    GROUP BY
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        breeding_source_type_option_uid
),
comparison AS (
    SELECT
        old.field_risk_response_key,
        direct.workday_option_uid AS direct_key
    FROM lsm_work.lsm_field_risk_response_workday old
    FULL JOIN direct_risk direct
        ON concat_ws(
            '|',
            COALESCE(direct.workday_option_uid, '<NULL>'),
            COALESCE(
                direct.operational_supervisor_team_uid,
                '<NULL>'
            ),
            COALESCE(direct.field_team_uid, '<NULL>'),
            COALESCE(direct.target_org_unit_uid, '<NULL>'),
            COALESCE(direct.governorate_uid, '<NULL>'),
            COALESCE(direct.district_uid, '<NULL>'),
            COALESCE(direct.subdistrict_uid, '<NULL>'),
            COALESCE(
                direct.breeding_source_type_option_uid,
                '<NULL>'
            )
        ) = concat_ws(
            '|',
            COALESCE(old.workday_option_uid, '<NULL>'),
            COALESCE(
                old.operational_supervisor_team_uid,
                '<NULL>'
            ),
            COALESCE(old.field_team_uid, '<NULL>'),
            COALESCE(old.target_org_unit_uid, '<NULL>'),
            COALESCE(old.governorate_uid, '<NULL>'),
            COALESCE(old.district_uid, '<NULL>'),
            COALESCE(old.subdistrict_uid, '<NULL>'),
            COALESCE(
                old.breeding_source_type_option_uid,
                '<NULL>'
            )
        )
    WHERE old.field_risk_response_key IS NULL
       OR direct.workday_option_uid IS NULL
       OR direct.inspected_detail_count
            IS DISTINCT FROM old.inspected_detail_count
       OR direct.reported_habitat_answered_detail_count
            IS DISTINCT FROM old.reported_habitat_answered_detail_count
       OR direct.reported_breeding_habitat_count
            IS DISTINCT FROM old.reported_breeding_habitat_count
       OR direct.larval_presence_answered_detail_count
            IS DISTINCT FROM old.larval_presence_answered_detail_count
       OR direct.larval_positive_detail_count
            IS DISTINCT FROM old.larval_positive_detail_count
       OR direct.intervention_selected_detail_count
            IS DISTINCT FROM old.intervention_selected_detail_count
       OR direct.intervention_recorded_detail_count
            IS DISTINCT FROM old.intervention_recorded_detail_count
       OR direct.positive_with_intervention_detail_count
            IS DISTINCT FROM old.positive_with_intervention_detail_count
       OR direct.temphos_applied_detail_count
            IS DISTINCT FROM old.temphos_applied_detail_count
       OR direct.reported_temphos_ml
            IS DISTINCT FROM old.reported_temphos_ml
       OR direct.growth_regulator_applied_detail_count
            IS DISTINCT FROM old.growth_regulator_applied_detail_count
       OR direct.reported_growth_regulator_grams
            IS DISTINCT FROM old.reported_growth_regulator_grams
)
SELECT 'field_risk_exact_group_equivalence', count(*)
FROM comparison;

INSERT INTO lsm30_failure
WITH old_selection AS (
    SELECT
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        breeding_source_type_option_uid,
        intervention_category_code AS intervention_type_code,
        sum(intervention_detail_count) AS inspection_count
    FROM lsm_work.lsm_field_intervention_category_workday_dashboard
    GROUP BY
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        breeding_source_type_option_uid,
        intervention_category_code
),
direct_selection AS (
    SELECT
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        breeding_source_type_option_uid,
        intervention_type_code,
        sum(selected_inspection_count) AS inspection_count
    FROM lsm_work.lsm_field_intervention_selection
    GROUP BY
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        breeding_source_type_option_uid,
        intervention_type_code
)
SELECT
    'intervention_selection_exact_group_equivalence',
    count(*)
FROM old_selection
FULL JOIN direct_selection USING (
    workday_option_uid,
    operational_supervisor_team_uid,
    field_team_uid,
    target_org_unit_uid,
    governorate_uid,
    district_uid,
    subdistrict_uid,
    breeding_source_type_option_uid,
    intervention_type_code
)
WHERE old_selection.inspection_count
      IS DISTINCT FROM direct_selection.inspection_count;

INSERT INTO lsm30_failure
WITH old_size AS (
    SELECT
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        length_band_axis_label,
        width_band_axis_label,
        count(*) AS inspection_count
    FROM lsm_work.lsm_breeding_source_size_detail
    WHERE length_band_axis_label IS NOT NULL
      AND width_band_axis_label IS NOT NULL
    GROUP BY
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        length_band_axis_label,
        width_band_axis_label
),
direct_size AS (
    SELECT
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        CASE breeding_source_length_code
            WHEN 'less than_one_meter' THEN '1 · Under 1 m'
            WHEN 'less_than_one_meter' THEN '1 · Under 1 m'
            WHEN 'one_to_ten_meters' THEN '2 · 1–10 m'
            WHEN 'greater_than_ten_meters' THEN '3 · Over 10 m'
        END AS length_band_axis_label,
        CASE breeding_source_width_code
            WHEN 'less_than_one_meter' THEN '1 · Under 1 m'
            WHEN 'one_to_ten_meters' THEN '2 · 1–10 m'
            WHEN 'greater_than_ten_meters' THEN '3 · Over 10 m'
        END AS width_band_axis_label,
        count(*) AS inspection_count
    FROM lsm_work.lsm_field_event_fact
    WHERE production_classification = 'production'
      AND event_role = 'breeding_source_inspection'
      AND breeding_source_type_code NOT IN (
          'Household_water_storage_containers',
          'tires'
      )
      AND breeding_source_length_code IN (
          'less than_one_meter',
          'less_than_one_meter',
          'one_to_ten_meters',
          'greater_than_ten_meters'
      )
      AND breeding_source_width_code IN (
          'less_than_one_meter',
          'one_to_ten_meters',
          'greater_than_ten_meters'
      )
    GROUP BY
        workday_option_uid,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        governorate_uid,
        district_uid,
        subdistrict_uid,
        length_band_axis_label,
        width_band_axis_label
)
SELECT
    'old_field_size_cells_preserved_in_direct',
    count(*)
FROM old_size
FULL JOIN direct_size USING (
    workday_option_uid,
    operational_supervisor_team_uid,
    field_team_uid,
    target_org_unit_uid,
    governorate_uid,
    district_uid,
    subdistrict_uid,
    length_band_axis_label,
    width_band_axis_label
)
WHERE old_size.inspection_count IS NOT NULL
  AND old_size.inspection_count
      IS DISTINCT FROM direct_size.inspection_count;

\echo 'LSM30-01 direct chart query response plans'
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT
    workday_date,
    breeding_source_type_name,
    count(*) AS breeding_source_inspections,
    count(larval_presence_flag) AS larval_result_inspections,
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
GROUP BY workday_date, breeding_source_type_name;

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT
    workday_date,
    intervention_type_code,
    sum(selected_inspection_count) AS intervention_type_selections
FROM lsm_work.lsm_field_intervention_selection
GROUP BY workday_date, intervention_type_code;

\echo 'LSM30-02 blocking acceptance'
SELECT check_name, failure_count
FROM lsm30_failure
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
    FROM lsm30_failure
    WHERE failure_count <> 0;

    IF failed_checks IS NOT NULL THEN
        RAISE EXCEPTION
            'LSM direct field-chart rebase acceptance failed: %',
            failed_checks;
    END IF;
END
$accept$;

ROLLBACK;
\timing off
