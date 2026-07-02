-- Profile ICCM CHV admin-district authority candidates.
--
-- Purpose:
-- Validate whether legacy monthly CHV district evidence is stable enough to be
-- the candidate durable CHV admin-district authority, with current platform
-- assignment district kept as scope evidence and warning context.
--
-- This is read-only. It does not build a final CHV registry.

\pset null 'NULL'

\echo '1) Legacy monthly CHV district stability'
WITH legacy AS (
    SELECT
        NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        left(NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), ''), 4)
            AS chv_code_prefix,
        NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), '')
            AS legacy_district_code,
        NULLIF(trim(district_name), '') AS legacy_district_name,
        NULLIF(trim(chv_full_name), '') AS legacy_chv_name,
        period_start_date
    FROM iccm.chv_malaria_data
),
by_code AS (
    SELECT
        chv_code_norm,
        min(chv_code_prefix) AS chv_code_prefix,
        count(*) AS legacy_rows,
        count(DISTINCT legacy_district_code) FILTER (WHERE legacy_district_code IS NOT NULL)
            AS legacy_district_count,
        count(DISTINCT legacy_chv_name) FILTER (WHERE legacy_chv_name IS NOT NULL)
            AS legacy_name_count,
        min(period_start_date) AS first_legacy_period,
        max(period_start_date) AS last_legacy_period
    FROM legacy
    GROUP BY chv_code_norm
)
SELECT
    count(*) AS legacy_codes,
    sum(legacy_rows) AS legacy_rows,
    min(first_legacy_period) AS first_legacy_period,
    max(last_legacy_period) AS last_legacy_period,
    count(*) FILTER (WHERE legacy_district_count = 1) AS one_legacy_district_codes,
    count(*) FILTER (WHERE legacy_district_count > 1) AS multiple_legacy_district_codes,
    count(*) FILTER (WHERE legacy_district_count = 0) AS missing_legacy_district_codes,
    count(*) FILTER (WHERE chv_code_prefix IS NOT NULL AND legacy_district_count = 1)
        AS one_district_with_prefix_codes,
    count(*) FILTER (
        WHERE legacy_district_count = 1
          AND chv_code_prefix = (
              SELECT min(l2.legacy_district_code)
              FROM legacy l2
              WHERE l2.chv_code_norm = by_code.chv_code_norm
                AND l2.legacy_district_code IS NOT NULL
          )
    ) AS one_district_prefix_matches_codes,
    count(*) FILTER (
        WHERE legacy_district_count = 1
          AND chv_code_prefix IS DISTINCT FROM (
              SELECT min(l2.legacy_district_code)
              FROM legacy l2
              WHERE l2.chv_code_norm = by_code.chv_code_norm
                AND l2.legacy_district_code IS NOT NULL
          )
    ) AS one_district_prefix_mismatch_codes,
    count(*) FILTER (WHERE legacy_name_count > 1) AS multiple_legacy_name_codes
FROM by_code;

\echo '2) Legacy district anomalies'
WITH legacy AS (
    SELECT
        NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        left(NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), ''), 4)
            AS chv_code_prefix,
        NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), '')
            AS legacy_district_code,
        NULLIF(trim(district_name), '') AS legacy_district_name,
        NULLIF(trim(chv_full_name), '') AS legacy_chv_name,
        period_start_date
    FROM iccm.chv_malaria_data
),
by_code AS (
    SELECT
        chv_code_norm,
        min(chv_code_prefix) AS chv_code_prefix,
        count(*) AS legacy_rows,
        count(DISTINCT legacy_district_code) FILTER (WHERE legacy_district_code IS NOT NULL)
            AS legacy_district_count,
        string_agg(DISTINCT legacy_district_code, ' | ' ORDER BY legacy_district_code)
            FILTER (WHERE legacy_district_code IS NOT NULL) AS legacy_district_codes,
        string_agg(DISTINCT legacy_district_name, ' | ' ORDER BY legacy_district_name)
            FILTER (WHERE legacy_district_name IS NOT NULL) AS legacy_district_names,
        count(DISTINCT legacy_chv_name) FILTER (WHERE legacy_chv_name IS NOT NULL)
            AS legacy_name_count,
        string_agg(DISTINCT legacy_chv_name, ' | ' ORDER BY legacy_chv_name)
            FILTER (WHERE legacy_chv_name IS NOT NULL) AS legacy_chv_names,
        min(period_start_date) AS first_legacy_period,
        max(period_start_date) AS last_legacy_period
    FROM legacy
    GROUP BY chv_code_norm
)
SELECT
    chv_code_norm,
    chv_code_prefix,
    legacy_rows,
    legacy_district_count,
    legacy_district_codes,
    legacy_district_names,
    legacy_name_count,
    legacy_chv_names,
    first_legacy_period,
    last_legacy_period
