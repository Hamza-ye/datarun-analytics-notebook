-- ICCM / CHV read-only source profile.
-- Purpose: refresh the context counts and relationship checks before ETL work.
-- This script creates no database objects.

-- 1) Project activities.
WITH team_counts AS (
  SELECT activity_id, COUNT(*) AS teams
  FROM public.team
  GROUP BY activity_id
),
assignment_counts AS (
  SELECT activity_id, COUNT(*) AS assignments
  FROM public.assignment
  GROUP BY activity_id
)
SELECT
  p.uid AS project_uid,
  p.id AS project_id,
  a.uid AS activity_uid,
  a.code AS activity_code,
  a.disabled AS activity_disabled,
  a.start_date,
  a.end_date,
  COALESCE(tc.teams, 0) AS teams,
  COALESCE(ac.assignments, 0) AS assignments
FROM public.project p
JOIN public.activity a
  ON a.project_id = p.id
LEFT JOIN team_counts tc
  ON tc.activity_id = a.id
LEFT JOIN assignment_counts ac
  ON ac.activity_id = a.id
WHERE p.uid = 'H3aZm36ZGMF'
ORDER BY a.code;

-- 2) Pivot fact profile by activity/template/project.
WITH facts AS (
  SELECT 'fact_iccm_awarness_sessions' AS fact_table, activity_uid, template_uid, activity_name, COUNT(*) AS rows
  FROM pivot.fact_iccm_awarness_sessions
  GROUP BY 1, 2, 3, 4
  UNION ALL
  SELECT 'fact_iccm_cases_register', activity_uid, template_uid, activity_name, COUNT(*)
  FROM pivot.fact_iccm_cases_register
  GROUP BY 1, 2, 3, 4
  UNION ALL
  SELECT 'fact_iccm_stock_consumption', activity_uid, template_uid, activity_name, COUNT(*)
  FROM pivot.fact_iccm_stock_consumption
  GROUP BY 1, 2, 3, 4
  UNION ALL
  SELECT 'fact_iccm_supervision_502', activity_uid, template_uid, activity_name, COUNT(*)
  FROM pivot.fact_iccm_supervision_502
  GROUP BY 1, 2, 3, 4
  UNION ALL
  SELECT 'fact_iccm_supporting_supervision_501', activity_uid, template_uid, activity_name, COUNT(*)
  FROM pivot.fact_iccm_supporting_supervision_501
  GROUP BY 1, 2, 3, 4
  UNION ALL
  SELECT 'fact_chv_monthly_data_tfc', activity_uid, template_uid, activity_name, COUNT(*)
  FROM pivot.fact_chv_monthly_data_tfc
  GROUP BY 1, 2, 3, 4
)
SELECT
  f.fact_table,
  f.activity_uid,
  a.code AS public_activity_code,
  p.uid AS project_uid,
  f.template_uid,
  dt.name AS template_name,
  f.rows
FROM facts f
LEFT JOIN public.activity a
  ON a.uid = f.activity_uid
LEFT JOIN public.project p
  ON p.id = a.project_id
LEFT JOIN public.data_template dt
  ON dt.uid = f.template_uid
ORDER BY f.fact_table, f.rows DESC;

