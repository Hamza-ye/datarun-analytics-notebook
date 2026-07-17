-- Check the accepted LSM field-risk and field-intervention serving slice.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

BEGIN;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '5min';

CREATE TEMP TABLE lsm20_field_detail ON COMMIT DROP AS
SELECT
    detail.field_detail_key,
    detail.breeding_habitat_type_code,
    detail.breeding_habitat_length_option_uid,
    detail.breeding_habitat_width_option_uid,
    detail.breeding_habitat_depth_option_uid,
    detail.larval_stage_presence,
    detail.temphos_ml,
    detail.growth_regulator_grams
FROM lsm_work.lsm_field_authority_projection detail
WHERE detail.production_classification = 'production';

CREATE UNIQUE INDEX lsm20_field_detail_key_uidx
    ON lsm20_field_detail (field_detail_key);
ANALYZE lsm20_field_detail;

DO $check$
DECLARE
    mismatch_count bigint;
BEGIN
    SELECT count(*) INTO mismatch_count
    FROM (
        SELECT field_risk_response_key
        FROM lsm_work.lsm_field_risk_response_workday
        GROUP BY field_risk_response_key
        HAVING count(*) <> 1
    ) duplicate;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'field-risk serving key is not unique';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM lsm_work.lsm_field_risk_response_workday risk
    WHERE inspected_detail_count < 1
       OR larval_presence_answered_detail_count > inspected_detail_count
       OR larval_positive_detail_count >
          larval_presence_answered_detail_count
       OR intervention_selected_detail_count > inspected_detail_count
       OR intervention_recorded_detail_count > inspected_detail_count
       OR positive_with_intervention_detail_count >
          larval_positive_detail_count
       OR temphos_applied_detail_count > inspected_detail_count
       OR growth_regulator_applied_detail_count > inspected_detail_count;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'field-risk row violates count bounds';
    END IF;

    WITH source AS (
        SELECT
            count(*) AS inspected_detail_count,
            count(detail.larval_stage_presence)
                AS larval_presence_answered_detail_count,
            count(*) FILTER (WHERE detail.larval_stage_presence)
                AS larval_positive_detail_count,
            sum(detail.temphos_ml) AS reported_temphos_ml,
            sum(detail.growth_regulator_grams)
                AS reported_growth_regulator_grams
        FROM lsm20_field_detail detail
    ),
    serving AS (
        SELECT
            sum(risk.inspected_detail_count) AS inspected_detail_count,
            sum(risk.larval_presence_answered_detail_count)
                AS larval_presence_answered_detail_count,
            sum(risk.larval_positive_detail_count)
                AS larval_positive_detail_count,
            sum(risk.reported_temphos_ml) AS reported_temphos_ml,
            sum(risk.reported_growth_regulator_grams)
                AS reported_growth_regulator_grams
        FROM lsm_work.lsm_field_risk_response_workday risk
    )
    SELECT count(*) INTO mismatch_count
    FROM source
    CROSS JOIN serving
    WHERE source.inspected_detail_count IS DISTINCT FROM
              serving.inspected_detail_count
       OR source.larval_presence_answered_detail_count IS DISTINCT FROM
              serving.larval_presence_answered_detail_count
       OR source.larval_positive_detail_count IS DISTINCT FROM
              serving.larval_positive_detail_count
       OR source.reported_temphos_ml IS DISTINCT FROM
              serving.reported_temphos_ml
       OR source.reported_growth_regulator_grams IS DISTINCT FROM
              serving.reported_growth_regulator_grams;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'field-risk serving totals do not conserve field authority';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM (
        SELECT
            field_risk_response_key,
            intervention_category_code
        FROM lsm_work.lsm_field_intervention_category_workday_dashboard
        GROUP BY
            field_risk_response_key,
            intervention_category_code
        HAVING count(*) <> 1
    ) duplicate;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'intervention companion key is not unique';
    END IF;

    WITH json_count AS (
        SELECT
            risk.field_risk_response_key,
            category.key AS intervention_category_code,
            (category.value ->> 'detail_count')::bigint
                AS intervention_detail_count,
            (
                category.value ->> 'larval_positive_detail_count'
            )::bigint AS larval_positive_intervention_detail_count
        FROM lsm_work.lsm_field_risk_response_workday risk
        CROSS JOIN LATERAL jsonb_each(
            risk.intervention_category_counts_json
        ) category
    )
    SELECT count(*) INTO mismatch_count
    FROM json_count expected
    FULL JOIN
        lsm_work.lsm_field_intervention_category_workday_dashboard actual
        USING (field_risk_response_key, intervention_category_code)
    WHERE expected.intervention_detail_count IS DISTINCT FROM
              actual.intervention_detail_count
       OR expected.larval_positive_intervention_detail_count IS DISTINCT FROM
              actual.larval_positive_intervention_detail_count;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'intervention companion does not preserve materialized counts';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM lsm_work.lsm_field_intervention_category_workday_dashboard intervention
    WHERE intervention.intervention_type_display_name IS NULL
       OR CASE intervention.intervention_category_code
            WHEN 'temporary' THEN
                intervention.intervention_type_display_name <>
                    'Temporary Source Management (Drainage)'
            WHEN 'permanent' THEN
                intervention.intervention_type_display_name <>
                    'Permanent Source Management (Filling/Removal)'
            WHEN 'larviciding' THEN
                intervention.intervention_type_display_name <>
                    'Larvicide Application'
            ELSE false
          END;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'intervention type presentation label is missing or incorrect';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM information_schema.columns column_metadata
    WHERE column_metadata.table_schema = 'lsm_work'
      AND column_metadata.table_name =
          'lsm_field_intervention_category_workday_dashboard'
      AND column_metadata.column_name IN (
          'reported_breeding_habitat_count',
          'larval_presence_answered_detail_count',
          'larval_positive_detail_count',
          'reported_temphos_ml',
          'reported_growth_regulator_grams'
      );

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'intervention companion exposes multiplicable direct measures';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM lsm_work.lsm_field_risk_response_workday_dashboard risk
    WHERE (
            risk.operational_supervisor_team_uid IS NOT NULL
        AND risk.operational_supervisor_person_filter_label IS NULL
    ) OR (
            risk.field_team_uid IS NOT NULL
        AND risk.field_team_person_filter_label IS NULL
    );

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'field-risk dashboard row lacks a conformed person filter label';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM lsm_work.lsm_field_risk_response_workday risk
    JOIN (
        SELECT workday_option_uid, min(workday_date) AS workday_date
        FROM lsm_work.lsm_field_progress_workday
        WHERE workday_option_uid IS NOT NULL
        GROUP BY workday_option_uid
        HAVING count(DISTINCT workday_date) = 1
    ) accepted
        ON accepted.workday_option_uid = risk.workday_option_uid
    WHERE risk.workday_date IS DISTINCT FROM accepted.workday_date;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'field-risk workday differs from the accepted field-progress axis';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM (
        SELECT breeding_source_size_detail_key
        FROM lsm_work.lsm_breeding_source_size_detail
        GROUP BY breeding_source_size_detail_key
        HAVING count(*) <> 1
    ) duplicate;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'breeding-source size serving key is not unique';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM lsm_work.lsm_breeding_source_size_detail size_profile
    WHERE size_profile.inspected_detail_count < 1
       OR size_profile.size_band_status <> 'complete'
       OR size_profile.length_band_axis_label IS NULL
       OR size_profile.width_band_axis_label IS NULL
       OR size_profile.length_band_sort_order NOT BETWEEN 1 AND 3
       OR size_profile.width_band_sort_order NOT BETWEEN 1 AND 3
       OR size_profile.depth_band_sort_order NOT BETWEEN 1 AND 3;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'breeding-source size serving contains incomplete size bands';
    END IF;

    WITH source AS (
        SELECT count(*) AS inspected_detail_count
        FROM lsm20_field_detail detail
        WHERE detail.breeding_habitat_type_code NOT IN (
              'Household_water_storage_containers',
              'tires'
          )
    ),
    serving AS (
        SELECT sum(inspected_detail_count) AS inspected_detail_count
        FROM lsm_work.lsm_breeding_source_size_detail
    )
    SELECT count(*) INTO mismatch_count
    FROM source
    CROSS JOIN serving
    WHERE source.inspected_detail_count IS DISTINCT FROM
          serving.inspected_detail_count;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'breeding-source size serving does not conserve applicable inspections';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM lsm20_field_detail detail
    WHERE (
          (
              detail.breeding_habitat_type_code IN (
                  'Household_water_storage_containers',
                  'tires'
              )
              AND (
                  detail.breeding_habitat_length_option_uid IS NOT NULL
                  OR detail.breeding_habitat_width_option_uid IS NOT NULL
                  OR detail.breeding_habitat_depth_option_uid IS NOT NULL
              )
          )
          OR (
              detail.breeding_habitat_type_code NOT IN (
                  'Household_water_storage_containers',
                  'tires'
              )
              AND (
                  detail.breeding_habitat_length_option_uid IS NULL
                  OR detail.breeding_habitat_width_option_uid IS NULL
                  OR detail.breeding_habitat_depth_option_uid IS NULL
              )
          )
      );

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'breeding-source size applicability differs from the active form branch';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM information_schema.columns column_metadata
    WHERE column_metadata.table_schema = 'lsm_work'
      AND column_metadata.table_name =
          'lsm_breeding_source_size_detail_dashboard'
      AND column_metadata.column_name IN (
          'production_submission_count',
          'larval_positive_detail_count',
          'intervention_recorded_detail_count',
          'reported_temphos_ml',
          'reported_growth_regulator_grams'
      );

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'breeding-source size companion exposes unrelated measures';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM lsm_work.lsm_breeding_source_size_detail_dashboard size_profile
    WHERE size_profile.operational_supervisor_person_filter_label IS NULL
       OR size_profile.field_team_person_filter_label IS NULL;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'breeding-source size dashboard lacks conformed person labels';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM lsm_work.lsm_breeding_source_size_detail size_profile
    JOIN (
        SELECT workday_option_uid, min(workday_date) AS workday_date
        FROM lsm_work.lsm_field_progress_workday
        WHERE workday_option_uid IS NOT NULL
        GROUP BY workday_option_uid
        HAVING count(DISTINCT workday_date) = 1
    ) accepted
        ON accepted.workday_option_uid = size_profile.workday_option_uid
    WHERE size_profile.workday_date IS DISTINCT FROM accepted.workday_date;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION
            'breeding-source size workday differs from the accepted field-progress axis';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM (
        SELECT
            (SELECT count(*)
             FROM lsm_work.lsm_field_progress_workday_dashboard) AS base_rows,
            (SELECT count(*)
             FROM lsm_work.lsm_campaign_pulse_workday_dashboard) AS pulse_rows
    ) comparison
    WHERE comparison.base_rows <> comparison.pulse_rows;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'campaign pulse changed field-progress row count';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM (
        SELECT campaign_pulse_workday_key
        FROM lsm_work.lsm_campaign_pulse_workday_dashboard
        GROUP BY campaign_pulse_workday_key
        HAVING count(*) <> 1
    ) duplicate;

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'campaign pulse key is not unique';
    END IF;

    SELECT count(*) INTO mismatch_count
    FROM lsm_work.lsm_campaign_pulse_workday_dashboard pulse
    WHERE (
            pulse.operational_supervisor_team_uid IS NOT NULL
        AND pulse.operational_supervisor_person_filter_label IS NULL
    ) OR (
            pulse.field_team_uid IS NOT NULL
        AND pulse.field_team_person_filter_label IS NULL
    );

    IF mismatch_count <> 0 THEN
        RAISE EXCEPTION 'campaign pulse lacks a conformed filter label';
    END IF;
