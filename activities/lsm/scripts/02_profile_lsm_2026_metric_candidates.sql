-- Read-only metric-candidate evidence for the July 2026 LSM operational
-- analytics work sequence.
--
-- Previous same-project activities are comparison evidence only. Every query
-- carries activity and template-version context so evidence cannot leak into
-- the current July 2026 slice.

\set project_uid 'LHE9ACwYBAH'
\set activity_uid 'GipTtuKF85W'
\set field_template_uid 'Eelt7ZePvz0'
\set supervision_template_uid 'QIMwgBqVsqW'
\set movement_template_uid 'gGyX1CVnOaw'
\set outdoor_template_uid 'Ls9TW9eSlYH'
\set indoor_template_uid 'ONIaOpzoYAe'

\pset null 'NULL'
\pset pager off

BEGIN READ ONLY;

\echo '1) Current and previous comparable activity/template evidence lanes'
SELECT
    activity.uid AS activity_uid,
    activity.code AS activity_code,
    CASE
        WHEN activity.uid = :'activity_uid' THEN 'current_activity'
        ELSE 'historical_evidence_only'
    END AS evidence_lane,
    submission.template_uid,
    template.code AS template_code,
    submission.template_version_no,
    submission.template_version_uid,
    template.version_number AS current_template_version_number,
    template.version_uid AS current_template_version_uid,
    count(*) AS active_submissions,
    min(submission.created_date) AS min_created_date,
    max(submission.created_date) AS max_created_date,
    count(DISTINCT submission.team_uid) AS observed_teams,
    count(DISTINCT submission.assignment_uid) AS observed_assignments,
    count(DISTINCT submission.org_unit_uid) AS observed_targets
FROM public.project project
JOIN public.activity activity
    ON activity.project_id = project.id
JOIN public.data_submission submission
    ON submission.activity_uid = activity.uid
LEFT JOIN public.data_template template
    ON template.uid = submission.template_uid
WHERE project.uid = :'project_uid'
  AND submission.template_uid IN (
      :'field_template_uid',
      :'supervision_template_uid',
      :'movement_template_uid',
      :'outdoor_template_uid',
      :'indoor_template_uid'
  )
  AND NOT COALESCE(submission.deleted, false)
  AND submission.deleted_at IS NULL
GROUP BY
    activity.uid,
    activity.code,
    submission.template_uid,
    template.code,
    submission.template_version_no,
    submission.template_version_uid,
    template.version_number,
    template.version_uid
ORDER BY activity.code, template.code, submission.template_version_no;

\echo '2) Current planned readiness and supervisor reachability'
WITH active_assignment AS (
    SELECT
        assignment.*,
        team.uid AS team_uid,
        team.code AS team_code,
        org_unit.uid AS target_org_unit_uid,
        org_unit.code AS target_org_unit_code,
        org_unit.level AS target_org_unit_level
    FROM public.assignment assignment
    JOIN public.activity activity
        ON activity.id = assignment.activity_id
    JOIN public.team team
        ON team.id = assignment.team_id
    JOIN public.org_unit org_unit
        ON org_unit.id = assignment.org_unit_id
    WHERE activity.uid = :'activity_uid'
      AND NOT COALESCE(assignment.deleted, false)
      AND assignment.deleted_at IS NULL
),
assignment_form AS (
    SELECT
        assignment.*,
        form.template_uid
    FROM active_assignment assignment
    CROSS JOIN LATERAL jsonb_array_elements_text(
        COALESCE(NULLIF(assignment.forms, '')::jsonb, '[]'::jsonb)
    ) AS form(template_uid)
)
SELECT
    form.template_uid,
    template.code AS template_code,
    count(*) AS assignment_form_rows,
    count(DISTINCT form.team_uid) AS planned_teams,
    count(DISTINCT form.target_org_unit_uid) AS planned_targets,
    count(*) FILTER (WHERE form.target_org_unit_level = 2)
        AS governorate_assignment_rows,
    count(*) FILTER (WHERE form.target_org_unit_level = 5)
        AS location_assignment_rows,
    (SELECT count(*)
     FROM public.team_managed_teams relationship
     JOIN public.team manager
         ON manager.id = relationship.team_id
     JOIN public.activity activity
         ON activity.id = manager.activity_id
     WHERE activity.uid = :'activity_uid') AS managed_team_relationships