-- 3) Freshness comparison: public.events vs pivot facts by event_id.
WITH template_map(fact_table, template_uid) AS (
  VALUES
    ('fact_iccm_awarness_sessions', 'RQlMiMcukid'),
    ('fact_iccm_cases_register', 'KcsA3KETRbY'),
    ('fact_iccm_stock_consumption', 'zglED4TsbTh'),
    ('fact_iccm_supervision_502', 'mpmjpJcMuas'),
    ('fact_iccm_supporting_supervision_501', 'LaGeMmmCEtH'),
    ('fact_chv_monthly_data_tfc', 'uTociSCWOiK')
),
pivot_events AS (
  SELECT 'fact_iccm_awarness_sessions' AS fact_table, event_id, start_time
  FROM pivot.fact_iccm_awarness_sessions
  WHERE activity_uid = 'ukOZze4TzAU'
  UNION ALL
  SELECT 'fact_iccm_cases_register', event_id, start_time
  FROM pivot.fact_iccm_cases_register
  WHERE activity_uid = 'ukOZze4TzAU'
  UNION ALL
  SELECT 'fact_iccm_stock_consumption', event_id, start_time
  FROM pivot.fact_iccm_stock_consumption
  WHERE activity_uid = 'ukOZze4TzAU'
  UNION ALL
  SELECT 'fact_iccm_supervision_502', event_id, start_time
  FROM pivot.fact_iccm_supervision_502
  WHERE activity_uid = 'RXcOzWO4HhD'
  UNION ALL
  SELECT 'fact_iccm_supporting_supervision_501', event_id, start_time
  FROM pivot.fact_iccm_supporting_supervision_501
  WHERE activity_uid = 'RXcOzWO4HhD'
  UNION ALL
  SELECT 'fact_chv_monthly_data_tfc', event_id, start_time
  FROM pivot.fact_chv_monthly_data_tfc
  WHERE activity_uid = 'XOfojOXGhhn'
),
public_project_events AS (
  SELECT tm.fact_table, e.event_id, e.start_time
  FROM public.events e
  JOIN template_map tm
    ON tm.template_uid = e.template_uid
  JOIN public.activity a
    ON a.uid = e.activity_uid
  JOIN public.project p
    ON p.id = a.project_id
  WHERE p.uid = 'H3aZm36ZGMF'
),
pivot_counts AS (
  SELECT fact_table, COUNT(DISTINCT event_id) AS pivot_event_ids, MAX(start_time) AS pivot_max_start_time
  FROM pivot_events
  GROUP BY fact_table
),
public_counts AS (
  SELECT fact_table, COUNT(DISTINCT event_id) AS public_event_ids, MAX(start_time) AS public_max_start_time
  FROM public_project_events
  GROUP BY fact_table
),
public_missing AS (
  SELECT ppe.fact_table, COUNT(DISTINCT ppe.event_id) AS public_events_missing_from_pivot
  FROM public_project_events ppe
  LEFT JOIN pivot_events pe
    ON pe.fact_table = ppe.fact_table
   AND pe.event_id = ppe.event_id
  WHERE pe.event_id IS NULL
  GROUP BY ppe.fact_table
),
pivot_missing AS (
  SELECT pe.fact_table, COUNT(DISTINCT pe.event_id) AS pivot_events_missing_from_public
  FROM pivot_events pe
  LEFT JOIN public_project_events ppe
    ON ppe.fact_table = pe.fact_table
   AND ppe.event_id = pe.event_id
  WHERE ppe.event_id IS NULL
  GROUP BY pe.fact_table
)
SELECT
  tm.fact_table,
  COALESCE(pc.pivot_event_ids, 0) AS pivot_event_ids,
  COALESCE(puc.public_event_ids, 0) AS public_event_ids,
  COALESCE(pm.public_events_missing_from_pivot, 0) AS public_events_missing_from_pivot,
  COALESCE(pim.pivot_events_missing_from_public, 0) AS pivot_events_missing_from_public,
  pc.pivot_max_start_time,
  puc.public_max_start_time
FROM template_map tm
LEFT JOIN pivot_counts pc
  ON pc.fact_table = tm.fact_table
LEFT JOIN public_counts puc
  ON puc.fact_table = tm.fact_table
LEFT JOIN public_missing pm
  ON pm.fact_table = tm.fact_table
LEFT JOIN pivot_missing pim
  ON pim.fact_table = tm.fact_table
ORDER BY tm.fact_table;

