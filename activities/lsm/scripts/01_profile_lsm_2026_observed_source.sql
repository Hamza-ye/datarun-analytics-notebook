-- Read-only source and current-version field profile for the July 2026 LSM
-- operational analytics work sequence.
--
-- Current activity/template UIDs and current template-version fields define
-- the live slice. Older versions and previous activities are evidence only.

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

\echo '1) Target identity and source watermarks'
SELECT
    current_database() AS database_name,
    current_user AS database_user,
    current_timestamp AS database_timestamp,
    (SELECT max(_airbyte_extracted_at) FROM public.activity)
        AS activity_sync_watermark,
    (SELECT max(_airbyte_extracted_at) FROM public.assignment)
        AS assignment_sync_watermark,
    (SELECT max(_airbyte_extracted_at) FROM public.data_template)
        AS template_sync_watermark,
    (SELECT max(_airbyte_extracted_at) FROM public.data_submission)
        AS submission_sync_watermark,
    (SELECT max(_airbyte_extracted_at) FROM public.events)
        AS event_sync_watermark,
    (SELECT max(_airbyte_extracted_at) FROM public.tall_canonical)
        AS tall_sync_watermark;

\echo '2) Unique project/activity and current template standing'
WITH configured_template(template_uid, expected_role) AS (
    VALUES
        (:'field_template_uid', 'field_work'),
        (:'supervision_template_uid', 'supervision'),
        (:'movement_template_uid', 'larvicide_movement'),
        (:'outdoor_template_uid', 'outdoor_entomology'),
        (:'indoor_template_uid', 'indoor_entomology')
)
SELECT
    p.uid AS project_uid,
    p.code AS project_code,
    p.name AS project_name,
    p.disabled AS project_disabled,
    a.uid AS activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    a.disabled AS activity_disabled,
    a.start_date,
    a.end_date,
    a.planned_duration_days,
    configured.expected_role,
    dt.uid AS template_uid,
    dt.code AS template_code,
    dt.name AS template_name,
    dt.version_uid AS current_template_version_uid,
    dt.version_number AS current_template_version_number,
    dt.deleted AS template_deleted
FROM public.project p
JOIN public.activity a
    ON a.project_id = p.id
CROSS JOIN configured_template configured
LEFT JOIN public.data_template dt
    ON dt.uid = configured.template_uid
WHERE p.uid = :'project_uid'
  AND a.uid = :'activity_uid'
ORDER BY configured.expected_role;

\echo '3) Accepted activity/template eligibility standing'
SELECT
    activity_uid,
    template_uid,
    template_code,
    template_version_number,
    active_assignment_form_rows,
    active_assignments,
    active_assignment_teams,
    active_assignment_org_units,
    team_add_permission_assignment_rows,
    assignment_eligible_flag,
    assignment_team_add_permission_flag,
    activity_template_scope_status,
    quality_status,
    activity_template_scope_build_timestamp
FROM ref_core.activity_template_scope
WHERE activity_uid = :'activity_uid'
  AND template_uid IN (
      :'field_template_uid',
      :'supervision_template_uid',
      :'movement_template_uid',
      :'outdoor_template_uid',
      :'indoor_template_uid'
  )
ORDER BY template_code;

\echo '4) Current-version field dictionary reconciled to canonical metadata'
WITH configured_template(template_uid) AS (
    VALUES
        (:'field_template_uid'),
        (:'supervision_template_uid'),
        (:'movement_template_uid'),
        (:'outdoor_template_uid'),
        (:'indoor_template_uid')
),
current_version_field AS (
    SELECT
        dt.uid AS template_uid,
        dt.code AS template_code,
        dt.version_uid AS template_version_uid,
        dt.version_number AS template_version_number,
        field.value AS field_json
    FROM configured_template configured
    JOIN public.data_template dt
        ON dt.uid = configured.template_uid
    JOIN public.data_template_version dtv
        ON dtv.uid = dt.version_uid
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(NULLIF(dtv.fields, '')::jsonb, '[]'::jsonb)
    ) AS field(value)
)
SELECT
    current_field.template_code,
    current_field.template_version_number,
    current_field.template_version_uid,
    current_field.field_json ->> 'id' AS version_field_id,
    current_field.field_json ->> 'code' AS version_field_code,
    current_field.field_json ->> 'path' AS version_field_path,
    current_field.field_json ->> 'parent' AS version_field_parent,
    current_field.field_json ->> 'type' AS version_field_type,
    current_field.field_json ->> 'mandatory' AS version_field_mandatory,
    current_field.field_json ->> 'optionSet' AS version_option_set_uid,
    ce.id AS canonical_element_id,
    ce.canonical_path,
    ce.safe_name,
    ce.data_type,
    ce.semantic_type,
    ce.parent_repeat_id,
    ce.option_set_uid AS canonical_option_set_uid,
    ce.display_label,
    CASE
        WHEN ce.id IS NULL THEN 'unresolved_current_version_field'
        WHEN NULLIF(current_field.field_json ->> 'optionSet', '') IS DISTINCT
             FROM ce.option_set_uid
            THEN 'option_set_mismatch'
        ELSE 'matched_current_version_field'
    END AS current_version_match_status
