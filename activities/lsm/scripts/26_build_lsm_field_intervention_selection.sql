-- Materialize selected intervention options from the checked field event fact.
--
-- One row is one production breeding-source inspection event + distinct
-- selected intervention choice. Current option metadata supplies UID/code and
-- bilingual names; a deterministic raw-value category preserves newly
-- observed choices while separately synced metadata catches up.
--
-- Installation/schema-migration only: this script replaces relation
-- identities and is not the operational refresh path. Use
-- 11_refresh_lsm_serving_projections.sql for in-place concurrent refresh.

\set ON_ERROR_STOP on
\pset pager off
\timing on

BEGIN;
SET LOCAL statement_timeout = '5min';

CREATE SCHEMA IF NOT EXISTS lsm_work;

DROP MATERIALIZED VIEW IF EXISTS
    lsm_work.lsm_field_intervention_selection;
DROP VIEW IF EXISTS lsm_work.lsm_field_intervention_selection_source;

CREATE OR REPLACE VIEW
lsm_work.lsm_field_intervention_selection_source AS
WITH intervention_option AS (
    SELECT
        option_value.uid AS intervention_type_option_uid,
        option_value.code AS intervention_type_code,
        option_value.sort_order AS intervention_type_sort_order,
        COALESCE(
            translation.intervention_type_name_en,
            option_value.name,
            option_value.code
        ) AS intervention_type_name_en,
        COALESCE(
            translation.intervention_type_name_ar,
            option_value.name,
            option_value.code
        ) AS intervention_type_name_ar
    FROM public.canonical_element element
    JOIN public.option_set option_set
        ON option_set.uid = element.option_set_uid
    JOIN public.option_value option_value
        ON option_value.option_set_id = option_set.id
       AND option_value.deleted_at IS NULL
    LEFT JOIN LATERAL (
        SELECT
            max(item.value ->> 'value') FILTER (
                WHERE item.value ->> 'property' = 'name'
                  AND item.value ->> 'locale' = 'en'
            ) AS intervention_type_name_en,
            max(item.value ->> 'value') FILTER (
                WHERE item.value ->> 'property' = 'name'
                  AND item.value ->> 'locale' = 'ar'
            ) AS intervention_type_name_ar
        FROM jsonb_array_elements(
            COALESCE(
                NULLIF(option_value.translations, '')::jsonb,
                '[]'::jsonb
            )
        ) item(value)
    ) translation ON true
    WHERE element.template_uid = 'Eelt7ZePvz0'
      AND element.canonical_path = 'breedingsources.lsm_type'
),
intervention_label AS (
    SELECT
        lower(trim(candidate.accepted_label)) AS normalized_label,
        min(candidate.intervention_type_option_uid)
            AS intervention_type_option_uid,
        min(candidate.intervention_type_code) AS intervention_type_code,
        min(candidate.intervention_type_sort_order)
            AS intervention_type_sort_order,
        min(candidate.intervention_type_name_en)
            AS intervention_type_name_en,
        min(candidate.intervention_type_name_ar)
            AS intervention_type_name_ar,
        count(DISTINCT candidate.intervention_type_option_uid)
            AS option_match_count
    FROM (
        SELECT option.*, option.intervention_type_option_uid AS accepted_label
        FROM intervention_option option
        UNION ALL
        SELECT option.*, option.intervention_type_code
        FROM intervention_option option
        UNION ALL
        SELECT option.*, option.intervention_type_name_en
        FROM intervention_option option
        UNION ALL
        SELECT option.*, option.intervention_type_name_ar
        FROM intervention_option option
    ) candidate
    WHERE NULLIF(trim(candidate.accepted_label), '') IS NOT NULL
    GROUP BY lower(trim(candidate.accepted_label))
),
intervention_item AS (
    SELECT DISTINCT
        fact.field_event_key,
        CASE jsonb_typeof(item.value)
            WHEN 'string' THEN item.value #>> '{}'
            WHEN 'object' THEN COALESCE(
                item.value ->> 'uid',
                item.value ->> 'code',
                item.value ->> 'value',
                item.value ->> 'name'
            )
        END AS raw_value
    FROM lsm_work.lsm_field_event_fact fact
    CROSS JOIN LATERAL jsonb_array_elements(
        CASE
            WHEN left(
                trim(COALESCE(fact.intervention_type_raw_json, '')),
                1
            ) = '[' THEN fact.intervention_type_raw_json::jsonb
            ELSE '[]'::jsonb
        END
    ) item(value)
    WHERE fact.production_classification = 'production'
      AND fact.event_role = 'breeding_source_inspection'
),
selection AS (
    SELECT
        item.field_event_key,
        item.raw_value,
        CASE
            WHEN label.option_match_count = 1
                THEN label.intervention_type_option_uid
        END AS intervention_type_option_uid,
        CASE
            WHEN label.option_match_count = 1
                THEN label.intervention_type_code
            ELSE 'unresolved_' || substr(
                md5(COALESCE(item.raw_value, 'Unresolved intervention')),
                1,
                12
            )
        END AS intervention_type_code,
        CASE
            WHEN label.option_match_count = 1
                THEN label.intervention_type_sort_order
        END AS intervention_type_sort_order,
        CASE
            WHEN label.option_match_count = 1
                THEN label.intervention_type_name_en
            ELSE COALESCE(item.raw_value, 'Unresolved intervention')
        END AS intervention_type_name_en,
        CASE
            WHEN label.option_match_count = 1
                THEN label.intervention_type_name_ar
            ELSE COALESCE(item.raw_value, 'Unresolved intervention')
        END AS intervention_type_name_ar
    FROM intervention_item item
    LEFT JOIN intervention_label label
        ON label.normalized_label = lower(trim(item.raw_value))
)
SELECT
    md5(
        'lsm_field_intervention_selection:' ||
        fact.field_event_key || ':' ||
        selection.intervention_type_code
    ) AS field_intervention_selection_key,
    fact.field_event_key,
    fact.activity_uid,
    fact.template_uid,
    fact.template_code,
    fact.template_version_uid,
    fact.template_version_no,
    fact.submission_uid,
    fact.event_id,
    fact.parent_event_id,
    fact.event_repeat_index,
    fact.workday_option_uid,
    fact.workday_code,
    fact.workday_name,
    fact.workday_sort_order,
    fact.workday_date,
    fact.planned_workday_order,
    fact.planned_workday_name,
    fact.planned_workday_date,
    fact.recorded_assignment_uid,
    fact.operational_supervisor_team_uid,
    fact.operational_supervisor_team_code,
    fact.operational_supervisor_team_name,
    fact.operational_supervisor_occupant_first_names,
    fact.operational_supervisor_occupant_logins,
    fact.operational_supervisor_occupant_user_uids,
    fact.operational_supervisor_person_filter_label,
    fact.field_team_uid,
    fact.field_team_code,
    fact.field_team_name,
    fact.field_team_occupant_first_names,
    fact.field_team_occupant_logins,
    fact.field_team_occupant_user_uids,
    fact.field_team_person_filter_label,
    fact.target_org_unit_uid,
    fact.target_org_unit_code,
    fact.target_org_unit_name,
    fact.governorate_uid,
    fact.governorate_code,
    fact.governorate_name,
    fact.district_uid,
    fact.district_code,
    fact.district_name,
    fact.subdistrict_uid,
    fact.subdistrict_code,
    fact.subdistrict_name,
    fact.breeding_source_type_option_uid,
    fact.breeding_source_type_code,
    fact.breeding_source_type_name,
    fact.breeding_source_type_name_ar,
    selection.intervention_type_option_uid,
    selection.intervention_type_code,
    selection.intervention_type_sort_order,
    selection.intervention_type_name_en,
    selection.intervention_type_name_ar,
    1::bigint AS selected_inspection_count
