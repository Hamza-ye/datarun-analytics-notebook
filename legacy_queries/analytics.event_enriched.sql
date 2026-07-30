-- analytics.events_enriched source

CREATE OR REPLACE VIEW analytics.events_enriched
AS SELECT assc.project_uid,
    assc.project_name,
    assc.project_name_ar,
    assc.activity_uid,
    assc.activity_name,
    assc.activity_name_ar,
    dt.uid AS template_uid,
    dt.code AS template_code,
    TRIM(BOTH FROM COALESCE(analytics.translation_value(COALESCE(dt.translations::jsonb, '[]'::jsonb), 'en'::text, 'name'::text), dt.name::text)) AS template_name,
    TRIM(BOTH FROM COALESCE(analytics.translation_value(COALESCE(dt.translations::jsonb, '[]'::jsonb), 'ar'::text, 'name'::text), dt.name::text)) AS template_name_ar,
    assc.assignment_uid AS assigned_assignment_uid,
    assc.org_unit_uid AS assigned_org_unit_uid,
    assc.gov_name AS assigned_org_unit_gov,
    assc.district_name AS assigned_org_unit_district,
    assc.org_unit_code AS assigned_org_unit_code,
    assc.org_unit_name AS assigned_org_unit_name,
    assc.team_uid AS assigned_team_uid,
    assc.team_code AS assigned_team_code,
    assc.team_name AS assigned_team_name,
    assc.team_description AS assigned_team_description,
    assc.start_day AS planned_day,
    ev.submission_uid,
    ev.submission_creation_time,
    ev.start_time,
    assc.latitude,
    assc.longitude,
    ev.event_id,
    ev.event_type,
    ev.parent_event_id,
    ev.event_ce_id,
    COALESCE(rce.preferred_name, 'Submission'::character varying) AS event_name,
    ev.submission_serial,
    assc.assigned_users,
    ev.last_modified_by,
    ev.created_at,
    ev.updated_at
   FROM events ev
     LEFT JOIN canonical_element rce ON ev.event_ce_id::uuid = rce.id::uuid
     LEFT JOIN data_template dt ON dt.uid::text = ev.template_uid::text
     LEFT JOIN dims.dim_assignment assc ON assc.assignment_uid::text = ev.assignment_uid::text;