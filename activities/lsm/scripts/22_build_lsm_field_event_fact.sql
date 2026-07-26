-- Materialize the current July 2026 LSM field form at its event grain.
--
-- One row is one active submission UID + active event ID. Root answers and
-- breeding-source inspections remain separate event roles. Inspection fields
-- are pivoted only within their own event instance; the mandatory root
-- source-presence answer is repeated as submission context. No target/workday
-- aggregation or latest-submission selection occurs here.
--
-- Installation/schema-migration only: this script replaces relation
-- identities and is not the operational refresh path. Use
-- 11_refresh_lsm_serving_projections.sql for in-place concurrent refresh.

\set ON_ERROR_STOP on
\pset pager off
\timing on

BEGIN;
SET LOCAL statement_timeout = '10min';

CREATE SCHEMA IF NOT EXISTS lsm_work;

DROP MATERIALIZED VIEW IF EXISTS lsm_work.lsm_field_event_fact;
DROP VIEW IF EXISTS lsm_work.lsm_field_event_fact_source;

CREATE OR REPLACE VIEW lsm_work.lsm_field_event_fact_source AS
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
breeding_source_type_option AS (
    SELECT
        option_value.uid AS breeding_source_type_option_uid,
        COALESCE(
            max(translation.value ->> 'value') FILTER (
                WHERE translation.value ->> 'property' = 'name'
                  AND translation.value ->> 'locale' = 'ar'
            ),
            option_value.name,
            option_value.code
        ) AS breeding_source_type_name_ar
    FROM public.canonical_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
       AND option_value.deleted_at IS NULL
    LEFT JOIN LATERAL jsonb_array_elements(
        COALESCE(
            NULLIF(option_value.translations, '')::jsonb,
            '[]'::jsonb
        )
    ) translation(value) ON true
    WHERE element.template_uid = 'Eelt7ZePvz0'
      AND lower(element.safe_name) = 'breeding_habitat_type'
    GROUP BY option_value.uid, option_value.name, option_value.code
),
intervention_label AS (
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
            COALESCE(
                NULLIF(option_value.translations, '')::jsonb,
                '[]'::jsonb
            )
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
    GROUP BY lower(trim(accepted_label))
),
field_event AS (
    SELECT
        submission.*,
        event.event_id,
        event.parent_event_id,
        event.event_ce_id,
        CASE
            WHEN event.parent_event_id IS NULL THEN 'submission_root'
            ELSE 'breeding_source_inspection'
        END AS event_role
    FROM lsm_work.lsm_observed_submission submission
    JOIN public.events event
        ON event.submission_uid = submission.submission_uid
       AND event.deleted_at IS NULL
    WHERE submission.template_uid = 'Eelt7ZePvz0'
      AND submission.operational_role = 'field_work'
),
event_value AS (
    SELECT
        event.submission_uid,
        event.event_id,
        min(value.value_repeat_index) AS event_repeat_index,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'workdays'
        ) AS workday_canonical_element_id,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'visitdate'
        ) AS visitdate_canonical_element_id,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'presence_of_breeding_sites'
        ) AS breeding_source_presence_canonical_element_id,
        bool_or(value.value_bool) FILTER (
            WHERE lower(value.safe_name) = 'presence_of_breeding_sites'
        ) AS breeding_source_presence_flag,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_description'
        ) AS breeding_source_description_canonical_element_id,
        max(value.value_text) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_description'
        ) AS breeding_source_description,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_type'
        ) AS breeding_source_type_canonical_element_id,
        max(value.value_ref_uid) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_type'
        ) AS breeding_source_type_option_uid,
        max(value.resolved_option_code) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_type'
        ) AS breeding_source_type_code,
        max(value.resolved_option_name) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_type'
        ) AS breeding_source_type_name,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_length_meter'
        ) AS breeding_source_length_canonical_element_id,
        max(value.value_ref_uid) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_length_meter'
        ) AS breeding_source_length_option_uid,
        max(value.resolved_option_code) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_length_meter'
        ) AS breeding_source_length_code,
        max(value.resolved_option_name) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_length_meter'
        ) AS breeding_source_length_name,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_width_meter'
        ) AS breeding_source_width_canonical_element_id,
        max(value.value_ref_uid) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_width_meter'
        ) AS breeding_source_width_option_uid,
        max(value.resolved_option_code) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_width_meter'
        ) AS breeding_source_width_code,
        max(value.resolved_option_name) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_width_meter'
        ) AS breeding_source_width_name,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_depth_meter'
        ) AS breeding_source_depth_canonical_element_id,
        max(value.value_ref_uid) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_depth_meter'
        ) AS breeding_source_depth_option_uid,
        max(value.resolved_option_code) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_depth_meter'
        ) AS breeding_source_depth_code,
        max(value.resolved_option_name) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitat_depth_meter'
        ) AS breeding_source_depth_name,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitats_count'
        ) AS reported_breeding_source_count_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'breeding_habitats_count'
        ) AS reported_breeding_source_count,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'larval_stage_presence'
        ) AS larval_presence_canonical_element_id,
        bool_or(value.value_bool) FILTER (
            WHERE lower(value.safe_name) = 'larval_stage_presence'
        ) AS larval_presence_flag,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'lsm_type'
        ) AS intervention_type_canonical_element_id,
        max(value.value_json) FILTER (
            WHERE lower(value.safe_name) = 'lsm_type'
        ) AS intervention_type_raw_json,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'indoor_lsm_yesno'
        ) AS indoor_lsm_canonical_element_id,
        bool_or(value.value_bool) FILTER (
            WHERE lower(value.safe_name) = 'indoor_lsm_yesno'
        ) AS indoor_lsm_flag,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'larval_sample_collected'
        ) AS larval_sample_collected_canonical_element_id,
        bool_or(value.value_bool) FILTER (
            WHERE lower(value.safe_name) = 'larval_sample_collected'
        ) AS larval_sample_collected_flag,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'larval_sample_id'
        ) AS larval_sample_id_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'larval_sample_id'
        ) AS larval_sample_id,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'temphos_ml'
        ) AS temphos_ml_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'temphos_ml'
        ) AS temphos_ml,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'growth_regulator_grams'
        ) AS growth_regulator_grams_canonical_element_id,
        max(value.value_number) FILTER (
            WHERE lower(value.safe_name) = 'growth_regulator_grams'
        ) AS growth_regulator_grams,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'householdname'
        ) AS household_name_canonical_element_id,
        max(value.value_text) FILTER (
            WHERE lower(value.safe_name) = 'householdname'
        ) AS household_name,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'other_breeding_habitat'
        ) AS other_breeding_source_canonical_element_id,
        max(value.value_text) FILTER (
            WHERE lower(value.safe_name) = 'other_breeding_habitat'
        ) AS other_breeding_source,
        max(value.canonical_element_id) FILTER (
            WHERE lower(value.safe_name) = 'other_parties_participated'
        ) AS other_parties_participated_canonical_element_id,
        bool_or(value.value_bool) FILTER (
            WHERE lower(value.safe_name) = 'other_parties_participated'
        ) AS other_parties_participated_flag
    FROM field_event event
    LEFT JOIN lsm_work.lsm_observed_value value
        ON value.submission_uid = event.submission_uid
       AND value.event_id = event.event_id
    GROUP BY event.submission_uid, event.event_id
),
submission_root_context AS (
    SELECT
        event.submission_uid,
        max(value.breeding_source_presence_canonical_element_id)
            AS breeding_source_presence_canonical_element_id,
        bool_or(value.breeding_source_presence_flag) FILTER (
            WHERE value.breeding_source_presence_flag IS NOT NULL
        ) AS breeding_source_presence_flag,
        count(*) FILTER (
            WHERE event.event_role = 'breeding_source_inspection'
        ) AS breeding_source_inspection_count
    FROM field_event event
    LEFT JOIN event_value value
        ON value.submission_uid = event.submission_uid
       AND value.event_id = event.event_id
    GROUP BY event.submission_uid
),
intervention_item AS (
    SELECT
        value.submission_uid,
        value.event_id,
        CASE jsonb_typeof(item.value)
            WHEN 'string' THEN item.value #>> '{}'
            WHEN 'object' THEN COALESCE(
                item.value ->> 'uid',
                item.value ->> 'code',
                item.value ->> 'value',
                item.value ->> 'name'
            )
        END AS raw_value
    FROM event_value value
    CROSS JOIN LATERAL jsonb_array_elements(
        CASE
            WHEN left(
                trim(COALESCE(value.intervention_type_raw_json, '')),
                1
            ) = '[' THEN value.intervention_type_raw_json::jsonb
            ELSE '[]'::jsonb
        END
    ) item(value)
),
intervention_resolved AS (
    SELECT DISTINCT
        item.submission_uid,
        item.event_id,
        item.raw_value,
        CASE
            WHEN label.option_match_count = 1 THEN label.option_uid
        END AS option_uid,
        CASE
            WHEN label.option_match_count = 1 THEN label.option_code
        END AS option_code,
        CASE
            WHEN label.option_match_count = 1 THEN label.option_name
            ELSE item.raw_value
        END AS option_name,
        label.option_match_count = 1 AS resolved_flag
    FROM intervention_item item
    LEFT JOIN intervention_label label
        ON label.normalized_label = lower(trim(item.raw_value))
),
intervention_rollup AS (
    SELECT
        item.submission_uid,
        item.event_id,
        jsonb_agg(item.option_uid ORDER BY item.option_code)
            FILTER (WHERE item.resolved_flag)
            AS intervention_type_option_uids_json,
        jsonb_agg(item.option_code ORDER BY item.option_code)
            FILTER (WHERE item.resolved_flag)
            AS intervention_type_codes_json,
        jsonb_agg(item.option_name ORDER BY item.option_code, item.option_name)
            AS intervention_type_names_json,
        count(*) AS intervention_type_item_count
    FROM intervention_resolved item
    GROUP BY item.submission_uid, item.event_id
),
snapshot_target AS (
    SELECT
        target.target_list_key,
        target.assignment_uid,
        target.target_org_unit_uid,
        target.denominator_eligible_flag
    FROM ref_core.target_list target
    WHERE target.source_authority_key = 'lsm_2026_field_go_live_scope'
),
live_target AS (
    SELECT
        target.target_list_key,
        target.assignment_uid,
        target.target_org_unit_uid,
        target.denominator_eligible_flag
    FROM ref_core.target_list target
    WHERE target.source_authority_key = 'lsm_2026_field_live_scope'
)
SELECT
    md5(
        'lsm_field_event_fact:' ||
        event.submission_uid || ':' ||
        event.event_id
    ) AS field_event_key,
    event.event_role,
    event.event_id,
    event.parent_event_id,
    event.event_ce_id,
    value.event_repeat_index,
    event.observed_submission_key,
    event.activity_uid,
    event.template_uid,
    event.template_code,
    event.template_version_uid,
    event.template_version_no,
    event.current_template_version_uid,
    event.current_template_version_no,
    event.activity_start_date,
    event.activity_end_date,
    event.submission_uid,
    event.submission_source_id,
    event.submission_serial_number,
    event.submission_version,
    event.submission_status,
    event.production_classification,
    event.submission_created_date,
    event.submission_last_modified_date,
    event.start_entry_time,
    event.finished_entry_time,
    event.source_date,
    event.source_date_text,
    event.created_by AS recorded_creator_login,
    creator.app_user_uid AS recorded_creator_app_user_uid,
    creator.first_name AS recorded_creator_first_name,
    creator.last_name AS recorded_creator_last_name,
    event.workday_option_uid,
    COALESCE(event.workday_code, workday.workday_code) AS workday_code,
    COALESCE(event.workday_name, workday.workday_name) AS workday_name,
    workday.workday_sort_order,
    CASE
        WHEN workday.workday_sort_order IS NOT NULL
            THEN event.activity_start_date::date
                 + workday.workday_sort_order::integer - 1
    END AS workday_date,
    assignment.start_day AS planned_workday_order,
    planned_workday.workday_name AS planned_workday_name,
    CASE
        WHEN assignment.start_day IS NOT NULL
            THEN event.activity_start_date::date
                 + assignment.start_day::integer - 1
    END AS planned_workday_date,
    value.workday_canonical_element_id,
    value.visitdate_canonical_element_id,
    event.recorded_assignment_uid,
    event.recorded_team_uid AS field_team_uid,
    event.recorded_team_code AS field_team_code,
    event.recorded_team_name AS field_team_name,
    field_team.occupant_count AS field_team_occupant_count,
    field_team.occupant_first_names AS field_team_occupant_first_names,
    field_team.occupant_logins AS field_team_occupant_logins,
    field_team.occupant_user_uids AS field_team_occupant_user_uids,
    field_team.person_filter_label AS field_team_person_filter_label,
    event.recorded_target_org_unit_uid AS target_org_unit_uid,
    event.recorded_target_org_unit_code AS target_org_unit_code,
    event.recorded_target_org_unit_name AS target_org_unit_name,
    event.recorded_target_org_unit_level AS target_org_unit_level,
    event.recorded_target_org_unit_path AS target_org_unit_path,
    event.governorate_uid,
    event.governorate_code,
    event.governorate_name,
    event.district_uid,
    event.district_code,
    event.district_name,
    event.subdistrict_uid,
    event.subdistrict_code,
    event.subdistrict_name,
    event.operational_supervisor_team_uid,
    event.operational_supervisor_team_code,
    event.operational_supervisor_team_name,
    supervisor.occupant_count AS operational_supervisor_occupant_count,
    supervisor.occupant_first_names
        AS operational_supervisor_occupant_first_names,
    supervisor.occupant_logins AS operational_supervisor_occupant_logins,
    supervisor.occupant_user_uids
        AS operational_supervisor_occupant_user_uids,
    supervisor.person_filter_label
        AS operational_supervisor_person_filter_label,
    event.current_assignment_relationship_key,
    event.current_assignment_team_uid,
    event.current_assignment_team_code,
    event.current_assignment_target_org_unit_uid,
    event.current_assignment_target_org_unit_code,
    event.current_assignment_target_org_unit_name,
    snapshot.target_list_key AS campaign_start_target_list_key,
    live.target_list_key AS current_target_list_key,
    CASE
        WHEN snapshot.target_list_key IS NOT NULL
         AND live.target_list_key IS NOT NULL
            THEN 'campaign_start_and_current_target'
        WHEN snapshot.target_list_key IS NOT NULL
            THEN 'removed_after_campaign_start'
        WHEN live.target_list_key IS NOT NULL
            THEN 'added_after_campaign_start'
        ELSE 'reported_outside_target_scope'
    END AS target_membership_status,
    root.breeding_source_presence_canonical_element_id,
    root.breeding_source_presence_flag,
    CASE
        WHEN event.event_role = 'submission_root'
         AND root.breeding_source_presence_flag
         AND root.breeding_source_inspection_count = 0
            THEN 1::bigint
        ELSE 0::bigint
    END AS sources_present_without_inspection_flag,
    value.breeding_source_description_canonical_element_id,
    value.breeding_source_description,
    value.breeding_source_type_canonical_element_id,
    value.breeding_source_type_option_uid,
    value.breeding_source_type_code,
    value.breeding_source_type_name,
    breeding_source_type.breeding_source_type_name_ar,
    value.breeding_source_length_canonical_element_id,
    value.breeding_source_length_option_uid,
    value.breeding_source_length_code,
    value.breeding_source_length_name,
    length_option.sort_order AS breeding_source_length_sort_order,
    value.breeding_source_width_canonical_element_id,
    value.breeding_source_width_option_uid,
    value.breeding_source_width_code,
    value.breeding_source_width_name,
    width_option.sort_order AS breeding_source_width_sort_order,
    value.breeding_source_depth_canonical_element_id,
    value.breeding_source_depth_option_uid,
    value.breeding_source_depth_code,
    value.breeding_source_depth_name,
    depth_option.sort_order AS breeding_source_depth_sort_order,
    value.reported_breeding_source_count_canonical_element_id,
    value.reported_breeding_source_count,
    value.larval_presence_canonical_element_id,
    value.larval_presence_flag,
    value.intervention_type_canonical_element_id,
    value.intervention_type_raw_json,
    COALESCE(
        intervention.intervention_type_option_uids_json,
        '[]'::jsonb
    ) AS intervention_type_option_uids_json,
    COALESCE(
        intervention.intervention_type_codes_json,
        '[]'::jsonb
    ) AS intervention_type_codes_json,
    COALESCE(
        intervention.intervention_type_names_json,
        '[]'::jsonb
    ) AS intervention_type_names_json,
    COALESCE(intervention.intervention_type_item_count, 0)
        AS intervention_type_item_count,
    value.indoor_lsm_canonical_element_id,
    value.indoor_lsm_flag,
    value.larval_sample_collected_canonical_element_id,
    value.larval_sample_collected_flag,
    value.larval_sample_id_canonical_element_id,
    value.larval_sample_id,
    value.temphos_ml_canonical_element_id,
    value.temphos_ml,
    value.growth_regulator_grams_canonical_element_id,
    value.growth_regulator_grams,
    value.household_name_canonical_element_id,
    value.household_name,
    value.other_breeding_source_canonical_element_id,
    value.other_breeding_source,
    value.other_parties_participated_canonical_element_id,
    value.other_parties_participated_flag
