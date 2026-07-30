-- ICCM CHV monthly surface scaffold (project-scoped)
-- Scope: project `مدخلات متطوعات صحة المجتمع` (uid `H3aZm36ZGMF`)
--
-- Outputs:
-- 1) analytics.mv_iccm_chv_name_by_team_code
--    - one row per normalized CHV code derived from public.team.code
--    - team-user name bridge via team -> team_user -> app_user
-- 2) analytics.mv_iccm_chv_monthly_surface
--    - merged CHV surface:
--      - legacy 2018-2025 monthly rows (`iccm.chv_malaria_data`)
--      - project pivot rows from operational CHV tables only (`cases_register`, `stock_consumption`, `chv_monthly_data_tfc`)
--      - normalized CHV code from assigned_team_code then assigned_org_unit_code
--      - optional CHV name enrichment from team-user-app_user
-- 4) QA-ready metadata fields (`chv_code_source`, `chv_code_norm_status`)

BEGIN;

DROP MATERIALIZED VIEW IF EXISTS analytics.mv_iccm_chv_monthly_surface;
DROP MATERIALIZED VIEW IF EXISTS analytics.mv_iccm_chv_name_by_team_code;

-- 1) Team-code -> app-user name bridge
CREATE MATERIALIZED VIEW analytics.mv_iccm_chv_name_by_team_code AS
WITH team_norm AS (
  SELECT
    t.id AS team_id,
    t.uid AS team_uid,
    t.code AS team_code_raw,
    t.name AS team_name,
    NULLIF(BTRIM(CONCAT_WS(' ', u.first_name, u.last_name)), '') AS team_user_full_name
  FROM public.team t
  LEFT JOIN junction_relations.junction_team_user tu
    ON tu.team_id = t.id
  LEFT JOIN public.app_user u
    ON u.id = tu.user_id
), normalized AS (
  SELECT
    team_id,
    team_uid,
    team_code_raw,
    team_name,
    team_user_full_name,
    NULLIF(regexp_replace(NULLIF(TRIM(team_code_raw), ''), '[^0-9]', '', 'g'), '') AS team_code_digits
  FROM team_norm
), normalized_codes AS (
  SELECT
    team_id,
    team_uid,
    team_code_raw,
    team_name,
    team_user_full_name,
    CASE
      WHEN team_code_digits IS NULL THEN NULL
      WHEN LEFT(team_code_digits, 1) = '9' AND LENGTH(team_code_digits) > 1
        THEN SUBSTRING(team_code_digits FROM 2)
      ELSE team_code_digits
    END AS chv_code_norm
  FROM normalized
)
SELECT
  chv_code_norm,
  MIN(team_uid) FILTER (WHERE team_uid IS NOT NULL) AS sample_team_uid,
  MIN(team_code_raw) FILTER (WHERE team_code_raw IS NOT NULL) AS sample_team_code_raw,
  MIN(team_id) FILTER (WHERE team_id IS NOT NULL) AS sample_team_id,
  STRING_AGG(DISTINCT team_name, ', ' ORDER BY team_name) FILTER (WHERE team_name IS NOT NULL) AS sample_team_names,
  STRING_AGG(DISTINCT team_user_full_name, ', ' ORDER BY team_user_full_name) FILTER (WHERE team_user_full_name IS NOT NULL) AS team_user_names
FROM normalized_codes
WHERE chv_code_norm IS NOT NULL
GROUP BY chv_code_norm
WITH DATA;

CREATE UNIQUE INDEX mv_iccm_chv_name_by_team_code_pk
  ON analytics.mv_iccm_chv_name_by_team_code (chv_code_norm);

