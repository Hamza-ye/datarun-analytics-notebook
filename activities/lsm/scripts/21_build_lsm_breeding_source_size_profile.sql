-- Build the bounded LSM breeding-source size profile.
--
-- This companion keeps categorical length/width/depth observations out of the
-- accepted field-risk grain, whose per-group submission count is non-additive.
-- It exposes one additive inspection count and the five dashboard dimensions.

\set ON_ERROR_STOP on
\pset pager off

BEGIN;
SET LOCAL statement_timeout = '5min';

CREATE SCHEMA IF NOT EXISTS lsm_work;

DROP VIEW IF EXISTS
    lsm_work.lsm_breeding_source_size_detail_dashboard;
DROP MATERIALIZED VIEW IF EXISTS
    lsm_work.lsm_breeding_source_size_detail;
DROP VIEW IF EXISTS
    lsm_work.lsm_breeding_source_size_detail_source;

CREATE OR REPLACE VIEW
lsm_work.lsm_breeding_source_size_detail_source AS
WITH workday_option AS (
    SELECT DISTINCT
        option_value.uid AS workday_option_uid,
        option_value.code AS workday_code,
        option_value.name AS workday_name,
        option_value.sort_order AS workday_sort_order
    FROM public.canonical_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
       AND option_value.deleted_at IS NULL
    WHERE element.template_uid = 'Eelt7ZePvz0'
      AND lower(element.safe_name) = 'workdays'
),
classified AS MATERIALIZED (
    SELECT
        detail.field_detail_key,
        detail.activity_uid,
        detail.template_uid,
        detail.workday_option_uid,
        COALESCE(detail.workday_code, workday.workday_code)
            AS workday_code,
        workday.workday_name,
        workday.workday_sort_order,
        CASE
            WHEN workday.workday_sort_order IS NOT NULL
                THEN activity.start_date::date
                     + workday.workday_sort_order::integer - 1
        END AS workday_date,
        detail.operational_supervisor_team_uid,
        detail.operational_supervisor_team_code,
        detail.operational_supervisor_team_name,
        detail.recorded_team_uid AS field_team_uid,
        detail.recorded_team_code AS field_team_code,
        detail.recorded_team_name AS field_team_name,
        detail.recorded_target_org_unit_uid AS target_org_unit_uid,
        detail.recorded_target_org_unit_code AS target_org_unit_code,
        detail.recorded_target_org_unit_name AS target_org_unit_name,
        detail.governorate_uid,
        detail.governorate_code,
        detail.governorate_name,
        detail.district_uid,
        detail.district_code,
        detail.district_name,
        detail.subdistrict_uid,
        detail.subdistrict_code,
        detail.subdistrict_name,
        detail.breeding_habitat_length_option_uid
            AS length_band_option_uid,
        detail.breeding_habitat_length_code AS length_band_code,
        CASE detail.breeding_habitat_length_code
            WHEN 'less than_one_meter' THEN 'Under 1 m'
            WHEN 'less_than_one_meter' THEN 'Under 1 m'
            WHEN 'one_to_ten_meters' THEN '1–10 m'
            WHEN 'greater_than_ten_meters' THEN 'Over 10 m'
        END AS length_band_name,
        CASE detail.breeding_habitat_length_code
            WHEN 'less than_one_meter' THEN '1 · Under 1 m'
            WHEN 'less_than_one_meter' THEN '1 · Under 1 m'
            WHEN 'one_to_ten_meters' THEN '2 · 1–10 m'
            WHEN 'greater_than_ten_meters' THEN '3 · Over 10 m'
        END AS length_band_axis_label,
        CASE detail.breeding_habitat_length_code
            WHEN 'less than_one_meter' THEN 1
            WHEN 'less_than_one_meter' THEN 1
            WHEN 'one_to_ten_meters' THEN 2
            WHEN 'greater_than_ten_meters' THEN 3
        END AS length_band_sort_order,
        detail.breeding_habitat_width_option_uid
            AS width_band_option_uid,
        detail.breeding_habitat_width_code AS width_band_code,
        CASE detail.breeding_habitat_width_code
            WHEN 'less_than_one_meter' THEN 'Under 1 m'
            WHEN 'one_to_ten_meters' THEN '1–10 m'
            WHEN 'greater_than_ten_meters' THEN 'Over 10 m'
        END AS width_band_name,
        CASE detail.breeding_habitat_width_code
            WHEN 'less_than_one_meter' THEN '1 · Under 1 m'
            WHEN 'one_to_ten_meters' THEN '2 · 1–10 m'
            WHEN 'greater_than_ten_meters' THEN '3 · Over 10 m'
        END AS width_band_axis_label,
        CASE detail.breeding_habitat_width_code
            WHEN 'less_than_one_meter' THEN 1
            WHEN 'one_to_ten_meters' THEN 2
            WHEN 'greater_than_ten_meters' THEN 3
        END AS width_band_sort_order,
        detail.breeding_habitat_depth_option_uid
            AS depth_band_option_uid,
        detail.breeding_habitat_depth_code AS depth_band_code,
        CASE detail.breeding_habitat_depth_code
            WHEN 'less_than_half_meter' THEN 'Under 0.5 m'
            WHEN 'half_to_two_meter' THEN '0.5–2 m'
            WHEN 'greater_than_two_meter' THEN 'Over 2 m'
        END AS depth_band_name,
        CASE detail.breeding_habitat_depth_code
            WHEN 'less_than_half_meter' THEN 1
            WHEN 'half_to_two_meter' THEN 2
            WHEN 'greater_than_two_meter' THEN 3
        END AS depth_band_sort_order,
        CASE
            WHEN detail.breeding_habitat_length_option_uid IS NOT NULL
             AND detail.breeding_habitat_width_option_uid IS NOT NULL
             AND detail.breeding_habitat_depth_option_uid IS NOT NULL
             AND detail.breeding_habitat_length_code IN (
                 'less than_one_meter',
                 'less_than_one_meter',
                 'one_to_ten_meters',
                 'greater_than_ten_meters'
             )
             AND detail.breeding_habitat_width_code IN (
                 'less_than_one_meter',
                 'one_to_ten_meters',
                 'greater_than_ten_meters'
             )
             AND detail.breeding_habitat_depth_code IN (
                 'less_than_half_meter',
                 'half_to_two_meter',
                 'greater_than_two_meter'
             )
                THEN 'complete'
            ELSE 'incomplete'
        END AS size_band_status,
        detail.submission_quality_status
    FROM lsm_work.lsm_field_work_observed_detail detail
    LEFT JOIN workday_option workday
        ON workday.workday_option_uid = detail.workday_option_uid
    CROSS JOIN public.activity activity
    WHERE detail.production_classification = 'production'
      AND detail.breeding_habitat_type_code NOT IN (
          'Household_water_storage_containers',
          'tires'
      )
      AND activity.uid = 'GipTtuKF85W'
)
SELECT
    field_detail_key AS breeding_source_size_detail_key,
    activity_uid,
    template_uid,
    workday_option_uid,
    workday_code,
    workday_name,
    workday_sort_order,
    workday_date,
    operational_supervisor_team_uid,
    operational_supervisor_team_code,
    operational_supervisor_team_name,
    field_team_uid,
    field_team_code,
    field_team_name,
    target_org_unit_uid,
    target_org_unit_code,
    target_org_unit_name,
    governorate_uid,
    governorate_code,
    governorate_name,
    district_uid,
    district_code,
    district_name,
    subdistrict_uid,
    subdistrict_code,
    subdistrict_name,
    length_band_option_uid,
    length_band_code,
    length_band_name,
    length_band_axis_label,
    length_band_sort_order,
    width_band_option_uid,
    width_band_code,
    width_band_name,
    width_band_axis_label,
    width_band_sort_order,
    depth_band_option_uid,
    depth_band_code,
    depth_band_name,
    depth_band_sort_order,
    size_band_status,
    1::bigint AS inspected_detail_count,
    CASE
        WHEN workday_option_uid IS NULL
          OR operational_supervisor_team_uid IS NULL
          OR field_team_uid IS NULL
          OR target_org_unit_uid IS NULL
          OR size_band_status <> 'complete'
          OR submission_quality_status <> 'valid'
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS metric_quality_status
FROM classified;