END
$check$;

SELECT
    count(*) AS field_risk_rows,
    sum(inspected_detail_count) AS inspected_detail_count,
    sum(larval_positive_detail_count) AS larval_positive_detail_count,
    sum(positive_with_intervention_detail_count)
        AS positive_with_intervention_detail_count,
    sum(temphos_applied_detail_count) AS temphos_applied_detail_count,
    sum(reported_temphos_ml) AS reported_temphos_ml,
    sum(growth_regulator_applied_detail_count)
        AS growth_regulator_applied_detail_count,
    sum(reported_growth_regulator_grams)
        AS reported_growth_regulator_grams,
    sum(unresolved_intervention_category_count)
        AS unresolved_intervention_category_count,
    count(*) FILTER (WHERE metric_quality_status <> 'valid')
        AS warning_rows
FROM lsm_work.lsm_field_risk_response_workday;

SELECT
    intervention_category_code,
    min(intervention_type_display_name) AS intervention_type,
    sum(intervention_detail_count) AS intervention_detail_count,
    sum(larval_positive_intervention_detail_count)
        AS larval_positive_intervention_detail_count
FROM lsm_work.lsm_field_intervention_category_workday_dashboard
GROUP BY intervention_category_code
ORDER BY intervention_detail_count DESC, intervention_category_code;