-- 2) Merge contract surface for project ICCM facts + legacy
CREATE MATERIALIZED VIEW analytics.mv_iccm_chv_monthly_surface AS
WITH
project_activity AS (
  SELECT a.uid
  FROM public.activity a
  JOIN public.project p
    ON p.id = a.project_id
  WHERE p.uid = 'H3aZm36ZGMF'
),
dim_chv_history AS (
  SELECT
    TRIM(chv_code) AS chv_code_norm,
    MIN(NULLIF(TRIM(chv_full_name), '')) AS legacy_chv_full_name,
    MIN(NULLIF(chv_no::text, '')) AS legacy_chv_no,
    MIN(NULLIF(TRIM(district_name), '')) AS legacy_district_name,
    MIN(NULLIF(TRIM(district_code), '')) AS legacy_district_code,
    MIN(NULLIF(TRIM(district_name_ar), '')) AS legacy_district_name_ar,
    MIN(year) AS legacy_min_year,
    MAX(year) AS legacy_max_year,
    MIN(period_start_date) AS legacy_first_period_start,
    MAX(period_start_date) AS legacy_last_period_start,
    COUNT(*) FILTER (WHERE chv_full_name IS NOT NULL) AS legacy_rows_with_name
  FROM iccm.chv_malaria_data
  WHERE TRIM(chv_code) IS NOT NULL
    AND TRIM(chv_code) <> ''
  GROUP BY TRIM(chv_code)
),
dim_chv_directory AS (
  SELECT
    TRIM(chv_code) AS chv_code_norm,
    MIN(NULLIF(TRIM(chv_name), '')) AS directory_chv_name,
    MIN(NULLIF(chv_no::text, '')) AS directory_chv_no,
    MIN(NULLIF(TRIM(district_code), '')) AS directory_district_code,
    MIN(NULLIF(min_year::text, '')) AS min_year_text,
    MAX(NULLIF(max_year::text, '')) AS max_year_text
  FROM iccm.dim_chv_list
  WHERE TRIM(chv_code) IS NOT NULL
    AND TRIM(chv_code) <> ''
  GROUP BY TRIM(chv_code)
),
legacy_rows AS (
  SELECT
    'iccm.chv_malaria_data'::text AS source_table,
    'iccm_chv_malaria_data'::text AS source_system,
    10::smallint AS source_priority,
    false AS source_is_project_pivot,
    concat_ws('|', 'legacy', TRIM(chv_code), year::text, month::text) AS source_row_id,
    'legacy_row'::text AS source_event_id,
    period_start_date::timestamp AS source_event_ts,
    make_date(year::int, month::int, 1) AS event_month,
    period_start_date::date AS event_date,
    NULL::text AS submission_uid,
    NULL::bigint AS submission_serial,
    NULL::text AS event_name,
    NULL::text AS event_type,
    NULL::text AS activity_uid,
    NULL::text AS template_uid,
    NULL::text AS activity_name,
    NULL::text AS assigned_team_uid,
    TRIM(chv_code) AS assigned_team_code,
    NULL::text AS assigned_org_unit_uid,
    NULL::text AS assigned_org_unit_code,
    NULL::text AS assigned_org_unit_name,
    NULL::text AS assigned_org_unit_district,
    NULL::text AS assigned_assignment_uid,
    TRIM(chv_code) AS chv_code_norm,
    'LEGACY'::text AS chv_code_source,
    'DIRECT'::text AS chv_code_norm_status,
    NULL::text AS chv_code_note,
    COALESCE(
      NULLIF(TRIM(chv_full_name), ''),
      NULLIF(TRIM(dh.legacy_chv_full_name), '')
    ) AS chv_name_lookup,
    NULL::text AS chv_team_user_names,
    NULL::text AS chv_team_names,
    to_jsonb(c) AS source_payload,
    dh.legacy_chv_full_name AS chv_full_name,
    dh.legacy_district_name,
    dh.legacy_district_code
  FROM iccm.chv_malaria_data c
  LEFT JOIN dim_chv_history dh
    ON dh.chv_code_norm = TRIM(c.chv_code)
),
-- Operational tables used in monthly/case continuity merge.
pivot_operational_union AS (
  SELECT
    'fact_chv_monthly_data_tfc'::text AS source_table,
    'pivot_iccm'::text AS source_system,
    20::smallint AS source_priority,
    true AS source_is_project_pivot,
    concat_ws('|', 'fact_chv_monthly_data_tfc', COALESCE(NULLIF(submission_uid, ''), NULLIF(event_id, ''), 'unknown')) AS source_row_id,
    COALESCE(submission_uid, event_id, '')::text AS source_event_id,
    COALESCE(start_time, submission_creation_time) AS source_event_ts,
    date_trunc('month', COALESCE(start_time, submission_creation_time))::date AS event_month,
    COALESCE(start_time, submission_creation_time)::date AS event_date,
    submission_uid::text AS submission_uid,
    submission_serial,
    event_name::text,
    event_type::text,
    activity_uid::text,
    template_uid::text,
    activity_name::text,
    assigned_team_uid::text,
    assigned_team_code::text AS assigned_team_code,
    assigned_org_unit_uid::text,
    assigned_org_unit_code::text,
    assigned_org_unit_name::text,
    assigned_org_unit_district::text,
    assigned_assignment_uid::text,
    to_jsonb(t) AS source_payload
  FROM pivot.fact_chv_monthly_data_tfc t
  JOIN project_activity a
    ON a.uid = t.activity_uid
  UNION ALL
  SELECT
    'fact_iccm_cases_register'::text AS source_table,
    'pivot_iccm'::text AS source_system,
    20::smallint AS source_priority,
    true AS source_is_project_pivot,
    concat_ws('|', 'fact_iccm_cases_register', COALESCE(NULLIF(submission_uid, ''), NULLIF(event_id, ''), 'unknown')) AS source_row_id,
    COALESCE(submission_uid, event_id, '')::text AS source_event_id,
    COALESCE(start_time, submission_creation_time) AS source_event_ts,
    date_trunc('month', COALESCE(start_time, submission_creation_time))::date AS event_month,
    COALESCE(start_time, submission_creation_time)::date AS event_date,
    submission_uid::text AS submission_uid,
    submission_serial,
    event_name::text,
    event_type::text,
    activity_uid::text,
    template_uid::text,
    activity_name::text,
    assigned_team_uid::text,
    assigned_team_code::text AS assigned_team_code,
    assigned_org_unit_uid::text,
    assigned_org_unit_code::text,
    assigned_org_unit_name::text,
    assigned_org_unit_district::text,
    assigned_assignment_uid::text,
    to_jsonb(t) AS source_payload
  FROM pivot.fact_iccm_cases_register t
  JOIN project_activity a
    ON a.uid = t.activity_uid
  UNION ALL
  SELECT
    'fact_iccm_stock_consumption'::text AS source_table,
    'pivot_iccm'::text AS source_system,
    20::smallint AS source_priority,
    true AS source_is_project_pivot,
    concat_ws('|', 'fact_iccm_stock_consumption', COALESCE(NULLIF(submission_uid, ''), NULLIF(event_id, ''), 'unknown')) AS source_row_id,
    COALESCE(submission_uid, event_id, '')::text AS source_event_id,
    COALESCE(start_time, submission_creation_time) AS source_event_ts,
    date_trunc('month', COALESCE(start_time, submission_creation_time))::date AS event_month,
    COALESCE(start_time, submission_creation_time)::date AS event_date,
    submission_uid::text AS submission_uid,
    submission_serial,
    event_name::text,
    event_type::text,
    activity_uid::text,
    template_uid::text,
    activity_name::text,
    assigned_team_uid::text,
    assigned_team_code::text AS assigned_team_code,
    assigned_org_unit_uid::text,
    assigned_org_unit_code::text,
    assigned_org_unit_name::text,
    assigned_org_unit_district::text,
    assigned_assignment_uid::text,
    to_jsonb(t) AS source_payload
  FROM pivot.fact_iccm_stock_consumption t
  JOIN project_activity a
    ON a.uid = t.activity_uid
),
-- Supervision lane kept separate from monthly trend continuity until explicitly added.
pivot_supervision_union AS (
  SELECT
    'fact_iccm_supervision_502'::text AS source_table,
    'pivot_iccm'::text AS source_system,
    30::smallint AS source_priority,
    true AS source_is_project_pivot,
    concat_ws('|', 'fact_iccm_supervision_502', COALESCE(NULLIF(submission_uid, ''), NULLIF(event_id, ''), 'unknown')) AS source_row_id,
    COALESCE(submission_uid, event_id, '')::text AS source_event_id,
    COALESCE(start_time, submission_creation_time) AS source_event_ts,
    date_trunc('month', COALESCE(start_time, submission_creation_time))::date AS event_month,
    COALESCE(start_time, submission_creation_time)::date AS event_date,
    submission_uid::text AS submission_uid,
    submission_serial,
    event_name::text,
    event_type::text,
    activity_uid::text,
    template_uid::text,
    activity_name::text,
    assigned_team_uid::text,
    assigned_team_code::text AS assigned_team_code,
    assigned_org_unit_uid::text,
    assigned_org_unit_code::text,
    assigned_org_unit_name::text,
    assigned_org_unit_district::text,
    assigned_assignment_uid::text,
    to_jsonb(t) AS source_payload
  FROM pivot.fact_iccm_supervision_502 t
  JOIN project_activity a
    ON a.uid = t.activity_uid
  UNION ALL
  SELECT
    'fact_iccm_supporting_supervision_501'::text AS source_table,
    'pivot_iccm'::text AS source_system,
    30::smallint AS source_priority,
    true AS source_is_project_pivot,
    concat_ws('|', 'fact_iccm_supporting_supervision_501', COALESCE(NULLIF(submission_uid, ''), NULLIF(event_id, ''), 'unknown')) AS source_row_id,
    COALESCE(submission_uid, event_id, '')::text AS source_event_id,
    COALESCE(start_time, submission_creation_time) AS source_event_ts,
    date_trunc('month', COALESCE(start_time, submission_creation_time))::date AS event_month,
    COALESCE(start_time, submission_creation_time)::date AS event_date,
    submission_uid::text AS submission_uid,
    submission_serial,
    event_name::text,
    event_type::text,
    activity_uid::text,
    template_uid::text,
    activity_name::text,
    assigned_team_uid::text,
    assigned_team_code::text AS assigned_team_code,
    assigned_org_unit_uid::text,
    assigned_org_unit_code::text,
    assigned_org_unit_name::text,
    assigned_org_unit_district::text,
    assigned_assignment_uid::text,
    to_jsonb(t) AS source_payload
  FROM pivot.fact_iccm_supporting_supervision_501 t
  JOIN project_activity a
    ON a.uid = t.activity_uid
),
pivot_candidate_codes AS (
  SELECT
    p.*,
    candidate.code_source,
    candidate.code_priority,
    candidate.code_value,
    NULLIF(regexp_replace(NULLIF(TRIM(candidate.code_value), ''), '[^0-9]', '', 'g'), '') AS code_digits
  FROM pivot_operational_union p
  CROSS JOIN LATERAL (
    VALUES
      ('TEAM_CODE', 1, p.assigned_team_code),
      ('ORG_UNIT_CODE', 2, p.assigned_org_unit_code)
  ) AS candidate(code_source, code_priority, code_value)
),
pivot_normalized AS (
  SELECT
    source_table,
    source_system,
    source_priority,
    source_is_project_pivot,
    source_row_id,
    source_event_id,
    source_event_ts,
    event_month,
    event_date,
    submission_uid,
    submission_serial,
    event_name,
    event_type,
    activity_uid,
    template_uid,
    activity_name,
    assigned_team_uid,
    assigned_team_code,
    assigned_org_unit_uid,
    assigned_org_unit_code,
    assigned_org_unit_name,
    assigned_org_unit_district,
    assigned_assignment_uid,
    source_payload,
    code_source,
    code_priority,
    code_digits,
    CASE
      WHEN code_digits IS NULL THEN NULL
      WHEN code_digits = '0' THEN NULL
      WHEN LEFT(code_digits, 1) = '9' AND LENGTH(code_digits) > 1
        THEN SUBSTRING(code_digits FROM 2)
      ELSE code_digits
    END AS chv_code_norm,
    CASE
      WHEN code_digits IS NULL THEN 'NON_NUMERIC_OR_EMPTY'
      WHEN LEFT(code_digits, 1) = '9' AND LENGTH(code_digits) > 1 THEN 'LEADING_9_STRIPPED'
      ELSE 'DIRECT'
    END AS chv_code_norm_status,
    ROW_NUMBER() OVER (
      PARTITION BY source_row_id
      ORDER BY code_priority,
               CASE WHEN code_digits IS NULL OR code_digits = '0' THEN 1 ELSE 0 END,
               CASE WHEN code_source = 'TEAM_CODE' THEN 0 ELSE 1 END
    ) AS candidate_rank
  FROM pivot_candidate_codes
),
pivot_resolved AS (
  SELECT
    source_table,
    source_system,
    source_priority,
    source_is_project_pivot,
    source_row_id,
    source_event_id,
    source_event_ts,
    event_month,
    event_date,
    submission_uid,
    submission_serial,
    event_name,
    event_type,
    activity_uid,
    template_uid,
    activity_name,
    assigned_team_uid,
    assigned_team_code,
    assigned_org_unit_uid,
    assigned_org_unit_code,
    assigned_org_unit_name,
    assigned_org_unit_district,
    assigned_assignment_uid,
    source_payload,
    CASE WHEN candidate_rank = 1 THEN chv_code_norm ELSE NULL END AS chv_code_norm,
    CASE WHEN candidate_rank = 1 THEN code_source ELSE 'UNRESOLVED' END AS chv_code_source,
    CASE
      WHEN candidate_rank = 1 THEN chv_code_norm_status
      ELSE 'UNRESOLVED'
    END AS chv_code_norm_status,
    CASE WHEN candidate_rank = 1 THEN CONCAT('candidate_', code_source) ELSE 'candidate_none' END AS chv_code_note,
    ROW_NUMBER() OVER (PARTITION BY source_table, source_row_id ORDER BY candidate_rank) AS one_per_row_rank
  FROM pivot_normalized
),
pivot_enriched AS (
  SELECT
    r.source_table,
    r.source_system,
    r.source_priority,
    r.source_is_project_pivot,
    r.source_row_id,
    r.source_event_id,
    r.source_event_ts,
    r.event_month,
    r.event_date,
    r.submission_uid,
    r.submission_serial,
    r.event_name,
    r.event_type,
    r.activity_uid,
    r.template_uid,
    r.activity_name,
    r.assigned_team_uid,
    r.assigned_team_code,
    r.assigned_org_unit_uid,
    r.assigned_org_unit_code,
    r.assigned_org_unit_name,
    r.assigned_org_unit_district,
    r.assigned_assignment_uid,
    r.source_payload,
    CASE WHEN r.one_per_row_rank = 1 THEN r.chv_code_norm ELSE NULL END AS chv_code_norm,
    CASE WHEN r.one_per_row_rank = 1 THEN r.chv_code_source ELSE 'UNRESOLVED' END AS chv_code_source,
    CASE WHEN r.one_per_row_rank = 1 THEN r.chv_code_norm_status ELSE 'UNRESOLVED' END AS chv_code_norm_status,
    CASE WHEN r.one_per_row_rank = 1 THEN r.chv_code_note ELSE 'candidate_none' END AS chv_code_note,
    CASE WHEN r.chv_code_source = 'TEAM_CODE' THEN t.team_user_names ELSE NULL END AS chv_team_user_names,
    CASE WHEN r.chv_code_source = 'TEAM_CODE' THEN t.sample_team_names ELSE NULL END AS chv_team_names,
    CASE
      WHEN r.chv_code_source = 'TEAM_CODE' THEN COALESCE(NULLIF(t.team_user_names, ''), NULLIF(chv_dir.directory_chv_name, ''))
      ELSE NULLIF(chv_dir.directory_chv_name, '')
    END AS chv_name_lookup,
    COALESCE(dh.legacy_chv_full_name, NULLIF(chv_dir.directory_chv_name, '')) AS chv_full_name
  FROM pivot_resolved r
  LEFT JOIN analytics.mv_iccm_chv_name_by_team_code t
    ON t.chv_code_norm = r.chv_code_norm
    AND r.chv_code_source = 'TEAM_CODE'
  LEFT JOIN dim_chv_history dh
    ON dh.chv_code_norm = r.chv_code_norm
  LEFT JOIN dim_chv_directory chv_dir
    ON chv_dir.chv_code_norm = r.chv_code_norm
  WHERE r.one_per_row_rank = 1
)
SELECT
  source_table,
  source_system,
  source_priority,
  source_is_project_pivot,
  source_row_id,
  source_event_id,
  source_event_ts,
  event_month,
  event_date,
  submission_uid,
  submission_serial,
  event_name,
  event_type,
  activity_uid,
  template_uid,
  activity_name,
  assigned_team_uid,
  assigned_team_code,
  assigned_org_unit_uid,
  assigned_org_unit_code,
  assigned_org_unit_name,
  assigned_org_unit_district,
  assigned_assignment_uid,
  chv_code_norm,
  chv_code_source,
  chv_code_norm_status,
  chv_code_note,
  chv_team_user_names,
  chv_team_names,
  chv_name_lookup,
  chv_full_name,
  source_payload
