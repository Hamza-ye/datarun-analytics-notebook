-- Check the generated ICCM TFC -> CHV authority input.

\pset null 'NULL'

\echo '1) Grain and row counts'
SELECT
    count(*) AS rows,
    count(DISTINCT authority_input_key) AS distinct_keys,
    count(DISTINCT tfc_assignment_uid) AS tfc_assignments,
    count(DISTINCT tfc_team_uid) AS tfc_teams,
    count(DISTINCT target_chv_org_unit_uid) AS target_chv_org_units,
    count(DISTINCT target_chv_code_norm) AS target_chv_codes,
    count(DISTINCT chv_team_uid) FILTER (WHERE chv_team_uid IS NOT NULL)
        AS matched_chv_teams
FROM iccm_work.iccm_tfc_chv_authority_input;

\echo '2) Authority and bridge status'
SELECT
    authority_status,
    bridge_quality_status,
    count(*) AS rows,
    count(DISTINCT tfc_team_uid) AS tfc_teams,
    count(DISTINCT target_chv_code_norm) AS target_chv_codes,
    count(DISTINCT chv_team_uid) FILTER (WHERE chv_team_uid IS NOT NULL)
        AS matched_chv_teams
FROM iccm_work.iccm_tfc_chv_authority_input
GROUP BY authority_status, bridge_quality_status
ORDER BY rows DESC;

\echo '3) Form and permission scope'
SELECT
    activity_uid,
    activity_code,
    template_uid,
    template_code,
    count(*) AS rows,
    count(DISTINCT tfc_assignment_uid) AS tfc_assignments,
    count(DISTINCT tfc_team_uid) AS tfc_teams
FROM iccm_work.iccm_tfc_chv_authority_input
GROUP BY
    activity_uid,
    activity_code,
    template_uid,
    template_code
ORDER BY rows DESC;

\echo '4) Duplicate checks'
WITH checks AS (
    SELECT 'duplicate_authority_input_key' AS check_name, count(*) AS issue_count
    FROM (
        SELECT authority_input_key
        FROM iccm_work.iccm_tfc_chv_authority_input
        GROUP BY authority_input_key
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'duplicate_tfc_assignment_uid', count(*)
    FROM (
        SELECT tfc_assignment_uid
        FROM iccm_work.iccm_tfc_chv_authority_input
        GROUP BY tfc_assignment_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'active_eligible_tfc_assignment_missing', count(*)
    FROM (
        WITH tfc_scope AS (
            SELECT
                a.id AS activity_id,
                dt.uid AS template_uid
            FROM public.activity a
            JOIN public.data_template dt
                ON dt.uid = 'uTociSCWOiK'
            WHERE a.uid = 'XOfojOXGhhn'
        ),
        eligible AS (
            SELECT ass.uid
            FROM tfc_scope ts
            JOIN public.assignment ass
                ON ass.activity_id = ts.activity_id
            JOIN public.team t
                ON t.id = ass.team_id
            WHERE NOT COALESCE(ass.deleted, false)
              AND NOT COALESCE(t.disabled, false)
              AND COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
                  ? ts.template_uid
              AND EXISTS (
                  SELECT 1
                  FROM jsonb_array_elements(
                      COALESCE(NULLIF(t.form_permissions, '')::jsonb, '[]'::jsonb)
                  ) AS fp(form_permission)
                  WHERE fp.form_permission ->> 'form' = ts.template_uid
                    AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                        ? 'ADD_SUBMISSIONS'
              )
        )
        SELECT e.uid
        FROM eligible e
        LEFT JOIN iccm_work.iccm_tfc_chv_authority_input ai
            ON ai.tfc_assignment_uid = e.uid
        WHERE ai.tfc_assignment_uid IS NULL
    ) d
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

\echo '5) Unresolved and warning samples'
SELECT
    authority_status,
    bridge_quality_status,
    tfc_team_code,
    target_chv_org_unit_code,
    target_chv_org_unit_name,
    target_chv_code_norm,
    target_parent_district_org_unit_code,
    chv_team_code,
    chv_assignment_district_code,
    chv_assignment_district_codes,
    chv_active_assignment_count,
    chv_assignment_district_count
FROM iccm_work.iccm_tfc_chv_authority_input
WHERE authority_status <> 'valid'
ORDER BY authority_status, bridge_quality_status, tfc_team_code, target_chv_org_unit_code
LIMIT 120;

\echo '6) TFC team district-prefix relation to target CHV'
SELECT
    CASE
        WHEN tfc_team_district_prefix = target_chv_code_district_prefix
            THEN 'tfc_prefix_matches_target_chv_prefix'
        ELSE 'tfc_prefix_differs_from_target_chv_prefix'
    END AS tfc_prefix_status,
    count(*) AS rows,
    count(DISTINCT tfc_team_uid) AS tfc_teams,
    count(DISTINCT target_chv_code_norm) AS target_chv_codes
FROM iccm_work.iccm_tfc_chv_authority_input
GROUP BY
    CASE
        WHEN tfc_team_district_prefix = target_chv_code_district_prefix
            THEN 'tfc_prefix_matches_target_chv_prefix'
        ELSE 'tfc_prefix_differs_from_target_chv_prefix'
    END
ORDER BY rows DESC;