FROM by_code
WHERE legacy_district_count <> 1
   OR legacy_name_count > 1
   OR chv_code_prefix IS DISTINCT FROM legacy_district_codes
ORDER BY chv_code_norm
LIMIT 100;

\echo '3) Legacy copy comparison: iccm.chv_malaria_data vs public.chv_malaria_data'
WITH iccm_legacy AS (
    SELECT
        NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), '')
            AS district_code,
        period_start_date
    FROM iccm.chv_malaria_data
),
public_legacy AS (
    SELECT
        NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), '')
            AS district_code,
        period_start_date
    FROM public.chv_malaria_data
),
iccm_keys AS (
    SELECT chv_code_norm, district_code, period_start_date, count(*) AS rows
    FROM iccm_legacy
    GROUP BY chv_code_norm, district_code, period_start_date
),
public_keys AS (
    SELECT chv_code_norm, district_code, period_start_date, count(*) AS rows
    FROM public_legacy
    GROUP BY chv_code_norm, district_code, period_start_date
),
all_keys AS (
    SELECT
        'iccm'::text AS source_name,
        chv_code_norm,
        district_code,
        period_start_date,
        rows
    FROM iccm_keys
    UNION ALL
    SELECT
        'public'::text AS source_name,
        chv_code_norm,
        district_code,
        period_start_date,
        rows
    FROM public_keys
),
key_compare AS (
    SELECT
        chv_code_norm,
        district_code,
        period_start_date,
        sum(rows) FILTER (WHERE source_name = 'iccm') AS iccm_rows,
        sum(rows) FILTER (WHERE source_name = 'public') AS public_rows
    FROM all_keys
    GROUP BY chv_code_norm, district_code, period_start_date
)
SELECT
    (SELECT count(*) FROM iccm_legacy) AS iccm_rows,
    (SELECT count(*) FROM public_legacy) AS public_rows,
    (SELECT count(DISTINCT chv_code_norm) FROM iccm_legacy) AS iccm_codes,
    (SELECT count(DISTINCT chv_code_norm) FROM public_legacy) AS public_codes,
    count(*) FILTER (WHERE public_rows IS NULL) AS keys_only_in_iccm,
    count(*) FILTER (WHERE iccm_rows IS NULL) AS keys_only_in_public,
    count(*) FILTER (WHERE iccm_rows IS DISTINCT FROM public_rows)
        AS key_row_count_mismatches
FROM key_compare;

