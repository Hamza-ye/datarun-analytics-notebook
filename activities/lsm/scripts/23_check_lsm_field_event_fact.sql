-- Accept the materialized July 2026 LSM field event fact.
--
-- Snapshot the active field source once into indexed temporary tables. Every
-- check reuses those tables instead of repeatedly expanding the live observed
-- views.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '5min';

CREATE TEMP TABLE lsm23_submission ON COMMIT DROP AS
SELECT
    submission.uid AS submission_uid,
    submission.assignment_uid,
    submission.team_uid,
    submission.org_unit_uid,
    submission.created_by,
    submission.created_date,
    submission.template_version_uid
FROM public.data_submission submission
WHERE submission.activity_uid = 'GipTtuKF85W'
  AND submission.template_uid = 'Eelt7ZePvz0'
  AND NOT COALESCE(submission.deleted, false)
  AND submission.deleted_at IS NULL;

CREATE UNIQUE INDEX lsm23_submission_uidx
    ON lsm23_submission (submission_uid);
ANALYZE lsm23_submission;

CREATE TEMP TABLE lsm23_event ON COMMIT DROP AS
SELECT
    event.event_id,
    event.submission_uid,
    event.parent_event_id,
    event.event_ce_id
FROM public.events event
JOIN lsm23_submission submission
    ON submission.submission_uid = event.submission_uid
WHERE event.deleted_at IS NULL;

CREATE UNIQUE INDEX lsm23_event_uidx
    ON lsm23_event (submission_uid, event_id);
ANALYZE lsm23_event;

CREATE TEMP TABLE lsm23_value ON COMMIT DROP AS
SELECT
    value.tall_id,
    value.submission_uid,
    value.instance_key AS event_id,
    value.canonical_element_id,
    element.canonical_path,
    element.safe_name,
    element.data_type,
    element.semantic_type,
    element.parent_repeat_id,
    value.value_text,
    value.value_number,
    value.value_bool,
    value.value_json,
    value.value_ref_uid,
    value.value_ref_type,
    option_value.code AS resolved_option_code,
    option_value.name AS resolved_option_name,
    option_value.sort_order AS resolved_option_sort_order
FROM public.tall_canonical value
JOIN lsm23_event event
    ON event.submission_uid = value.submission_uid
   AND event.event_id = value.instance_key
JOIN public.canonical_element element
    ON element.id = value.canonical_element_id
LEFT JOIN public.option_value option_value
    ON option_value.uid = value.value_ref_uid
   AND option_value.deleted_at IS NULL;

CREATE UNIQUE INDEX lsm23_value_tall_uidx
    ON lsm23_value (tall_id);
CREATE INDEX lsm23_value_event_idx
    ON lsm23_value (submission_uid, event_id);
ANALYZE lsm23_value;

CREATE TEMP TABLE lsm23_failure (
    check_name text PRIMARY KEY,
    failure_count bigint NOT NULL
) ON COMMIT DROP;

CREATE TEMP TABLE lsm23_source_review (
    finding_name text PRIMARY KEY,
    record_count bigint NOT NULL
) ON COMMIT DROP;

INSERT INTO lsm23_failure
SELECT
    'active_field_event_conservation',
    abs(source.source_rows - fact.fact_rows)
FROM (SELECT count(*) AS source_rows FROM lsm23_event) source
CROSS JOIN (
    SELECT count(*) AS fact_rows
    FROM lsm_work.lsm_field_event_fact
) fact;

INSERT INTO lsm23_failure
SELECT
    'unique_field_event_key',
    count(*)
FROM (
    SELECT field_event_key
    FROM lsm_work.lsm_field_event_fact
    GROUP BY field_event_key
    HAVING count(*) <> 1
) duplicate;

INSERT INTO lsm23_failure
SELECT
    'unique_submission_event',
    count(*)
FROM (
    SELECT submission_uid, event_id
    FROM lsm_work.lsm_field_event_fact
    GROUP BY submission_uid, event_id
    HAVING count(*) <> 1
) duplicate;