-- 4) Pivot-to-public relationship coverage.
WITH facts AS (
  SELECT 'fact_iccm_awarness_sessions' AS fact_table, event_id, submission_uid, activity_uid, template_uid,
         assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_iccm_awarness_sessions
  UNION ALL
  SELECT 'fact_iccm_cases_register', event_id, submission_uid, activity_uid, template_uid,
         assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_iccm_cases_register
  UNION ALL
  SELECT 'fact_iccm_stock_consumption', event_id, submission_uid, activity_uid, template_uid,
         assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_iccm_stock_consumption
  UNION ALL
  SELECT 'fact_iccm_supervision_502', event_id, submission_uid, activity_uid, template_uid,
         assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_iccm_supervision_502
  UNION ALL
  SELECT 'fact_iccm_supporting_supervision_501', event_id, submission_uid, activity_uid, template_uid,
         assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_iccm_supporting_supervision_501
  UNION ALL
  SELECT 'fact_chv_monthly_data_tfc', event_id, submission_uid, activity_uid, template_uid,
         assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_chv_monthly_data_tfc
),
joined AS (
  SELECT
    f.*,
    p.uid AS project_uid,
    a.id AS activity_id_match,
    dt.id AS template_id_match,
    t.id AS team_id_match,
    ass.id AS assignment_id_match,
    ou.id AS org_unit_id_match,
    e.event_id AS event_id_match,
    ds.id AS data_submission_id_match
  FROM facts f
  LEFT JOIN public.activity a
    ON a.uid = f.activity_uid
  LEFT JOIN public.project p
    ON p.id = a.project_id
  LEFT JOIN public.data_template dt
    ON dt.uid = f.template_uid
  LEFT JOIN public.team t
    ON t.uid = f.assigned_team_uid
  LEFT JOIN public.assignment ass
    ON ass.uid = f.assigned_assignment_uid
  LEFT JOIN public.org_unit ou
    ON ou.uid = f.assigned_org_unit_uid
  LEFT JOIN public.events e
    ON e.event_id = f.event_id
  LEFT JOIN public.data_submission ds
    ON ds.uid = f.submission_uid
)
SELECT
  fact_table,
  COUNT(*) AS rows,
  COUNT(*) FILTER (WHERE project_uid = 'H3aZm36ZGMF') AS project_rows,
  COUNT(*) FILTER (WHERE activity_id_match IS NULL) AS unmatched_activity,
  COUNT(*) FILTER (WHERE template_id_match IS NULL) AS unmatched_template,
  COUNT(*) FILTER (WHERE team_id_match IS NULL) AS unmatched_team,
  COUNT(*) FILTER (WHERE assignment_id_match IS NULL) AS unmatched_assignment,
  COUNT(*) FILTER (WHERE org_unit_id_match IS NULL) AS unmatched_org_unit,
  COUNT(*) FILTER (WHERE event_id_match IS NULL) AS unmatched_event_id,
  COUNT(*) FILTER (WHERE data_submission_id_match IS NULL) AS unmatched_submission_uid
FROM joined
GROUP BY fact_table
ORDER BY fact_table;

-- 5) Assignment consistency: pivot team/org-unit equals the assignment target.
WITH facts AS (
  SELECT 'fact_iccm_awarness_sessions' AS fact_table, assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_iccm_awarness_sessions
  UNION ALL
  SELECT 'fact_iccm_cases_register', assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_iccm_cases_register
  UNION ALL
  SELECT 'fact_iccm_stock_consumption', assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_iccm_stock_consumption
  UNION ALL
  SELECT 'fact_iccm_supervision_502', assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_iccm_supervision_502
  UNION ALL
  SELECT 'fact_iccm_supporting_supervision_501', assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_iccm_supporting_supervision_501
  UNION ALL
  SELECT 'fact_chv_monthly_data_tfc', assigned_team_uid, assigned_assignment_uid, assigned_org_unit_uid
  FROM pivot.fact_chv_monthly_data_tfc
),
joined AS (
  SELECT
    f.fact_table,
    ass.uid AS assignment_uid,
    t.uid AS assignment_team_uid,
    ou.uid AS assignment_org_unit_uid,
    f.assigned_team_uid,
    f.assigned_org_unit_uid
  FROM facts f
  JOIN public.assignment ass
    ON ass.uid = f.assigned_assignment_uid
  LEFT JOIN public.team t
    ON t.id = ass.team_id
  LEFT JOIN public.org_unit ou
    ON ou.id = ass.org_unit_id
)
SELECT
  fact_table,
  COUNT(*) AS rows,
  COUNT(*) FILTER (WHERE assigned_team_uid IS DISTINCT FROM assignment_team_uid) AS rows_team_uid_differs_from_assignment,
  COUNT(*) FILTER (WHERE assigned_org_unit_uid IS DISTINCT FROM assignment_org_unit_uid) AS rows_org_unit_uid_differs_from_assignment,
  COUNT(DISTINCT assignment_uid) AS assignments