\echo '4) Current CHV teams vs legacy admin district'
WITH legacy_by_code AS (
    SELECT
        NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        min(NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''))
            AS legacy_district_code,
        count(*) AS legacy_rows,
        count(DISTINCT NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''))
            FILTER (WHERE district_code IS NOT NULL) AS legacy_district_count,
        min(period_start_date) AS first_legacy_period,
        max(period_start_date) AS last_legacy_period
    FROM iccm.chv_malaria_data
    GROUP BY NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '')
),
chv_team AS (
    SELECT
        t.uid AS chv_team_uid,
        t.code AS chv_team_code,
        NULLIF(regexp_replace(t.code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        left(NULLIF(regexp_replace(t.code::text, '[^0-9]', '', 'g'), ''), 4)
            AS chv_code_prefix,
        COALESCE(t.disabled, false) AS team_disabled
    FROM public.team t
    JOIN public.activity a
        ON a.id = t.activity_id
    WHERE a.uid = 'ukOZze4TzAU'
)
SELECT
    CASE
        WHEN ct.team_disabled THEN 'disabled_chv_team'
        WHEN lbc.chv_code_norm IS NULL THEN 'current_team_not_in_legacy'
        WHEN lbc.legacy_district_count <> 1 THEN 'legacy_district_unstable'
        WHEN ct.chv_code_prefix = lbc.legacy_district_code
            THEN 'legacy_district_matches_team_code_prefix'
        ELSE 'legacy_district_differs_from_team_code_prefix'
    END AS comparison_status,
    count(*) AS chv_teams,
    count(DISTINCT ct.chv_code_norm) AS chv_codes
FROM chv_team ct
LEFT JOIN legacy_by_code lbc
    ON lbc.chv_code_norm = ct.chv_code_norm
GROUP BY
    CASE
        WHEN ct.team_disabled THEN 'disabled_chv_team'
        WHEN lbc.chv_code_norm IS NULL THEN 'current_team_not_in_legacy'
        WHEN lbc.legacy_district_count <> 1 THEN 'legacy_district_unstable'
        WHEN ct.chv_code_prefix = lbc.legacy_district_code
            THEN 'legacy_district_matches_team_code_prefix'
        ELSE 'legacy_district_differs_from_team_code_prefix'
    END
ORDER BY chv_teams DESC;

\echo '5) Current CHV assignment district vs legacy admin district'
WITH legacy_by_code AS (
    SELECT
        NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        min(NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''))
            AS legacy_district_code,
        count(DISTINCT NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''))
            FILTER (WHERE district_code IS NOT NULL) AS legacy_district_count
    FROM iccm.chv_malaria_data
    GROUP BY NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '')
)
SELECT
    CASE
        WHEN lbc.chv_code_norm IS NULL THEN 'no_legacy_admin_district'
        WHEN lbc.legacy_district_count <> 1 THEN 'legacy_district_unstable'
        WHEN s.assignment_district_org_unit_code IS NULL THEN 'assignment_district_missing'
        WHEN s.assignment_district_org_unit_code = lbc.legacy_district_code
            THEN 'assignment_district_matches_legacy'
        ELSE 'assignment_district_differs_from_legacy'
    END AS assignment_vs_legacy_status,
    count(*) AS scope_rows,
    count(DISTINCT s.chv_team_uid) AS chv_teams,
    count(DISTINCT s.chv_code_norm) AS chv_codes
FROM iccm_work.iccm_chv_scope_input s
LEFT JOIN legacy_by_code lbc
    ON lbc.chv_code_norm = s.chv_code_norm
WHERE s.scope_row_type = 'catchment_assignment'
GROUP BY
    CASE
        WHEN lbc.chv_code_norm IS NULL THEN 'no_legacy_admin_district'
        WHEN lbc.legacy_district_count <> 1 THEN 'legacy_district_unstable'
        WHEN s.assignment_district_org_unit_code IS NULL THEN 'assignment_district_missing'
        WHEN s.assignment_district_org_unit_code = lbc.legacy_district_code
            THEN 'assignment_district_matches_legacy'
        ELSE 'assignment_district_differs_from_legacy'
    END
ORDER BY scope_rows DESC;

\echo '6) Assignment vs legacy mismatch samples'
WITH legacy_by_code AS (
    SELECT
        NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        min(NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''))
            AS legacy_district_code,
        min(NULLIF(trim(district_name), '')) AS legacy_district_name,
        min(NULLIF(trim(chv_full_name), '')) AS legacy_chv_name,
        count(DISTINCT NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''))
            FILTER (WHERE district_code IS NOT NULL) AS legacy_district_count
    FROM iccm.chv_malaria_data
    GROUP BY NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '')
)
SELECT
    s.chv_code_norm,
    s.chv_team_name,
    lbc.legacy_chv_name,
    lbc.legacy_district_code,
    lbc.legacy_district_name,
    s.assignment_district_org_unit_code,
    s.assignment_district_org_unit_name,
    s.catchment_org_unit_code,
    s.catchment_org_unit_name,
    s.scope_quality_status,
    s.assignment_uid
FROM iccm_work.iccm_chv_scope_input s
JOIN legacy_by_code lbc
    ON lbc.chv_code_norm = s.chv_code_norm
WHERE s.scope_row_type = 'catchment_assignment'
  AND lbc.legacy_district_count = 1
  AND s.assignment_district_org_unit_code IS DISTINCT FROM lbc.legacy_district_code
ORDER BY s.chv_code_norm, s.assignment_district_org_unit_code, s.catchment_org_unit_code
LIMIT 100;

