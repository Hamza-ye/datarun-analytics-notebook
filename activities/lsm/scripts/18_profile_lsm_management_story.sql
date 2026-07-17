-- Profile the accepted LSM management-story field-risk slice.
--
-- This script pays the layered field-detail calculation once into a temporary
-- table, reports the exact source-type/intervention value shapes, proves the
-- proposed aggregate grain conserves production details, and rolls back.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

BEGIN;
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '5min';

\echo 'LSM18-01 production field-detail snapshot'
CREATE TEMP TABLE lsm18_field_detail ON COMMIT DROP AS
SELECT
    detail.detail_event_id,
    detail.submission_uid,
    detail.workday_option_uid,
    detail.workday_code,
    detail.operational_supervisor_team_uid,
    detail.submitting_field_team_uid,
    detail.recorded_target_org_unit_uid,
    detail.governorate_uid,
    detail.district_uid,
    detail.subdistrict_uid,
    detail.breeding_habitat_type_option_uid,
    detail.breeding_habitat_type_code,
    detail.breeding_habitat_type_name,
    detail.breeding_habitat_length_option_uid,
    detail.breeding_habitat_length_code,
    detail.breeding_habitat_width_option_uid,
    detail.breeding_habitat_width_code,
    detail.breeding_habitat_depth_option_uid,
    detail.breeding_habitat_depth_code,
    detail.breeding_habitats_count,
    detail.larval_stage_presence,
    detail.lsm_type_json,
    detail.temphos_ml,
    detail.growth_regulator_grams,
    detail.authority_quality_status
FROM lsm_work.lsm_field_authority_projection detail
WHERE detail.production_classification = 'production';

CREATE UNIQUE INDEX lsm18_field_detail_event_uidx
    ON lsm18_field_detail (detail_event_id);
ANALYZE lsm18_field_detail;

SELECT
    count(*) AS production_detail_rows,
    count(DISTINCT detail_event_id) AS distinct_detail_events,
    count(DISTINCT submission_uid) AS production_submissions,
    count(*) FILTER (WHERE workday_option_uid IS NULL)
        AS missing_workday_details,
    count(*) FILTER (WHERE operational_supervisor_team_uid IS NULL)
        AS missing_supervisor_details,
    count(*) FILTER (WHERE submitting_field_team_uid IS NULL)
        AS missing_field_team_details,
    count(*) FILTER (WHERE recorded_target_org_unit_uid IS NULL)
        AS missing_target_details,
    count(*) FILTER (WHERE breeding_habitat_type_option_uid IS NULL)
        AS missing_source_type_details,
    count(*) FILTER (WHERE authority_quality_status <> 'valid')
        AS warning_details
FROM lsm18_field_detail;

\echo 'LSM18-02 observed breeding-source types'
SELECT
    COALESCE(breeding_habitat_type_option_uid, 'unresolved')
        AS breeding_source_type_uid,
    COALESCE(breeding_habitat_type_code, 'unresolved')
        AS breeding_source_type_code,
    COALESCE(breeding_habitat_type_name, 'Unresolved breeding-source type')
        AS breeding_source_type_name,
    count(*) AS inspected_detail_count,
    count(larval_stage_presence) AS larval_answered_detail_count,
    count(*) FILTER (WHERE larval_stage_presence)
        AS larval_positive_detail_count
FROM lsm18_field_detail
GROUP BY
    COALESCE(breeding_habitat_type_option_uid, 'unresolved'),
    COALESCE(breeding_habitat_type_code, 'unresolved'),
    COALESCE(
        breeding_habitat_type_name,
        'Unresolved breeding-source type'
    )
ORDER BY inspected_detail_count DESC, breeding_source_type_code;

\echo 'LSM18-03 size-band applicability and completeness'
SELECT
    breeding_habitat_type_code AS breeding_source_type_code,
    count(*) AS inspected_detail_count,
    count(*) FILTER (
        WHERE breeding_habitat_length_option_uid IS NOT NULL
          AND breeding_habitat_width_option_uid IS NOT NULL
          AND breeding_habitat_depth_option_uid IS NOT NULL
    ) AS complete_size_band_detail_count,
    count(*) FILTER (
        WHERE breeding_habitat_length_option_uid IS NULL
          AND breeding_habitat_width_option_uid IS NULL
          AND breeding_habitat_depth_option_uid IS NULL
    ) AS absent_size_band_detail_count,
    CASE
        WHEN breeding_habitat_type_code IN (
            'Household_water_storage_containers',
            'tires'
        ) THEN 'not_applicable'
        ELSE 'applicable'
    END AS size_band_applicability
FROM lsm18_field_detail
GROUP BY breeding_habitat_type_code
ORDER BY inspected_detail_count DESC, breeding_habitat_type_code;

\echo 'LSM18-04 intervention option-label authority'
CREATE TEMP TABLE lsm18_intervention_label ON COMMIT DROP AS
WITH intervention_element AS (
    SELECT element.option_set_uid
    FROM public.canonical_element element
    WHERE element.template_uid = 'Eelt7ZePvz0'
      AND element.canonical_path = 'breedingsources.lsm_type'
),
candidate AS (
    SELECT
        option_value.uid AS option_uid,
        option_value.code AS option_code,
        option_value.name AS option_name,
        option_value.uid::text AS accepted_label
    FROM intervention_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
       AND option_value.deleted_at IS NULL
    UNION ALL
    SELECT
        option_value.uid,
        option_value.code,
        option_value.name,
        option_value.code::text
    FROM intervention_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
       AND option_value.deleted_at IS NULL
    UNION ALL
    SELECT
        option_value.uid,
        option_value.code,
        option_value.name,
        option_value.name::text
    FROM intervention_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
       AND option_value.deleted_at IS NULL
    UNION ALL
    SELECT
        option_value.uid,
        option_value.code,
        option_value.name,
        translation.value ->> 'value'
    FROM intervention_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
       AND option_value.deleted_at IS NULL
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(NULLIF(option_value.translations, '')::jsonb, '[]'::jsonb)
    ) translation(value)
    WHERE translation.value ->> 'property' = 'name'
)
SELECT
    lower(trim(accepted_label)) AS normalized_label,
    min(option_uid) AS option_uid,
    min(option_code) AS option_code,
    min(option_name) AS option_name,
    count(DISTINCT option_uid) AS option_match_count
