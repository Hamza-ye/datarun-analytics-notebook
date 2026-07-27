WITH cycle(cycle_number, first_day_offset, last_day_offset) AS (
    VALUES
        (1, 0, 2),
        (2, 3, 5),
        (3, 6, 8)
),
activity_context AS (
    SELECT
        activity.id AS activity_id,
        activity.uid AS activity_uid,
        activity.start_date::date AS campaign_start_date
    FROM public.activity activity
    WHERE activity.uid = 'VtTAdEjwDOb'
),
active_team_count AS (
    SELECT count(DISTINCT team.uid) AS active_campaign_teams
    FROM public.team team
    JOIN activity_context activity
        ON activity.activity_id = team.activity_id
    WHERE NOT COALESCE(team.disabled, false)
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
indoor_scope AS (
    SELECT DISTINCT
        relationship.target_org_unit_uid,
        relationship.team_uid,
        relationship.team_code
    FROM ref_core.relationship relationship
    WHERE relationship.activity_uid = 'VtTAdEjwDOb'
      AND relationship.relationship_type = 'assignment_scope'
      AND relationship.current_flag
      AND relationship.relationship_status = 'active'
      AND relationship.quality_status = 'valid'
      AND relationship.assignment_forms_json ? 'YJ1Gc0rxZty'
      AND EXISTS (
          SELECT 1
          FROM jsonb_array_elements(
              relationship.team_form_permissions_json
          ) permission(item)
          WHERE permission.item ->> 'form' = 'YJ1Gc0rxZty'
            AND COALESCE(
                permission.item -> 'permissions',
                '[]'::jsonb
            ) ? 'ADD_SUBMISSIONS'
      )
),
observed AS (
    SELECT
        fact.target_org_unit_uid,
        fact.fogging_cycle,
        count(DISTINCT fact.submission_uid) FILTER (
            WHERE fact.event_type = 'root'
        ) AS reported_submissions,
        COALESCE(
            sum(fact.indoor_houses_sprayed) FILTER (
                WHERE fact.event_role = 'spray_worker'
            ),
            0
        ) AS observed_houses_sprayed,
        COALESCE(
            sum(fact.indoor_fogger_units_used) FILTER (
                WHERE fact.event_role = 'spray_worker'
            ),
            0
        ) AS observed_fogger_units_used,
        COALESCE(
            sum(fact.indoor_diesel_liters) FILTER (
                WHERE fact.event_role = 'spray_worker'
            ),
            0
        ) AS observed_diesel_liters,
        COALESCE(
            sum(fact.indoor_petrol_liters) FILTER (
                WHERE fact.event_role = 'spray_worker'
            ),
            0
        ) AS observed_petrol_liters
    FROM dengue_work.dengue_event_fact fact
    WHERE fact.operation_lane = 'indoor_fogging'
      AND fact.campaign_day BETWEEN 1 AND 9
      AND fact.fogging_cycle BETWEEN 1 AND 3
    GROUP BY fact.target_org_unit_uid, fact.fogging_cycle
)
SELECT
    plan.activity_uid,
    activity.campaign_start_date,
    CASE
        WHEN current_date >= activity.campaign_start_date
         AND current_date < activity.campaign_start_date + 9
            THEN (current_date - activity.campaign_start_date) + 1
    END AS current_campaign_day,
    team_count.active_campaign_teams,
    cycle.cycle_number AS fogging_cycle,
    activity.campaign_start_date
        + cycle.first_day_offset AS cycle_start_date,
    activity.campaign_start_date
        + cycle.last_day_offset AS cycle_end_date,
    scope.team_uid,
    scope.team_code,
    team.name AS team_name,
    identity.team_user_first_names,
    plan.target_org_unit_uid,
    plan.target_org_unit_code,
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
    point.longitude,
    point.latitude,
    plan.planned_houses,
    COALESCE(observed.reported_submissions, 0) AS reported_submissions,
    COALESCE(observed.observed_houses_sprayed, 0)
        AS observed_houses_sprayed,
    plan.planned_houses
        - COALESCE(observed.observed_houses_sprayed, 0)
        AS planned_minus_observed_houses,
    COALESCE(
        observed.observed_houses_sprayed
            / NULLIF(plan.planned_houses, 0),
        0
    ) AS indoor_house_coverage_ratio,
    COALESCE(observed.observed_fogger_units_used, 0)
        AS observed_fogger_units_used,
    COALESCE(observed.observed_diesel_liters, 0)
        AS observed_diesel_liters,
    COALESCE(observed.observed_petrol_liters, 0)
        AS observed_petrol_liters
FROM dengue_work.dengue_target_plan plan
JOIN activity_context activity
    ON activity.activity_uid = plan.activity_uid
CROSS JOIN cycle
CROSS JOIN active_team_count team_count
JOIN indoor_scope scope
    ON scope.target_org_unit_uid = plan.target_org_unit_uid
LEFT JOIN public.team team
    ON team.uid = scope.team_uid
LEFT JOIN team_identity identity
    ON identity.team_uid = scope.team_uid
LEFT JOIN public.org_unit target
    ON target.uid = plan.target_org_unit_uid
LEFT JOIN public.org_unit local_area
    ON local_area.id = target.parent_id
LEFT JOIN public.org_unit district
    ON district.id = local_area.parent_id
LEFT JOIN public.org_unit governorate
    ON governorate.id = district.parent_id
LEFT JOIN ref_core.platform_org_unit_point point
    ON point.org_unit_uid = plan.target_org_unit_uid
LEFT JOIN observed
    ON observed.target_org_unit_uid = plan.target_org_unit_uid
   AND observed.fogging_cycle = cycle.cycle_number
WHERE plan.planned_houses IS NOT NULL