FROM assignment_form form
LEFT JOIN public.data_template template
    ON template.uid = form.template_uid
WHERE form.template_uid IN (
    :'field_template_uid',
    :'supervision_template_uid',
    :'movement_template_uid',
    :'outdoor_template_uid',
    :'indoor_template_uid'
)
GROUP BY form.template_uid, template.code
ORDER BY template.code;

\echo '3) Work-day observations by activity/template/version (evidence lanes kept separate)'
WITH evidence_submission AS (
    SELECT
        activity.code AS activity_code,
        CASE
            WHEN activity.uid = :'activity_uid' THEN 'current_activity'
            ELSE 'historical_evidence_only'
        END AS evidence_lane,
        submission.*
    FROM public.project project
    JOIN public.activity activity
        ON activity.project_id = project.id
    JOIN public.data_submission submission
        ON submission.activity_uid = activity.uid
    WHERE project.uid = :'project_uid'
      AND submission.template_uid IN (
          :'field_template_uid',
          :'supervision_template_uid',
          :'movement_template_uid'
      )
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
),
root_workday AS (
    SELECT
        submission.uid AS submission_uid,
        max(value.value_ref_uid) FILTER (
            WHERE element.id IS NOT NULL
        ) AS workday_option_uid,
        max(option_value.code) FILTER (
            WHERE element.id IS NOT NULL
        ) AS workday_code,
        max(option_value.name) FILTER (
            WHERE element.id IS NOT NULL
        ) AS workday_name
    FROM evidence_submission submission
    JOIN public.events event
        ON event.submission_uid = submission.uid
       AND event.parent_event_id IS NULL
       AND event.deleted_at IS NULL
    LEFT JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    LEFT JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
       AND element.safe_name = 'workdays'
    LEFT JOIN public.option_value option_value
        ON option_value.uid = value.value_ref_uid
    GROUP BY submission.uid
)
SELECT
    submission.evidence_lane,
    submission.activity_uid,
    submission.activity_code,
    template.code AS template_code,
    submission.template_version_no,
    submission.template_version_uid,
    workday.workday_option_uid,
    workday.workday_code,
    workday.workday_name,
    count(*) AS submissions,
    count(DISTINCT submission.team_uid) AS submitting_teams,
    count(DISTINCT submission.assignment_uid) AS assignments,
    count(DISTINCT submission.org_unit_uid) AS targets,
    min(submission.created_date) AS min_created_date,
    max(submission.created_date) AS max_created_date
FROM evidence_submission submission
LEFT JOIN root_workday workday
    ON workday.submission_uid = submission.uid
LEFT JOIN public.data_template template
    ON template.uid = submission.template_uid
GROUP BY
    submission.evidence_lane,
    submission.activity_uid,
    submission.activity_code,
    template.code,
    submission.template_version_no,
    submission.template_version_uid,
    workday.workday_option_uid,
    workday.workday_code,
    workday.workday_name
ORDER BY
    submission.evidence_lane,
    submission.activity_code,
    template.code,
    workday.workday_code NULLS LAST;

