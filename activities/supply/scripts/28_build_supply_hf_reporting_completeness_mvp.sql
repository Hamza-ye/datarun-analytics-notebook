-- Build the parked HF reporting completeness downstream candidate.
--
-- This tests the reference-layer pattern for expected monthly reporting:
-- - planned scope comes from active, form-eligible hf_msr assignments;
-- - HF identity is bridged to dims.dim_health_facilities when possible;
-- - observed reporting comes from active root stocktake events and canonical
--   date/tall evidence;
-- - DateOnly is normalized to reporting month, not stock-count day;
-- - month reporting completeness joins planned scope to observed participation.
-- - expected/missing rows use the current assignment scope across the declared
--   current monitoring reporting-month window.
--
-- It is not a stock ledger, inventory input, or accepted downstream reporting
-- contract, and it does not use pivots or raw form_data.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_hf_reporting_completeness_month_mvp;
DROP TABLE IF EXISTS supply_work.supply_hf_reporting_readiness_month_mvp;
DROP TABLE IF EXISTS supply_work.supply_hf_reporting_observed_overlay;
DROP TABLE IF EXISTS supply_work.supply_hf_reporting_scope_input;

CREATE TEMP TABLE hf_reporting_active_submission_stage AS
SELECT
    a.id AS activity_id,
    a.uid AS activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    dt.uid AS template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    ds.id AS submission_id,
    ds.uid AS submission_uid,
    ds.serial_number AS submission_serial_number,
    ds.status AS submission_status,
    ds.assignment_uid,
    ds.team_uid,
    ds.team_code,
    ds.org_unit_uid AS submission_org_unit_uid,
    ds.org_unit_code AS submission_org_unit_code,
    ds.org_unit_name AS submission_org_unit_name,
    ds.created_date AS submission_created_date,
    ds.start_entry_time,
    ds.finished_entry_time,
    ds.last_modified_date AS submission_last_modified_date,
    ds.template_version_no,
    ds.template_version_uid
FROM public.activity a
JOIN public.data_template dt
    ON dt.uid = 'eKCIxhng48k'
JOIN public.data_submission ds
    ON ds.activity_uid = a.uid
   AND ds.template_uid = dt.uid
WHERE a.uid = 'c1bnCUk9Ywi'
  AND NOT COALESCE(a.disabled, false)
  AND NOT COALESCE(dt.deleted, false)
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

CREATE UNIQUE INDEX hf_reporting_active_submission_stage_uid_idx
    ON hf_reporting_active_submission_stage (submission_uid);

ANALYZE hf_reporting_active_submission_stage;

CREATE TEMP TABLE hf_reporting_active_event_stage AS
SELECT e.*
FROM public.events e
JOIN hf_reporting_active_submission_stage s
    ON s.submission_uid = e.submission_uid
   AND s.activity_uid = e.activity_uid
   AND s.template_uid = e.template_uid
WHERE e.activity_uid = 'c1bnCUk9Ywi'
  AND e.template_uid = 'eKCIxhng48k'
  AND e.deleted_at IS NULL;

CREATE UNIQUE INDEX hf_reporting_active_event_stage_event_idx
    ON hf_reporting_active_event_stage (event_id);

CREATE INDEX hf_reporting_active_event_stage_submission_idx
    ON hf_reporting_active_event_stage (submission_uid);

ANALYZE hf_reporting_active_event_stage;

CREATE TEMP TABLE hf_reporting_tall_filtered_stage AS
SELECT tc.*
FROM public.tall_canonical tc
WHERE tc.activity_uid = 'c1bnCUk9Ywi'
  AND tc.template_uid = 'eKCIxhng48k';

CREATE INDEX hf_reporting_tall_filtered_stage_instance_idx
    ON hf_reporting_tall_filtered_stage (instance_key, submission_uid);

CREATE INDEX hf_reporting_tall_filtered_stage_element_idx
    ON hf_reporting_tall_filtered_stage (canonical_element_id);

ANALYZE hf_reporting_tall_filtered_stage;

CREATE TEMP TABLE hf_reporting_active_tall_stage AS
SELECT tf.*
FROM hf_reporting_tall_filtered_stage tf
JOIN hf_reporting_active_event_stage e
    ON e.event_id = tf.instance_key
   AND e.submission_uid = tf.submission_uid
   AND e.activity_uid = tf.activity_uid
   AND e.template_uid = tf.template_uid;