INSERT INTO lsm23_failure
SELECT
    'source_event_identity_and_role',
    (
        SELECT count(*)
        FROM lsm23_event source
        LEFT JOIN lsm_work.lsm_field_event_fact fact
            ON fact.submission_uid = source.submission_uid
           AND fact.event_id = source.event_id
        WHERE fact.field_event_key IS NULL
           OR fact.parent_event_id IS DISTINCT FROM source.parent_event_id
           OR fact.event_ce_id IS DISTINCT FROM source.event_ce_id
           OR fact.event_role IS DISTINCT FROM CASE
               WHEN source.parent_event_id IS NULL
                   THEN 'submission_root'
               ELSE 'breeding_source_inspection'
           END
    ) + (
        SELECT count(*)
        FROM lsm_work.lsm_field_event_fact fact
        LEFT JOIN lsm23_event source
            ON source.submission_uid = fact.submission_uid
           AND source.event_id = fact.event_id
        WHERE source.event_id IS NULL
    );

INSERT INTO lsm23_failure
SELECT
    'one_root_per_field_submission',
    count(*)
FROM (
    SELECT
        submission_uid,
        count(*) FILTER (WHERE event_role = 'submission_root') AS roots
    FROM lsm_work.lsm_field_event_fact
    GROUP BY submission_uid
    HAVING count(*) FILTER (WHERE event_role = 'submission_root') <> 1
) invalid;

INSERT INTO lsm23_failure
SELECT
    'removed_duplicate_canonical_payload_columns',
    count(*)
FROM information_schema.columns
WHERE table_schema = 'lsm_work'
  AND table_name = 'lsm_field_event_fact'
  AND column_name IN ('canonical_values_json', 'event_value_count');

INSERT INTO lsm23_failure
SELECT
    'duplicate_business_field_within_event',
    count(*)
FROM (
    SELECT submission_uid, event_id, lower(safe_name)
    FROM lsm23_value
    WHERE lower(safe_name) IN (
        'workdays',
        'visitdate',
        'presence_of_breeding_sites',
        'breeding_habitat_description',
        'breeding_habitat_type',
        'breeding_habitat_length_meter',
        'breeding_habitat_width_meter',
        'breeding_habitat_depth_meter',
        'breeding_habitats_count',
        'larval_stage_presence',
        'lsm_type',
        'indoor_lsm_yesno',
        'larval_sample_collected',
        'larval_sample_id',
        'temphos_ml',
        'growth_regulator_grams',
        'householdname',
        'other_breeding_habitat',
        'other_parties_participated'
    )
    GROUP BY submission_uid, event_id, lower(safe_name)
    HAVING count(*) <> 1
) duplicate;

INSERT INTO lsm23_failure
SELECT
    'known_wide_field_equivalence',
    count(*)
FROM lsm23_value source
JOIN lsm_work.lsm_field_event_fact fact
    ON fact.submission_uid = source.submission_uid
   AND fact.event_id = source.event_id