FROM joined
GROUP BY fact_table
ORDER BY fact_table;

-- 6) public.events to public.data_submission consistency for the ICCM project.
WITH project_events AS (
  SELECT e.*
  FROM public.events e
  JOIN public.activity a
    ON a.uid = e.activity_uid
  JOIN public.project p
    ON p.id = a.project_id
  WHERE p.uid = 'H3aZm36ZGMF'
),
joined AS (
  SELECT
    e.event_id,
    e.submission_uid,
    e.team_uid AS event_team_uid,
    ds.team_uid AS submission_team_uid,
    e.org_unit_uid AS event_org_unit_uid,
    ds.org_unit_uid AS submission_org_unit_uid,
    e.assignment_uid AS event_assignment_uid,
    ds.assignment_uid AS submission_assignment_uid,
    e.activity_uid AS event_activity_uid,
    ds.activity_uid AS submission_activity_uid,
    e.template_uid AS event_template_uid,
    ds.template_uid AS submission_template_uid
  FROM project_events e
  LEFT JOIN public.data_submission ds
    ON ds.uid = e.submission_uid
)
SELECT
  COUNT(*) AS project_event_rows,
  COUNT(*) FILTER (WHERE submission_uid IS NULL OR submission_uid = '') AS blank_submission_uid,
  COUNT(*) FILTER (WHERE submission_team_uid IS NULL) AS unmatched_data_submission,
  COUNT(*) FILTER (WHERE event_team_uid IS DISTINCT FROM submission_team_uid) AS team_uid_mismatch,
  COUNT(*) FILTER (WHERE event_org_unit_uid IS DISTINCT FROM submission_org_unit_uid) AS org_unit_uid_mismatch,
  COUNT(*) FILTER (WHERE event_assignment_uid IS DISTINCT FROM submission_assignment_uid) AS assignment_uid_mismatch,
  COUNT(*) FILTER (WHERE event_activity_uid IS DISTINCT FROM submission_activity_uid) AS activity_uid_mismatch,
  COUNT(*) FILTER (WHERE event_template_uid IS DISTINCT FROM submission_template_uid) AS template_uid_mismatch
FROM joined;

-- 7) CHV-submitted current work grain profile.
WITH daily AS (
  SELECT 'awareness_sessions' AS work_type, assigned_team_code AS chv_code,
         assigned_org_unit_uid AS catchment_uid, submission_uid, event_id, start_time
  FROM pivot.fact_iccm_awarness_sessions
  WHERE activity_uid = 'ukOZze4TzAU'
  UNION ALL
  SELECT 'case_register', assigned_team_code, assigned_org_unit_uid, submission_uid, event_id, start_time
  FROM pivot.fact_iccm_cases_register
  WHERE activity_uid = 'ukOZze4TzAU'
  UNION ALL
  SELECT 'stock_consumption', assigned_team_code, assigned_org_unit_uid, submission_uid, event_id, start_time
  FROM pivot.fact_iccm_stock_consumption
  WHERE activity_uid = 'ukOZze4TzAU'
)
SELECT
  work_type,
  COUNT(*) AS rows,
  COUNT(DISTINCT event_id) AS events,
  COUNT(DISTINCT submission_uid) AS submissions,
  COUNT(DISTINCT chv_code) AS submitted_chvs,
  COUNT(DISTINCT catchment_uid) AS catchments,
  MIN(start_time) AS min_start_time,
  MAX(start_time) AS max_start_time,
  MIN(rows_per_submission) AS min_rows_per_submission,
  PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY rows_per_submission) AS median_rows_per_submission,
  MAX(rows_per_submission) AS max_rows_per_submission