FROM legacy_rows
UNION ALL
SELECT
  source_table,
  source_system,
  source_priority,
  source_is_project_pivot,
  source_row_id,
  source_event_id,
  source_event_ts,
  event_month,
  event_date,
  submission_uid,
  submission_serial,
  event_name,
  event_type,
  activity_uid,
  template_uid,
  activity_name,
  assigned_team_uid,
  assigned_team_code,
  assigned_org_unit_uid,
  assigned_org_unit_code,
  assigned_org_unit_name,
  assigned_org_unit_district,
  assigned_assignment_uid,
  chv_code_norm,
  chv_code_source,
  chv_code_norm_status,
  chv_code_note,
  chv_team_user_names,
  chv_team_names,
  chv_name_lookup,
  chv_full_name,
  source_payload
FROM pivot_enriched
WITH DATA;

CREATE INDEX mv_iccm_chv_monthly_surface_src
  ON analytics.mv_iccm_chv_monthly_surface (source_system, source_table);

CREATE INDEX mv_iccm_chv_monthly_surface_chv
  ON analytics.mv_iccm_chv_monthly_surface (chv_code_norm);

CREATE INDEX mv_iccm_chv_monthly_surface_event
  ON analytics.mv_iccm_chv_monthly_surface (event_month);

COMMIT;