FROM current_version_field current_field
LEFT JOIN public.canonical_element ce
    ON ce.template_uid = current_field.template_uid
   -- Current form codes sometimes use a presentation-only de_ prefix while
   -- canonical safe names intentionally remove it.
   AND lower(ce.safe_name) = regexp_replace(
       lower(current_field.field_json ->> 'code'),
       '^de_',
       ''
   )
ORDER BY
    current_field.template_code,
    current_field.field_json ->> 'path';

\echo '5) Current-version/canonical reconciliation summary'
WITH configured_template(template_uid) AS (
    VALUES
        (:'field_template_uid'),
        (:'supervision_template_uid'),
        (:'movement_template_uid'),
        (:'outdoor_template_uid'),
        (:'indoor_template_uid')
),
current_version_field AS (
    SELECT
        dt.uid AS template_uid,
        dt.code AS template_code,
        field.value AS field_json
    FROM configured_template configured
    JOIN public.data_template dt
        ON dt.uid = configured.template_uid
    JOIN public.data_template_version dtv
        ON dtv.uid = dt.version_uid
    CROSS JOIN LATERAL jsonb_array_elements(
        COALESCE(NULLIF(dtv.fields, '')::jsonb, '[]'::jsonb)
    ) AS field(value)
),
field_match AS (
    SELECT
        current_field.*,
        ce.id AS canonical_element_id,
        ce.option_set_uid AS canonical_option_set_uid
    FROM current_version_field current_field
    LEFT JOIN public.canonical_element ce
        ON ce.template_uid = current_field.template_uid
       AND lower(ce.safe_name) = regexp_replace(
           lower(current_field.field_json ->> 'code'),
           '^de_',
           ''
       )
)
SELECT
    template_code,
    count(*) AS current_version_fields,
    count(canonical_element_id) AS matched_canonical_fields,
    count(*) FILTER (WHERE canonical_element_id IS NULL)
        AS unresolved_current_version_fields,
    count(*) FILTER (
        WHERE canonical_element_id IS NOT NULL
          AND NULLIF(field_json ->> 'optionSet', '') IS DISTINCT FROM
              canonical_option_set_uid
    ) AS option_set_mismatches
FROM field_match
GROUP BY template_code
ORDER BY template_code;

\echo '6) Canonical repeat families and current children'
WITH configured_template(template_uid) AS (
    VALUES
        (:'field_template_uid'),
        (:'supervision_template_uid'),
        (:'movement_template_uid'),
        (:'outdoor_template_uid'),
        (:'indoor_template_uid')
)
SELECT
    dt.code AS template_code,
    repeat_element.id AS repeat_element_id,
    repeat_element.canonical_path AS repeat_canonical_path,
    count(child.id) AS repeat_child_fields,
    string_agg(child.canonical_path, ', ' ORDER BY child.canonical_path)
        AS repeat_child_paths
FROM configured_template configured
JOIN public.data_template dt
    ON dt.uid = configured.template_uid
JOIN public.canonical_element repeat_element
    ON repeat_element.template_uid = dt.uid
   AND repeat_element.semantic_type = 'Repeat'
LEFT JOIN public.canonical_element child
    ON child.parent_repeat_id = repeat_element.id
   AND child.id <> repeat_element.id
GROUP BY
    dt.code,
    repeat_element.id,
    repeat_element.canonical_path
ORDER BY dt.code, repeat_element.canonical_path;

\echo '7) Current option sets and values used by configured fields'
WITH configured_template(template_uid) AS (
    VALUES
        (:'field_template_uid'),
        (:'supervision_template_uid'),
        (:'movement_template_uid'),
        (:'outdoor_template_uid'),
        (:'indoor_template_uid')
),
configured_option_set AS (
    SELECT DISTINCT
        ce.template_uid,
        ce.canonical_path,
        ce.option_set_uid
    FROM configured_template configured
    JOIN public.canonical_element ce
        ON ce.template_uid = configured.template_uid
    WHERE ce.option_set_uid IS NOT NULL
)
SELECT
    dt.code AS template_code,
    configured.canonical_path,
    option_set.uid AS option_set_uid,
    option_set.code AS option_set_code,
    option_set.name AS option_set_name,
    option_value.uid AS option_uid,
    option_value.code AS option_code,
    option_value.name AS option_name,
    option_value.sort_order,
    option_value.deleted_at