FROM (
  SELECT d.*, COUNT(*) OVER (PARTITION BY work_type, submission_uid) AS rows_per_submission
  FROM daily d
) x
GROUP BY work_type
ORDER BY work_type;

-- 8) Current CHV assignment completeness against public.events.
WITH chv_activity AS (
  SELECT id, uid
  FROM public.activity
  WHERE uid = 'ukOZze4TzAU'
),
configured AS (
  SELECT
    t.id AS team_id,
    t.uid AS team_uid,
    t.code AS team_code,
    COUNT(a.id) AS assignment_count,
    COUNT(DISTINCT a.org_unit_id) AS assigned_catchments
  FROM public.team t
  JOIN chv_activity act
    ON act.id = t.activity_id
  LEFT JOIN public.assignment a
    ON a.activity_id = act.id
   AND a.team_id = t.id
   AND COALESCE(a.deleted, false) = false
  GROUP BY t.id, t.uid, t.code
),
public_submitting AS (
  SELECT
    e.team_uid,
    COUNT(*) AS event_rows,
    COUNT(DISTINCT e.submission_uid) AS submissions,
    COUNT(DISTINCT e.org_unit_uid) AS submitted_catchments,
    MIN(e.start_time) AS first_submission_time,
    MAX(e.start_time) AS last_submission_time
  FROM public.events e
  WHERE e.activity_uid = 'ukOZze4TzAU'
    AND e.template_uid IN ('KcsA3KETRbY', 'zglED4TsbTh', 'RQlMiMcukid')
  GROUP BY e.team_uid
)
SELECT
  COUNT(*) AS configured_chv_teams,
  COUNT(*) FILTER (WHERE assignment_count = 0) AS configured_without_active_assignment,
  COUNT(*) FILTER (WHERE assignment_count > 0) AS configured_with_active_assignment,
  COUNT(*) FILTER (WHERE ps.team_uid IS NOT NULL) AS teams_with_public_submission,
  COUNT(*) FILTER (WHERE ps.team_uid IS NULL) AS teams_without_public_submission,
  COUNT(*) FILTER (WHERE assignment_count > 0 AND ps.team_uid IS NULL) AS assigned_teams_without_public_submission,
  SUM(assignment_count) AS active_assignment_links,
  SUM(assigned_catchments) AS configured_catchment_links,
  SUM(COALESCE(ps.submitted_catchments, 0)) AS public_submitted_catchment_links,
  MIN(ps.first_submission_time) AS first_public_submission_time,
  MAX(ps.last_submission_time) AS last_public_submission_time
FROM configured c
LEFT JOIN public_submitting ps
  ON ps.team_uid = c.team_uid;

