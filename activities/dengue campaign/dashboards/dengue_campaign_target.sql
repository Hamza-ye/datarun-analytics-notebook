WITH selected_template(template_uid) AS (
    VALUES
        ('YJ1Gc0rxZty'::text),
        ('Jz1s5O9J5CF'::text),
        ('ONIaOpzoYAe'::text),
        ('Ls9TW9eSlYH'::text),
        ('BoEmHvJUEpb'::text)
),
activity_context AS (
    SELECT
        activity.uid AS activity_uid,
        activity.start_date::date AS campaign_start_date
    FROM public.activity activity
    WHERE activity.uid = 'VtTAdEjwDOb'
),
campaign_target AS (
    SELECT DISTINCT
        relationship.target_org_unit_uid
    FROM ref_core.relationship relationship
    CROSS JOIN LATERAL jsonb_array_elements_text(
        relationship.assignment_forms_json
    ) assignment_form(template_uid)
    JOIN selected_template selected
        ON selected.template_uid = assignment_form.template_uid
    WHERE relationship.activity_uid = 'VtTAdEjwDOb'
      AND relationship.relationship_type = 'assignment_scope'
      AND relationship.current_flag
      AND relationship.relationship_status = 'active'
      AND relationship.quality_status = 'valid'
      AND EXISTS (
          SELECT 1
          FROM jsonb_array_elements(
              relationship.team_form_permissions_json
          ) permission(item)
          WHERE permission.item ->> 'form' = selected.template_uid
            AND COALESCE(
                permission.item -> 'permissions',
                '[]'::jsonb
            ) ? 'ADD_SUBMISSIONS'
      )
)
SELECT
    activity.activity_uid,
    activity.campaign_start_date,
    target.uid AS target_org_unit_uid,
    target.code AS target_org_unit_code,
    target.name AS target_org_unit_name,
    local_area.uid AS local_area_uid,
    local_area.code AS local_area_code,
    local_area.name AS local_area_name,
    district.uid AS district_uid,
    district.code AS district_code,
    district.name AS district_name,
    governorate.uid AS governorate_uid,
    governorate.code AS governorate_code,
    governorate.name AS governorate_name,
    plan.planned_population,
    point.longitude,
    point.latitude
FROM campaign_target scope
CROSS JOIN activity_context activity
JOIN public.org_unit target
    ON target.uid = scope.target_org_unit_uid
LEFT JOIN public.org_unit local_area
    ON local_area.id = target.parent_id
LEFT JOIN public.org_unit district
    ON district.id = local_area.parent_id
LEFT JOIN public.org_unit governorate
    ON governorate.id = district.parent_id
LEFT JOIN dengue_work.dengue_target_plan plan
    ON plan.activity_uid = activity.activity_uid
   AND plan.target_org_unit_uid = scope.target_org_unit_uid
LEFT JOIN ref_core.platform_org_unit_point point
    ON point.org_unit_uid = scope.target_org_unit_uid