WHERE lower(source.safe_name) IN (
        'workdays',
        'visitdate',
        'presence_of_breeding_sites',
        'breeding_habitat_description',
        'breeding_habitat_type',
        'breeding_habitat_length_meter',
        'breeding_habitat_width_meter',
        'breeding_habitat_depth_meter',
        'breeding_habitats_count',
        'larval_stage_presence',
        'lsm_type',
        'indoor_lsm_yesno',
        'larval_sample_collected',
        'larval_sample_id',
        'temphos_ml',
        'growth_regulator_grams',
        'householdname',
        'other_breeding_habitat',
        'other_parties_participated'
    )
  AND NOT CASE lower(source.safe_name)
      WHEN 'workdays' THEN
          fact.workday_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.workday_option_uid
              IS NOT DISTINCT FROM source.value_ref_uid
          AND fact.workday_code
              IS NOT DISTINCT FROM source.resolved_option_code
      WHEN 'visitdate' THEN
          fact.visitdate_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.source_date_text IS NOT DISTINCT FROM source.value_text
      WHEN 'presence_of_breeding_sites' THEN
          fact.breeding_source_presence_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.breeding_source_presence_flag
              IS NOT DISTINCT FROM source.value_bool
      WHEN 'breeding_habitat_description' THEN
          fact.breeding_source_description_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.breeding_source_description
              IS NOT DISTINCT FROM source.value_text
      WHEN 'breeding_habitat_type' THEN
          fact.breeding_source_type_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.breeding_source_type_option_uid
              IS NOT DISTINCT FROM source.value_ref_uid
          AND fact.breeding_source_type_code
              IS NOT DISTINCT FROM source.resolved_option_code
          AND fact.breeding_source_type_name
              IS NOT DISTINCT FROM source.resolved_option_name
      WHEN 'breeding_habitat_length_meter' THEN
          fact.breeding_source_length_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.breeding_source_length_option_uid
              IS NOT DISTINCT FROM source.value_ref_uid
          AND fact.breeding_source_length_code
              IS NOT DISTINCT FROM source.resolved_option_code
          AND fact.breeding_source_length_name
              IS NOT DISTINCT FROM source.resolved_option_name
          AND fact.breeding_source_length_sort_order
              IS NOT DISTINCT FROM source.resolved_option_sort_order
      WHEN 'breeding_habitat_width_meter' THEN
          fact.breeding_source_width_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.breeding_source_width_option_uid
              IS NOT DISTINCT FROM source.value_ref_uid
          AND fact.breeding_source_width_code
              IS NOT DISTINCT FROM source.resolved_option_code
          AND fact.breeding_source_width_name
              IS NOT DISTINCT FROM source.resolved_option_name
          AND fact.breeding_source_width_sort_order
              IS NOT DISTINCT FROM source.resolved_option_sort_order
      WHEN 'breeding_habitat_depth_meter' THEN
          fact.breeding_source_depth_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.breeding_source_depth_option_uid
              IS NOT DISTINCT FROM source.value_ref_uid
          AND fact.breeding_source_depth_code
              IS NOT DISTINCT FROM source.resolved_option_code
          AND fact.breeding_source_depth_name
              IS NOT DISTINCT FROM source.resolved_option_name
          AND fact.breeding_source_depth_sort_order
              IS NOT DISTINCT FROM source.resolved_option_sort_order
      WHEN 'breeding_habitats_count' THEN
          fact.reported_breeding_source_count_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.reported_breeding_source_count
              IS NOT DISTINCT FROM source.value_number
      WHEN 'larval_stage_presence' THEN
          fact.larval_presence_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.larval_presence_flag
              IS NOT DISTINCT FROM source.value_bool
      WHEN 'lsm_type' THEN
          fact.intervention_type_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.intervention_type_raw_json
              IS NOT DISTINCT FROM source.value_json
      WHEN 'indoor_lsm_yesno' THEN
          fact.indoor_lsm_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.indoor_lsm_flag IS NOT DISTINCT FROM source.value_bool
      WHEN 'larval_sample_collected' THEN
          fact.larval_sample_collected_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.larval_sample_collected_flag
              IS NOT DISTINCT FROM source.value_bool
      WHEN 'larval_sample_id' THEN
          fact.larval_sample_id_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.larval_sample_id IS NOT DISTINCT FROM source.value_number
      WHEN 'temphos_ml' THEN
          fact.temphos_ml_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.temphos_ml IS NOT DISTINCT FROM source.value_number
      WHEN 'growth_regulator_grams' THEN
          fact.growth_regulator_grams_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.growth_regulator_grams
              IS NOT DISTINCT FROM source.value_number
      WHEN 'householdname' THEN
          fact.household_name_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.household_name IS NOT DISTINCT FROM source.value_text
      WHEN 'other_breeding_habitat' THEN
          fact.other_breeding_source_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.other_breeding_source
              IS NOT DISTINCT FROM source.value_text
      WHEN 'other_parties_participated' THEN
          fact.other_parties_participated_canonical_element_id
              IS NOT DISTINCT FROM source.canonical_element_id
          AND fact.other_parties_participated_flag
              IS NOT DISTINCT FROM source.value_bool
      ELSE true
  END;

INSERT INTO lsm23_failure
SELECT
    'root_and_inspection_local_field_separation',
    count(*)
FROM lsm_work.lsm_field_event_fact
WHERE (
        event_role = 'submission_root'
        AND (
            breeding_source_description_canonical_element_id IS NOT NULL
            OR breeding_source_type_canonical_element_id IS NOT NULL
            OR reported_breeding_source_count_canonical_element_id IS NOT NULL
            OR larval_presence_canonical_element_id IS NOT NULL
            OR intervention_type_canonical_element_id IS NOT NULL
        )
    );

INSERT INTO lsm23_failure
WITH root_presence AS (
    SELECT
        event.submission_uid,
        max(value.canonical_element_id)
            AS breeding_source_presence_canonical_element_id,
        bool_or(value.value_bool) FILTER (
            WHERE value.value_bool IS NOT NULL
        ) AS breeding_source_presence_flag
    FROM lsm23_event event
    JOIN lsm23_value value
        ON value.submission_uid = event.submission_uid
       AND value.event_id = event.event_id
       AND lower(value.safe_name) = 'presence_of_breeding_sites'
    WHERE event.parent_event_id IS NULL
    GROUP BY event.submission_uid
)
SELECT
    'root_presence_propagated_to_every_event',
    count(*)