FROM configured_option_set configured
JOIN public.data_template dt
    ON dt.uid = configured.template_uid
LEFT JOIN public.option_set option_set
    ON option_set.uid = configured.option_set_uid
LEFT JOIN public.option_value option_value
    ON option_value.option_set_id = option_set.id
ORDER BY
    dt.code,
    configured.canonical_path,
    option_value.sort_order,
    option_value.code;

\echo '8) Current activity active submission and version standing'
SELECT
    ds.template_uid,
    dt.code AS template_code,
    ds.template_version_uid,
    ds.template_version_no,
    count(*) AS active_submissions,
    min(ds.created_date) AS min_created_date,
    max(ds.created_date) AS max_created_date,
    min(ds.last_modified_date) AS min_last_modified_date,
    max(ds.last_modified_date) AS max_last_modified_date,
    count(DISTINCT ds.team_uid) AS observed_teams,
    count(DISTINCT ds.assignment_uid) AS observed_assignments,
    count(DISTINCT ds.org_unit_uid) AS observed_org_units,
    count(*) FILTER (WHERE ds.status IS NULL) AS null_status_rows,
    array_agg(DISTINCT ds.status ORDER BY ds.status) AS statuses
FROM public.data_submission ds
LEFT JOIN public.data_template dt
    ON dt.uid = ds.template_uid
WHERE ds.activity_uid = :'activity_uid'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL
GROUP BY
    ds.template_uid,
    dt.code,
    ds.template_version_uid,
    ds.template_version_no
ORDER BY dt.code, ds.template_version_no;

\echo '9) Current activity canonical projection integrity'
WITH active_submission AS (
    SELECT *
    FROM public.data_submission
    WHERE activity_uid = :'activity_uid'
      AND NOT COALESCE(deleted, false)
      AND deleted_at IS NULL
),
active_event AS (
    SELECT event.*
    FROM public.events event
    JOIN active_submission submission
        ON submission.uid = event.submission_uid
    WHERE event.deleted_at IS NULL
),
active_value AS (
    SELECT value.*
    FROM public.tall_canonical value
    JOIN active_submission submission
        ON submission.uid = value.submission_uid
    JOIN active_event event
        ON event.event_id = value.instance_key
       AND event.submission_uid = value.submission_uid
),
duplicate_value_key AS (
    SELECT
        submission_uid,
        canonical_element_id,
        instance_key,
        count(*) AS row_count
    FROM active_value
    GROUP BY submission_uid, canonical_element_id, instance_key
    HAVING count(*) > 1
)
SELECT
    (SELECT count(*) FROM active_submission) AS active_submissions,
    (SELECT count(*) FROM active_event) AS active_events,
    (SELECT count(*) FROM active_event WHERE parent_event_id IS NULL)
        AS active_root_events,
    (SELECT count(*) FROM active_event WHERE parent_event_id IS NOT NULL)
        AS active_detail_events,
    (SELECT count(*) FROM active_value) AS active_tall_values,
    (SELECT count(DISTINCT instance_key) FROM active_value)
        AS active_tall_instances,
    (SELECT count(*) FROM active_event event
     WHERE NOT EXISTS (
         SELECT 1
         FROM active_value value
         WHERE value.instance_key = event.event_id
           AND value.submission_uid = event.submission_uid
     )) AS events_without_values,
    (SELECT count(*) FROM duplicate_value_key) AS duplicate_value_keys;