CREATE INDEX hf_reporting_active_tall_stage_submission_idx
    ON hf_reporting_active_tall_stage (submission_uid);

CREATE INDEX hf_reporting_active_tall_stage_instance_element_idx
    ON hf_reporting_active_tall_stage (instance_key, canonical_element_id);

ANALYZE hf_reporting_active_tall_stage;

CREATE TEMP TABLE hf_reporting_root_event_stage AS
SELECT
    s.*,
    e.event_id AS root_event_id,
    e.event_type AS root_event_type,
    e.created_at AS root_event_created_at,
    e.start_time AS root_event_start_time,
    e.updated_at AS root_event_updated_at,
    e.event_ce_id AS root_event_canonical_element_id,
    e.submission_creation_time AS root_event_submission_creation_time
FROM hf_reporting_active_submission_stage s
JOIN hf_reporting_active_event_stage e
    ON e.submission_uid = s.submission_uid
   AND e.activity_uid = s.activity_uid
   AND e.template_uid = s.template_uid
   AND e.parent_event_id IS NULL;

CREATE UNIQUE INDEX hf_reporting_root_event_stage_root_idx
    ON hf_reporting_root_event_stage (root_event_id);

CREATE INDEX hf_reporting_root_event_stage_submission_idx
    ON hf_reporting_root_event_stage (submission_uid);

ANALYZE hf_reporting_root_event_stage;

CREATE TEMP TABLE hf_reporting_event_rollup_stage AS
SELECT
    e.submission_uid,
    count(*) AS active_event_count,
    count(*) FILTER (WHERE e.parent_event_id IS NULL) AS active_root_event_count,
    count(*) FILTER (WHERE e.parent_event_id IS NOT NULL) AS active_detail_event_count,
    min(e.created_at) AS first_event_created_at,
    max(e.created_at) AS last_event_created_at
FROM hf_reporting_active_event_stage e
GROUP BY e.submission_uid;

CREATE UNIQUE INDEX hf_reporting_event_rollup_stage_submission_idx
    ON hf_reporting_event_rollup_stage (submission_uid);

ANALYZE hf_reporting_event_rollup_stage;

CREATE TEMP TABLE hf_reporting_tall_rollup_stage AS
SELECT
    tc.submission_uid,
    count(*) AS active_tall_row_count,
    count(DISTINCT tc.canonical_element_id) AS canonical_element_count,
    count(DISTINCT tc.repeat_instance_id) FILTER (
        WHERE tc.repeat_instance_id IS NOT NULL
    ) AS repeat_instance_count,
    count(*) FILTER (WHERE tc.value_text IS NOT NULL) AS value_text_rows,
    count(*) FILTER (WHERE tc.value_number IS NOT NULL) AS value_number_rows,
    count(*) FILTER (WHERE tc.value_ref_uid IS NOT NULL) AS value_ref_rows
FROM hf_reporting_active_tall_stage tc
GROUP BY tc.submission_uid;

CREATE UNIQUE INDEX hf_reporting_tall_rollup_stage_submission_idx
    ON hf_reporting_tall_rollup_stage (submission_uid);

ANALYZE hf_reporting_tall_rollup_stage;

CREATE TEMP TABLE hf_reporting_date_value_stage AS
WITH date_field AS (
    SELECT
        ce.id AS canonical_element_id,
        ce.canonical_path
    FROM public.canonical_element ce
    WHERE ce.template_uid = 'eKCIxhng48k'
      AND ce.safe_name = 'dateonly'
)
SELECT
    ranked.submission_uid,
    ranked.root_event_id,
    ranked.business_date_tall_id,
    ranked.business_date_canonical_element_id,
    ranked.business_date_canonical_path,
    ranked.business_date_raw,
    ranked.business_date_source_value_count,
    CASE
        WHEN substring(ranked.business_date_raw FROM 1 FOR 10) ~ '^\d{4}-\d{2}-\d{2}$'
            THEN substring(ranked.business_date_raw FROM 1 FOR 10)::date
    END AS business_date