FROM lsm_work.lsm_field_event_fact fact
LEFT JOIN root_presence root
    ON root.submission_uid = fact.submission_uid
WHERE fact.breeding_source_presence_canonical_element_id
          IS DISTINCT FROM root.breeding_source_presence_canonical_element_id
   OR fact.breeding_source_presence_flag
          IS DISTINCT FROM root.breeding_source_presence_flag;

-- Preserve this source contradiction for review without rejecting a
-- source-faithful fact. The root answer and child inspection are independent
-- submitted records; neither is rewritten here.
INSERT INTO lsm23_source_review
SELECT
    'inspection_under_false_or_missing_root',
    count(*)
FROM lsm_work.lsm_field_event_fact
WHERE event_role = 'breeding_source_inspection'
  AND breeding_source_presence_flag IS DISTINCT FROM true;

INSERT INTO lsm23_failure
WITH expected AS (
    SELECT
        root.submission_uid,
        CASE
            WHEN root.breeding_source_presence_flag
             AND NOT EXISTS (
                 SELECT 1
                 FROM lsm_work.lsm_field_event_fact detail
                 WHERE detail.submission_uid = root.submission_uid
                   AND detail.event_role = 'breeding_source_inspection'
             )
                THEN 1::bigint
            ELSE 0::bigint
        END AS expected_flag
    FROM lsm_work.lsm_field_event_fact root
    WHERE root.event_role = 'submission_root'
)
SELECT
    'sources_present_without_inspection_flag',
    count(*)
FROM lsm_work.lsm_field_event_fact fact
JOIN expected
    ON expected.submission_uid = fact.submission_uid
WHERE fact.sources_present_without_inspection_flag IS DISTINCT FROM CASE
    WHEN fact.event_role = 'submission_root' THEN expected.expected_flag
    ELSE 0::bigint
END;

INSERT INTO lsm23_failure
WITH source_type AS (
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
)
SELECT
    'breeding_source_type_arabic_label',
    count(*)
FROM lsm_work.lsm_field_event_fact fact
LEFT JOIN source_type
    ON source_type.breeding_source_type_option_uid =
       fact.breeding_source_type_option_uid
WHERE fact.breeding_source_type_option_uid IS NOT NULL
  AND (
      source_type.breeding_source_type_option_uid IS NULL
      OR fact.breeding_source_type_name_ar
            IS DISTINCT FROM source_type.breeding_source_type_name_ar
  );

INSERT INTO lsm23_failure
WITH manager_rollup AS (
    SELECT
        managed.uid AS field_team_uid,
        count(*) AS manager_count,
        min(manager.uid) AS supervisor_team_uid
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
    GROUP BY managed.uid
),
source_context AS (
    SELECT
        submission.*,
        target.path AS target_org_unit_path,
        target.level AS target_org_unit_level,
        manager.manager_count,
        manager.supervisor_team_uid,
        geography.governorate_uid,
        geography.district_uid,
        geography.subdistrict_uid,
        creator.app_user_uid AS creator_app_user_uid,
        creator.first_name AS creator_first_name,
        creator.app_user_login AS creator_login
    FROM lsm23_submission submission
    LEFT JOIN public.org_unit target
        ON target.uid = submission.org_unit_uid
    LEFT JOIN manager_rollup manager
        ON manager.field_team_uid = submission.team_uid
    LEFT JOIN ref_core.app_user creator
        ON creator.app_user_login = submission.created_by
    LEFT JOIN LATERAL (
        SELECT
            max(ancestor.uid) FILTER (WHERE ancestor.level = 2)
                AS governorate_uid,
            max(ancestor.uid) FILTER (WHERE ancestor.level = 3)
                AS district_uid,
            max(ancestor.uid) FILTER (WHERE ancestor.level = 4)
                AS subdistrict_uid
        FROM unnest(
            string_to_array(trim(both ',' from target.path), ',')
        ) AS path_uid(org_unit_uid)
        JOIN public.org_unit ancestor
            ON ancestor.uid = path_uid.org_unit_uid
    ) geography ON true
)
SELECT
    'recorded_identity_responsibility_geography',
    count(*)
FROM lsm_work.lsm_field_event_fact fact
JOIN source_context source
    ON source.submission_uid = fact.submission_uid