SELECT
    count(*) AS size_profile_rows,
    sum(inspected_detail_count) AS size_applicable_inspections,
    count(DISTINCT length_band_option_uid) AS length_bands,
    count(DISTINCT width_band_option_uid) AS width_bands,
    count(DISTINCT depth_band_option_uid) AS depth_bands,
    count(*) FILTER (WHERE metric_quality_status <> 'valid')
        AS warning_rows
FROM lsm_work.lsm_breeding_source_size_detail;

SELECT
    length_band_axis_label,
    width_band_axis_label,
    sum(inspected_detail_count) AS inspected_detail_count
FROM lsm_work.lsm_breeding_source_size_detail
GROUP BY
    length_band_axis_label,
    width_band_axis_label,
    length_band_sort_order,
    width_band_sort_order
ORDER BY
    length_band_sort_order,
    width_band_sort_order;

SELECT
    workday_date,
    sum(cumulative_snapshot_target_count)
        AS cumulative_snapshot_targets,
    sum(go_live_target_count) AS go_live_snapshot_targets,
    round(
        100 * sum(cumulative_snapshot_target_count)::numeric
        / NULLIF(sum(go_live_target_count), 0),
        2
    ) AS cumulative_snapshot_progress_percent,
    sum(daily_distinct_target_count) AS daily_targets_worked,
    count(DISTINCT field_team_uid) FILTER (
        WHERE field_reporting_team_flag
    ) AS field_teams_reporting,
    count(DISTINCT field_team_uid) FILTER (
        WHERE configured_current_team_flag
    ) AS configured_field_teams,
    count(DISTINCT field_team_uid) FILTER (
        WHERE supervisor_reported_team_flag
    ) AS teams_with_supervisor_report,
    max(latest_progress_reporting_time) AS latest_progress_reporting_time
FROM lsm_work.lsm_campaign_pulse_workday_dashboard
WHERE campaign_observed_workday_flag
GROUP BY workday_date
ORDER BY workday_date;

ROLLBACK;
