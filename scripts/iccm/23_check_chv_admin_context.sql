-- Check the ICCM/CHV administration context surface after running
-- 22_build_chv_admin_context.sql.

\pset null 'NULL'

SELECT
    count(*) AS rows,
    count(DISTINCT chv_team_uid) AS chv_teams,
    count(*) FILTER (WHERE admin_hf_relation_status = 'CLEAN_ONE_HF') AS clean_one_hf_chvs,
    count(*) FILTER (WHERE admin_hf_relation_status = 'MULTIPLE_HF_INFERRED') AS multiple_hf_chvs,
    count(*) FILTER (WHERE admin_hf_relation_status = 'NO_HF_MATCH') AS no_hf_match_chvs,
    count(*) FILTER (WHERE tfc_relation_status = 'CLEAN_ONE_TFC') AS clean_one_tfc_chvs,
    count(*) FILTER (WHERE tfc_relation_status = 'NO_TFC_MATCH') AS no_tfc_match_chvs,
    count(*) FILTER (WHERE tfc_relation_status = 'MULTIPLE_TFC_INFERRED') AS multiple_tfc_chvs,
    count(*) FILTER (WHERE chv_app_user_first_names IS NULL) AS chvs_without_first_name,
    count(*) FILTER (WHERE position(' | ' in chv_app_user_first_names) > 0) AS chvs_with_multiple_first_names,
    count(*) FILTER (
        WHERE tfc_relation_status = 'CLEAN_ONE_TFC'
          AND tfc_app_user_first_names IS NULL
    ) AS clean_one_tfc_without_first_name,
    count(*) FILTER (WHERE position(' | ' in tfc_app_user_first_names) > 0) AS tfc_rows_with_multiple_first_names
FROM iccm_work.chv_admin_context;

WITH active_chv AS (
    SELECT count(DISTINCT chv_team_uid) AS active_chv_teams
    FROM iccm_work.chv_assignment_roster
    WHERE roster_active_flag
),
admin_context AS (
    SELECT count(*) AS admin_rows
    FROM iccm_work.chv_admin_context
)
SELECT
    active_chv.active_chv_teams,
    admin_context.admin_rows,
    admin_context.admin_rows - active_chv.active_chv_teams AS row_delta
FROM active_chv
CROSS JOIN admin_context;

WITH checks AS (
    SELECT 'duplicate_chv_team_uid' AS check_name, count(*) AS issue_count
    FROM (
        SELECT chv_team_uid
        FROM iccm_work.chv_admin_context
        GROUP BY chv_team_uid
        HAVING count(*) > 1
    ) d
    UNION ALL
    SELECT 'clean_hf_without_hf_code', count(*)
    FROM iccm_work.chv_admin_context
    WHERE admin_hf_relation_status = 'CLEAN_ONE_HF'
      AND admin_hf_code IS NULL
    UNION ALL
    SELECT 'nonclean_hf_with_hf_code', count(*)
    FROM iccm_work.chv_admin_context
    WHERE admin_hf_relation_status <> 'CLEAN_ONE_HF'
      AND admin_hf_code IS NOT NULL
    UNION ALL
    SELECT 'clean_tfc_without_tfc_team', count(*)
    FROM iccm_work.chv_admin_context
    WHERE tfc_relation_status = 'CLEAN_ONE_TFC'
      AND tfc_team_uid IS NULL
    UNION ALL
    SELECT 'clean_tfc_without_tfc_first_name', count(*)
    FROM iccm_work.chv_admin_context
    WHERE tfc_relation_status = 'CLEAN_ONE_TFC'
      AND tfc_app_user_first_names IS NULL
    UNION ALL
    SELECT 'nonclean_tfc_with_tfc_team', count(*)
    FROM iccm_work.chv_admin_context
    WHERE tfc_relation_status <> 'CLEAN_ONE_TFC'
      AND tfc_team_uid IS NOT NULL
)
SELECT check_name, issue_count
FROM checks
ORDER BY check_name;

SELECT
    admin_hf_relation_status,
    tfc_relation_status,
    count(*) AS chv_teams,
    count(DISTINCT admin_hf_code) FILTER (WHERE admin_hf_code IS NOT NULL) AS hfs,
    count(DISTINCT tfc_team_uid) FILTER (WHERE tfc_team_uid IS NOT NULL) AS tfc_teams
FROM iccm_work.chv_admin_context
GROUP BY
    admin_hf_relation_status,
    tfc_relation_status
ORDER BY
    admin_hf_relation_status,
    tfc_relation_status;