WHERE fact.recorded_assignment_uid
          IS DISTINCT FROM source.assignment_uid
   OR fact.field_team_uid IS DISTINCT FROM source.team_uid
   OR fact.target_org_unit_uid IS DISTINCT FROM source.org_unit_uid
   OR fact.target_org_unit_path
          IS DISTINCT FROM source.target_org_unit_path
   OR fact.target_org_unit_level
          IS DISTINCT FROM source.target_org_unit_level
   OR fact.operational_supervisor_team_uid
          IS DISTINCT FROM source.supervisor_team_uid
   OR fact.governorate_uid IS DISTINCT FROM source.governorate_uid
   OR fact.district_uid IS DISTINCT FROM source.district_uid
   OR fact.subdistrict_uid IS DISTINCT FROM source.subdistrict_uid
   OR fact.recorded_creator_login IS DISTINCT FROM source.creator_login
   OR fact.recorded_creator_app_user_uid
          IS DISTINCT FROM source.creator_app_user_uid
   OR fact.recorded_creator_first_name
          IS DISTINCT FROM source.creator_first_name;

INSERT INTO lsm23_failure
SELECT
    'target_membership_equivalence',
    count(*)
FROM lsm_work.lsm_field_event_fact fact
LEFT JOIN ref_core.target_list snapshot
    ON snapshot.source_authority_key = 'lsm_2026_field_go_live_scope'
   AND snapshot.assignment_uid = fact.recorded_assignment_uid
   AND snapshot.target_org_unit_uid = fact.target_org_unit_uid
LEFT JOIN ref_core.target_list live
    ON live.source_authority_key = 'lsm_2026_field_live_scope'
   AND live.assignment_uid = fact.recorded_assignment_uid
   AND live.target_org_unit_uid = fact.target_org_unit_uid
WHERE fact.campaign_start_target_list_key
          IS DISTINCT FROM snapshot.target_list_key
   OR fact.current_target_list_key IS DISTINCT FROM live.target_list_key
   OR fact.target_membership_status IS DISTINCT FROM CASE
       WHEN snapshot.target_list_key IS NOT NULL
        AND live.target_list_key IS NOT NULL
           THEN 'campaign_start_and_current_target'
       WHEN snapshot.target_list_key IS NOT NULL
           THEN 'removed_after_campaign_start'
       WHEN live.target_list_key IS NOT NULL
           THEN 'added_after_campaign_start'
       ELSE 'reported_outside_target_scope'
   END;

INSERT INTO lsm23_failure
SELECT
    'workday_date_derivation',
    count(*)
FROM lsm_work.lsm_field_event_fact
WHERE workday_date IS DISTINCT FROM CASE
    WHEN workday_sort_order IS NOT NULL
        THEN activity_start_date::date + workday_sort_order::integer - 1
END;

INSERT INTO lsm23_failure
WITH workday AS (
    SELECT DISTINCT
        option_value.sort_order AS workday_sort_order,
        option_value.name AS workday_name
    FROM public.canonical_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
       AND option_value.deleted_at IS NULL
    WHERE element.template_uid = 'Eelt7ZePvz0'
      AND lower(element.safe_name) = 'workdays'
)
SELECT
    'planned_workday_derivation',
    count(*)
FROM lsm_work.lsm_field_event_fact fact
LEFT JOIN public.assignment assignment
    ON assignment.uid = fact.recorded_assignment_uid
LEFT JOIN workday
    ON workday.workday_sort_order = assignment.start_day
WHERE fact.planned_workday_order IS DISTINCT FROM assignment.start_day
   OR fact.planned_workday_name IS DISTINCT FROM workday.workday_name
   OR fact.planned_workday_date IS DISTINCT FROM CASE
       WHEN assignment.start_day IS NOT NULL
           THEN fact.activity_start_date::date
                + assignment.start_day::integer - 1
   END;

INSERT INTO lsm23_failure
SELECT
    'forbidden_source_dependency',
    count(*)
FROM (
    SELECT pg_get_viewdef(
        'lsm_work.lsm_field_event_fact_source'::regclass,
        true
    ) AS definition
) source
WHERE lower(source.definition) ~
      '(pivot\\.|supply_work\\.|iccm_work\\.)';

\echo 'LSM23-01 accepted field-event fact summary'
SELECT
    count(*) AS event_rows,
    count(DISTINCT submission_uid) AS submissions,
    count(*) FILTER (WHERE event_role = 'submission_root') AS root_rows,
    count(*) FILTER (
        WHERE event_role = 'breeding_source_inspection'
    ) AS inspection_rows,
    count(*) FILTER (
        WHERE production_classification = 'production'
    ) AS production_event_rows,
    min(submission_created_date) AS first_submission_created_date,
    max(submission_created_date) AS latest_submission_created_date