-- 9) Active assignment/catchment completeness.
WITH active_assignments AS (
  SELECT
    t.uid AS team_uid,
    t.code AS team_code,
    a.uid AS assignment_uid,
    ou.uid AS org_unit_uid,
    ou.code AS org_unit_code,
    ou.name AS org_unit_name
  FROM public.activity act
  JOIN public.team t
    ON t.activity_id = act.id
  JOIN public.assignment a
    ON a.activity_id = act.id
   AND a.team_id = t.id
  JOIN public.org_unit ou
    ON ou.id = a.org_unit_id
  WHERE act.uid = 'ukOZze4TzAU'
    AND COALESCE(a.deleted, false) = false
),
submitted_assignment AS (
  SELECT DISTINCT assignment_uid
  FROM public.events
  WHERE activity_uid = 'ukOZze4TzAU'
    AND template_uid IN ('KcsA3KETRbY', 'zglED4TsbTh', 'RQlMiMcukid')
),
submitted_catchment AS (
  SELECT DISTINCT org_unit_uid
  FROM public.events
  WHERE activity_uid = 'ukOZze4TzAU'
    AND template_uid IN ('KcsA3KETRbY', 'zglED4TsbTh', 'RQlMiMcukid')
),
submitted_team AS (
  SELECT DISTINCT team_uid
  FROM public.events
  WHERE activity_uid = 'ukOZze4TzAU'
    AND template_uid IN ('KcsA3KETRbY', 'zglED4TsbTh', 'RQlMiMcukid')
)
SELECT
  COUNT(*) AS active_assignment_links,
  COUNT(DISTINCT aa.team_uid) AS active_assigned_teams,
  COUNT(DISTINCT aa.org_unit_uid) AS active_assigned_catchments,
  COUNT(*) FILTER (WHERE sa.assignment_uid IS NOT NULL) AS assignment_links_with_submission,
  COUNT(*) FILTER (WHERE sa.assignment_uid IS NULL) AS assignment_links_without_submission,
  COUNT(DISTINCT aa.org_unit_uid) FILTER (WHERE sc.org_unit_uid IS NOT NULL) AS active_catchments_with_submission,
  COUNT(DISTINCT aa.org_unit_uid) FILTER (WHERE sc.org_unit_uid IS NULL) AS active_catchments_without_submission,
  COUNT(DISTINCT aa.team_uid) FILTER (WHERE st.team_uid IS NOT NULL) AS active_teams_with_submission,
  COUNT(DISTINCT aa.team_uid) FILTER (WHERE st.team_uid IS NULL) AS active_teams_without_submission
FROM active_assignments aa
LEFT JOIN submitted_assignment sa
  ON sa.assignment_uid = aa.assignment_uid
LEFT JOIN submitted_catchment sc
  ON sc.org_unit_uid = aa.org_unit_uid
LEFT JOIN submitted_team st
  ON st.team_uid = aa.team_uid;

-- 10) Supervision visit profile. Count visits by distinct submission_uid.
WITH sup AS (
  SELECT 'supervision_502' AS supervision_table, submission_uid, event_id,
         assigned_team_uid, assigned_team_code, assigned_org_unit_uid,
         assigned_org_unit_code, start_time
  FROM pivot.fact_iccm_supervision_502
  WHERE activity_uid = 'RXcOzWO4HhD'
  UNION ALL
  SELECT 'supporting_supervision_501', submission_uid, event_id,
         assigned_team_uid, assigned_team_code, assigned_org_unit_uid,
         assigned_org_unit_code, start_time
  FROM pivot.fact_iccm_supporting_supervision_501
  WHERE activity_uid = 'RXcOzWO4HhD'
),
per_submission AS (
  SELECT
    supervision_table,
    submission_uid,
    COUNT(*) AS rows_per_submission,
    COUNT(DISTINCT event_id) AS events_per_submission,
    COUNT(DISTINCT assigned_org_unit_uid) AS target_chvs_per_submission
  FROM sup
  GROUP BY supervision_table, submission_uid
),
per_target AS (
  SELECT
    supervision_table,
    assigned_org_unit_uid,
    assigned_org_unit_code,
    COUNT(*) AS event_rows,
    COUNT(DISTINCT submission_uid) AS visits,
    MIN(start_time) AS first_seen,
    MAX(start_time) AS last_seen
  FROM sup
  GROUP BY supervision_table, assigned_org_unit_uid, assigned_org_unit_code
)
SELECT
  'per_submission' AS profile,
  supervision_table,
  COUNT(*) AS groups,
  MIN(rows_per_submission) AS min_rows,
  PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY rows_per_submission) AS median_rows,
  MAX(rows_per_submission) AS max_rows,
  MIN(target_chvs_per_submission) AS min_target_chvs,
  PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY target_chvs_per_submission) AS median_target_chvs,
  MAX(target_chvs_per_submission) AS max_target_chvs,
  NULL::bigint AS targets_seen_more_than_once
