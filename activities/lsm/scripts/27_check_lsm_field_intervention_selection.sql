-- Accept the field intervention multi-select expansion.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'
\timing on

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SET LOCAL statement_timeout = '5min';

CREATE TEMP TABLE lsm27_failure (
    check_name text PRIMARY KEY,
    failure_count bigint NOT NULL
) ON COMMIT DROP;

INSERT INTO lsm27_failure
SELECT
    'unique_selection_key',
    count(*)
FROM (
    SELECT field_intervention_selection_key
    FROM lsm_work.lsm_field_intervention_selection
    GROUP BY field_intervention_selection_key
    HAVING count(*) <> 1
) duplicate;

INSERT INTO lsm27_failure
SELECT
    'unique_event_choice',
    count(*)
FROM (
    SELECT field_event_key, intervention_type_code
    FROM lsm_work.lsm_field_intervention_selection
    GROUP BY field_event_key, intervention_type_code
    HAVING count(*) <> 1
) duplicate;

INSERT INTO lsm27_failure
SELECT
    'selected_item_conservation',
    abs(source.selected_items - selection.selected_items)
FROM (
    SELECT COALESCE(sum(intervention_type_item_count), 0) AS selected_items
    FROM lsm_work.lsm_field_event_fact
    WHERE production_classification = 'production'
      AND event_role = 'breeding_source_inspection'
) source
CROSS JOIN (
    SELECT COALESCE(sum(selected_inspection_count), 0) AS selected_items
    FROM lsm_work.lsm_field_intervention_selection
) selection;

INSERT INTO lsm27_failure
SELECT
    'owning_event_and_dimensions',
    count(*)
FROM lsm_work.lsm_field_intervention_selection selection
LEFT JOIN lsm_work.lsm_field_event_fact fact
    ON fact.field_event_key = selection.field_event_key
WHERE fact.field_event_key IS NULL
   OR fact.production_classification <> 'production'
   OR fact.event_role <> 'breeding_source_inspection'
   OR selection.selected_inspection_count <> 1
   OR selection.submission_uid IS DISTINCT FROM fact.submission_uid
   OR selection.event_id IS DISTINCT FROM fact.event_id
   OR selection.workday_option_uid IS DISTINCT FROM fact.workday_option_uid
   OR selection.planned_workday_order
        IS DISTINCT FROM fact.planned_workday_order
   OR selection.planned_workday_name
        IS DISTINCT FROM fact.planned_workday_name
   OR selection.planned_workday_date
        IS DISTINCT FROM fact.planned_workday_date
   OR selection.recorded_assignment_uid
        IS DISTINCT FROM fact.recorded_assignment_uid
   OR selection.operational_supervisor_team_uid
        IS DISTINCT FROM fact.operational_supervisor_team_uid
   OR selection.field_team_uid IS DISTINCT FROM fact.field_team_uid
   OR selection.target_org_unit_uid
        IS DISTINCT FROM fact.target_org_unit_uid
   OR selection.governorate_uid IS DISTINCT FROM fact.governorate_uid
   OR selection.district_uid IS DISTINCT FROM fact.district_uid
   OR selection.subdistrict_uid IS DISTINCT FROM fact.subdistrict_uid
   OR selection.breeding_source_type_option_uid
        IS DISTINCT FROM fact.breeding_source_type_option_uid
   OR selection.breeding_source_type_name_ar
        IS DISTINCT FROM fact.breeding_source_type_name_ar
   OR (
        selection.intervention_type_option_uid IS NOT NULL
    AND NOT (
        fact.intervention_type_option_uids_json
        ? selection.intervention_type_option_uid
    )
   );

INSERT INTO lsm27_failure
SELECT
    'stable_option_and_bilingual_labels',
    count(*)
FROM lsm_work.lsm_field_intervention_selection selection
LEFT JOIN public.option_value option_value
    ON option_value.uid = selection.intervention_type_option_uid
   AND option_value.deleted_at IS NULL
WHERE (
        selection.intervention_type_option_uid IS NOT NULL
    AND (
            option_value.uid IS NULL
         OR selection.intervention_type_code
            IS DISTINCT FROM option_value.code
    )
)
   OR selection.intervention_type_option_uid IS NULL
   OR NULLIF(trim(selection.intervention_type_code), '') IS NULL
   OR NULLIF(trim(selection.intervention_type_name_en), '') IS NULL
   OR NULLIF(trim(selection.intervention_type_name_ar), '') IS NULL
   OR (
       selection.breeding_source_type_option_uid IS NOT NULL
       AND NULLIF(
           trim(selection.breeding_source_type_name_ar),
           ''
       ) IS NULL
   );

INSERT INTO lsm27_failure
WITH existing AS (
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
replacement AS (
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
    'existing_intervention_metric_equivalence',
    count(*)
FROM existing
FULL JOIN replacement USING (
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
WHERE existing.inspection_count
      IS DISTINCT FROM replacement.inspection_count;

INSERT INTO lsm27_failure
SELECT
    'multiplicable_measure_columns_absent',
    count(*)
FROM pg_catalog.pg_attribute attribute
JOIN pg_catalog.pg_class relation
    ON relation.oid = attribute.attrelid
JOIN pg_catalog.pg_namespace namespace
    ON namespace.oid = relation.relnamespace
WHERE namespace.nspname = 'lsm_work'
  AND relation.relname = 'lsm_field_intervention_selection'
  AND attribute.attnum > 0
  AND NOT attribute.attisdropped
  AND attribute.attname IN (
      'production_submission_count',
      'reported_breeding_source_count',
      'larval_presence_answered_detail_count',
      'larval_positive_detail_count',
      'temphos_ml',
      'growth_regulator_grams'
  );

\echo 'LSM27-01 selected interventions by option'
SELECT
    intervention_type_code,
    intervention_type_name_en,
    intervention_type_name_ar,
    sum(selected_inspection_count) AS selected_inspections
FROM lsm_work.lsm_field_intervention_selection
GROUP BY
    intervention_type_sort_order,
    intervention_type_code,
    intervention_type_name_en,
    intervention_type_name_ar
ORDER BY intervention_type_sort_order, intervention_type_code;

\echo 'LSM27-02 selected interventions by workday'
SELECT
    workday_name,
    workday_sort_order,
    count(*) AS selected_interventions,
    count(DISTINCT field_event_key) AS inspections_with_selected_type
FROM lsm_work.lsm_field_intervention_selection
GROUP BY workday_name, workday_sort_order
ORDER BY workday_sort_order;

\echo 'LSM27-03 blocking acceptance results'
SELECT check_name, failure_count
FROM lsm27_failure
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
    FROM lsm27_failure
    WHERE failure_count <> 0;

    IF failed_checks IS NOT NULL THEN
        RAISE EXCEPTION
            'LSM field intervention selection acceptance failed: %',
            failed_checks;
    END IF;
END
$accept$;

ROLLBACK;
\timing off