COMMENT ON VIEW
lsm_work.lsm_breeding_source_size_detail_source IS
    'One production breeding-source inspection with workday, responsibility, target, geography, and categorical length/width/depth for source types where the field form records size bands; exposes no unrelated measures.';

CREATE MATERIALIZED VIEW
lsm_work.lsm_breeding_source_size_detail AS
SELECT *
FROM lsm_work.lsm_breeding_source_size_detail_source;

CREATE UNIQUE INDEX
lsm_breeding_source_size_detail_key_uidx
    ON lsm_work.lsm_breeding_source_size_detail (
        breeding_source_size_detail_key
    );
CREATE INDEX lsm_breeding_source_size_detail_scope_idx
    ON lsm_work.lsm_breeding_source_size_detail (
        workday_date,
        operational_supervisor_team_uid,
        field_team_uid,
        length_band_sort_order,
        width_band_sort_order
    );
ANALYZE lsm_work.lsm_breeding_source_size_detail;

COMMENT ON MATERIALIZED VIEW
lsm_work.lsm_breeding_source_size_detail IS
    'Exact materialized LSM breeding-source size-detail projection; refreshed manually after a completed canonical source advance.';

CREATE OR REPLACE VIEW
lsm_work.lsm_breeding_source_size_detail_dashboard AS
SELECT
    base.*,
    template.code AS template_code,
    supervisor.occupant_first_names
        AS operational_supervisor_occupant_first_names,
    supervisor.occupant_logins
        AS operational_supervisor_occupant_logins,
    supervisor.occupant_user_uids
        AS operational_supervisor_occupant_user_uids,
    supervisor.person_filter_label
        AS operational_supervisor_person_filter_label,
    field_team.occupant_first_names AS field_team_occupant_first_names,
    field_team.occupant_logins AS field_team_occupant_logins,
    field_team.occupant_user_uids AS field_team_occupant_user_uids,
    field_team.person_filter_label AS field_team_person_filter_label
FROM lsm_work.lsm_breeding_source_size_detail base
LEFT JOIN public.data_template template
    ON template.uid = base.template_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup supervisor
    ON supervisor.team_uid = base.operational_supervisor_team_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup field_team
    ON field_team.team_uid = base.field_team_uid;

COMMENT ON VIEW
lsm_work.lsm_breeding_source_size_detail_dashboard IS
    'Row-preserving person-readable composition over the materialized LSM categorical breeding-source size profile.';

COMMIT;
