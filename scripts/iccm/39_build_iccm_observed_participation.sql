-- Build the ICCM observed participation candidate.
--
-- Grain:
-- - one row per active root event for the scoped ICCM templates.
-- - plus one submission-only unresolved row when an active scoped submission
--   has no active root event.
--
-- This surface is source-faithful observed work only. It intentionally does
-- not join CHV scope, TFC responsibility, admin district, denominator,
-- completeness, or BI metric meaning.

CREATE SCHEMA IF NOT EXISTS iccm_work;

DROP TABLE IF EXISTS iccm_work.iccm_observed_participation;

CREATE TABLE iccm_work.iccm_observed_participation AS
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
    LEFT JOIN active_event e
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
)
SELECT
    md5(
        'iccm_observed_participation:'
        || COALESCE(re.root_event_id, 'submission:' || re.submission_uid)
    ) AS observed_participation_key,
    re.observed_lane,
    re.work_type,
    re.activity_uid,
    re.activity_code,
    re.activity_name,
    re.template_uid,
    re.template_code,
    re.template_name,
    re.submission_uid,
    re.submission_id,
    re.submission_serial_number,
    re.submission_status,
    re.assignment_uid,
    re.root_event_id,
    re.root_event_type,
    re.root_event_created_at,
    re.root_event_start_time,
    re.root_event_updated_at,
    re.root_event_canonical_element_id,
    re.root_event_submission_creation_time,
    re.actor_team_uid,
    re.actor_team_code,
    CASE
        WHEN re.observed_lane = 'chv_direct_work' THEN 'chv_team_position'
        WHEN re.observed_lane = 'tfc_monthly_support' THEN 'tfc_team_position'
    END AS observed_actor_entity_type,
    re.submission_org_unit_uid,
    re.submission_org_unit_code,
    re.submission_org_unit_name,
    re.submission_created_date,
    re.start_entry_time,
    re.finished_entry_time,
    re.submission_last_modified_date,
    re.template_version_no,
    re.template_version_uid,
    COALESCE(er.active_event_count, 0) AS active_event_count,
    COALESCE(er.active_root_event_count, 0) AS active_root_event_count,
    COALESCE(er.active_detail_event_count, 0) AS active_detail_event_count,
    COALESCE(er.active_repeat_event_count, 0) AS active_repeat_event_count,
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
    CASE
        WHEN re.root_event_id IS NULL
            THEN 'unresolved_no_active_root_event'
        WHEN COALESCE(er.active_root_event_count, 0) > 1
            THEN 'valid_with_warning_multiple_active_root_events'
        WHEN COALESCE(tr.active_tall_row_count, 0) = 0
            THEN 'valid_with_warning_no_active_tall_values'
        ELSE 'valid'
    END AS observed_quality_status,
    CASE
        WHEN re.root_event_id IS NULL
            THEN 'unresolved'
        WHEN COALESCE(er.active_root_event_count, 0) > 1
          OR COALESCE(tr.active_tall_row_count, 0) = 0
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS observed_status,
    'public.data_submission/public.events/public.tall_canonical'::text
        AS observed_source_authority,
    'active_submission_with_root_event_or_submission_gap'::text
        AS observed_projection_policy,
    now() AS built_at
FROM root_event re
LEFT JOIN event_rollup er
    ON er.submission_uid = re.submission_uid
LEFT JOIN tall_rollup tr
    ON tr.submission_uid = re.submission_uid;

CREATE UNIQUE INDEX iccm_observed_participation_key_idx
    ON iccm_work.iccm_observed_participation (observed_participation_key);

CREATE UNIQUE INDEX iccm_observed_participation_root_event_idx
    ON iccm_work.iccm_observed_participation (root_event_id)
    WHERE root_event_id IS NOT NULL;

CREATE UNIQUE INDEX iccm_observed_participation_submission_gap_idx
    ON iccm_work.iccm_observed_participation (submission_uid)
    WHERE root_event_id IS NULL;

CREATE INDEX iccm_observed_participation_lane_idx
    ON iccm_work.iccm_observed_participation (
        observed_lane,
        work_type,
        observed_status
    );

CREATE INDEX iccm_observed_participation_actor_idx
    ON iccm_work.iccm_observed_participation (
        actor_team_uid,
        observed_actor_entity_type
    );

COMMENT ON TABLE iccm_work.iccm_observed_participation IS
    'Generated ICCM observed participation candidate at active root-event grain, with submission-only unresolved rows for scoped active submissions missing a root event. Source-faithful; no CHV scope, TFC responsibility, admin district, denominator, completeness, or BI metric authority.';