\echo '4) Field-work current and historical metric evidence by work day'
WITH field_submission AS (
    SELECT
        activity.code AS activity_code,
        CASE
            WHEN activity.uid = :'activity_uid' THEN 'current_activity'
            ELSE 'historical_evidence_only'
        END AS evidence_lane,
        submission.*
    FROM public.project project
    JOIN public.activity activity
        ON activity.project_id = project.id
    JOIN public.data_submission submission
        ON submission.activity_uid = activity.uid
    WHERE project.uid = :'project_uid'
      AND submission.template_uid = :'field_template_uid'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
),
active_event AS (
    SELECT event.*
    FROM public.events event
    JOIN field_submission submission
        ON submission.uid = event.submission_uid
    WHERE event.deleted_at IS NULL
),
root_context AS (
    SELECT
        submission.uid AS submission_uid,
        max(option_value.code) FILTER (
            WHERE element.safe_name = 'workdays'
        ) AS workday_code,
        max(value.value_text) FILTER (
            WHERE element.safe_name = 'visitdate'
        ) AS visit_date_text,
        bool_or(value.value_bool) FILTER (
            WHERE element.safe_name = 'presence_of_breeding_sites'
        ) AS presence_of_breeding_sites
    FROM field_submission submission
    JOIN active_event event
        ON event.submission_uid = submission.uid
       AND event.parent_event_id IS NULL
    LEFT JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    LEFT JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
    LEFT JOIN public.option_value option_value
        ON option_value.uid = value.value_ref_uid
    GROUP BY submission.uid
),
detail AS (
    SELECT
        submission.evidence_lane,
        submission.activity_uid,
        submission.activity_code,
        submission.template_version_no,
        submission.template_version_uid,
        submission.uid AS submission_uid,
        submission.team_uid,
        submission.assignment_uid,
        submission.org_unit_uid,
        event.event_id,
        root.workday_code,
        root.visit_date_text,
        root.presence_of_breeding_sites,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'breeding_habitats_count'
        ) AS breeding_habitats_count,
        bool_or(value.value_bool) FILTER (
            WHERE element.safe_name = 'larval_stage_presence'
        ) AS larval_stage_presence,
        bool_or(value.value_bool) FILTER (
            WHERE element.safe_name = 'indoor_lsm_yesno'
        ) AS indoor_lsm,
        bool_or(value.value_bool) FILTER (
            WHERE element.safe_name = 'larval_sample_collected'
        ) AS larval_sample_collected,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'temphos_ml'
        ) AS temphos_ml,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'growth_regulator_grams'
        ) AS growth_regulator_grams,
        max(value.value_json) FILTER (
            WHERE element.safe_name = 'lsm_type'
        ) AS lsm_type_json
    FROM field_submission submission
    JOIN active_event event
        ON event.submission_uid = submission.uid
       AND event.parent_event_id IS NOT NULL
    JOIN root_context root
        ON root.submission_uid = submission.uid
    LEFT JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    LEFT JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
    GROUP BY
        submission.evidence_lane,
        submission.activity_uid,
        submission.activity_code,
        submission.template_version_no,
        submission.template_version_uid,
        submission.uid,
        submission.team_uid,
        submission.assignment_uid,
        submission.org_unit_uid,
        event.event_id,
        root.workday_code,
        root.visit_date_text,
        root.presence_of_breeding_sites
)
SELECT
    evidence_lane,
    activity_uid,
    activity_code,
    template_version_no,
    template_version_uid,
    workday_code,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT org_unit_uid) AS observed_targets,
    count(*) AS breeding_source_detail_events,
    sum(breeding_habitats_count) AS reported_breeding_habitats,
    count(*) FILTER (WHERE larval_stage_presence) AS larval_positive_details,
    count(*) FILTER (WHERE indoor_lsm) AS indoor_details,
    count(*) FILTER (WHERE larval_sample_collected)
        AS sample_collected_details,
    sum(temphos_ml) AS reported_temphos_ml,
    sum(growth_regulator_grams) AS reported_growth_regulator_grams,
    count(*) FILTER (WHERE lsm_type_json IS NOT NULL)
        AS details_with_intervention_values
FROM detail
GROUP BY
    evidence_lane,
    activity_uid,
    activity_code,
    template_version_no,
    template_version_uid,
    workday_code
ORDER BY evidence_lane, activity_code, workday_code NULLS LAST;