FROM field_event event
JOIN event_value value
    ON value.submission_uid = event.submission_uid
   AND value.event_id = event.event_id
JOIN submission_root_context root
    ON root.submission_uid = event.submission_uid
LEFT JOIN intervention_rollup intervention
    ON intervention.submission_uid = event.submission_uid
   AND intervention.event_id = event.event_id
LEFT JOIN workday_option workday
    ON workday.workday_option_uid = event.workday_option_uid
LEFT JOIN public.assignment assignment
    ON assignment.uid = event.recorded_assignment_uid
LEFT JOIN workday_option planned_workday
    ON planned_workday.workday_sort_order = assignment.start_day
LEFT JOIN ref_core.app_user creator
    ON creator.app_user_login = event.created_by
LEFT JOIN lsm_work.lsm_team_identity_rollup field_team
    ON field_team.team_uid = event.recorded_team_uid
LEFT JOIN lsm_work.lsm_team_identity_rollup supervisor
    ON supervisor.team_uid = event.operational_supervisor_team_uid
LEFT JOIN snapshot_target snapshot
    ON snapshot.assignment_uid = event.recorded_assignment_uid
   AND snapshot.target_org_unit_uid = event.recorded_target_org_unit_uid
LEFT JOIN live_target live
    ON live.assignment_uid = event.recorded_assignment_uid
   AND live.target_org_unit_uid = event.recorded_target_org_unit_uid
