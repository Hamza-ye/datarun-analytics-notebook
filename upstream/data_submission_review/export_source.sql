\pset tuples_only on
\pset format unaligned
\pset pager off

-- Generic, read-only source extract for the submission review tool.
--
-- Required psql variable:
--   template_uid
--
-- Optional psql variable:
--   activity_uid (pass an empty string to select all activities)
--
-- This query deliberately reads only source submission/metadata/reference
-- tables. Python expands form_data into source-rooted rows and columns.

WITH
parameter AS (
    SELECT
        :'template_uid'::text AS template_uid,
        :'activity_uid'::text AS activity_uid
),
selected_submission AS (
    SELECT submission.*
    FROM public.data_submission submission
    CROSS JOIN parameter
    WHERE submission.template_uid = parameter.template_uid
      AND (
          parameter.activity_uid = ''
          OR submission.activity_uid = parameter.activity_uid
      )
      AND NOT COALESCE(submission.deleted, false)
      AND submission.deleted_at IS NULL
),
canonical_element_scope AS (
    SELECT element.*
    FROM public.canonical_element element
    CROSS JOIN parameter
    WHERE element.template_uid = parameter.template_uid
),
team_user AS (
    SELECT
        team.uid AS team_uid,
        string_agg(
            DISTINCT app_user.first_name,
            ', ' ORDER BY app_user.first_name
        ) FILTER (
            WHERE app_user.first_name IS NOT NULL
              AND app_user.first_name <> ''
        ) AS user_first_name
    FROM public.team team
    LEFT JOIN junction_relations.junction_team_user occupancy
        ON occupancy.team_id = team.id
    LEFT JOIN public.app_user app_user
        ON app_user.id = occupancy.user_id
    GROUP BY team.uid
),
submission_context AS (
    SELECT
        submission.uid AS submission_uid,
        team.name AS team_name,
        team_user.user_first_name,
        template.name AS template_name,
        template.code AS template_code,
        geography.governorate_name AS org_unit_governorate_name,
        geography.district_name AS org_unit_district_name
    FROM selected_submission submission
    JOIN public.data_template template
        ON template.uid = submission.template_uid
    LEFT JOIN public.team team
        ON team.uid = submission.team_uid
    LEFT JOIN team_user
        ON team_user.team_uid = submission.team_uid
    LEFT JOIN public.org_unit target
        ON target.uid = submission.org_unit_uid
    LEFT JOIN LATERAL (
        SELECT
            max(ancestor.name) FILTER (
                WHERE ancestor.level = 2
            ) AS governorate_name,
            max(ancestor.name) FILTER (
                WHERE ancestor.level = 3
            ) AS district_name
        FROM unnest(
            string_to_array(
                trim(both ',' from target.path),
                ','
            )
        ) AS path_uid(org_unit_uid)
        JOIN public.org_unit ancestor
            ON ancestor.uid = path_uid.org_unit_uid
    ) geography ON true
),
template_record AS (
    SELECT
        0 AS record_order,
        template.uid AS record_key,
        jsonb_build_object(
            'record_type', 'template',
            'uid', template.uid,
            'code', template.code,
            'name', template.name,
            'version_uid', template.version_uid,
            'version_number', template.version_number,
            'activity_uid', parameter.activity_uid,
            'submission_columns', (
                SELECT jsonb_agg(column_name ORDER BY ordinal_position)
                FROM information_schema.columns
                WHERE table_schema = 'public'
                  AND table_name = 'data_submission'
                  AND column_name NOT IN (
                      'form_data',
                      'translations',
                      'properties_map'
                  )
                  AND column_name NOT LIKE '\_airbyte\_%' ESCAPE '\'
            )
        ) AS payload
    FROM public.data_template template
    CROSS JOIN parameter
    WHERE template.uid = parameter.template_uid
),
element_record AS (
    SELECT
        1 AS record_order,
        element.canonical_path AS record_key,
        jsonb_build_object(
            'record_type', 'element',
            'id', element.id,
            'safe_name', element.safe_name,
            'canonical_path', element.canonical_path,
            'json_data_paths', COALESCE(
                NULLIF(element.json_data_paths, '')::jsonb,
                '[]'::jsonb
            ),
            'data_type', element.data_type,
            'semantic_type', element.semantic_type,
            'option_set_id', element.option_set_id,
            'option_set_uid', element.option_set_uid,
            'parent_repeat_id', element.parent_repeat_id
        ) AS payload
    FROM canonical_element_scope element
),
option_record AS (
    SELECT
        2 AS record_order,
        option_value.uid AS record_key,
        jsonb_build_object(
            'record_type', 'option',
            'id', option_value.id,
            'uid', option_value.uid,
            'option_set_id', option_value.option_set_id,
            'code', option_value.code,
            'name', option_value.name,
            'translations', COALESCE(
                NULLIF(option_value.translations, '')::jsonb,
                '[]'::jsonb
            ),
            'sort_order', option_value.sort_order
        ) AS payload
    FROM public.option_value option_value
    WHERE option_value.option_set_id IN (
        SELECT DISTINCT element.option_set_id
        FROM canonical_element_scope element
        WHERE element.option_set_id IS NOT NULL
    )
      AND option_value.deleted_at IS NULL
),
submission_record AS (
    SELECT
        3 AS record_order,
        lpad(COALESCE(submission.serial_number, 0)::text, 20, '0')
            || ':' || submission.uid AS record_key,
        jsonb_build_object(
            'record_type', 'submission',
            'submission',
                to_jsonb(submission)
                - 'translations'
                - 'properties_map'
                - '_airbyte_raw_id'
                - '_airbyte_extracted_at'
                - '_airbyte_generation_id'
                - '_airbyte_meta',
            'normalized', jsonb_build_object(
                'team_name', context.team_name,
                'user_first_name', context.user_first_name,
                'template_name', context.template_name,
                'template_code', context.template_code,
                'org_unit_governorate_name',
                    context.org_unit_governorate_name,
                'org_unit_district_name',
                    context.org_unit_district_name
            )
        ) AS payload
    FROM selected_submission submission
    JOIN submission_context context
        ON context.submission_uid = submission.uid
)
SELECT record.payload::text
FROM (
    SELECT * FROM template_record
    UNION ALL
    SELECT * FROM element_record
    UNION ALL
    SELECT * FROM option_record
    UNION ALL
    SELECT * FROM submission_record
) record
ORDER BY record.record_order, record.record_key;
