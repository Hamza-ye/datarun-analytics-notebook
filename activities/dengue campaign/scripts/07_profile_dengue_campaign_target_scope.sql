-- Reconcile the current campaign-wide assignment target scope with the
-- owner-supplied population/indoor-house plan and ref_core coordinates.
--
-- This is read-only profiling. Population is target-level campaign context;
-- planned houses remain an indoor-fogging denominator.

\set ON_ERROR_STOP on
\pset pager off
\pset null 'NULL'

CREATE TEMP VIEW dengue_current_assignment_target_lane AS
WITH selected_template(template_uid, operation_lane) AS (
    VALUES
        ('YJ1Gc0rxZty'::text, 'indoor_fogging'::text),
        ('Jz1s5O9J5CF'::text, 'outdoor_fogging'::text),
        ('ONIaOpzoYAe'::text, 'indoor_entomology'::text),
        ('Ls9TW9eSlYH'::text, 'outdoor_entomology'::text),
        ('BoEmHvJUEpb'::text, 'larval_control'::text)
)
SELECT DISTINCT
    relationship.target_org_unit_uid,
    relationship.target_org_unit_code,
    relationship.target_org_unit_name,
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
  );

CREATE TEMP VIEW dengue_current_campaign_target AS
SELECT
    scope.target_org_unit_uid,
    min(scope.target_org_unit_code) AS target_org_unit_code,
    min(scope.target_org_unit_name) AS target_org_unit_name,
    string_agg(
        DISTINCT scope.operation_lane,
        ', '
        ORDER BY scope.operation_lane
    ) AS operation_lanes
FROM dengue_current_assignment_target_lane scope
GROUP BY scope.target_org_unit_uid;

\echo 'CAMPAIGN_TARGET_SUMMARY'
SELECT
    count(*) AS assigned_campaign_targets,
    count(plan.target_org_unit_uid) AS targets_with_population,
    count(*) FILTER (
        WHERE plan.target_org_unit_uid IS NULL
    ) AS targets_without_population,
    sum(plan.planned_population) AS shared_planned_population,
    count(point.org_unit_uid) FILTER (
        WHERE point.longitude IS NOT NULL
          AND point.latitude IS NOT NULL
    ) AS targets_with_coordinates,
    count(*) FILTER (
        WHERE point.longitude IS NULL
           OR point.latitude IS NULL
    ) AS targets_without_coordinates
FROM dengue_current_campaign_target target
LEFT JOIN dengue_work.dengue_target_plan plan
    ON plan.activity_uid = 'VtTAdEjwDOb'
   AND plan.target_org_unit_uid = target.target_org_unit_uid
LEFT JOIN ref_core.platform_org_unit_point point
    ON point.org_unit_uid = target.target_org_unit_uid;

\echo 'LANE_TARGET_SUMMARY'
SELECT
    scope.operation_lane,
    count(*) AS assigned_targets,
    count(plan.target_org_unit_uid) AS targets_with_population,
    sum(plan.planned_population) AS shared_planned_population,
    count(point.org_unit_uid) FILTER (
        WHERE point.longitude IS NOT NULL
          AND point.latitude IS NOT NULL
    ) AS targets_with_coordinates,
    count(*) FILTER (
        WHERE point.longitude IS NULL
           OR point.latitude IS NULL
    ) AS targets_without_coordinates
FROM dengue_current_assignment_target_lane scope
LEFT JOIN dengue_work.dengue_target_plan plan
    ON plan.activity_uid = 'VtTAdEjwDOb'
   AND plan.target_org_unit_uid = scope.target_org_unit_uid
LEFT JOIN ref_core.platform_org_unit_point point
    ON point.org_unit_uid = scope.target_org_unit_uid
GROUP BY scope.operation_lane
ORDER BY scope.operation_lane;

\echo 'TARGETS_WITHOUT_COORDINATES'
SELECT
    target.target_org_unit_uid,
    target.target_org_unit_code,
    target.target_org_unit_name,
    local_area.name AS local_area_name,
    district.name AS district_name,
    governorate.name AS governorate_name,
    target.operation_lanes,
    plan.planned_population,
    plan.planned_houses
FROM dengue_current_campaign_target target
LEFT JOIN public.org_unit target_org_unit
    ON target_org_unit.uid = target.target_org_unit_uid
LEFT JOIN public.org_unit local_area
    ON local_area.id = target_org_unit.parent_id
LEFT JOIN public.org_unit district
    ON district.id = local_area.parent_id
LEFT JOIN public.org_unit governorate
    ON governorate.id = district.parent_id
LEFT JOIN dengue_work.dengue_target_plan plan
    ON plan.activity_uid = 'VtTAdEjwDOb'
   AND plan.target_org_unit_uid = target.target_org_unit_uid
LEFT JOIN ref_core.platform_org_unit_point point
    ON point.org_unit_uid = target.target_org_unit_uid
WHERE point.longitude IS NULL
   OR point.latitude IS NULL
ORDER BY
    governorate.name,
    district.name,
    local_area.name,
    target.target_org_unit_name,
    target.target_org_unit_code;

\echo 'TARGETS_WITHOUT_POPULATION_PLAN'
SELECT
    target.target_org_unit_uid,
    target.target_org_unit_code,
    target.target_org_unit_name,
    target.operation_lanes,
    CASE
        WHEN point.longitude IS NOT NULL
         AND point.latitude IS NOT NULL
            THEN 'available'
        ELSE 'missing'
    END AS coordinate_status
FROM dengue_current_campaign_target target
LEFT JOIN dengue_work.dengue_target_plan plan
    ON plan.activity_uid = 'VtTAdEjwDOb'
   AND plan.target_org_unit_uid = target.target_org_unit_uid
LEFT JOIN ref_core.platform_org_unit_point point
    ON point.org_unit_uid = target.target_org_unit_uid
WHERE plan.target_org_unit_uid IS NULL
ORDER BY
    target.target_org_unit_name,
    target.target_org_unit_code;

\echo 'PLAN_TARGETS_OUTSIDE_CURRENT_ASSIGNMENTS'
SELECT
    plan.target_org_unit_uid,
    plan.target_org_unit_code,
    target_org_unit.name AS target_org_unit_name,
    plan.planned_population,
    plan.planned_houses
FROM dengue_work.dengue_target_plan plan
LEFT JOIN dengue_current_campaign_target target
    ON target.target_org_unit_uid = plan.target_org_unit_uid
LEFT JOIN public.org_unit target_org_unit
    ON target_org_unit.uid = plan.target_org_unit_uid
WHERE plan.activity_uid = 'VtTAdEjwDOb'
  AND target.target_org_unit_uid IS NULL
ORDER BY plan.target_org_unit_code;