FROM (
    SELECT
        tc.submission_uid,
        tc.instance_key AS root_event_id,
        tc.tall_id AS business_date_tall_id,
        df.canonical_element_id AS business_date_canonical_element_id,
        df.canonical_path AS business_date_canonical_path,
        tc.value_text AS business_date_raw,
        row_number() OVER (
            PARTITION BY tc.submission_uid, tc.instance_key
            ORDER BY tc.tall_id DESC
        ) AS value_rank,
        count(*) OVER (
            PARTITION BY tc.submission_uid, tc.instance_key
        ) AS business_date_source_value_count
    FROM hf_reporting_active_tall_stage tc
    JOIN date_field df
        ON df.canonical_element_id = tc.canonical_element_id
) ranked
WHERE ranked.value_rank = 1;

CREATE UNIQUE INDEX hf_reporting_date_value_stage_root_idx
    ON hf_reporting_date_value_stage (root_event_id);

ANALYZE hf_reporting_date_value_stage;

CREATE TABLE supply_work.supply_hf_reporting_observed_overlay AS
SELECT
    md5('hf_reporting_observed:' || re.root_event_id) AS observed_overlay_key,
    'hf_stocktake_reporting_observation'::text AS observed_lane,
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
    re.team_uid AS actor_team_uid,
    re.team_code AS actor_team_code,
    re.submission_org_unit_uid,
    re.submission_org_unit_code,
    re.submission_org_unit_name,
    re.root_event_id,
    re.root_event_type,
    re.root_event_created_at,
    re.root_event_start_time,
    re.root_event_updated_at,
    re.root_event_canonical_element_id,
    re.root_event_submission_creation_time,
    re.submission_created_date,
    re.start_entry_time,
    re.finished_entry_time,
    re.submission_last_modified_date,
    re.template_version_no,
    re.template_version_uid,
    er.active_event_count,
    er.active_root_event_count,
    er.active_detail_event_count,
    COALESCE(tr.active_tall_row_count, 0) AS active_tall_row_count,
    COALESCE(tr.canonical_element_count, 0) AS canonical_element_count,
    COALESCE(tr.repeat_instance_count, 0) AS repeat_instance_count,
    COALESCE(tr.value_text_rows, 0) AS value_text_rows,
    COALESCE(tr.value_number_rows, 0) AS value_number_rows,
    COALESCE(tr.value_ref_rows, 0) AS value_ref_rows,
    dv.business_date_tall_id,
    dv.business_date_canonical_element_id,
    dv.business_date_canonical_path,
    dv.business_date_raw,
    dv.business_date,
    date_trunc('month', dv.business_date)::date AS business_month,
    dv.business_date_source_value_count,
    CASE
        WHEN dv.business_date_raw IS NULL OR btrim(dv.business_date_raw) = '' THEN 'blank'
        WHEN dv.business_date IS NULL THEN 'unparseable'
        WHEN dv.business_date > CURRENT_DATE THEN 'future_date'
        WHEN dv.business_date < DATE '2025-01-01' THEN 'pre_2025_date'
        ELSE 'valid'
    END AS business_date_quality_status,
    CASE
        WHEN COALESCE(tr.active_tall_row_count, 0) = 0 THEN 'valid_with_warning_no_active_tall_values'
        WHEN dv.business_date_raw IS NULL OR btrim(dv.business_date_raw) = ''
            THEN 'valid_with_warning_blank_business_date'
        WHEN dv.business_date IS NULL THEN 'valid_with_warning_unparseable_business_date'
        WHEN dv.business_date > CURRENT_DATE THEN 'valid_with_warning_future_business_date'
        WHEN dv.business_date < DATE '2025-01-01' THEN 'valid_with_warning_pre_2025_business_date'
        ELSE 'valid'
    END AS observed_quality_status,
    CASE
        WHEN COALESCE(tr.active_tall_row_count, 0) = 0
          OR dv.business_date_raw IS NULL
          OR btrim(dv.business_date_raw) = ''
          OR dv.business_date IS NULL
          OR dv.business_date > CURRENT_DATE
          OR dv.business_date < DATE '2025-01-01'
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS observed_status,
    'public.events/public.tall_canonical'::text AS observed_source_authority,
    'active_root_event_with_canonical_business_date_and_projection_counts'::text
        AS observed_projection_policy,
    now() AS built_at
FROM hf_reporting_root_event_stage re
LEFT JOIN hf_reporting_event_rollup_stage er
    ON er.submission_uid = re.submission_uid
LEFT JOIN hf_reporting_tall_rollup_stage tr
    ON tr.submission_uid = re.submission_uid