FROM lsm_work.lsm_field_event_fact;

\echo 'LSM23-02 production root answers and detail availability'
SELECT
    breeding_source_presence_flag,
    count(*) AS root_rows,
    sum(sources_present_without_inspection_flag)
        AS roots_with_presence_but_no_inspection,
    count(*) FILTER (
        WHERE EXISTS (
            SELECT 1
            FROM lsm_work.lsm_field_event_fact detail
            WHERE detail.submission_uid = root.submission_uid
              AND detail.event_role = 'breeding_source_inspection'
        )
    ) AS roots_with_inspections
FROM lsm_work.lsm_field_event_fact root
WHERE event_role = 'submission_root'
  AND production_classification = 'production'
GROUP BY breeding_source_presence_flag
ORDER BY breeding_source_presence_flag NULLS FIRST;

\echo 'LSM23-03 repeated production reports by field-team/target/workday'
SELECT
    count(*) AS repeated_groups,
    max(submission_count) AS maximum_submissions_in_group
FROM (
    SELECT
        field_team_uid,
        target_org_unit_uid,
        workday_option_uid,
        count(DISTINCT submission_uid) AS submission_count
    FROM lsm_work.lsm_field_event_fact
    WHERE event_role = 'submission_root'
      AND production_classification = 'production'
    GROUP BY field_team_uid, target_org_unit_uid, workday_option_uid
    HAVING count(DISTINCT submission_uid) > 1
) repeated;

\echo 'LSM23-04 target membership and target-derived geography'
SELECT
    target_membership_status,
    count(*) FILTER (WHERE event_role = 'submission_root') AS submissions,
    count(DISTINCT field_team_uid) AS field_teams,
    count(DISTINCT governorate_uid) AS governorates,
    count(DISTINCT district_uid) AS districts,
    count(DISTINCT target_org_unit_uid) AS targets
FROM lsm_work.lsm_field_event_fact
WHERE production_classification = 'production'
GROUP BY target_membership_status
ORDER BY target_membership_status;

\echo 'LSM23-05 person identity and multi-occupant context'
SELECT
    count(*) FILTER (
        WHERE recorded_creator_app_user_uid IS NULL
    ) AS events_with_unresolved_creator,
    count(*) FILTER (
        WHERE field_team_occupant_count IS NULL
    ) AS events_without_current_field_team_occupant,
    count(*) FILTER (
        WHERE field_team_occupant_count > 1
    ) AS events_with_multiple_current_field_team_occupants,
    count(*) FILTER (
        WHERE operational_supervisor_occupant_count IS NULL
    ) AS events_without_current_supervisor_occupant,
    count(*) FILTER (
        WHERE operational_supervisor_occupant_count > 1
    ) AS events_with_multiple_current_supervisor_occupants
FROM lsm_work.lsm_field_event_fact;

\echo 'LSM23-06 intervention option preservation'
SELECT
    sum(intervention_type_item_count) AS selected_intervention_items,
    count(*) FILTER (
        WHERE intervention_type_raw_json IS NOT NULL
    ) AS events_with_raw_intervention_json
FROM lsm_work.lsm_field_event_fact
WHERE event_role = 'breeding_source_inspection';

\echo 'LSM23-07 field-team administrative span retained from targets'
SELECT
    count(*) FILTER (WHERE governorate_count > 1)
        AS field_teams_spanning_multiple_governorates,
    count(*) FILTER (WHERE district_count > 1)
        AS field_teams_spanning_multiple_districts,
    max(governorate_count) AS maximum_governorates_per_field_team,
    max(district_count) AS maximum_districts_per_field_team
FROM (
    SELECT
        field_team_uid,
        count(DISTINCT governorate_uid) AS governorate_count,
        count(DISTINCT district_uid) AS district_count
    FROM lsm_work.lsm_field_event_fact
    WHERE production_classification = 'production'
    GROUP BY field_team_uid
) span;

\echo 'LSM23-08 source-review findings (non-blocking)'
SELECT finding_name, record_count
FROM lsm23_source_review
ORDER BY finding_name;

\echo 'LSM23-09 blocking acceptance results'
SELECT check_name, failure_count
FROM lsm23_failure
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
    FROM lsm23_failure
    WHERE failure_count <> 0;

    IF failed_checks IS NOT NULL THEN
        RAISE EXCEPTION
            'LSM field event fact acceptance failed: %',
            failed_checks;
    END IF;
END
$accept$;

ROLLBACK;