FROM selection
JOIN lsm_work.lsm_field_event_fact fact
    ON fact.field_event_key = selection.field_event_key;

COMMENT ON VIEW lsm_work.lsm_field_intervention_selection_source IS
    'One production LSM field inspection plus selected intervention choice, with bilingual intervention and breeding-source-type labels, conformed field dimensions, and no multiplicable event measures.';

CREATE MATERIALIZED VIEW lsm_work.lsm_field_intervention_selection AS
SELECT *
FROM lsm_work.lsm_field_intervention_selection_source;

CREATE UNIQUE INDEX lsm_field_intervention_selection_key_uidx
    ON lsm_work.lsm_field_intervention_selection (
        field_intervention_selection_key
    );
CREATE UNIQUE INDEX lsm_field_intervention_selection_event_choice_uidx
    ON lsm_work.lsm_field_intervention_selection (
        field_event_key,
        intervention_type_code
    );
CREATE INDEX lsm_field_intervention_selection_scope_idx
    ON lsm_work.lsm_field_intervention_selection (
        workday_date,
        planned_workday_date,
        operational_supervisor_team_uid,
        field_team_uid,
        target_org_unit_uid,
        intervention_type_code
    );
CREATE INDEX lsm_field_intervention_selection_source_type_idx
    ON lsm_work.lsm_field_intervention_selection (
        breeding_source_type_code,
        intervention_type_code
    );

ANALYZE lsm_work.lsm_field_intervention_selection;

COMMENT ON MATERIALIZED VIEW
lsm_work.lsm_field_intervention_selection IS
    'Pay-once production LSM intervention multi-select expansion; one field inspection plus selected choice, with metadata-lag-tolerant resolution and immediate refresh after the field event fact.';

COMMIT;
\timing off