FROM per_submission
GROUP BY supervision_table
UNION ALL
SELECT
  'per_target_chv',
  supervision_table,
  COUNT(*) AS groups,
  MIN(event_rows),
  PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY event_rows),
  MAX(event_rows),
  MIN(visits),
  PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY visits),
  MAX(visits),
  COUNT(*) FILTER (WHERE visits > 1)
FROM per_target
GROUP BY supervision_table
ORDER BY supervision_table, profile;

-- 11) Legacy/current code overlap.
WITH daily AS (
  SELECT assigned_team_code AS chv_code
  FROM pivot.fact_iccm_awarness_sessions
  WHERE activity_uid = 'ukOZze4TzAU'
  UNION
  SELECT assigned_team_code
  FROM pivot.fact_iccm_cases_register
  WHERE activity_uid = 'ukOZze4TzAU'
  UNION
  SELECT assigned_team_code
  FROM pivot.fact_iccm_stock_consumption
  WHERE activity_uid = 'ukOZze4TzAU'
),
supervision AS (
  SELECT DISTINCT regexp_replace(assigned_org_unit_code, '[^0-9]', '', 'g') AS chv_code
  FROM pivot.fact_iccm_supervision_502
  WHERE activity_uid = 'RXcOzWO4HhD'
  UNION
  SELECT DISTINCT regexp_replace(assigned_org_unit_code, '[^0-9]', '', 'g')
  FROM pivot.fact_iccm_supporting_supervision_501
  WHERE activity_uid = 'RXcOzWO4HhD'
),
monthly AS (
  SELECT DISTINCT
    CASE
      WHEN regexp_replace(assigned_org_unit_code, '[^0-9]', '', 'g') ~ '^9[0-9]+$'
        THEN substring(regexp_replace(assigned_org_unit_code, '[^0-9]', '', 'g') FROM 2)
      ELSE regexp_replace(assigned_org_unit_code, '[^0-9]', '', 'g')
    END AS chv_code
  FROM pivot.fact_chv_monthly_data_tfc
  WHERE activity_uid = 'XOfojOXGhhn'
),
legacy AS (
  SELECT DISTINCT trim(chv_code) AS chv_code
  FROM iccm.chv_malaria_data
  WHERE trim(chv_code) <> ''
),
directory AS (
  SELECT DISTINCT trim(chv_code) AS chv_code
  FROM iccm.dim_chv_list
  WHERE trim(chv_code) <> ''
),
allsets AS (
  SELECT 'daily_submitted_chv_team_codes' AS set_name, chv_code FROM daily
  UNION ALL
  SELECT 'supervision_target_org_unit_codes', chv_code FROM supervision
  UNION ALL
  SELECT 'district_monthly_target_org_unit_codes', chv_code FROM monthly
  UNION ALL
  SELECT 'legacy_iccm_chv_malaria_data', chv_code FROM legacy
  UNION ALL
  SELECT 'legacy_iccm_dim_chv_list', chv_code FROM directory
)
SELECT
  set_name,
  COUNT(DISTINCT chv_code) AS distinct_chv_codes,
  COUNT(DISTINCT chv_code) FILTER (WHERE chv_code IN (SELECT chv_code FROM daily)) AS overlap_with_daily_submitted,
  COUNT(DISTINCT chv_code) FILTER (WHERE chv_code IN (SELECT chv_code FROM supervision)) AS overlap_with_supervision_targets,
  COUNT(DISTINCT chv_code) FILTER (WHERE chv_code IN (SELECT chv_code FROM monthly)) AS overlap_with_district_monthly_targets,
  COUNT(DISTINCT chv_code) FILTER (WHERE chv_code IN (SELECT chv_code FROM legacy)) AS overlap_with_legacy_monthly
FROM allsets
GROUP BY set_name
ORDER BY set_name;