\echo '5) Field value coverage by recorded template version'
WITH evidence_submission AS (
    SELECT
        activity.uid AS activity_uid,
        activity.code AS activity_code,
        CASE
            WHEN activity.uid = :'activity_uid' THEN 'current_activity'
            ELSE 'historical_evidence_only'
        END AS evidence_lane,
        submission.uid AS submission_uid,
        submission.template_version_no,
        submission.template_version_uid
    FROM public.project project
    JOIN public.activity activity
        ON activity.project_id = project.id
    JOIN public.data_submission submission
        ON submission.activity_uid = activity.uid
    WHERE project.uid = :'project_uid'
      AND submission.template_uid = :'field_template_uid'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
),
active_value AS (
    SELECT
        submission.activity_uid,
        submission.activity_code,
        submission.evidence_lane,
        submission.submission_uid AS evidence_submission_uid,
        submission.template_version_no,
        submission.template_version_uid,
        value.canonical_element_id,
        value.value_text,
        value.value_number,
        value.value_bool,
        value.value_json
    FROM evidence_submission submission
    JOIN public.events event
        ON event.submission_uid = submission.submission_uid
       AND event.deleted_at IS NULL
    JOIN public.tall_canonical value
        ON value.submission_uid = submission.submission_uid
       AND value.instance_key = event.event_id
)
SELECT
    value.evidence_lane,
    value.activity_uid,
    value.activity_code,
    value.template_version_no,
    value.template_version_uid,
    element.canonical_path,
    element.data_type,
    element.semantic_type,
    count(*) AS value_rows,
    count(DISTINCT value.evidence_submission_uid) AS submissions_with_value,
    count(*) FILTER (WHERE value.value_text IS NOT NULL) AS text_rows,
    count(*) FILTER (WHERE value.value_number IS NOT NULL) AS number_rows,
    count(*) FILTER (WHERE value.value_bool IS NOT NULL) AS boolean_rows,
    count(*) FILTER (WHERE value.value_json IS NOT NULL) AS json_rows,
    count(DISTINCT value.value_text) FILTER (WHERE value.value_text IS NOT NULL)
        AS distinct_text_values,
    min(value.value_number) AS min_number,
    max(value.value_number) AS max_number,
    sum(value.value_number) AS sum_number
FROM active_value value
JOIN public.canonical_element element
    ON element.id = value.canonical_element_id
GROUP BY
    value.evidence_lane,
    value.activity_uid,
    value.activity_code,
    value.template_version_no,
    value.template_version_uid,
    element.canonical_path,
    element.data_type,
    element.semantic_type
ORDER BY
    value.evidence_lane,
    value.activity_code,
    element.canonical_path;

\echo '6) Supervision detail evidence at reported team/work-day grain'
WITH supervision_submission AS (
    SELECT
        activity.code AS activity_code,
        CASE
            WHEN activity.uid = :'activity_uid' THEN 'current_activity'
            ELSE 'historical_evidence_only'
        END AS evidence_lane,
        submission.*
    FROM public.project project
    JOIN public.activity activity
        ON activity.project_id = project.id
    JOIN public.data_submission submission
        ON submission.activity_uid = activity.uid
    WHERE project.uid = :'project_uid'
      AND submission.template_uid = :'supervision_template_uid'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
),
active_event AS (
    SELECT event.*
    FROM public.events event
    JOIN supervision_submission submission
        ON submission.uid = event.submission_uid
    WHERE event.deleted_at IS NULL
),
root_context AS (
    SELECT
        submission.uid AS submission_uid,
        max(option_value.code) FILTER (
            WHERE element.safe_name = 'workdays'
        ) AS workday_code,
        max(value.value_text) FILTER (
            WHERE element.safe_name = 'visitdate'
        ) AS visit_date_text
    FROM supervision_submission submission
    JOIN active_event event
        ON event.submission_uid = submission.uid
       AND event.parent_event_id IS NULL
    LEFT JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    LEFT JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
    LEFT JOIN public.option_value option_value
        ON option_value.uid = value.value_ref_uid
    GROUP BY submission.uid
),
detail AS (
    SELECT
        submission.evidence_lane,
        submission.activity_uid,
        submission.activity_code,
        submission.template_version_no,
        submission.template_version_uid,
        submission.uid AS submission_uid,
        submission.team_uid AS supervisor_team_uid,
        submission.org_unit_uid AS recorded_target_org_unit_uid,
        event.event_id,
        root.workday_code,
        root.visit_date_text,
        max(value.value_ref_uid) FILTER (
            WHERE element.safe_name = 'team'
        ) AS selected_team_uid,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'cumulative_covered_villages'
        ) AS cumulative_covered_villages,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'cumulative_remaining_villages'
        ) AS cumulative_remaining_villages,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'cumulative_performance_ratio'
        ) AS cumulative_performance_ratio,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'temporarily_managed_habitats'
        ) AS temporarily_managed_habitats,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'permanently_managed_habitats'
        ) AS permanently_managed_habitats,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'habitats_requiring_heavy_equipment'
        ) AS habitats_requiring_heavy_equipment,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'initiatively_managed_habitats'
        ) AS initiatively_managed_habitats,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'local_authorities_managed_habitats'
        ) AS local_authorities_managed_habitats,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'total_tires_collected'
        ) AS total_tires_collected,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'community_initiative_teams'
        ) AS community_initiative_teams,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'community_initiative_teams_members'
        ) AS community_initiative_team_members
    FROM supervision_submission submission
    JOIN active_event event
        ON event.submission_uid = submission.uid
       AND event.parent_event_id IS NOT NULL
    JOIN root_context root
        ON root.submission_uid = submission.uid
    LEFT JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    LEFT JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
    GROUP BY
        submission.evidence_lane,
        submission.activity_uid,
        submission.activity_code,
        submission.template_version_no,
        submission.template_version_uid,
        submission.uid,
        submission.team_uid,
        submission.org_unit_uid,
        event.event_id,
        root.workday_code,
        root.visit_date_text
)
SELECT
    detail.*,
    selected_team.code AS selected_team_code,
    selected_team.name AS selected_team_name
