-- Build the ICCM observed-work overlay.
--
-- Grain:
-- - one active root event per active submission for the current CHV direct
--   and TFC monthly support lanes.
--
-- This is a transitional overlay: it combines observed participation/source
-- lineage with CHV scope, TFC responsibility, and admin-district context for
-- checked evidence. It is not the durable observed-extraction contract.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.iccm_observed_work_overlay;

CREATE TABLE iccm_work.iccm_observed_work_overlay AS
WITH template_scope AS (
    SELECT *
    FROM (
        VALUES
            (
                'ukOZze4TzAU'::text,
                'RQlMiMcukid'::text,
                'chv_direct_work'::text,
                'awareness'::text
            ),
            (
                'ukOZze4TzAU'::text,
                'KcsA3KETRbY'::text,
                'chv_direct_work'::text,
                'case_register'::text
            ),
            (
                'ukOZze4TzAU'::text,
                'zglED4TsbTh'::text,
                'chv_direct_work'::text,
                'stock_consumption'::text
            ),
            (
                'XOfojOXGhhn'::text,
                'uTociSCWOiK'::text,
                'tfc_monthly_support'::text,
                'tfc_monthly_report'::text
            )
    ) AS v(activity_uid, template_uid, observed_lane, work_type)
),
template_meta AS (
    SELECT
        ts.activity_uid,
        a.code AS activity_code,
        a.name AS activity_name,
        ts.template_uid,
        dt.code AS template_code,
        dt.name AS template_name,
        ts.observed_lane,
        ts.work_type
    FROM template_scope ts
    LEFT JOIN public.activity a
        ON a.uid = ts.activity_uid
    LEFT JOIN public.data_template dt
        ON dt.uid = ts.template_uid
),
active_submission AS (
    SELECT
        tm.*,
        ds.id AS submission_id,
        ds.uid AS submission_uid,
        ds.serial_number AS submission_serial_number,
        ds.status AS submission_status,
        ds.team_uid AS actor_team_uid,
        ds.team_code AS actor_team_code,
        ds.org_unit_uid AS submission_org_unit_uid,
        ds.org_unit_code AS submission_org_unit_code,
        ds.org_unit_name AS submission_org_unit_name,
        ds.assignment_uid,
        ds.created_date AS submission_created_date,
        ds.start_entry_time,
        ds.finished_entry_time,
        ds.last_modified_date AS submission_last_modified_date,
        ds.template_version_no,
        ds.template_version_uid
    FROM template_meta tm
    JOIN public.data_submission ds
        ON ds.activity_uid = tm.activity_uid
       AND ds.template_uid = tm.template_uid
    WHERE NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
),
active_event AS (
    SELECT
        e.*
    FROM public.events e
    JOIN active_submission s
        ON s.submission_uid = e.submission_uid
       AND s.activity_uid = e.activity_uid
       AND s.template_uid = e.template_uid
    WHERE e.deleted_at IS NULL
),
root_event AS (
    SELECT
        s.*,
        e.event_id AS root_event_id,
        e.event_type AS root_event_type,
        e.created_at AS root_event_created_at,
        e.start_time AS root_event_start_time,
        e.updated_at AS root_event_updated_at,
        e.event_ce_id AS root_event_canonical_element_id,
        e.submission_creation_time AS root_event_submission_creation_time
    FROM active_submission s
    JOIN active_event e
        ON e.submission_uid = s.submission_uid
       AND e.activity_uid = s.activity_uid
       AND e.template_uid = s.template_uid
       AND e.parent_event_id IS NULL
),
event_rollup AS (
    SELECT
        e.submission_uid,
        count(*) AS active_event_count,
        count(*) FILTER (WHERE e.parent_event_id IS NULL) AS active_root_event_count,
        count(*) FILTER (WHERE e.parent_event_id IS NOT NULL) AS active_detail_event_count,
        count(*) FILTER (WHERE e.event_type = 'repeat') AS active_repeat_event_count,
        min(e.created_at) AS first_event_created_at,
        max(e.created_at) AS last_event_created_at
    FROM active_event e
    GROUP BY e.submission_uid
),
active_tall AS (
    SELECT
        tc.*
    FROM public.tall_canonical tc
    JOIN active_event e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
       AND e.activity_uid = tc.activity_uid
       AND e.template_uid = tc.template_uid
),
tall_rollup AS (
    SELECT
        tc.submission_uid,
        count(*) AS active_tall_row_count,
        count(DISTINCT tc.canonical_element_id) AS canonical_element_count,
        count(DISTINCT tc.repeat_instance_id) FILTER (
            WHERE tc.repeat_instance_id IS NOT NULL
        ) AS repeat_instance_count,
        count(*) FILTER (WHERE tc.value_text IS NOT NULL) AS value_text_rows,
        count(*) FILTER (WHERE tc.value_number IS NOT NULL) AS value_number_rows,
        count(*) FILTER (WHERE tc.value_bool IS NOT NULL) AS value_bool_rows,
        count(*) FILTER (WHERE tc.value_json IS NOT NULL) AS value_json_rows,
        count(*) FILTER (WHERE tc.value_ref_uid IS NOT NULL) AS value_ref_rows
    FROM active_tall tc
    GROUP BY tc.submission_uid
),
chv_actor AS (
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
        min(s.assignment_district_org_unit_code) AS assignment_district_org_unit_code,
        min(s.assignment_district_org_unit_name) AS assignment_district_org_unit_name,
        min(s.scope_quality_status) AS assignment_scope_quality_status
    FROM iccm_work.iccm_chv_scope_input s
    WHERE s.assignment_uid IS NOT NULL
    GROUP BY s.assignment_uid
),
joined AS (
    SELECT
        re.*,
        er.active_event_count,
        er.active_root_event_count,
        er.active_detail_event_count,
        er.active_repeat_event_count,
        er.first_event_created_at,
        er.last_event_created_at,
        COALESCE(tr.active_tall_row_count, 0) AS active_tall_row_count,
        COALESCE(tr.canonical_element_count, 0) AS canonical_element_count,
        COALESCE(tr.repeat_instance_count, 0) AS repeat_instance_count,
        COALESCE(tr.value_text_rows, 0) AS value_text_rows,
        COALESCE(tr.value_number_rows, 0) AS value_number_rows,
        COALESCE(tr.value_bool_rows, 0) AS value_bool_rows,
        COALESCE(tr.value_json_rows, 0) AS value_json_rows,
        COALESCE(tr.value_ref_rows, 0) AS value_ref_rows,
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
        adm_actor.candidate_admin_district_code AS actor_chv_admin_district_code,
        adm_actor.candidate_admin_district_org_unit_name AS actor_chv_admin_district_name,
        adm_actor.identity_evidence_status AS actor_chv_admin_identity_evidence_status,
        adm_target.chv_admin_input_key AS target_chv_admin_input_key,
        adm_target.admin_status AS target_chv_admin_status,
        adm_target.admin_quality_status AS target_chv_admin_quality_status,
        adm_target.candidate_admin_district_code AS target_chv_admin_district_code,
        adm_target.candidate_admin_district_org_unit_name AS target_chv_admin_district_name,
        adm_target.identity_evidence_status AS target_chv_admin_identity_evidence_status
    FROM root_event re
    LEFT JOIN event_rollup er
        ON er.submission_uid = re.submission_uid
    LEFT JOIN tall_rollup tr
        ON tr.submission_uid = re.submission_uid
    LEFT JOIN chv_actor ca
        ON ca.chv_team_uid = re.actor_team_uid
       AND re.observed_lane = 'chv_direct_work'
    LEFT JOIN chv_assignment_scope cas
        ON cas.assignment_uid = re.assignment_uid
       AND cas.chv_team_uid = re.actor_team_uid
       AND re.observed_lane = 'chv_direct_work'
    LEFT JOIN iccm_work.iccm_tfc_chv_authority_input ai
        ON ai.tfc_assignment_uid = re.assignment_uid
       AND re.observed_lane = 'tfc_monthly_support'
    LEFT JOIN iccm_work.iccm_chv_admin_district_input adm_actor
        ON adm_actor.chv_code_norm = ca.chv_code_norm
       AND adm_actor.current_chv_team_count IS NOT NULL
       AND re.observed_lane = 'chv_direct_work'
    LEFT JOIN iccm_work.iccm_chv_admin_district_input adm_target
        ON adm_target.chv_code_norm = ai.target_chv_code_norm
       AND re.observed_lane = 'tfc_monthly_support'
)
SELECT
    md5('iccm_observed:' || root_event_id) AS observed_overlay_key,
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
    actor_team_uid,
    actor_team_code,
    CASE
        WHEN observed_lane = 'chv_direct_work' THEN 'chv_team_position'
        WHEN observed_lane = 'tfc_monthly_support' THEN 'tfc_team_position'
    END AS observed_actor_entity_type,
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
    active_tall_row_count,
    canonical_element_count,
    repeat_instance_count,
    value_text_rows,
    value_number_rows,
    value_bool_rows,
    value_json_rows,
    value_ref_rows,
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
            THEN 'current_chv_actor_team_uid_to_admin_input'
        WHEN observed_lane = 'tfc_monthly_support'
            THEN 'tfc_assignment_target_context_not_chv_observed_actor'
    END AS chv_join_policy,
    CASE
        WHEN active_tall_row_count = 0
            THEN 'valid_with_warning_no_active_tall_values'
        WHEN observed_lane = 'chv_direct_work'
         AND actor_chv_team_uid IS NULL
            THEN 'unresolved_no_current_chv_actor_identity'
        WHEN observed_lane = 'chv_direct_work'
         AND actor_chv_admin_input_key IS NULL
            THEN 'unresolved_no_current_chv_admin_identity'
        WHEN observed_lane = 'chv_direct_work'
         AND assignment_uid IS NOT NULL
         AND catchment_org_unit_uid IS NULL
            THEN 'valid_with_warning_no_exact_assignment_scope'
        WHEN observed_lane = 'chv_direct_work'
         AND actor_chv_admin_status = 'valid_with_warning'
            THEN actor_chv_admin_quality_status
        WHEN observed_lane = 'tfc_monthly_support'
         AND tfc_authority_input_key IS NULL
            THEN 'unresolved_no_tfc_assignment_authority'
        WHEN observed_lane = 'tfc_monthly_support'
         AND tfc_authority_status = 'valid_with_warning'
            THEN tfc_bridge_quality_status
        WHEN observed_lane = 'tfc_monthly_support'
         AND tfc_authority_status = 'unresolved'
            THEN tfc_bridge_quality_status
        ELSE 'valid'
    END AS observed_quality_status,
    CASE
        WHEN active_tall_row_count = 0
          OR (
              observed_lane = 'chv_direct_work'
              AND actor_chv_admin_status = 'valid_with_warning'
          )
          OR (
              observed_lane = 'chv_direct_work'
              AND assignment_uid IS NOT NULL
              AND catchment_org_unit_uid IS NULL
          )
          OR (
              observed_lane = 'tfc_monthly_support'
              AND tfc_authority_status = 'valid_with_warning'
          )
            THEN 'valid_with_warning'
        WHEN (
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
        ELSE 'valid'
    END AS observed_status,
    'public.events/public.tall_canonical'::text AS observed_source_authority,
    'active_root_event_with_active_tall_projection_counts'::text AS observed_projection_policy,
    now() AS built_at
FROM joined;

CREATE UNIQUE INDEX iccm_observed_work_overlay_key_idx
    ON iccm_work.iccm_observed_work_overlay (observed_overlay_key);

CREATE UNIQUE INDEX iccm_observed_work_overlay_root_event_idx
    ON iccm_work.iccm_observed_work_overlay (root_event_id);

CREATE INDEX iccm_observed_work_overlay_lane_idx
    ON iccm_work.iccm_observed_work_overlay (observed_lane, work_type, observed_status);

CREATE INDEX iccm_observed_work_overlay_chv_idx
    ON iccm_work.iccm_observed_work_overlay (observed_chv_team_uid, observed_chv_code_norm);

CREATE INDEX iccm_observed_work_overlay_target_idx
    ON iccm_work.iccm_observed_work_overlay (target_chv_team_uid, target_chv_code_norm);

COMMENT ON TABLE iccm_work.iccm_observed_work_overlay IS
    'Generated ICCM transitional observed-work overlay at active root event/submission grain. It carries CHV scope, TFC responsibility, and admin-district context for checked evidence; not the durable observed-extraction contract.';
