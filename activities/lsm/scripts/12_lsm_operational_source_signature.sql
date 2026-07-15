-- Return one private control signature for canonical LSM source advancement.
--
-- Airbyte extraction metadata is used only to avoid redundant refresh work
-- and to wait briefly for a changing sync to settle. It is not exposed as
-- operational time, dashboard freshness, ordering, or a metric tie-breaker.

\set ON_ERROR_STOP on
\pset format unaligned
\pset tuples_only on
\pset fieldsep '|'

SET statement_timeout = '30s';

WITH relevant_submission AS MATERIALIZED (
    SELECT
        submission.uid AS submission_uid,
        submission.deleted,
        submission.deleted_at,
        submission.last_modified_date,
        submission._airbyte_extracted_at,
        submission._airbyte_generation_id
    FROM public.data_submission submission
    WHERE submission.activity_uid = 'GipTtuKF85W'
      AND submission.template_uid IN (
          'Eelt7ZePvz0',
          'QIMwgBqVsqW',
          'gGyX1CVnOaw',
          'Ls9TW9eSlYH',
          'ONIaOpzoYAe'
      )
),
layer_state AS (
    SELECT
        'submission'::text AS source_layer,
        count(*) AS row_count,
        count(*) FILTER (
            WHERE COALESCE(submission.deleted, false)
               OR submission.deleted_at IS NOT NULL
        ) AS deleted_row_count,
        max(submission._airbyte_extracted_at) AS latest_extracted_at,
        max(submission._airbyte_generation_id) AS latest_generation_id,
        max(submission.last_modified_date) AS latest_source_change_at
    FROM relevant_submission submission

    UNION ALL
    SELECT
        'event',
        count(*),
        count(*) FILTER (WHERE event.deleted_at IS NOT NULL),
        max(event._airbyte_extracted_at),
        max(event._airbyte_generation_id),
        max(event.updated_at)
    FROM public.events event
    JOIN relevant_submission submission
        ON submission.submission_uid = event.submission_uid

    UNION ALL
    SELECT
        'tall_canonical',
        count(*),
        0::bigint,
        max(value._airbyte_extracted_at),
        max(value._airbyte_generation_id),
        max(value.updated_at)
    FROM public.tall_canonical value
    JOIN relevant_submission submission
        ON submission.submission_uid = value.submission_uid
),
combined_state AS (
    SELECT
        md5(string_agg(
            concat_ws(
                ':',
                source_layer,
                row_count,
                deleted_row_count,
                COALESCE(
                    extract(epoch FROM latest_extracted_at)::text,
                    'missing'
                ),
                COALESCE(latest_generation_id::text, 'missing'),
                COALESCE(
                    extract(epoch FROM latest_source_change_at)::text,
                    'missing'
                )
            ),
            '|' ORDER BY source_layer
        )) AS source_signature,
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