LEFT JOIN public.option_value length_option
    ON length_option.uid = value.breeding_source_length_option_uid
   AND length_option.deleted_at IS NULL
LEFT JOIN public.option_value width_option
    ON width_option.uid = value.breeding_source_width_option_uid
   AND width_option.deleted_at IS NULL
LEFT JOIN public.option_value depth_option
    ON depth_option.uid = value.breeding_source_depth_option_uid
   AND depth_option.deleted_at IS NULL
LEFT JOIN breeding_source_type_option breeding_source_type
    ON breeding_source_type.breeding_source_type_option_uid =
       value.breeding_source_type_option_uid;

COMMENT ON VIEW lsm_work.lsm_field_event_fact_source IS
    'One active July 2026 field submission/event with explicit root or breeding-source-inspection role, root source-presence context repeated onto inspections, actual and planned workdays, submitted typed values and bilingual source-type labels, recorded creator, current team occupants, target-derived geography, target-list membership, and lineage.';

CREATE MATERIALIZED VIEW lsm_work.lsm_field_event_fact AS
SELECT *
FROM lsm_work.lsm_field_event_fact_source;

CREATE UNIQUE INDEX lsm_field_event_fact_key_uidx
    ON lsm_work.lsm_field_event_fact (field_event_key);
CREATE UNIQUE INDEX lsm_field_event_fact_submission_event_uidx
    ON lsm_work.lsm_field_event_fact (submission_uid, event_id);
CREATE INDEX lsm_field_event_fact_scope_idx
    ON lsm_work.lsm_field_event_fact (
        production_classification,
        workday_option_uid,
        planned_workday_date,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        event_role
    );
CREATE INDEX lsm_field_event_fact_submission_idx
    ON lsm_work.lsm_field_event_fact (submission_uid);
CREATE INDEX lsm_field_event_fact_membership_idx
    ON lsm_work.lsm_field_event_fact (
        target_membership_status,
        workday_date
    );

ANALYZE lsm_work.lsm_field_event_fact;

COMMENT ON MATERIALIZED VIEW lsm_work.lsm_field_event_fact IS
    'Pay-once current LSM field-template event fact; one active submission UID plus event ID, refreshed after canonical source advance before dependent target and metric projections.';

COMMIT;
\timing off
