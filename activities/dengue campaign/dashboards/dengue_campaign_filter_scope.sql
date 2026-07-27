WITH selected_template(template_uid, operation_lane) AS (
    VALUES
        ('YJ1Gc0rxZty'::text, 'indoor_fogging'::text),
        ('Jz1s5O9J5CF'::text, 'outdoor_fogging'::text),
        ('ONIaOpzoYAe'::text, 'indoor_entomology'::text),
        ('Ls9TW9eSlYH'::text, 'outdoor_entomology'::text),
        ('BoEmHvJUEpb'::text, 'larval_control'::text)
),
template_translation AS (
    SELECT
        template.uid AS template_uid,
        max(translation.item ->> 'value') FILTER (
            WHERE translation.item ->> 'property' = 'name'
              AND translation.item ->> 'locale' = 'ar'
        ) AS operation_lane_name_ar,
        max(translation.item ->> 'value') FILTER (
            WHERE translation.item ->> 'property' = 'name'
              AND translation.item ->> 'locale' = 'en'
        ) AS operation_lane_name_en
    FROM public.data_template template
    LEFT JOIN LATERAL jsonb_array_elements(
        COALESCE(
            NULLIF(template.translations, '')::jsonb,
            '[]'::jsonb
        )
    ) translation(item)
        ON true
    JOIN selected_template selected
        ON selected.template_uid = template.uid
    WHERE NOT COALESCE(template.deleted, false)
    GROUP BY template.uid
),
template_event_role(template_uid, event_role) AS (
    VALUES
        ('YJ1Gc0rxZty'::text, 'submission_root'::text),
        ('YJ1Gc0rxZty'::text, 'spray_worker'::text),
        ('Jz1s5O9J5CF'::text, 'submission_root'::text),
        ('Jz1s5O9J5CF'::text, 'fogged_area'::text),
        ('ONIaOpzoYAe'::text, 'submission_root'::text),
        ('ONIaOpzoYAe'::text, 'indoor_habitat'::text),
        ('ONIaOpzoYAe'::text, 'adult_classification'::text),
        ('Ls9TW9eSlYH'::text, 'submission_root'::text),
        ('Ls9TW9eSlYH'::text, 'outdoor_habitat'::text),
        ('BoEmHvJUEpb'::text, 'submission_root'::text),
        ('BoEmHvJUEpb'::text, 'larval_habitat'::text)
),
activity_context AS (
    SELECT
        activity.uid AS activity_uid,
        activity.start_date::date AS campaign_start_date
    FROM public.activity activity
    WHERE activity.uid = 'VtTAdEjwDOb'
),
campaign_calendar AS (
    SELECT
        day_number AS campaign_day,
        activity.campaign_start_date + day_number - 1
            AS operation_date
    FROM activity_context activity
    CROSS JOIN generate_series(1, 9) day_number
),
team_identity AS (
    SELECT
        occupancy.team_uid,
        string_agg(
            NULLIF(btrim(occupancy.app_user_first_name), ''),
            ' / '
            ORDER BY occupancy.app_user_uid
        ) FILTER (
            WHERE NULLIF(
                btrim(occupancy.app_user_first_name),
                ''
            ) IS NOT NULL
        ) AS team_user_first_names
    FROM ref_core.team_user_occupancy occupancy
    WHERE occupancy.activity_uid = 'VtTAdEjwDOb'
    GROUP BY occupancy.team_uid
),
active_assignment_template AS (
    SELECT DISTINCT
        relationship.assignment_uid,
        relationship.team_uid,
        relationship.team_code,
        relationship.target_org_unit_uid,
        relationship.target_org_unit_code,
        selected.template_uid,
        selected.operation_lane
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
    calendar.operation_date,
    calendar.campaign_day,
    assignment.operation_lane,
    translation.operation_lane_name_ar,
    translation.operation_lane_name_en,
    NULLIF(
        concat_ws(
            ' / ',
            translation.operation_lane_name_ar,
            translation.operation_lane_name_en
        ),
        ''
    ) AS operation_lane_label,
    assignment.template_uid,
    role.event_role,
    CASE
        WHEN assignment.operation_lane IN (
            'indoor_fogging',
            'outdoor_fogging'
        )
            THEN ((calendar.campaign_day - 1) / 3 + 1)::smallint
    END AS fogging_cycle,
    assignment.assignment_uid,
    assignment.team_uid,
    assignment.team_code,
    team.name AS team_name,
    identity.team_user_first_names,
    assignment.target_org_unit_uid,
    assignment.target_org_unit_code,
    target.name AS target_org_unit_name,
    local_area.uid AS local_area_uid,
    local_area.code AS local_area_code,
    local_area.name AS local_area_name,
    district.uid AS district_uid,
    district.code AS district_code,
    district.name AS district_name,
    governorate.uid AS governorate_uid,
    governorate.code AS governorate_code,
    governorate.name AS governorate_name
FROM active_assignment_template assignment
CROSS JOIN activity_context activity
CROSS JOIN campaign_calendar calendar
LEFT JOIN template_translation translation
    ON translation.template_uid = assignment.template_uid
JOIN template_event_role role
    ON role.template_uid = assignment.template_uid
LEFT JOIN public.team team
    ON team.uid = assignment.team_uid
LEFT JOIN team_identity identity
    ON identity.team_uid = assignment.team_uid
LEFT JOIN public.org_unit target
    ON target.uid = assignment.target_org_unit_uid
LEFT JOIN public.org_unit local_area
    ON local_area.id = target.parent_id
LEFT JOIN public.org_unit district
    ON district.id = local_area.parent_id
LEFT JOIN public.org_unit governorate
    ON governorate.id = district.parent_id