LEFT JOIN hf_reporting_date_value_stage dv
    ON dv.submission_uid = re.submission_uid
   AND dv.root_event_id = re.root_event_id;

CREATE UNIQUE INDEX supply_hf_reporting_observed_overlay_key_idx
    ON supply_work.supply_hf_reporting_observed_overlay (observed_overlay_key);

CREATE UNIQUE INDEX supply_hf_reporting_observed_overlay_root_event_idx
    ON supply_work.supply_hf_reporting_observed_overlay (root_event_id);

CREATE INDEX supply_hf_reporting_observed_overlay_assignment_month_idx
    ON supply_work.supply_hf_reporting_observed_overlay (assignment_uid, business_month);

CREATE TABLE supply_work.supply_hf_reporting_completeness_month_mvp AS
WITH params AS (
    SELECT
        DATE '2026-01-01' AS data_start_month,
        date_trunc('month', CURRENT_DATE)::date AS data_end_month,
        CURRENT_DATE::date AS as_of_date,
        date_trunc('month', CURRENT_DATE)::date AS current_month,
        'declared_current_monitoring_window_2026_01'::text
            AS reporting_window_policy
),
month_spine AS (
    SELECT
        gs.period_start_date::date,
        (gs.period_start_date + INTERVAL '1 month - 1 day')::date AS period_end_date
    FROM params p
    CROSS JOIN LATERAL generate_series(
        p.data_start_month,
        p.data_end_month,
        INTERVAL '1 month'
    ) AS gs(period_start_date)
),
target_scope AS (
    SELECT
        tl.target_list_key AS denominator_target_list_key,
        tl.source_authority_key,
        'hf_stocktake_reporting_completeness'::text AS authority_slice,
        tl.target_list_name,
        tl.source_relationship_type AS relationship_type,
        tl.activity_uid,
        a.activity_code,
        a.activity_name,
        tl.template_uid,
        dt.code AS template_code,
        dt.name AS template_name,
        tl.assignment_uid,
        tl.assignment_status,
        tl.team_uid,
        tl.team_code,
        tl.target_org_unit_uid,
        tl.target_org_unit_code,
        tl.target_org_unit_name,
        tl.target_org_unit_level,
        CASE
            WHEN ou.org_unit_level = 3 THEN ou.org_unit_uid
            WHEN p1.org_unit_level = 3 THEN p1.org_unit_uid
            WHEN p2.org_unit_level = 3 THEN p2.org_unit_uid
            WHEN p3.org_unit_level = 3 THEN p3.org_unit_uid
        END AS district_org_unit_uid,
        CASE
            WHEN ou.org_unit_level = 3 THEN ou.org_unit_code
            WHEN p1.org_unit_level = 3 THEN p1.org_unit_code
            WHEN p2.org_unit_level = 3 THEN p2.org_unit_code
            WHEN p3.org_unit_level = 3 THEN p3.org_unit_code
        END AS district_org_unit_code,
        CASE
            WHEN ou.org_unit_level = 3 THEN ou.org_unit_name
            WHEN p1.org_unit_level = 3 THEN p1.org_unit_name
            WHEN p2.org_unit_level = 3 THEN p2.org_unit_name
            WHEN p3.org_unit_level = 3 THEN p3.org_unit_name
        END AS district_org_unit_name,
        CASE
            WHEN ou.org_unit_level = 2 THEN ou.org_unit_uid
            WHEN p1.org_unit_level = 2 THEN p1.org_unit_uid
            WHEN p2.org_unit_level = 2 THEN p2.org_unit_uid
            WHEN p3.org_unit_level = 2 THEN p3.org_unit_uid
        END AS governorate_org_unit_uid,
        CASE
            WHEN ou.org_unit_level = 2 THEN ou.org_unit_code
            WHEN p1.org_unit_level = 2 THEN p1.org_unit_code
            WHEN p2.org_unit_level = 2 THEN p2.org_unit_code
            WHEN p3.org_unit_level = 2 THEN p3.org_unit_code
        END AS governorate_org_unit_code,
        CASE
            WHEN ou.org_unit_level = 2 THEN ou.org_unit_name
            WHEN p1.org_unit_level = 2 THEN p1.org_unit_name
            WHEN p2.org_unit_level = 2 THEN p2.org_unit_name
            WHEN p3.org_unit_level = 2 THEN p3.org_unit_name
        END AS governorate_org_unit_name,
        tl.target_entity_code AS target_hf_code,
        tl.target_entity_name AS target_hf_name,
        tl.target_bridge_method AS target_hf_bridge_method,
        tl.quality_status AS hf_identity_status,
        tl.quality_status AS scope_status,
        tl.quality_reason AS scope_quality_status,
        tl.source_authority,
        tl.source_filter_policy
    FROM ref_core.target_list tl
    LEFT JOIN ref_core.activity a
        ON a.activity_uid = tl.activity_uid
    LEFT JOIN public.data_template dt
        ON dt.uid = tl.template_uid
    LEFT JOIN ref_core.platform_org_unit ou
        ON ou.org_unit_uid = tl.target_org_unit_uid
    LEFT JOIN ref_core.platform_org_unit p1
        ON p1.org_unit_uid = ou.parent_org_unit_uid
    LEFT JOIN ref_core.platform_org_unit p2
        ON p2.org_unit_uid = p1.parent_org_unit_uid
    LEFT JOIN ref_core.platform_org_unit p3
        ON p3.org_unit_uid = p2.parent_org_unit_uid
    WHERE tl.source_authority_key = 'supply_hf_stocktake_reporting_scope'
),
expected_rows AS (
    SELECT
        si.*,
        p.as_of_date,
        p.data_start_month AS reporting_window_start_month,
        p.data_end_month AS reporting_window_end_month,
        p.reporting_window_policy,
        ms.period_start_date,
        ms.period_end_date,
        ms.period_start_date < p.current_month AS period_complete_flag,
        1::integer AS expected_report_count
    FROM target_scope si
    CROSS JOIN params p
    JOIN month_spine ms
        ON ms.period_start_date BETWEEN p.data_start_month AND p.data_end_month
),
observed_month AS (
    SELECT
        oo.assignment_uid,
        oo.business_month AS period_start_date,
        count(DISTINCT oo.submission_uid)::integer AS actual_submission_count,
        count(DISTINCT oo.root_event_id)::integer AS actual_root_event_count,
        COALESCE(sum(oo.active_detail_event_count), 0)::integer
            AS actual_detail_event_count,
        COALESCE(sum(oo.active_tall_row_count), 0)::integer
            AS actual_tall_row_count,
        count(*) FILTER (WHERE oo.observed_status <> 'valid')::integer
            AS observed_warning_submission_count,
        count(*) FILTER (
            WHERE oo.business_date_quality_status <> 'valid'
        )::integer AS business_date_warning_submission_count,
        min(oo.business_date) AS first_business_date,
        max(oo.business_date) AS last_business_date,
        min(oo.submission_created_date) AS first_submission_created_date,
        max(oo.submission_created_date) AS last_submission_created_date,
        min(oo.root_event_created_at) AS first_root_event_created_at,
        max(oo.root_event_created_at) AS last_root_event_created_at
    FROM supply_work.supply_hf_reporting_observed_overlay oo
    CROSS JOIN params p
    WHERE oo.business_month BETWEEN p.data_start_month AND p.data_end_month
    GROUP BY oo.assignment_uid, oo.business_month
)
SELECT
    md5(
        'hf_reporting_completeness:' ||
        er.denominator_target_list_key || ':' ||
        er.period_start_date::text
    ) AS reporting_completeness_month_key,
    'month'::text AS period_type,
    er.period_start_date,
    er.period_end_date,
    er.as_of_date,
    er.reporting_window_start_month,
    er.reporting_window_end_month,
    er.reporting_window_policy,
    er.period_complete_flag,
    er.expected_report_count,
    er.denominator_target_list_key,
    er.authority_slice,
    er.target_list_name,
    er.relationship_type,
    er.activity_uid,
    er.activity_code,
    er.template_uid,
    er.template_code,
    er.assignment_uid,
    er.team_uid,
    er.team_code,
    er.target_org_unit_uid,
    er.target_org_unit_code,
    er.target_org_unit_name,
    er.target_org_unit_level,
    er.district_org_unit_uid,
    er.district_org_unit_code,
    er.district_org_unit_name,
    er.governorate_org_unit_uid,
    er.governorate_org_unit_code,
    er.governorate_org_unit_name,
    er.target_hf_code,
    er.target_hf_name,
    er.target_hf_bridge_method,
    er.hf_identity_status,
    er.scope_status,
    er.scope_quality_status,
    COALESCE(om.actual_submission_count, 0) AS actual_submission_count,
    COALESCE(om.actual_root_event_count, 0) AS actual_root_event_count,
    COALESCE(om.actual_detail_event_count, 0) AS actual_detail_event_count,
    COALESCE(om.actual_tall_row_count, 0) AS actual_tall_row_count,
    COALESCE(om.observed_warning_submission_count, 0)
        AS observed_warning_submission_count,
    COALESCE(om.business_date_warning_submission_count, 0)
        AS business_date_warning_submission_count,
    om.first_business_date,
    om.last_business_date,
    om.first_submission_created_date,
    om.last_submission_created_date,
    om.first_root_event_created_at,
    om.last_root_event_created_at,
    COALESCE(om.actual_submission_count, 0) > 0 AS reported_flag,
    COALESCE(om.actual_submission_count, 0) > 1 AS multiple_reports_flag,
    er.period_complete_flag
      AND er.scope_status <> 'unresolved' AS denominator_eligible_flag,
    er.period_complete_flag
      AND er.scope_status <> 'unresolved'
      AND COALESCE(om.actual_submission_count, 0) > 0 AS reported_denominator_flag,
    er.period_complete_flag
      AND er.scope_status <> 'unresolved'
      AND COALESCE(om.actual_submission_count, 0) = 0 AS missing_denominator_flag,
    NOT er.period_complete_flag
      AND COALESCE(om.actual_submission_count, 0) = 0 AS pending_current_period_flag,
    CASE
        WHEN er.scope_status = 'unresolved' THEN 'scope_unresolved'
        WHEN NOT er.period_complete_flag
          AND COALESCE(om.actual_submission_count, 0) = 0
            THEN 'pending_current_period'
        WHEN COALESCE(om.actual_submission_count, 0) = 0 THEN 'missing_report'
        WHEN COALESCE(om.actual_submission_count, 0) > 1 THEN 'reported_multiple'
        WHEN COALESCE(om.business_date_warning_submission_count, 0) > 0
          OR COALESCE(om.observed_warning_submission_count, 0) > 0
            THEN 'reported_with_warning'
        ELSE 'reported'
    END AS reporting_completeness_status,
    CASE
        WHEN er.scope_status = 'unresolved' THEN 'unresolved'
        WHEN er.scope_status = 'valid_with_warning'
          OR NOT er.period_complete_flag
          OR COALESCE(om.actual_submission_count, 0) > 1
          OR COALESCE(om.business_date_warning_submission_count, 0) > 0
          OR COALESCE(om.observed_warning_submission_count, 0) > 0
            THEN 'valid_with_warning'
        ELSE 'valid'
    END AS reporting_completeness_quality_status,
    'ref_core.target_list/public.assignment'::text AS denominator_source_authority,
    'public.events/public.tall_canonical'::text AS numerator_source_authority,
    now() AS built_at
