-- lsm.vw_lsm_assignments source

CREATE OR REPLACE VIEW lsm.vw_lsm_assignments
AS SELECT assignment_id,
    assignment_uid,
    start_day,
    project_id,
    project_uid,
    project_code,
    project_name,
    project_name_ar,
    activity_id,
    activity_uid,
    activity_code,
    activity_name,
    activity_name_ar,
    activity_start_date,
    activity_end_date,
    gov_uid,
    gov_name,
    district_uid,
    district_name,
    org_unit_id,
    org_unit_uid,
    org_unit_code,
    org_unit_name,
    org_unit_level,
    org_unit_path,
    latitude,
    longitude,
    team_id,
    team_uid,
    team_code,
    team_name,
    team_description,
    source_last_modified_at,
    assigned_users,
    template_uids,
    assignment_properties,
        CASE
            WHEN template_uids::jsonb ?| ARRAY['QIMwgBqVsqW'::text, 'gGyX1CVnOaw'::text] THEN 'supervision'::text
            WHEN template_uids::jsonb ?| ARRAY['Ls9TW9eSlYH'::text, 'ONIaOpzoYAe'::text] THEN 'evaluation'::text
            WHEN template_uids::jsonb ?| ARRAY['Eelt7ZePvz0'::text] THEN 'lsm'::text
            ELSE 'other'::text
        END AS activity_type,
    activity_start_date::date AS start_date,
    6 AS duration_days,
    (activity_start_date::date + '6 days'::interval)::date AS end_date,
    CURRENT_DATE AS "current_date",
    CURRENT_DATE - activity_start_date::date + 1 AS current_day,
        CASE
            WHEN CURRENT_DATE < activity_start_date::date THEN 0
            WHEN CURRENT_DATE > (activity_start_date::date + '6 days'::interval)::date THEN 6
            ELSE CURRENT_DATE - activity_start_date::date + 1
        END AS expected_day,
    round(
        CASE
            WHEN CURRENT_DATE < activity_start_date::date THEN 0
            WHEN CURRENT_DATE > (activity_start_date::date + '6 days'::interval)::date THEN 6
            ELSE CURRENT_DATE - activity_start_date::date + 1
        END::numeric / 6::numeric * 100::numeric, 2) AS expected_progress_pct
   FROM dims.dim_assignment
  WHERE project_uid::text = 'LHE9ACwYBAH'::text;