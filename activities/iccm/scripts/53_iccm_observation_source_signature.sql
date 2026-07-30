-- Return one private control signature for ICCM observation-source advance.
--
-- Airbyte extraction metadata and this signature are refresh-controller inputs
-- only. They are not exposed as operational time, dashboard freshness,
-- ordering, or metric tie-breakers.

\set ON_ERROR_STOP on
\pset format unaligned
\pset tuples_only on
\pset fieldsep '|'

SET statement_timeout = '30s';

WITH template_scope AS (
    SELECT *
    FROM (
        VALUES
            (
                'ukOZze4TzAU'::text,
                'RQlMiMcukid'::text,
                'chv_direct_work'::text,
                'awareness'::text
            ),
            (
                'ukOZze4TzAU'::text,
                'KcsA3KETRbY'::text,
                'chv_direct_work'::text,
                'case_register'::text
            ),
            (
                'ukOZze4TzAU'::text,
                'zglED4TsbTh'::text,
                'chv_direct_work'::text,
                'stock_consumption'::text
            ),
            (
                'XOfojOXGhhn'::text,
                'uTociSCWOiK'::text,
                'tfc_monthly_support'::text,
                'tfc_monthly_report'::text
            )
    ) AS v(activity_uid, template_uid, observed_lane, work_type)
),
relevant_submission AS MATERIALIZED (
    SELECT
        scope.observed_lane,
        scope.work_type,
        submission.uid AS submission_uid,
        submission.activity_uid,
        submission.template_uid,
        submission.deleted,
        submission.deleted_at,
        submission.last_modified_date,
        submission._airbyte_extracted_at,
        submission._airbyte_generation_id
    FROM template_scope scope
    JOIN public.data_submission submission
        ON submission.activity_uid = scope.activity_uid
       AND submission.template_uid = scope.template_uid
),
source_layer_state AS (
    SELECT
        'submission'::text AS source_layer,
        count(*) AS row_count,
        count(*) FILTER (
            WHERE COALESCE(submission.deleted, false)
               OR submission.deleted_at IS NOT NULL
        ) AS inactive_row_count,
        max(submission._airbyte_extracted_at) AS latest_extracted_at,
        max(submission._airbyte_generation_id) AS latest_generation_id,
        max(submission.last_modified_date) AS latest_source_change_at,
        NULL::text AS scoped_detail_signature
    FROM relevant_submission submission

    UNION ALL
    SELECT
        'event',
        count(*),
        count(*) FILTER (WHERE event.deleted_at IS NOT NULL),
        max(event._airbyte_extracted_at),
        max(event._airbyte_generation_id),
        max(event.updated_at),
        NULL::text
    FROM public.events event
    JOIN relevant_submission submission
        ON submission.submission_uid = event.submission_uid
       AND submission.activity_uid = event.activity_uid
       AND submission.template_uid = event.template_uid

    UNION ALL
    SELECT
        'tall_canonical',
        count(*),
        0::bigint,
        max(value._airbyte_extracted_at),
        max(value._airbyte_generation_id),
        max(value.updated_at),
        NULL::text
    FROM public.tall_canonical value
    JOIN relevant_submission submission
        ON submission.submission_uid = value.submission_uid
       AND submission.activity_uid = value.activity_uid
       AND submission.template_uid = value.template_uid
),
iccm_chv_team AS (
    SELECT DISTINCT chv_team_uid
    FROM iccm_work.iccm_chv_scope_input
    WHERE chv_team_uid IS NOT NULL

    UNION

    SELECT DISTINCT chv_team_uid
    FROM iccm_work.iccm_tfc_chv_authority_input
    WHERE chv_team_uid IS NOT NULL
),
iccm_app_user AS (
    SELECT DISTINCT
        team_user.user_id
    FROM iccm_chv_team iccm_team
    JOIN public.team team
        ON team.uid = iccm_team.chv_team_uid
    JOIN junction_relations.junction_team_user team_user
        ON team_user.team_id = team.id
    WHERE team_user.user_id IS NOT NULL
),
app_activity_state AS (
    SELECT
        'user_last_seen'::text AS source_layer,
        count(DISTINCT app_user.user_id) AS row_count,
        count(DISTINCT app_user.user_id) FILTER (
            WHERE user_seen.user_id IS NULL
        ) AS inactive_row_count,
        NULL::timestamp with time zone AS latest_extracted_at,
        NULL::bigint AS latest_generation_id,
        max(user_seen.last_seen) AS latest_source_change_at,
        md5(
            COALESCE(
                string_agg(
                    concat_ws(
                        ':',
                        app_user.user_id::text,
                        COALESCE(
                            extract(epoch FROM user_seen.last_seen)::text,
                            'never_seen'
                        )
                    ),
                    '|' ORDER BY app_user.user_id
                ),
                'no_iccm_app_users'
            )
        ) AS scoped_detail_signature
    FROM iccm_app_user app_user
    LEFT JOIN public.user_last_seen user_seen
        ON user_seen.user_id = app_user.user_id
),
layer_state AS (
    SELECT * FROM source_layer_state
    UNION ALL
    SELECT * FROM app_activity_state
),
combined_state AS (
    SELECT
        md5(
            string_agg(
                concat_ws(
                    ':',
                    source_layer,
                    row_count,
                    inactive_row_count,
                    COALESCE(
                        extract(epoch FROM latest_extracted_at)::text,
                        'missing'
                    ),
                    COALESCE(latest_generation_id::text, 'missing'),
                    COALESCE(
                        extract(epoch FROM latest_source_change_at)::text,
                        'missing'
                    ),
                    COALESCE(scoped_detail_signature, 'missing')
                ),
                '|' ORDER BY source_layer
            )
        ) AS source_signature,
        max(latest_extracted_at) AS latest_extracted_at
    FROM layer_state
)
SELECT
    source_signature,
    COALESCE(
        extract(epoch FROM latest_extracted_at)::bigint::text,
        ''
    ) AS latest_extracted_epoch
FROM combined_state;

RESET statement_timeout;