FROM expected_rows er
LEFT JOIN observed_month om
    ON om.assignment_uid = er.assignment_uid
   AND om.period_start_date = er.period_start_date;

CREATE UNIQUE INDEX supply_hf_reporting_completeness_month_key_idx
    ON supply_work.supply_hf_reporting_completeness_month_mvp (reporting_completeness_month_key);

CREATE UNIQUE INDEX supply_hf_reporting_completeness_month_grain_idx
    ON supply_work.supply_hf_reporting_completeness_month_mvp (
        denominator_target_list_key,
        period_start_date
    );

CREATE INDEX supply_hf_reporting_completeness_month_period_idx
    ON supply_work.supply_hf_reporting_completeness_month_mvp (period_start_date);

CREATE INDEX supply_hf_reporting_completeness_month_hf_idx
    ON supply_work.supply_hf_reporting_completeness_month_mvp (target_hf_code);

COMMENT ON TABLE supply_work.supply_hf_reporting_observed_overlay IS
    'Parked HF stocktake observed-reporting support candidate. One row per active root stocktake event/submission from public.events and public.tall_canonical; numerator source, not denominator.';

COMMENT ON TABLE supply_work.supply_hf_reporting_completeness_month_mvp IS
    'Temporary downstream monthly HF stocktake reporting completeness candidate. Grain is ref_core.target_list HF target plus month; separates target-list denominator from observed root-event numerator. Not an inventory, ledger, or accepted BI contract.';