FROM detail
LEFT JOIN public.team selected_team
    ON selected_team.uid = detail.selected_team_uid
ORDER BY
    detail.evidence_lane,
    detail.activity_code,
    detail.workday_code NULLS LAST,
    detail.supervisor_team_uid,
    detail.selected_team_uid;

\echo '7) Larvicide journal evidence and candidate equation diagnostics'
WITH movement_submission AS (
    SELECT
        activity.code AS activity_code,
        CASE
            WHEN activity.uid = :'activity_uid' THEN 'current_activity'
            ELSE 'historical_evidence_only'
        END AS evidence_lane,
        submission.*
    FROM public.project project
    JOIN public.activity activity
        ON activity.project_id = project.id
    JOIN public.data_submission submission
        ON submission.activity_uid = activity.uid
    WHERE project.uid = :'project_uid'
      AND submission.template_uid = :'movement_template_uid'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
),
active_event AS (
    SELECT event.*
    FROM public.events event
    JOIN movement_submission submission
        ON submission.uid = event.submission_uid
    WHERE event.deleted_at IS NULL
),
root_context AS (
    SELECT
        submission.uid AS submission_uid,
        max(option_value.code) FILTER (
            WHERE element.safe_name = 'workdays'
        ) AS workday_code
    FROM movement_submission submission
    JOIN active_event event
        ON event.submission_uid = submission.uid
       AND event.parent_event_id IS NULL
    LEFT JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    LEFT JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
    LEFT JOIN public.option_value option_value
        ON option_value.uid = value.value_ref_uid
    GROUP BY submission.uid
),
detail AS (
    SELECT
        submission.evidence_lane,
        submission.activity_uid,
        submission.activity_code,
        submission.template_version_no,
        submission.template_version_uid,
        submission.uid AS submission_uid,
        submission.team_uid AS supervisor_team_uid,
        event.event_id,
        root.workday_code,
        max(value.value_ref_uid) FILTER (
            WHERE element.safe_name = 'team'
        ) AS selected_team_uid,
        max(value.value_ref_uid) FILTER (
            WHERE element.safe_name = 'larvicide'
        ) AS larvicide_option_uid,
        max(value.value_ref_uid) FILTER (
            WHERE element.safe_name = 'larvicide_uom'
        ) AS uom_option_uid,
        max(value.value_ref_uid) FILTER (
            WHERE element.safe_name = 'larvicidemovement'
        ) AS movement_option_uid,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'opening'
        ) AS opening,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'delivered_to_team'
        ) AS delivered_to_team,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'consumed_by_team'
        ) AS consumed_by_team,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'remaiining_with_team'
        ) AS remaining_with_team,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'returned_from_team'
        ) AS returned_from_team,
        max(value.value_number) FILTER (
            WHERE element.safe_name = 'closing'
        ) AS closing
    FROM movement_submission submission
    JOIN active_event event
        ON event.submission_uid = submission.uid
       AND event.parent_event_id IS NOT NULL
    JOIN root_context root
        ON root.submission_uid = submission.uid
    LEFT JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    LEFT JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
    GROUP BY
        submission.evidence_lane,
        submission.activity_uid,
        submission.activity_code,
        submission.template_version_no,
        submission.template_version_uid,
        submission.uid,
        submission.team_uid,
        event.event_id,
        root.workday_code
)
SELECT
    detail.*,
    selected_team.code AS selected_team_code,
    larvicide.code AS larvicide_code,
    larvicide.name AS larvicide_name,
    uom.code AS uom_code,
    uom.name AS uom_name,
    movement.code AS movement_code,
    movement.name AS movement_name,
    closing - (
        COALESCE(opening, 0)
        + COALESCE(delivered_to_team, 0)
        - COALESCE(consumed_by_team, 0)
        - COALESCE(returned_from_team, 0)
    ) AS candidate_closing_flow_delta,
    closing - remaining_with_team AS candidate_closing_remaining_delta