-- Quality checks you can run right after this MV is built:
-- 1) CHV code derivation confidence:
-- SELECT source_system, chv_code_source, chv_code_norm_status, COUNT(*) AS rows
-- FROM analytics.mv_iccm_chv_monthly_surface
-- GROUP BY 1,2,3
-- ORDER BY 1,2,3;
-- 2) Overlap legacy vs pivot merged by normalized CHV code:
-- SELECT
--   chv_code_norm,
--   COUNT(*) FILTER (WHERE source_system = 'pivot_iccm') AS pivot_rows,
--   COUNT(*) FILTER (WHERE source_system = 'chv_malaria_data') AS legacy_rows
-- FROM analytics.mv_iccm_chv_monthly_surface
-- GROUP BY chv_code_norm
-- ORDER BY pivot_rows DESC, legacy_rows DESC
-- LIMIT 200;
-- 3) Pivot CHV rows with no resolvable code:
-- SELECT * FROM analytics.mv_iccm_chv_monthly_surface
-- WHERE source_system = 'pivot_iccm'
--   AND chv_code_source = 'UNRESOLVED'
-- LIMIT 100;
-- Supervision tables are profiled separately via pivot_supervision_union.
-- To materialize a supervision surface, reuse pivot_supervision_union in place of
-- pivot_operational_union before `pivot_candidate_codes`.