\echo '7) TFC target district vs legacy admin district'
WITH legacy_by_code AS (
    SELECT
        NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        min(NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''))
            AS legacy_district_code,
        count(DISTINCT NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''))
            FILTER (WHERE district_code IS NOT NULL) AS legacy_district_count
    FROM iccm.chv_malaria_data
    GROUP BY NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '')
)
SELECT
    CASE
        WHEN lbc.chv_code_norm IS NULL THEN 'target_not_in_legacy'
        WHEN lbc.legacy_district_count <> 1 THEN 'legacy_district_unstable'
        WHEN ai.target_parent_district_org_unit_code IS NULL THEN 'target_district_missing'
        WHEN ai.target_parent_district_org_unit_code = lbc.legacy_district_code
            THEN 'target_district_matches_legacy'
        ELSE 'target_district_differs_from_legacy'
    END AS target_vs_legacy_status,
    ai.authority_status,
    ai.bridge_quality_status,
    count(*) AS target_rows,
    count(DISTINCT ai.target_chv_code_norm) AS target_chv_codes,
    count(DISTINCT ai.tfc_team_uid) AS tfc_teams
FROM iccm_work.iccm_tfc_chv_authority_input ai
LEFT JOIN legacy_by_code lbc
    ON lbc.chv_code_norm = ai.target_chv_code_norm
GROUP BY
    CASE
        WHEN lbc.chv_code_norm IS NULL THEN 'target_not_in_legacy'
        WHEN lbc.legacy_district_count <> 1 THEN 'legacy_district_unstable'
        WHEN ai.target_parent_district_org_unit_code IS NULL THEN 'target_district_missing'
        WHEN ai.target_parent_district_org_unit_code = lbc.legacy_district_code
            THEN 'target_district_matches_legacy'
        ELSE 'target_district_differs_from_legacy'
    END,
    ai.authority_status,
    ai.bridge_quality_status
ORDER BY target_rows DESC;

\echo '8) Current platform-only CHV teams by code-prefix district'
WITH legacy_codes AS (
    SELECT DISTINCT NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '')
        AS chv_code_norm
    FROM iccm.chv_malaria_data
),
current_chv AS (
    SELECT DISTINCT
        s.chv_code_norm,
        s.chv_code_admin_district_prefix,
        s.chv_team_name,
        s.assignment_district_org_unit_code,
        s.assignment_district_org_unit_name,
        s.scope_quality_status
    FROM iccm_work.iccm_chv_scope_input s
    WHERE s.scope_row_type = 'catchment_assignment'
)
SELECT
    chv_code_admin_district_prefix,
    assignment_district_org_unit_code,
    assignment_district_org_unit_name,
    scope_quality_status,
    count(DISTINCT cc.chv_code_norm) AS current_platform_only_chv_codes
FROM current_chv cc
LEFT JOIN legacy_codes lc
    ON lc.chv_code_norm = cc.chv_code_norm
WHERE lc.chv_code_norm IS NULL
GROUP BY
    chv_code_admin_district_prefix,
    assignment_district_org_unit_code,
    assignment_district_org_unit_name,
    scope_quality_status
ORDER BY current_platform_only_chv_codes DESC, chv_code_admin_district_prefix
LIMIT 100;

\echo '9) Legacy-only CHV codes by last observed period'
WITH legacy_codes AS (
    SELECT
        NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        min(NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''))
            AS legacy_district_code,
        min(NULLIF(trim(district_name), '')) AS legacy_district_name,
        max(period_start_date) AS last_legacy_period
    FROM iccm.chv_malaria_data
    GROUP BY NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '')
),
current_chv_codes AS (
    SELECT DISTINCT chv_code_norm
    FROM iccm_work.iccm_chv_scope_input
)
SELECT
    legacy_district_code,
    legacy_district_name,
    last_legacy_period,
    count(*) AS legacy_only_codes
FROM legacy_codes lc
LEFT JOIN current_chv_codes cc
    ON cc.chv_code_norm = lc.chv_code_norm
WHERE cc.chv_code_norm IS NULL
GROUP BY legacy_district_code, legacy_district_name, last_legacy_period
ORDER BY last_legacy_period DESC NULLS LAST, legacy_only_codes DESC
LIMIT 100;
