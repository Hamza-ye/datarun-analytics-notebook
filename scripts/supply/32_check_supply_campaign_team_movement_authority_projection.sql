-- Check the campaign team movement authority projection MVP after running
-- 31_build_supply_campaign_team_movement_authority_projection.sql.

\pset null 'NULL'

\echo '1) Grain and movement counts'
SELECT
    authority_slice,
    template_code,
    movement_template_role,
    count(*) AS rows,
    count(DISTINCT movement_authority_projection_key) AS distinct_keys,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT submitting_team_uid) AS submitting_teams,
    count(DISTINCT selected_team_uid) AS selected_teams,
    count(DISTINCT assignment_target_org_unit_uid) AS store_org_units
FROM supply_work.supply_campaign_team_movement_authority_projection
GROUP BY authority_slice, template_code, movement_template_role
ORDER BY template_code;

\echo '2) Authority status by movement'
SELECT
    template_code,
    movement_template_role,
    authority_status,
    form_eligibility_status,
    planned_store_context_status,
    observed_store_context_status,
    assignment_property_context_status,
    submitting_team_property_context_status,
    selected_team_status,
    managed_team_relation_status,
    selected_team_assignment_status,
    count(*) AS rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT selected_team_uid) AS selected_teams
FROM supply_work.supply_campaign_team_movement_authority_projection
GROUP BY
    template_code,
    movement_template_role,
    authority_status,
    form_eligibility_status,
    planned_store_context_status,
    observed_store_context_status,
    assignment_property_context_status,
    submitting_team_property_context_status,
    selected_team_status,
    managed_team_relation_status,
    selected_team_assignment_status
ORDER BY template_code, rows DESC;

\echo '3) Store/work context classification'
SELECT
    template_code,
    store_org_unit_class,
    count(*) AS rows,
    count(DISTINCT assignment_target_org_unit_uid) AS store_org_units,
    count(DISTINCT submitting_team_uid) AS submitting_teams,
    count(DISTINCT selected_team_uid) AS selected_teams
FROM supply_work.supply_campaign_team_movement_authority_projection
GROUP BY template_code, store_org_unit_class
ORDER BY template_code, rows DESC, store_org_unit_class;

\echo '4) Context alignment coverage'
SELECT
    template_code,
    count(*) AS rows,
    count(*) FILTER (
        WHERE assignment_target_org_unit_uid = observed_store_org_unit_uid
    ) AS rows_assignment_target_matches_observed_store,
    count(*) FILTER (
        WHERE assignment_wh_org_unit_uid = assignment_target_org_unit_uid
          AND assignment_wh_org_unit_uid = observed_store_org_unit_uid
    ) AS rows_assignment_property_matches_store,
    count(*) FILTER (
        WHERE submitting_team_wh_org_unit_uid = assignment_target_org_unit_uid
          AND submitting_team_wh_org_unit_uid = observed_store_org_unit_uid
    ) AS rows_team_property_matches_store,
    count(*) FILTER (WHERE has_team_managed_team_link)
        AS rows_with_team_managed_team_link,
    count(*) FILTER (WHERE selected_team_has_active_assignment_same_activity)
        AS rows_selected_team_has_active_assignment_same_activity
FROM supply_work.supply_campaign_team_movement_authority_projection
GROUP BY template_code
ORDER BY template_code;

\echo '5) Source submission to Team-value coverage'
WITH active_submission AS (
    SELECT
        dt.uid AS template_uid,
        dt.code AS template_code,
        ds.uid AS submission_uid
    FROM public.data_submission ds
    JOIN public.activity act
        ON act.uid = ds.activity_uid
    JOIN public.data_template dt
        ON dt.uid = ds.template_uid
    WHERE act.uid = 'JD0PHjVL1r5'
      AND dt.uid IN ('KyX2QVNHAy5', 'PBPpagrcHRm')
      AND COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
),
projection AS (
    SELECT DISTINCT
        template_uid,
        template_code,
        submission_uid
    FROM supply_work.supply_campaign_team_movement_authority_projection
)
SELECT
    s.template_code,
    count(*) AS active_source_submissions,
    count(p.submission_uid) AS submissions_with_projection_row,
    count(*) FILTER (WHERE p.submission_uid IS NULL)
        AS active_submissions_missing_projection_row
FROM active_submission s
LEFT JOIN projection p
    ON p.template_uid = s.template_uid
   AND p.submission_uid = s.submission_uid
GROUP BY s.template_code
ORDER BY s.template_code;

\echo '6) Duplicate and invariant checks'
WITH checks AS (
    SELECT
        'duplicate_projection_key' AS check_name,
        count(*) AS issue_count
    FROM (
        SELECT movement_authority_projection_key
        FROM supply_work.supply_campaign_team_movement_authority_projection
        GROUP BY movement_authority_projection_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_submission_team_field_rows', count(*)
    FROM (
        SELECT submission_uid, selected_team_canonical_element_id
        FROM supply_work.supply_campaign_team_movement_authority_projection
        GROUP BY submission_uid, selected_team_canonical_element_id
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'rows_without_assignment_target_uid', count(*)
    FROM supply_work.supply_campaign_team_movement_authority_projection
    WHERE assignment_target_org_unit_uid IS NULL
    UNION ALL
    SELECT 'rows_without_selected_team_uid', count(*)
    FROM supply_work.supply_campaign_team_movement_authority_projection
    WHERE selected_team_uid IS NULL
    UNION ALL
    SELECT 'rows_without_team_managed_link', count(*)
    FROM supply_work.supply_campaign_team_movement_authority_projection
    WHERE NOT has_team_managed_team_link
    UNION ALL
    SELECT 'rows_without_selected_team_same_activity_assignment', count(*)
    FROM supply_work.supply_campaign_team_movement_authority_projection
    WHERE NOT selected_team_has_active_assignment_same_activity
    UNION ALL
    SELECT 'rows_assignment_target_not_observed_store', count(*)
    FROM supply_work.supply_campaign_team_movement_authority_projection
    WHERE assignment_target_org_unit_uid IS DISTINCT FROM observed_store_org_unit_uid
    UNION ALL
    SELECT 'rows_unresolved_authority', count(*)
    FROM supply_work.supply_campaign_team_movement_authority_projection
    WHERE authority_status = 'unresolved'
)
SELECT *
FROM checks
ORDER BY check_name;

\echo '7) Warning or unresolved samples'
SELECT
    template_code,
    submission_uid,
    assignment_uid,
    submitting_team_code,
    selected_team_code,
    assignment_target_org_unit_code,
    assignment_target_org_unit_name,
    observed_store_org_unit_code,
    observed_store_org_unit_name,
    form_eligibility_status,
    planned_store_context_status,
    observed_store_context_status,
    assignment_property_context_status,
    submitting_team_property_context_status,
    selected_team_status,
    managed_team_relation_status,
    selected_team_assignment_status,
    authority_status
FROM supply_work.supply_campaign_team_movement_authority_projection
WHERE authority_status <> 'valid'
   OR form_eligibility_status <> 'valid'
   OR planned_store_context_status <> 'valid'
   OR observed_store_context_status <> 'valid'
   OR assignment_property_context_status <> 'valid'
   OR submitting_team_property_context_status <> 'valid'
   OR selected_team_status <> 'valid'
   OR managed_team_relation_status <> 'valid'
   OR selected_team_assignment_status <> 'valid'
ORDER BY template_code, submitting_team_code, selected_team_code
LIMIT 100;