WITH clean_tfc AS (
    SELECT
        *,
        substr(
            CASE
                WHEN regexp_replace(tfc_team_code::text, '[^0-9]', '', 'g') LIKE '9%'
                    THEN substr(regexp_replace(tfc_team_code::text, '[^0-9]', '', 'g'), 2)
                ELSE regexp_replace(tfc_team_code::text, '[^0-9]', '', 'g')
            END,
            1,
            4
        ) AS tfc_district_code_from_team_code,
        substr(chv_code_current, 1, 4) AS chv_district_code_from_chv_code
    FROM iccm_work.chv_admin_context
    WHERE tfc_relation_status = 'CLEAN_ONE_TFC'
),
clean_both AS (
    SELECT *
    FROM iccm_work.chv_admin_context
    WHERE tfc_relation_status = 'CLEAN_ONE_TFC'
      AND admin_hf_relation_status = 'CLEAN_ONE_HF'
),
tfc_hf AS (
    SELECT
        tfc_team_uid,
        count(DISTINCT admin_hf_code) AS hf_count
    FROM clean_both
    GROUP BY tfc_team_uid
),
hf_tfc AS (
    SELECT
        admin_hf_code,
        count(DISTINCT tfc_team_uid) AS tfc_count
    FROM clean_both
    GROUP BY admin_hf_code
),
relationship_observations AS (
    SELECT 'clean_tfc_chvs_prefix_match' AS observation_name, count(*) AS observed_count
    FROM clean_tfc
    WHERE tfc_district_code_from_team_code = chv_district_code_from_chv_code
    UNION ALL
    SELECT 'clean_tfc_chvs_prefix_nonmatch', count(*)
    FROM clean_tfc
    WHERE tfc_district_code_from_team_code IS DISTINCT FROM chv_district_code_from_chv_code
    UNION ALL
    SELECT 'clean_tfc_teams_all_chvs_prefix_match', count(DISTINCT tfc_team_uid)
    FROM clean_tfc ct
    WHERE NOT EXISTS (
        SELECT 1
        FROM clean_tfc x
        WHERE x.tfc_team_uid = ct.tfc_team_uid
          AND x.tfc_district_code_from_team_code IS DISTINCT FROM x.chv_district_code_from_chv_code
    )
    UNION ALL
    SELECT 'clean_tfc_teams_with_any_prefix_nonmatch', count(DISTINCT tfc_team_uid)
    FROM clean_tfc ct
    WHERE EXISTS (
        SELECT 1
        FROM clean_tfc x
        WHERE x.tfc_team_uid = ct.tfc_team_uid
          AND x.tfc_district_code_from_team_code IS DISTINCT FROM x.chv_district_code_from_chv_code
    )
    UNION ALL
    SELECT 'tfc_teams_with_multiple_hfs', count(*)
    FROM tfc_hf
    WHERE hf_count > 1
    UNION ALL
    SELECT 'max_hfs_per_tfc', max(hf_count)
    FROM tfc_hf
    UNION ALL
    SELECT 'hfs_with_multiple_tfc_teams', count(*)
    FROM hf_tfc
    WHERE tfc_count > 1
    UNION ALL
    SELECT 'max_tfc_teams_per_hf', max(tfc_count)
    FROM hf_tfc
)
SELECT observation_name, observed_count
FROM relationship_observations
ORDER BY observation_name;

WITH clean_tfc AS (
    SELECT
        chv_team_code,
        chv_code_current,
        admin_hf_code,
        admin_hf_name,
        tfc_team_code,
        tfc_team_name,
        substr(
            CASE
                WHEN regexp_replace(tfc_team_code::text, '[^0-9]', '', 'g') LIKE '9%'
                    THEN substr(regexp_replace(tfc_team_code::text, '[^0-9]', '', 'g'), 2)
                ELSE regexp_replace(tfc_team_code::text, '[^0-9]', '', 'g')
            END,
            1,
            4
        ) AS tfc_district_code_from_team_code,
        substr(chv_code_current, 1, 4) AS chv_district_code_from_chv_code
    FROM iccm_work.chv_admin_context
    WHERE tfc_relation_status = 'CLEAN_ONE_TFC'
)
SELECT
    chv_team_code,
    chv_code_current,
    tfc_team_code,
    tfc_team_name,
    tfc_district_code_from_team_code,
    chv_district_code_from_chv_code,
    admin_hf_code,
    admin_hf_name
FROM clean_tfc
WHERE tfc_district_code_from_team_code IS DISTINCT FROM chv_district_code_from_chv_code
ORDER BY
    tfc_team_code,
    chv_code_current;

WITH active_roster_codes AS (
    SELECT DISTINCT chv_code_current
    FROM iccm_work.chv_assignment_roster
    WHERE roster_active_flag
      AND chv_code_current IS NOT NULL
),
tfc_active_targets AS (
    SELECT
        a.uid AS tfc_assignment_uid,
        t.code AS tfc_team_code,
        ou.code AS target_org_unit_code,
        CASE
            WHEN regexp_replace(ou.code::text, '[^0-9]', '', 'g') LIKE '9%'
                THEN substr(regexp_replace(ou.code::text, '[^0-9]', '', 'g'), 2)
            ELSE regexp_replace(ou.code::text, '[^0-9]', '', 'g')
        END AS target_chv_code_norm
    FROM public.assignment a
    JOIN public.activity act
        ON act.id = a.activity_id
        AND act.uid = 'XOfojOXGhhn'
    LEFT JOIN public.team t
        ON t.id = a.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = a.org_unit_id
    WHERE COALESCE(a.deleted, false) = false
)
SELECT
    count(*) AS active_tfc_assignment_rows,
    count(*) FILTER (WHERE arc.chv_code_current IS NOT NULL) AS targets_matching_active_roster,
    count(*) FILTER (WHERE arc.chv_code_current IS NULL) AS targets_not_matching_active_roster
FROM tfc_active_targets tat
LEFT JOIN active_roster_codes arc
    ON arc.chv_code_current = tat.target_chv_code_norm;

SELECT
    chv_team_code,
    chv_code_current,
    chv_app_user_first_names,
    assignment_scope_count,
    catchment_count,
    inferred_hf_count,
    hf_evidence_catchment_count,
    unmatched_catchment_count
FROM iccm_work.chv_admin_context
WHERE admin_hf_relation_status <> 'CLEAN_ONE_HF'
ORDER BY
    admin_hf_relation_status,
    inferred_hf_count DESC,
    catchment_count DESC,
    chv_team_code
LIMIT 40;
