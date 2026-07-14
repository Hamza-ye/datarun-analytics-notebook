-- Build the ICCM observed participation context projection.
--
-- Grain:
-- - one row per iccm_work.iccm_observed_participation row.
--
-- This projection joins checked CHV scope, TFC target responsibility, and CHV
-- admin-district context onto the source-faithful observed participation
-- surface. It must preserve every observed participation row, including source
-- unresolved rows.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.iccm_observed_participation_context;

CREATE TABLE iccm_work.iccm_observed_participation_context AS
WITH chv_actor AS (
    SELECT
        s.chv_team_uid,
        s.chv_team_code,
        s.chv_code_norm,
        min(s.chv_team_name) AS chv_team_name,
        min(s.app_user_first_names) AS chv_app_user_first_names,
        max(s.active_assignment_count) AS active_assignment_count,
        max(s.catchment_count) AS catchment_count,
        max(s.assignment_district_count) AS assignment_district_count,
        min(s.scope_quality_status) AS actor_scope_quality_status
    FROM iccm_work.iccm_chv_scope_input s
    GROUP BY s.chv_team_uid, s.chv_team_code, s.chv_code_norm
),
chv_assignment_scope AS (
    SELECT
        s.assignment_uid,
        min(s.chv_team_uid) AS chv_team_uid,
        min(s.catchment_org_unit_uid) AS catchment_org_unit_uid,
        min(s.catchment_org_unit_code) AS catchment_org_unit_code,
        min(s.catchment_org_unit_name) AS catchment_org_unit_name,
        min(s.assignment_district_org_unit_code)
            AS assignment_district_org_unit_code,
        min(s.assignment_district_org_unit_name)
            AS assignment_district_org_unit_name,
        min(s.scope_quality_status) AS assignment_scope_quality_status
    FROM iccm_work.iccm_chv_scope_input s
    WHERE s.assignment_uid IS NOT NULL
    GROUP BY s.assignment_uid
),
joined AS (
    SELECT
        p.*,
        ca.chv_team_uid AS actor_chv_team_uid,
        ca.chv_team_code AS actor_chv_team_code,
        ca.chv_code_norm AS actor_chv_code_norm,
        ca.chv_team_name AS actor_chv_team_name,
        ca.chv_app_user_first_names,
        ca.active_assignment_count AS actor_chv_active_assignment_count,
        ca.catchment_count AS actor_chv_catchment_count,
        ca.assignment_district_count AS actor_chv_assignment_district_count,
        ca.actor_scope_quality_status,
        cas.catchment_org_unit_uid,
        cas.catchment_org_unit_code,
        cas.catchment_org_unit_name,
        cas.assignment_district_org_unit_code,
        cas.assignment_district_org_unit_name,
        cas.assignment_scope_quality_status,
        ai.authority_input_key AS tfc_authority_input_key,
        ai.authority_status AS tfc_authority_status,
        ai.bridge_quality_status AS tfc_bridge_quality_status,
        ai.tfc_team_uid,
        ai.tfc_team_code,
        ai.tfc_team_name,
        ai.tfc_app_user_first_names,
        ai.target_chv_org_unit_uid,
        ai.target_chv_org_unit_code,
        ai.target_chv_org_unit_name,
        ai.target_chv_code_norm,
        ai.target_parent_district_org_unit_code,
        ai.target_parent_district_org_unit_name,
        ai.chv_team_uid AS target_chv_team_uid,
        ai.chv_team_code AS target_chv_team_code,
        ai.chv_team_name AS target_chv_team_name,
        adm_actor.chv_admin_input_key AS actor_chv_admin_input_key,
        adm_actor.admin_status AS actor_chv_admin_status,
        adm_actor.admin_quality_status AS actor_chv_admin_quality_status,
        adm_actor.candidate_admin_district_code
            AS actor_chv_admin_district_code,
        adm_actor.candidate_admin_district_org_unit_name
            AS actor_chv_admin_district_name,
        adm_actor.identity_evidence_status
            AS actor_chv_admin_identity_evidence_status,
        adm_target.chv_admin_input_key AS target_chv_admin_input_key,
        adm_target.admin_status AS target_chv_admin_status,
        adm_target.admin_quality_status AS target_chv_admin_quality_status,
        adm_target.candidate_admin_district_code
            AS target_chv_admin_district_code,
        adm_target.candidate_admin_district_org_unit_name
            AS target_chv_admin_district_name,
        adm_target.identity_evidence_status
            AS target_chv_admin_identity_evidence_status
    FROM iccm_work.iccm_observed_participation p
    LEFT JOIN chv_actor ca
        ON ca.chv_team_uid = p.actor_team_uid
       AND p.observed_lane = 'chv_direct_work'
    LEFT JOIN chv_assignment_scope cas
        ON cas.assignment_uid = p.assignment_uid
       AND cas.chv_team_uid = p.actor_team_uid
       AND p.observed_lane = 'chv_direct_work'
    LEFT JOIN iccm_work.iccm_tfc_chv_authority_input ai
        ON ai.tfc_assignment_uid = p.assignment_uid
       AND p.observed_lane = 'tfc_monthly_support'
    LEFT JOIN iccm_work.iccm_chv_admin_district_input adm_actor
        ON adm_actor.chv_code_norm = ca.chv_code_norm
       AND adm_actor.current_chv_team_count IS NOT NULL
       AND p.observed_lane = 'chv_direct_work'
    LEFT JOIN iccm_work.iccm_chv_admin_district_input adm_target
        ON adm_target.chv_code_norm = ai.target_chv_code_norm
       AND p.observed_lane = 'tfc_monthly_support'
)
SELECT
    md5(
        'iccm_observed_participation_context:'
        || observed_participation_key
    ) AS observed_participation_context_key,
    observed_participation_key,
    observed_lane,
    work_type,
    activity_uid,
    activity_code,
    activity_name,
    template_uid,
    template_code,
    template_name,
    submission_uid,
    submission_id,
    submission_serial_number,
    submission_status,
    assignment_uid,
    root_event_id,
    root_event_type,
    root_event_created_at,
    root_event_start_time,
    root_event_updated_at,
    root_event_canonical_element_id,
    root_event_submission_creation_time,
    actor_team_uid,
    actor_team_code,
    observed_actor_entity_type,
    submission_org_unit_uid,
    submission_org_unit_code,
    submission_org_unit_name,
    submission_created_date,
    start_entry_time,
    finished_entry_time,
    submission_last_modified_date,
    template_version_no,
    template_version_uid,
    active_event_count,
    active_root_event_count,
    active_detail_event_count,
    active_repeat_event_count,
    first_event_created_at,
    last_event_created_at,
    active_tall_row_count,
    canonical_element_count,
    repeat_instance_count,
    value_text_rows,
    value_number_rows,
    value_bool_rows,
    value_json_rows,
    value_ref_rows,
    observed_quality_status,
    observed_status,
    observed_source_authority,
    observed_projection_policy,
    CASE WHEN observed_lane = 'chv_direct_work' THEN actor_chv_team_uid END
        AS observed_chv_team_uid,
    CASE WHEN observed_lane = 'chv_direct_work' THEN actor_chv_team_code END
        AS observed_chv_team_code,
    CASE WHEN observed_lane = 'chv_direct_work' THEN actor_chv_code_norm END
        AS observed_chv_code_norm,
    CASE WHEN observed_lane = 'chv_direct_work' THEN actor_chv_team_name END
        AS observed_chv_team_name,
    CASE WHEN observed_lane = 'chv_direct_work' THEN chv_app_user_first_names END
        AS observed_chv_app_user_first_names,
    CASE WHEN observed_lane = 'chv_direct_work' THEN actor_chv_admin_district_code END
        AS observed_chv_admin_district_code,
    CASE WHEN observed_lane = 'chv_direct_work' THEN actor_chv_admin_district_name END
        AS observed_chv_admin_district_name,
    CASE WHEN observed_lane = 'chv_direct_work' THEN actor_chv_admin_status END
        AS observed_chv_admin_status,
    CASE WHEN observed_lane = 'chv_direct_work' THEN actor_chv_admin_quality_status END
        AS observed_chv_admin_quality_status,
    CASE WHEN observed_lane = 'chv_direct_work' THEN actor_chv_admin_identity_evidence_status END
        AS observed_chv_admin_identity_evidence_status,
    CASE WHEN observed_lane = 'chv_direct_work' THEN catchment_org_unit_uid END
        AS observed_chv_catchment_org_unit_uid,
    CASE WHEN observed_lane = 'chv_direct_work' THEN catchment_org_unit_code END
        AS observed_chv_catchment_org_unit_code,
    CASE WHEN observed_lane = 'chv_direct_work' THEN catchment_org_unit_name END
        AS observed_chv_catchment_org_unit_name,
    CASE WHEN observed_lane = 'chv_direct_work' THEN assignment_district_org_unit_code END
        AS observed_assignment_district_code,
    CASE WHEN observed_lane = 'chv_direct_work' THEN assignment_district_org_unit_name END
        AS observed_assignment_district_name,
    CASE WHEN observed_lane = 'chv_direct_work' THEN assignment_scope_quality_status END
        AS observed_assignment_scope_quality_status,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN tfc_authority_input_key END
        AS tfc_authority_input_key,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN tfc_authority_status END
        AS tfc_authority_status,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN tfc_bridge_quality_status END
        AS tfc_bridge_quality_status,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN tfc_team_uid END
        AS tfc_team_uid,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN tfc_team_code END
        AS tfc_team_code,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN tfc_team_name END
        AS tfc_team_name,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN tfc_app_user_first_names END
        AS tfc_app_user_first_names,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_org_unit_uid END
        AS target_chv_org_unit_uid,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_org_unit_code END
        AS target_chv_org_unit_code,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_org_unit_name END
        AS target_chv_org_unit_name,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_code_norm END
        AS target_chv_code_norm,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_team_uid END
        AS target_chv_team_uid,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_team_code END
        AS target_chv_team_code,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_team_name END
        AS target_chv_team_name,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_admin_district_code END
        AS target_chv_admin_district_code,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_admin_district_name END
        AS target_chv_admin_district_name,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_admin_status END
        AS target_chv_admin_status,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_admin_quality_status END
        AS target_chv_admin_quality_status,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_chv_admin_identity_evidence_status END
        AS target_chv_admin_identity_evidence_status,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_parent_district_org_unit_code END
        AS target_parent_district_org_unit_code,
    CASE WHEN observed_lane = 'tfc_monthly_support' THEN target_parent_district_org_unit_name END
        AS target_parent_district_org_unit_name,
    CASE
        WHEN observed_lane = 'chv_direct_work'
            THEN 'current_chv_actor_team_uid_to_checked_context'
        WHEN observed_lane = 'tfc_monthly_support'
            THEN 'tfc_assignment_target_context_not_chv_observed_actor'
    END AS context_join_policy,
    CASE
        WHEN observed_status = 'unresolved'
            THEN observed_quality_status
        WHEN observed_lane = 'chv_direct_work'
         AND actor_chv_team_uid IS NULL
            THEN 'unresolved_no_current_chv_actor_identity'
        WHEN observed_lane = 'chv_direct_work'
         AND actor_chv_admin_input_key IS NULL
            THEN 'unresolved_no_current_chv_admin_identity'
        WHEN observed_lane = 'tfc_monthly_support'
         AND tfc_authority_input_key IS NULL
            THEN 'unresolved_no_tfc_assignment_authority'
        WHEN observed_lane = 'tfc_monthly_support'
         AND tfc_authority_status = 'unresolved'
            THEN tfc_bridge_quality_status
        WHEN observed_status = 'valid_with_warning'
            THEN observed_quality_status
        WHEN observed_lane = 'chv_direct_work'
         AND assignment_uid IS NOT NULL
         AND catchment_org_unit_uid IS NULL
            THEN 'valid_with_warning_no_exact_assignment_scope'
        WHEN observed_lane = 'chv_direct_work'
         AND actor_chv_admin_status = 'valid_with_warning'
            THEN actor_chv_admin_quality_status
        WHEN observed_lane = 'tfc_monthly_support'
         AND tfc_authority_status = 'valid_with_warning'
            THEN tfc_bridge_quality_status
        ELSE 'valid'
    END AS context_quality_status,
    CASE
        WHEN observed_status = 'unresolved'
          OR (
              observed_lane = 'chv_direct_work'
              AND (
                  actor_chv_team_uid IS NULL
                  OR actor_chv_admin_input_key IS NULL
              )
          )
          OR (
              observed_lane = 'tfc_monthly_support'
              AND (
                  tfc_authority_input_key IS NULL
                  OR tfc_authority_status = 'unresolved'
              )
          )
            THEN 'unresolved'
        WHEN observed_status = 'valid_with_warning'
          OR (
              observed_lane = 'chv_direct_work'
              AND assignment_uid IS NOT NULL
              AND catchment_org_unit_uid IS NULL
          )
          OR (
              observed_lane = 'chv_direct_work'
              AND actor_chv_admin_status = 'valid_with_warning'
          )
          OR (
              observed_lane = 'tfc_monthly_support'
              AND tfc_authority_status = 'valid_with_warning'
          )
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS context_status,
    'iccm_observed_participation + iccm_chv_scope_input + iccm_tfc_chv_authority_input + iccm_chv_admin_district_input'::text
        AS context_source_inputs,
    'observed_participation_preserved_with_checked_reference_context'::text
        AS context_projection_policy,
    now() AS built_at
FROM joined;

CREATE UNIQUE INDEX iccm_observed_participation_context_key_idx
    ON iccm_work.iccm_observed_participation_context (
        observed_participation_context_key
    );

CREATE UNIQUE INDEX iccm_observed_participation_context_observed_idx
    ON iccm_work.iccm_observed_participation_context (
        observed_participation_key
    );

CREATE INDEX iccm_observed_participation_context_lane_idx
    ON iccm_work.iccm_observed_participation_context (
        observed_lane,
        work_type,
        context_status
    );

CREATE INDEX iccm_observed_participation_context_chv_idx
    ON iccm_work.iccm_observed_participation_context (
        observed_chv_team_uid,
        observed_chv_code_norm
    );

CREATE INDEX iccm_observed_participation_context_target_idx
    ON iccm_work.iccm_observed_participation_context (
        target_chv_team_uid,
        target_chv_code_norm
    );

COMMENT ON TABLE iccm_work.iccm_observed_participation_context IS
    'Generated ICCM observed participation context projection at observed participation grain. It preserves every source-faithful observed participation row and adds checked CHV scope, TFC responsibility, and admin-district context with separate context status; not a service metric, completeness surface, denominator, or BI mart.';