FROM detail
LEFT JOIN public.team selected_team
    ON selected_team.uid = detail.selected_team_uid
LEFT JOIN public.option_value larvicide
    ON larvicide.uid = detail.larvicide_option_uid
LEFT JOIN public.option_value uom
    ON uom.uid = detail.uom_option_uid
LEFT JOIN public.option_value movement
    ON movement.uid = detail.movement_option_uid
ORDER BY
    detail.evidence_lane,
    detail.activity_code,
    detail.workday_code NULLS LAST,
    detail.supervisor_team_uid,
    detail.selected_team_uid,
    larvicide.code,
    uom.code;

\echo '8) Entomology current-activity value coverage by template/repeat family'
WITH active_submission AS (
    SELECT *
    FROM public.data_submission
    WHERE activity_uid = :'activity_uid'
      AND template_uid IN (:'outdoor_template_uid', :'indoor_template_uid')
      AND NOT COALESCE(deleted, false)
      AND deleted_at IS NULL
),
active_value AS (
    SELECT
        submission.template_version_no,
        submission.template_version_uid AS submission_template_version_uid,
        value.*
    FROM active_submission submission
    JOIN public.events event
        ON event.submission_uid = submission.uid
       AND event.deleted_at IS NULL
    JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
)
SELECT
    template.code AS template_code,
    active_value.template_version_no,
    active_value.submission_template_version_uid,
    COALESCE(parent.canonical_path, 'root') AS repeat_family,
    element.canonical_path,
    element.data_type,
    element.semantic_type,
    count(*) AS value_rows,
    count(DISTINCT active_value.submission_uid) AS submissions_with_value,
    count(*) FILTER (WHERE active_value.value_number IS NOT NULL)
        AS numeric_rows,
    count(*) FILTER (WHERE active_value.value_bool IS NOT NULL)
        AS boolean_rows,
    count(*) FILTER (WHERE active_value.value_ref_uid IS NOT NULL)
        AS reference_rows,
    min(active_value.value_number) AS min_number,
    max(active_value.value_number) AS max_number,
    sum(active_value.value_number) AS sum_number
FROM active_value
JOIN public.data_template template
    ON template.uid = active_value.template_uid
JOIN public.canonical_element element
    ON element.id = active_value.canonical_element_id
LEFT JOIN public.canonical_element parent
    ON parent.id = element.parent_repeat_id
   AND parent.id <> element.id
GROUP BY
    template.code,
    active_value.template_version_no,
    active_value.submission_template_version_uid,
    COALESCE(parent.canonical_path, 'root'),
    element.canonical_path,
    element.data_type,
    element.semantic_type
ORDER BY template.code, repeat_family, element.canonical_path;

