-- Build the ICCM generated CHV admin-district input.
--
-- Grain:
-- - one CHV code known from legacy monthly history, current CHV team-position
--   evidence, or current TFC target org-unit evidence.
--
-- This table models candidate durable CHV admin district. It does not define
-- CHV catchment/work-area scope, TFC responsibility, or observed reporting.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.iccm_chv_admin_district_input;

CREATE TABLE iccm_work.iccm_chv_admin_district_input AS
WITH legacy_by_code AS (
    SELECT
        NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '') AS chv_code_norm,
        left(NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), ''), 4)
            AS chv_code_admin_district_prefix,
        count(*) AS legacy_rows,
        count(DISTINCT NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''))
            FILTER (WHERE district_code IS NOT NULL) AS legacy_district_count,
        min(NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''))
            AS legacy_district_code,
        string_agg(
            DISTINCT NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), ''),
            ' | '
            ORDER BY NULLIF(regexp_replace(district_code::text, '[^0-9]', '', 'g'), '')
        ) FILTER (WHERE district_code IS NOT NULL) AS legacy_district_codes,
        min(NULLIF(trim(district_name), '')) AS legacy_district_name,
        string_agg(DISTINCT NULLIF(trim(district_name), ''), ' | '
            ORDER BY NULLIF(trim(district_name), ''))
            FILTER (WHERE NULLIF(trim(district_name), '') IS NOT NULL)
            AS legacy_district_names,
        count(DISTINCT NULLIF(trim(chv_full_name), ''))
            FILTER (WHERE NULLIF(trim(chv_full_name), '') IS NOT NULL)
            AS legacy_chv_name_count,
        min(NULLIF(trim(chv_full_name), '')) AS legacy_chv_name,
        string_agg(DISTINCT NULLIF(trim(chv_full_name), ''), ' | '
            ORDER BY NULLIF(trim(chv_full_name), ''))
            FILTER (WHERE NULLIF(trim(chv_full_name), '') IS NOT NULL)
            AS legacy_chv_names,
        min(period_start_date) AS first_legacy_period,
        max(period_start_date) AS last_legacy_period
    FROM iccm.chv_malaria_data
    GROUP BY NULLIF(regexp_replace(chv_code::text, '[^0-9]', '', 'g'), '')
),
current_scope AS (
    SELECT
        s.chv_code_norm,
        min(s.chv_code_admin_district_prefix) AS chv_code_admin_district_prefix,
        count(DISTINCT s.chv_team_uid) AS current_chv_team_count,
        min(s.chv_team_uid) AS chv_team_uid,
        min(s.chv_team_code) AS chv_team_code,
        min(s.chv_team_name) AS chv_team_name,
        min(s.app_user_first_names) AS app_user_first_names,
        max(s.active_assignment_count) AS active_assignment_count,
        max(s.catchment_count) AS catchment_count,
        max(s.assignment_district_count) AS assignment_district_count,
        count(*) FILTER (WHERE s.scope_row_type = 'catchment_assignment')
            AS catchment_assignment_rows,
        count(*) FILTER (WHERE s.scope_row_type <> 'catchment_assignment')
            AS non_assignment_scope_rows,
        count(*) FILTER (
            WHERE s.scope_quality_status LIKE 'valid_with_warning%'
        ) AS warning_scope_rows,
        string_agg(DISTINCT s.assignment_district_org_unit_code, ' | '
            ORDER BY s.assignment_district_org_unit_code)
            FILTER (WHERE s.assignment_district_org_unit_code IS NOT NULL)
            AS assignment_district_codes,
        string_agg(DISTINCT s.assignment_district_org_unit_name, ' | '
            ORDER BY s.assignment_district_org_unit_name)
            FILTER (WHERE s.assignment_district_org_unit_name IS NOT NULL)
            AS assignment_district_names
    FROM iccm_work.iccm_chv_scope_input s
    GROUP BY s.chv_code_norm
),
tfc_target AS (
    SELECT
        ai.target_chv_code_norm AS chv_code_norm,
        min(ai.target_chv_code_district_prefix) AS chv_code_admin_district_prefix,
        count(*) AS tfc_target_rows,
        count(DISTINCT ai.target_chv_org_unit_uid) AS tfc_target_org_unit_count,
        count(DISTINCT ai.tfc_team_uid) AS tfc_team_count,
        count(*) FILTER (WHERE ai.authority_status = 'valid') AS tfc_valid_target_rows,
        count(*) FILTER (WHERE ai.authority_status = 'valid_with_warning')
            AS tfc_warning_target_rows,
        count(*) FILTER (WHERE ai.authority_status = 'unresolved')
            AS tfc_unresolved_target_rows,
        min(ai.target_chv_org_unit_uid) AS target_chv_org_unit_uid,
        min(ai.target_chv_org_unit_code) AS target_chv_org_unit_code,
        min(ai.target_chv_org_unit_name) AS target_chv_org_unit_name,
        count(DISTINCT ai.target_parent_district_org_unit_code)
            FILTER (WHERE ai.target_parent_district_org_unit_code IS NOT NULL)
            AS target_parent_district_count,
        string_agg(DISTINCT ai.target_parent_district_org_unit_code, ' | '
            ORDER BY ai.target_parent_district_org_unit_code)
            FILTER (WHERE ai.target_parent_district_org_unit_code IS NOT NULL)
            AS target_parent_district_codes,
        string_agg(DISTINCT ai.target_parent_district_org_unit_name, ' | '
            ORDER BY ai.target_parent_district_org_unit_name)
            FILTER (WHERE ai.target_parent_district_org_unit_name IS NOT NULL)
            AS target_parent_district_names,
        string_agg(DISTINCT ai.tfc_team_code, ' | ' ORDER BY ai.tfc_team_code)
            FILTER (WHERE ai.tfc_team_code IS NOT NULL) AS tfc_team_codes
    FROM iccm_work.iccm_tfc_chv_authority_input ai
    GROUP BY ai.target_chv_code_norm
),
code_universe AS (
    SELECT chv_code_norm FROM legacy_by_code
    UNION
    SELECT chv_code_norm FROM current_scope
    UNION
    SELECT chv_code_norm FROM tfc_target
),
candidate_pre AS (
    SELECT
        cu.chv_code_norm,
        COALESCE(
            lb.chv_code_admin_district_prefix,
            cs.chv_code_admin_district_prefix,
            tt.chv_code_admin_district_prefix,
            left(cu.chv_code_norm, 4)
        ) AS chv_code_admin_district_prefix,
        lb.legacy_rows,
        lb.legacy_district_count,
        lb.legacy_district_code,
        lb.legacy_district_codes,
        lb.legacy_district_name,
        lb.legacy_district_names,
        lb.legacy_chv_name_count,
        lb.legacy_chv_name,
        lb.legacy_chv_names,
        lb.first_legacy_period,
        lb.last_legacy_period,
        cs.current_chv_team_count,
        cs.chv_team_uid,
        cs.chv_team_code,
        cs.chv_team_name,
        cs.app_user_first_names,
        cs.active_assignment_count,
        cs.catchment_count,
        cs.assignment_district_count,
        cs.catchment_assignment_rows,
        cs.non_assignment_scope_rows,
        cs.warning_scope_rows,
        cs.assignment_district_codes,
        cs.assignment_district_names,
        tt.tfc_target_rows,
        tt.tfc_target_org_unit_count,
        tt.tfc_team_count,
        tt.tfc_valid_target_rows,
        tt.tfc_warning_target_rows,
        tt.tfc_unresolved_target_rows,
        tt.target_chv_org_unit_uid,
        tt.target_chv_org_unit_code,
        tt.target_chv_org_unit_name,
        tt.target_parent_district_count,
        tt.target_parent_district_codes,
        tt.target_parent_district_names,
        tt.tfc_team_codes,
        CASE
            WHEN lb.chv_code_norm IS NOT NULL THEN lb.legacy_district_code
            ELSE COALESCE(
                cs.chv_code_admin_district_prefix,
                tt.chv_code_admin_district_prefix,
                left(cu.chv_code_norm, 4)
            )
        END AS candidate_admin_district_code,
        CASE
            WHEN lb.chv_code_norm IS NOT NULL
                THEN 'legacy_monthly_district'
            WHEN cs.chv_code_norm IS NOT NULL
             AND tt.chv_code_norm IS NOT NULL
                THEN 'chv_code_prefix_current_platform_and_tfc_target'
            WHEN cs.chv_code_norm IS NOT NULL
                THEN 'chv_code_prefix_current_platform_only'
            WHEN tt.chv_code_norm IS NOT NULL
                THEN 'chv_code_prefix_tfc_target_only_planned_new'
            ELSE 'unresolved_no_source_evidence'
        END AS admin_source_policy,
        CASE
            WHEN lb.chv_code_norm IS NOT NULL
             AND cs.chv_code_norm IS NOT NULL
             AND tt.chv_code_norm IS NOT NULL
                THEN 'legacy_current_and_tfc_target'
            WHEN lb.chv_code_norm IS NOT NULL
             AND cs.chv_code_norm IS NOT NULL
                THEN 'legacy_and_current'
            WHEN lb.chv_code_norm IS NOT NULL
             AND tt.chv_code_norm IS NOT NULL
                THEN 'legacy_and_tfc_target_only'
            WHEN lb.chv_code_norm IS NOT NULL
                THEN 'legacy_only'
            WHEN cs.chv_code_norm IS NOT NULL
             AND tt.chv_code_norm IS NOT NULL
                THEN 'current_platform_and_tfc_target'
            WHEN cs.chv_code_norm IS NOT NULL
                THEN 'current_platform_only'
            WHEN tt.chv_code_norm IS NOT NULL
                THEN 'tfc_target_only_planned_new'
            ELSE 'unknown'
        END AS identity_evidence_status
    FROM code_universe cu
    LEFT JOIN legacy_by_code lb
        ON lb.chv_code_norm = cu.chv_code_norm
    LEFT JOIN current_scope cs
        ON cs.chv_code_norm = cu.chv_code_norm
    LEFT JOIN tfc_target tt
        ON tt.chv_code_norm = cu.chv_code_norm
),
assignment_compare AS (
    SELECT
        cp.chv_code_norm,
        count(*) FILTER (
            WHERE s.scope_row_type = 'catchment_assignment'
              AND s.assignment_district_org_unit_code IS NOT NULL
              AND s.assignment_district_org_unit_code = cp.candidate_admin_district_code
        ) AS assignment_district_match_rows,
        count(*) FILTER (
            WHERE s.scope_row_type = 'catchment_assignment'
              AND s.assignment_district_org_unit_code IS NOT NULL
              AND s.assignment_district_org_unit_code <> cp.candidate_admin_district_code
        ) AS assignment_district_mismatch_rows,
        count(*) FILTER (
            WHERE s.scope_row_type = 'catchment_assignment'
              AND s.assignment_district_org_unit_code IS NULL
        ) AS assignment_district_missing_rows
    FROM candidate_pre cp
    LEFT JOIN iccm_work.iccm_chv_scope_input s
        ON s.chv_code_norm = cp.chv_code_norm
    GROUP BY cp.chv_code_norm
),
tfc_compare AS (
    SELECT
        cp.chv_code_norm,
        count(*) FILTER (
            WHERE ai.target_parent_district_org_unit_code IS NOT NULL
              AND ai.target_parent_district_org_unit_code = cp.candidate_admin_district_code
        ) AS tfc_target_district_match_rows,
        count(*) FILTER (
            WHERE ai.target_parent_district_org_unit_code IS NOT NULL
              AND ai.target_parent_district_org_unit_code <> cp.candidate_admin_district_code
        ) AS tfc_target_district_mismatch_rows,
        count(*) FILTER (
            WHERE ai.target_parent_district_org_unit_code IS NULL
        ) AS tfc_target_district_missing_rows
    FROM candidate_pre cp
    LEFT JOIN iccm_work.iccm_tfc_chv_authority_input ai
        ON ai.target_chv_code_norm = cp.chv_code_norm
    GROUP BY cp.chv_code_norm
),
district_ref AS (
    SELECT
        ou.code AS district_org_unit_code,
        min(ou.uid) AS district_org_unit_uid,
        min(ou.name) AS district_org_unit_name,
        count(*) AS district_org_unit_rows
    FROM public.org_unit ou
    WHERE ou.level = 3
    GROUP BY ou.code
),
enriched AS (
    SELECT
        cp.*,
        dr.district_org_unit_uid AS candidate_admin_district_org_unit_uid,
        dr.district_org_unit_name AS candidate_admin_district_org_unit_name,
        COALESCE(dr.district_org_unit_rows, 0) AS candidate_admin_district_org_unit_rows,
        COALESCE(ac.assignment_district_match_rows, 0) AS assignment_district_match_rows,
        COALESCE(ac.assignment_district_mismatch_rows, 0) AS assignment_district_mismatch_rows,
        COALESCE(ac.assignment_district_missing_rows, 0) AS assignment_district_missing_rows,
        COALESCE(tc.tfc_target_district_match_rows, 0) AS tfc_target_district_match_rows,
        COALESCE(tc.tfc_target_district_mismatch_rows, 0) AS tfc_target_district_mismatch_rows,
        COALESCE(tc.tfc_target_district_missing_rows, 0) AS tfc_target_district_missing_rows
    FROM candidate_pre cp
    LEFT JOIN district_ref dr
        ON dr.district_org_unit_code = cp.candidate_admin_district_code
    LEFT JOIN assignment_compare ac
        ON ac.chv_code_norm = cp.chv_code_norm
    LEFT JOIN tfc_compare tc
        ON tc.chv_code_norm = cp.chv_code_norm
)
SELECT
    md5('chv_admin_district:' || chv_code_norm) AS chv_admin_input_key,
    'chv_admin_district'::text AS authority_slice,
    chv_code_norm,
    chv_code_admin_district_prefix,
    identity_evidence_status,
    admin_source_policy,
    candidate_admin_district_code,
    candidate_admin_district_org_unit_uid,
    candidate_admin_district_org_unit_name,
    candidate_admin_district_org_unit_rows,
    legacy_rows,
    legacy_district_count,
    legacy_district_code,
    legacy_district_codes,
    legacy_district_name,
    legacy_district_names,
    legacy_chv_name_count,
    legacy_chv_name,
    legacy_chv_names,
    first_legacy_period,
    last_legacy_period,
    current_chv_team_count,
    chv_team_uid,
    chv_team_code,
    chv_team_name,
    app_user_first_names,
    active_assignment_count,
    catchment_count,
    assignment_district_count,
    catchment_assignment_rows,
    non_assignment_scope_rows,
    warning_scope_rows,
    assignment_district_codes,
    assignment_district_names,
    assignment_district_match_rows,
    assignment_district_mismatch_rows,
    assignment_district_missing_rows,
    tfc_target_rows,
    tfc_target_org_unit_count,
    tfc_team_count,
    tfc_valid_target_rows,
    tfc_warning_target_rows,
    tfc_unresolved_target_rows,
    target_chv_org_unit_uid,
    target_chv_org_unit_code,
    target_chv_org_unit_name,
    target_parent_district_count,
    target_parent_district_codes,
    target_parent_district_names,
    tfc_team_codes,
    tfc_target_district_match_rows,
    tfc_target_district_mismatch_rows,
    tfc_target_district_missing_rows,
    CASE
        WHEN COALESCE(legacy_district_count, 1) > 1
            THEN 'ambiguous_legacy_multiple_districts'
        WHEN candidate_admin_district_code IS NULL
            THEN 'unresolved_no_admin_district_code'
        WHEN candidate_admin_district_org_unit_uid IS NULL
            THEN 'unresolved_admin_district_not_in_platform'
        WHEN COALESCE(current_chv_team_count, 0) > 1
            THEN 'ambiguous_multiple_current_chv_teams'
        WHEN identity_evidence_status IN (
            'legacy_and_tfc_target_only',
            'tfc_target_only_planned_new'
        )
            THEN 'valid_with_warning_target_only_identity'
        WHEN assignment_district_mismatch_rows > 0
         AND tfc_target_district_mismatch_rows > 0
            THEN 'valid_with_warning_assignment_and_tfc_target_district_mismatch'
        WHEN assignment_district_mismatch_rows > 0
            THEN 'valid_with_warning_assignment_district_mismatch'
        WHEN tfc_target_district_mismatch_rows > 0
            THEN 'valid_with_warning_tfc_target_district_mismatch'
        WHEN COALESCE(assignment_district_count, 0) > 1
            THEN 'valid_with_warning_multiple_assignment_districts'
        WHEN COALESCE(target_parent_district_count, 0) > 1
            THEN 'valid_with_warning_multiple_tfc_target_districts'
        ELSE 'valid'
    END AS admin_quality_status,
    CASE
        WHEN COALESCE(legacy_district_count, 1) > 1
          OR COALESCE(current_chv_team_count, 0) > 1
            THEN 'ambiguous'
        WHEN candidate_admin_district_code IS NULL
          OR candidate_admin_district_org_unit_uid IS NULL
            THEN 'unresolved'
        WHEN identity_evidence_status IN (
            'legacy_and_tfc_target_only',
            'tfc_target_only_planned_new'
        )
          OR assignment_district_mismatch_rows > 0
          OR tfc_target_district_mismatch_rows > 0
          OR COALESCE(assignment_district_count, 0) > 1
          OR COALESCE(target_parent_district_count, 0) > 1
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS admin_status,
    'legacy_monthly_or_chv_code_prefix'::text AS source_authority,
    'legacy_monthly_district_wins_else_code_prefix'::text AS admin_policy,
    'admin_identity_only_not_catchment_or_tfc_scope'::text AS relationship_policy,
    now() AS built_at
FROM enriched;

CREATE UNIQUE INDEX iccm_chv_admin_district_input_key_idx
    ON iccm_work.iccm_chv_admin_district_input (chv_admin_input_key);

CREATE UNIQUE INDEX iccm_chv_admin_district_input_code_idx
    ON iccm_work.iccm_chv_admin_district_input (chv_code_norm);

CREATE INDEX iccm_chv_admin_district_input_status_idx
    ON iccm_work.iccm_chv_admin_district_input (admin_status, admin_quality_status);

CREATE INDEX iccm_chv_admin_district_input_district_idx
    ON iccm_work.iccm_chv_admin_district_input (candidate_admin_district_code);

COMMENT ON TABLE iccm_work.iccm_chv_admin_district_input IS
    'Generated ICCM reference candidate for CHV admin-district evidence. Legacy monthly district wins where present; otherwise CHV code prefix is used. Assignment and TFC target districts remain scope/responsibility evidence only.';