\echo '10) Current activity value coverage by canonical field and version'
WITH active_value AS (
    SELECT
        ds.template_version_no,
        ds.template_version_uid AS submission_template_version_uid,
        tc.*
    FROM public.data_submission ds
    JOIN public.events event
        ON event.submission_uid = ds.uid
       AND event.deleted_at IS NULL
    JOIN public.tall_canonical tc
        ON tc.submission_uid = ds.uid
       AND tc.instance_key = event.event_id
    WHERE ds.activity_uid = :'activity_uid'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
)
SELECT
    dt.code AS template_code,
    active_value.template_version_no,
    active_value.submission_template_version_uid,
    ce.id AS canonical_element_id,
    ce.canonical_path,
    ce.data_type,
    ce.semantic_type,
    count(*) AS value_rows,
    count(*) FILTER (WHERE active_value.value_text IS NOT NULL)
        AS text_value_rows,
    count(*) FILTER (WHERE active_value.value_number IS NOT NULL)
        AS number_value_rows,
    count(*) FILTER (WHERE active_value.value_bool IS NOT NULL)
        AS boolean_value_rows,
    count(*) FILTER (WHERE active_value.value_json IS NOT NULL)
        AS json_value_rows,
    count(*) FILTER (WHERE active_value.value_ref_uid IS NOT NULL)
        AS reference_value_rows,
    count(DISTINCT active_value.value_ref_uid)
        FILTER (WHERE active_value.value_ref_uid IS NOT NULL)
        AS distinct_reference_values,
    min(active_value.value_number) AS min_number,
    max(active_value.value_number) AS max_number
FROM active_value
JOIN public.canonical_element ce
    ON ce.id = active_value.canonical_element_id
JOIN public.data_template dt
    ON dt.uid = active_value.template_uid
GROUP BY
    dt.code,
    active_value.template_version_no,
    active_value.submission_template_version_uid,
    ce.id,
    ce.canonical_path,
    ce.data_type,
    ce.semantic_type
ORDER BY dt.code, active_value.template_version_no, ce.canonical_path;

\echo '11) Production/training cutover evidence from source timestamps'
SELECT
    a.start_date AS configured_activity_start,
    count(*) AS active_submissions,
    count(*) FILTER (WHERE ds.created_date < a.start_date)
        AS created_before_configured_start,
    count(*) FILTER (WHERE ds.created_date >= a.start_date)
        AS created_at_or_after_configured_start,
    count(*) FILTER (WHERE ds.last_modified_date >= a.start_date)
        AS modified_at_or_after_configured_start,
    min(ds.created_date) AS min_created_date,
    max(ds.created_date) AS max_created_date,
    min(ds.last_modified_date) AS min_last_modified_date,
    max(ds.last_modified_date) AS max_last_modified_date
FROM public.activity a
JOIN public.data_submission ds
    ON ds.activity_uid = a.uid
WHERE a.uid = :'activity_uid'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL
GROUP BY a.start_date;

\echo '12) Recorded current-activity context against current assignments'
SELECT
    count(*) AS active_submissions,
    count(*) FILTER (WHERE assignment.uid IS NULL)
        AS recorded_assignment_missing,
    count(*) FILTER (
        WHERE assignment.uid IS NOT NULL
          AND (COALESCE(assignment.deleted, false)
               OR assignment.deleted_at IS NOT NULL)
    ) AS recorded_assignment_now_deleted,
    count(*) FILTER (
        WHERE assignment.uid IS NOT NULL
          AND team.uid IS DISTINCT FROM ds.team_uid
    ) AS recorded_team_differs_from_current_assignment,
    count(*) FILTER (
        WHERE assignment.uid IS NOT NULL
          AND org_unit.uid IS DISTINCT FROM ds.org_unit_uid
    ) AS recorded_target_differs_from_current_assignment
FROM public.data_submission ds
LEFT JOIN public.assignment assignment
    ON assignment.uid = ds.assignment_uid
LEFT JOIN public.team team
    ON team.id = assignment.team_id
LEFT JOIN public.org_unit org_unit
    ON org_unit.id = assignment.org_unit_id
WHERE ds.activity_uid = :'activity_uid'
  AND NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL;

\echo '13) Previous same-project activities using configured templates (evidence only)'
SELECT
    activity.uid AS evidence_activity_uid,
    activity.code AS evidence_activity_code,
    activity.name AS evidence_activity_name,
    activity.disabled AS evidence_activity_disabled,
    activity.start_date,
    activity.end_date,
    submission.template_uid,
    template.code AS template_code,
    submission.template_version_no,
    submission.template_version_uid,
    count(*) AS active_submissions,
    min(submission.created_date) AS min_created_date,
    max(submission.created_date) AS max_created_date
FROM public.project project
JOIN public.activity activity
    ON activity.project_id = project.id
JOIN public.data_submission submission
    ON submission.activity_uid = activity.uid
LEFT JOIN public.data_template template
    ON template.uid = submission.template_uid
WHERE project.uid = :'project_uid'
  AND activity.uid <> :'activity_uid'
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
    activity.name,
    activity.disabled,
    activity.start_date,
    activity.end_date,
    submission.template_uid,
    template.code,
    submission.template_version_no,
    submission.template_version_uid
ORDER BY activity.code, template.code, submission.template_version_no;

COMMIT;