\echo '9) Selected Team reference reachability evidence'
WITH selected_team_value AS (
    SELECT
        submission.activity_uid,
        submission.template_uid,
        template.code AS template_code,
        submission.uid AS submission_uid,
        submission.team_uid AS submitting_team_uid,
        event.event_id,
        value.value_ref_uid AS selected_team_uid
    FROM public.data_submission submission
    JOIN public.activity activity
        ON activity.uid = submission.activity_uid
    JOIN public.project project
        ON project.id = activity.project_id
    JOIN public.data_template template
        ON template.uid = submission.template_uid
    JOIN public.events event
        ON event.submission_uid = submission.uid
       AND event.deleted_at IS NULL
    JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
       AND element.semantic_type = 'Team'
    WHERE submission.template_uid IN (
        :'supervision_template_uid',
        :'movement_template_uid'
    )
      AND project.uid = :'project_uid'
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
)
SELECT
    selected.activity_uid,
    selected.template_code,
    count(*) AS selected_team_values,
    count(*) FILTER (WHERE selected.selected_team_uid IS NULL)
        AS missing_selected_team_uid,
    count(*) FILTER (WHERE selected_team.uid IS NULL)
        AS unresolved_selected_team_uid,
    count(*) FILTER (WHERE relationship.team_id IS NOT NULL)
        AS currently_managed_selected_team,
    count(*) FILTER (
        WHERE selected.selected_team_uid IS NOT NULL
          AND selected_team.uid IS NOT NULL
          AND relationship.team_id IS NULL
    ) AS selected_team_outside_current_reachability
FROM selected_team_value selected
LEFT JOIN public.team selected_team
    ON selected_team.uid = selected.selected_team_uid
LEFT JOIN public.team manager
    ON manager.uid = selected.submitting_team_uid
LEFT JOIN public.team_managed_teams relationship
    ON relationship.team_id = manager.id
   AND relationship.managed_team_id = selected_team.id
GROUP BY selected.activity_uid, selected.template_code
ORDER BY selected.activity_uid, selected.template_code;

\echo '10) Current-activity Day-1 quality and classification evidence'
WITH active_submission AS (
    SELECT *
    FROM public.data_submission
    WHERE activity_uid = :'activity_uid'
      AND NOT COALESCE(deleted, false)
      AND deleted_at IS NULL
),
root_field AS (
    SELECT
        submission.uid AS submission_uid,
        max(value.value_ref_uid) FILTER (
            WHERE element.safe_name = 'workdays'
        ) AS workday_option_uid,
        max(value.value_text) FILTER (
            WHERE element.safe_name IN ('visitdate', 'executiondate')
        ) AS source_date_text
    FROM active_submission submission
    LEFT JOIN public.events event
        ON event.submission_uid = submission.uid
       AND event.parent_event_id IS NULL
       AND event.deleted_at IS NULL
    LEFT JOIN public.tall_canonical value
        ON value.submission_uid = submission.uid
       AND value.instance_key = event.event_id
    LEFT JOIN public.canonical_element element
        ON element.id = value.canonical_element_id
    GROUP BY submission.uid
)
SELECT
    count(*) AS active_submissions,
    count(*) FILTER (
        WHERE submission.created_date < activity.start_date
    ) AS created_before_activity_start,
    count(*) FILTER (
        WHERE submission.created_date >= activity.start_date
    ) AS created_at_or_after_activity_start,
    count(*) FILTER (
        WHERE submission.template_uid IN (
            :'field_template_uid',
            :'supervision_template_uid',
            :'movement_template_uid'
        )
          AND root.workday_option_uid IS NULL
    ) AS workday_applicable_missing_workday,
    count(*) FILTER (
        WHERE submission.template_uid IN (
            :'field_template_uid',
            :'supervision_template_uid',
            :'outdoor_template_uid',
            :'indoor_template_uid'
        )
          AND root.source_date_text IS NULL
    ) AS source_date_applicable_missing_date,
    count(*) FILTER (
        WHERE submission.template_version_uid IS DISTINCT FROM
              template.version_uid
    ) AS noncurrent_template_version_submissions,
    count(*) FILTER (
        WHERE scope.activity_template_scope_key IS NULL
    ) AS missing_current_template_scope
FROM active_submission submission
JOIN public.activity activity
    ON activity.uid = submission.activity_uid
LEFT JOIN root_field root
    ON root.submission_uid = submission.uid
LEFT JOIN public.data_template template
    ON template.uid = submission.template_uid
LEFT JOIN ref_core.activity_template_scope scope
    ON scope.activity_uid = submission.activity_uid
   AND scope.template_uid = submission.template_uid;

COMMIT;