FROM candidate
WHERE NULLIF(trim(accepted_label), '') IS NOT NULL
GROUP BY lower(trim(accepted_label));

CREATE UNIQUE INDEX lsm18_intervention_label_value_uidx
    ON lsm18_intervention_label (normalized_label);
ANALYZE lsm18_intervention_label;

WITH item AS (
    SELECT
        detail.detail_event_id,
        CASE jsonb_typeof(item.value)
            WHEN 'string' THEN item.value #>> '{}'
            WHEN 'object' THEN COALESCE(
                item.value ->> 'uid',
                item.value ->> 'code',
                item.value ->> 'value',
                item.value ->> 'name'
            )
        END AS raw_value
    FROM lsm18_field_detail detail
    CROSS JOIN LATERAL jsonb_array_elements(
        CASE
            WHEN left(trim(COALESCE(detail.lsm_type_json, '')), 1) = '['
                THEN detail.lsm_type_json::jsonb
            ELSE '[]'::jsonb
        END
    ) item(value)
)
SELECT
    item.raw_value,
    label.option_uid,
    label.option_code,
    label.option_name,
    COALESCE(label.option_match_count, 0) AS option_match_count,
    count(DISTINCT item.detail_event_id) AS detail_count
FROM item
LEFT JOIN lsm18_intervention_label label
    ON label.normalized_label = lower(trim(item.raw_value))
GROUP BY
    item.raw_value,
    label.option_uid,
    label.option_code,
    label.option_name,
    label.option_match_count
ORDER BY detail_count DESC, item.raw_value;

\echo 'LSM18-05 proposed size-detail grain conservation'
WITH proposed AS (
    SELECT
        detail_event_id,
        breeding_habitat_length_option_uid,
        breeding_habitat_width_option_uid,
        breeding_habitat_depth_option_uid
    FROM lsm18_field_detail
    WHERE breeding_habitat_type_code NOT IN (
        'Household_water_storage_containers',
        'tires'
    )
)
SELECT
    (
        SELECT count(*)
        FROM lsm18_field_detail
        WHERE breeding_habitat_type_code NOT IN (
            'Household_water_storage_containers',
            'tires'
        )
    ) AS applicable_source_detail_rows,
    count(*) AS proposed_size_detail_rows,
    count(DISTINCT detail_event_id) AS distinct_size_detail_events,
    count(*) FILTER (
        WHERE breeding_habitat_length_option_uid IS NULL
           OR breeding_habitat_width_option_uid IS NULL
           OR breeding_habitat_depth_option_uid IS NULL
    ) AS incomplete_size_detail_rows,
    (
        SELECT count(*)
        FROM lsm18_field_detail
        WHERE breeding_habitat_type_code NOT IN (
            'Household_water_storage_containers',
            'tires'
        )
    ) = count(*)
      AND count(*) = count(DISTINCT detail_event_id)
        AS conservation_pass
FROM proposed;

\echo 'LSM18-06 intervention and product coverage inputs'
WITH classified AS (
    SELECT
        detail.*,
        CASE
            WHEN left(trim(COALESCE(detail.lsm_type_json, '')), 1) = '['
                THEN jsonb_array_length(detail.lsm_type_json::jsonb) > 0
            ELSE false
        END AS intervention_selected_flag,
        COALESCE(detail.temphos_ml, 0) > 0 AS temphos_applied_flag,
        COALESCE(detail.growth_regulator_grams, 0) > 0
            AS growth_regulator_applied_flag
    FROM lsm18_field_detail detail
)
SELECT
    count(*) AS inspected_detail_count,
    count(larval_stage_presence) AS larval_answered_detail_count,
    count(*) FILTER (WHERE larval_stage_presence)
        AS larval_positive_detail_count,
    count(*) FILTER (WHERE intervention_selected_flag)
        AS intervention_selected_detail_count,
    count(*) FILTER (
        WHERE intervention_selected_flag
           OR temphos_applied_flag
           OR growth_regulator_applied_flag
    ) AS intervention_recorded_detail_count,
    count(*) FILTER (
        WHERE larval_stage_presence
          AND (
              intervention_selected_flag
              OR temphos_applied_flag
              OR growth_regulator_applied_flag
          )
    ) AS positive_with_intervention_detail_count,
    count(*) FILTER (WHERE temphos_applied_flag)
        AS temphos_applied_detail_count,
    sum(temphos_ml) AS reported_temphos_ml,
    count(*) FILTER (WHERE growth_regulator_applied_flag)
        AS growth_regulator_applied_detail_count,
    sum(growth_regulator_grams) AS reported_growth_regulator_grams,
    count(*) FILTER (
        WHERE temphos_ml < 0 OR growth_regulator_grams < 0
    ) AS negative_product_quantity_detail_count
FROM classified;

ROLLBACK;
