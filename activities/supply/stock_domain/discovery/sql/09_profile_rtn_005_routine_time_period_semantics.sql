-- RTN-005 read-only assessment of routine business-period, recorded movement
-- date, platform timestamps, reporting latency, calendar state, materialization
-- freshness, and historical as-of capability.
--
-- PostgreSQL does not permit temporary CTAS in a READ ONLY transaction. This
-- profile uses only pg_temp tables declared ON COMMIT DROP, ends with ROLLBACK,
-- and changes no persistent object.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN;

\echo 'RTN005-01 operational platform time range and materialization times'
SELECT
    date '2026-07-13' AS assessment_date,
    current_setting('TimeZone') AS database_session_timezone,
    current_timestamp AS database_now,
    current_date AS database_date,
    max(ds.created_date) FILTER (
        WHERE ds.template_uid = 'z0xxGWenaov'
    ) AS latest_receipt_platform_created_at,
    max(ds.created_date) FILTER (
        WHERE ds.template_uid = 'eKCIxhng48k'
    ) AS latest_stocktake_platform_created_at,
    max(ds.last_modified_date) FILTER (
        WHERE ds.template_uid = 'z0xxGWenaov'
    ) AS latest_receipt_platform_modified_at,
    max(ds.last_modified_date) FILTER (
        WHERE ds.template_uid = 'eKCIxhng48k'
    ) AS latest_stocktake_platform_modified_at,
    (
        SELECT max(snapshot_selection_build_timestamp)
        FROM supply_work.supply_routine_stocktake_snapshot_selection
    ) AS snapshot_selection_built_at,
    (
        SELECT max(inventory_movement_handoff_build_timestamp)
        FROM supply_work.supply_routine_inventory_movement_handoff
    ) AS movement_handoff_built_at,
    (
        SELECT max(inventory_period_inference_build_timestamp)
        FROM supply_work.supply_routine_inventory_period_inference
    ) AS period_inference_built_at
FROM public.data_submission ds
WHERE (ds.activity_uid, ds.template_uid) IN (
    ('OKP7MWeEEZe', 'z0xxGWenaov'),
    ('c1bnCUk9Ywi', 'eKCIxhng48k')
);

\echo 'RTN005-02 versioned form date and stocktake balance metadata'
WITH version_field AS (
    SELECT
        dtv.template_uid,
        dt.code AS template_code,
        dtv.version_number,
        field.value ->> 'code' AS field_code,
        field.value ->> 'type' AS field_type,
        field.value -> 'label' ->> 'ar' AS arabic_label,
        field.value -> 'label' ->> 'en' AS english_label,
        field.value -> 'properties' ->> 'appearance' AS appearance,
        field.value ->> 'mandatory' AS mandatory
    FROM public.data_template_version dtv
    JOIN public.data_template dt ON dt.uid = dtv.template_uid
    CROSS JOIN LATERAL jsonb_array_elements(dtv.fields::jsonb) AS field(value)
    WHERE dtv.template_uid IN ('z0xxGWenaov', 'eKCIxhng48k')
      AND field.value ->> 'code' IN ('DateOnly', 'wh_quantity')
)
SELECT *
FROM version_field
ORDER BY template_code, version_number, field_code;

\echo 'RTN005-03 timestamp storage types and database session timezone'
SELECT
    c.table_name,
    c.column_name,
    c.data_type,
    current_setting('TimeZone') AS database_session_timezone
FROM information_schema.columns c
WHERE c.table_schema = 'public'
  AND (
      (
          c.table_name = 'data_submission'
          AND c.column_name IN (
              'created_date',
              'last_modified_date',
              'start_entry_time',
              'finished_entry_time',
              'deleted_at'
          )
      )
      OR (
          c.table_name = 'events'
          AND c.column_name IN (
              'created_at',
              'updated_at',
              'start_time',
              'submission_creation_time',
              'deleted_at'
          )
      )
  )
ORDER BY c.table_name, c.ordinal_position;

CREATE TEMP TABLE rtn005_submission ON COMMIT DROP AS
WITH current_submission AS (
    -- RTN-004 proved one physical row per submission UID in this assessment
    -- snapshot.
    -- Do not use Airbyte-added extraction columns as domain chronology.
    SELECT ds.*
    FROM public.data_submission ds
    WHERE (ds.activity_uid, ds.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
), date_value AS (
    SELECT
        tc.submission_uid,
        max(
            CASE
                WHEN left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
                    THEN left(tc.value_text, 10)::date
            END
        ) AS business_date
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
       AND ce.safe_name = 'dateonly'
    WHERE (tc.activity_uid, tc.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
    GROUP BY tc.submission_uid
), root_event AS (
    SELECT
        e.submission_uid,
        count(*) FILTER (WHERE e.deleted_at IS NULL) AS active_root_events,
        min(e.created_at) FILTER (WHERE e.deleted_at IS NULL)
            AS root_event_created_at,
        max(e.updated_at) FILTER (WHERE e.deleted_at IS NULL)
            AS root_event_updated_at,
        min(e.start_time) FILTER (WHERE e.deleted_at IS NULL)
            AS root_event_start_time,
        min(e.submission_creation_time) FILTER (WHERE e.deleted_at IS NULL)
            AS root_submission_creation_time
    FROM public.events e
    WHERE (e.activity_uid, e.template_uid) IN (
        ('OKP7MWeEEZe', 'z0xxGWenaov'),
        ('c1bnCUk9Ywi', 'eKCIxhng48k')
    )
      AND e.parent_event_id IS NULL
    GROUP BY e.submission_uid
)
SELECT
    CASE ds.template_uid
        WHEN 'z0xxGWenaov' THEN 'receipt'
        WHEN 'eKCIxhng48k' THEN 'stocktake'
    END AS routine_role,
    ds.activity_uid,
    ds.template_uid,
    ds.template_version_no,
    ds.template_version_uid,
    ds.uid AS submission_uid,
    ds.assignment_uid,
    ds.team_uid,
    ds.org_unit_uid,
    ds.created_by,
    ds.last_modified_by,
    ds.status AS submission_status,
    COALESCE(ds.deleted, false) AS deleted_flag,
    ds.deleted_at,
    ds.created_date,
    ds.start_entry_time,
    ds.finished_entry_time,
    ds.last_modified_date,
    ds.submission_version,
    dv.business_date,
    date_trunc('month', dv.business_date)::date AS business_month,
    (date_trunc('month', dv.business_date) + interval '1 month')::timestamp
        AS business_period_end_exclusive,
    re.active_root_events,
    re.root_event_created_at,
    re.root_event_updated_at,
    re.root_event_start_time,
    re.root_submission_creation_time
FROM current_submission ds
LEFT JOIN date_value dv ON dv.submission_uid = ds.uid
LEFT JOIN root_event re ON re.submission_uid = ds.uid;

CREATE TEMP TABLE rtn005_stocktake_product_candidate ON COMMIT DROP AS
WITH category_value AS (
    SELECT
        s.submission_uid,
        COALESCE(ov.code, tc.value_text, tc.value_ref_uid) AS source_category,
        s.business_month,
        s.created_date,
        s.last_modified_date,
        s.template_version_no,
        COALESCE(tl.target_entity_code, tl.target_org_unit_code, s.org_unit_uid)
            AS holder_key
    FROM rtn005_submission s
    JOIN public.events e
        ON e.submission_uid = s.submission_uid
       AND e.activity_uid = s.activity_uid
       AND e.template_uid = s.template_uid
       AND e.parent_event_id IS NOT NULL
       AND e.deleted_at IS NULL
    JOIN public.tall_canonical tc
        ON tc.submission_uid = s.submission_uid
       AND tc.activity_uid = s.activity_uid
       AND tc.template_uid = s.template_uid
       AND tc.instance_key = e.event_id
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
       AND ce.safe_name = 'wh_category_hf'
    LEFT JOIN public.option_value ov
        ON tc.value_ref_type = 'Option'
       AND ov.uid = tc.value_ref_uid
    LEFT JOIN ref_core.target_list tl
        ON tl.source_authority_key = 'supply_hf_stocktake_reporting_scope'
       AND tl.assignment_uid = s.assignment_uid
    WHERE s.routine_role = 'stocktake'
      AND NOT s.deleted_flag
      AND s.deleted_at IS NULL
), distinct_candidate AS (
    SELECT DISTINCT
        c.holder_key,
        b.product_key,
        c.business_month,
        c.submission_uid,
        c.created_date,
        c.last_modified_date,
        c.template_version_no
    FROM category_value c
    JOIN supply_work.supply_product_unit_bridge b
        ON b.source_system = 'datarun_public'
       AND b.source_category_value = c.source_category
       AND b.source_quantity_context = 'stocktake_balance'
    WHERE c.holder_key IS NOT NULL
      AND c.business_month IS NOT NULL
), ranked AS (
    SELECT
        d.*,
        count(*) OVER (
            PARTITION BY d.holder_key, d.product_key, d.business_month
        ) AS candidate_submission_count,
        row_number() OVER (
            PARTITION BY d.holder_key, d.product_key, d.business_month
            ORDER BY d.created_date DESC, d.submission_uid DESC
        ) AS provisional_created_rank
    FROM distinct_candidate d
)
SELECT *
FROM ranked;

\echo 'RTN005-04 server submission time completeness and transformed-event contrast'
SELECT
    routine_role,
    count(*) AS submissions,
    count(*) FILTER (WHERE deleted_flag OR deleted_at IS NOT NULL)
        AS deleted_submissions,
    count(*) FILTER (WHERE business_date IS NULL) AS missing_business_date,
    count(*) FILTER (WHERE created_date IS NULL) AS missing_created_date,
    count(*) FILTER (WHERE last_modified_date IS NULL)
        AS missing_last_modified_date,
    count(*) FILTER (WHERE start_entry_time IS NULL)
        AS missing_start_entry_time,
    count(*) FILTER (WHERE finished_entry_time IS NULL)
        AS missing_finished_entry_time,
    count(*) FILTER (WHERE root_event_created_at IS NULL)
        AS missing_root_event_created_at,
    count(*) FILTER (WHERE last_modified_date < created_date)
        AS modified_before_created,
    count(*) FILTER (WHERE finished_entry_time < start_entry_time)
        AS finished_before_started,
    count(*) FILTER (WHERE created_date < finished_entry_time)
        AS submission_created_before_entry_finished,
    count(*) FILTER (WHERE root_event_created_at < start_entry_time)
        AS root_created_before_entry_started,
    count(*) FILTER (WHERE root_event_created_at > last_modified_date)
        AS root_created_after_submission_modified,
    min(created_date) AS first_submission_created_at,
    max(created_date) AS last_submission_created_at,
    max(last_modified_date) AS latest_platform_modified_at
FROM rtn005_submission
GROUP BY routine_role
ORDER BY routine_role;

\echo 'RTN005-05 stocktake submission timing relative to selected period end'
SELECT
    CASE
        WHEN business_month IS NULL OR created_date IS NULL
            THEN 'missing_period_or_created_time'
        WHEN created_date < business_month::timestamp
            THEN 'submitted_before_selected_month'
        WHEN created_date::date < (business_period_end_exclusive::date - 1)
            THEN 'submitted_during_month_before_final_day'
        WHEN created_date < business_period_end_exclusive
            THEN 'submitted_on_final_calendar_day'
        WHEN created_date < business_period_end_exclusive + interval '8 days'
            THEN 'submitted_0_to_7_days_after_period_end'
        WHEN created_date < business_period_end_exclusive + interval '31 days'
            THEN 'submitted_8_to_30_days_after_period_end'
        WHEN created_date < business_period_end_exclusive + interval '61 days'
            THEN 'submitted_31_to_60_days_after_period_end'
        WHEN created_date < business_period_end_exclusive + interval '91 days'
            THEN 'submitted_61_to_90_days_after_period_end'
        ELSE 'submitted_over_90_days_after_period_end'
    END AS period_submission_timing,
    count(*) AS submissions,
    count(DISTINCT submission_uid) AS distinct_submission_uids,
    min(created_date - business_period_end_exclusive)
        AS min_created_relative_to_period_end,
    max(created_date - business_period_end_exclusive)
        AS max_created_relative_to_period_end
FROM rtn005_submission
WHERE routine_role = 'stocktake'
  AND NOT deleted_flag
  AND deleted_at IS NULL
GROUP BY
    CASE
        WHEN business_month IS NULL OR created_date IS NULL
            THEN 'missing_period_or_created_time'
        WHEN created_date < business_month::timestamp
            THEN 'submitted_before_selected_month'
        WHEN created_date::date < (business_period_end_exclusive::date - 1)
            THEN 'submitted_during_month_before_final_day'
        WHEN created_date < business_period_end_exclusive
            THEN 'submitted_on_final_calendar_day'
        WHEN created_date < business_period_end_exclusive + interval '8 days'
            THEN 'submitted_0_to_7_days_after_period_end'
        WHEN created_date < business_period_end_exclusive + interval '31 days'
            THEN 'submitted_8_to_30_days_after_period_end'
        WHEN created_date < business_period_end_exclusive + interval '61 days'
            THEN 'submitted_31_to_60_days_after_period_end'
        WHEN created_date < business_period_end_exclusive + interval '91 days'
            THEN 'submitted_61_to_90_days_after_period_end'
        ELSE 'submitted_over_90_days_after_period_end'
    END
ORDER BY min(created_date - business_period_end_exclusive);

\echo 'RTN005-06 provisional latest-created group timing impact'
SELECT
    CASE
        WHEN business_month IS NULL OR created_date IS NULL
            THEN 'missing_period_or_created_time'
        WHEN created_date < business_month::timestamp
            THEN 'submitted_before_selected_month'
        WHEN created_date::date < ((business_month + interval '1 month')::date - 1)
            THEN 'submitted_during_month_before_final_day'
        WHEN created_date < business_month + interval '1 month'
            THEN 'submitted_on_final_calendar_day'
        WHEN created_date < business_month + interval '1 month 8 days'
            THEN 'submitted_0_to_7_days_after_period_end'
        WHEN created_date < business_month + interval '2 months 1 day'
            THEN 'submitted_8_to_30_days_after_period_end'
        WHEN created_date < business_month + interval '3 months 1 day'
            THEN 'submitted_31_to_60_days_after_period_end'
        WHEN created_date < business_month + interval '4 months 1 day'
            THEN 'submitted_61_to_90_days_after_period_end'
        ELSE 'submitted_over_90_days_after_period_end'
    END AS period_submission_timing,
    count(*) AS hf_product_month_groups,
    count(*) FILTER (WHERE candidate_submission_count > 1)
        AS competing_candidate_groups,
    count(DISTINCT holder_key) AS holders,
    count(DISTINCT product_key) AS products
FROM rtn005_stocktake_product_candidate
WHERE provisional_created_rank = 1
GROUP BY
    CASE
        WHEN business_month IS NULL OR created_date IS NULL
            THEN 'missing_period_or_created_time'
        WHEN created_date < business_month::timestamp
            THEN 'submitted_before_selected_month'
        WHEN created_date::date < ((business_month + interval '1 month')::date - 1)
            THEN 'submitted_during_month_before_final_day'
        WHEN created_date < business_month + interval '1 month'
            THEN 'submitted_on_final_calendar_day'
        WHEN created_date < business_month + interval '1 month 8 days'
            THEN 'submitted_0_to_7_days_after_period_end'
        WHEN created_date < business_month + interval '2 months 1 day'
            THEN 'submitted_8_to_30_days_after_period_end'
        WHEN created_date < business_month + interval '3 months 1 day'
            THEN 'submitted_31_to_60_days_after_period_end'
        WHEN created_date < business_month + interval '4 months 1 day'
            THEN 'submitted_61_to_90_days_after_period_end'
        ELSE 'submitted_over_90_days_after_period_end'
    END
ORDER BY period_submission_timing;

\echo 'RTN005-07 stocktake convention and latency by creation month/version'
SELECT
    date_trunc('month', created_date)::date AS submission_created_month,
    template_version_no,
    count(*) AS submissions,
    count(*) FILTER (
        WHERE business_month = (
            date_trunc('month', created_date) - interval '1 month'
        )::date
    ) AS selected_previous_month,
    count(*) FILTER (
        WHERE business_month = date_trunc('month', created_date)::date
    ) AS selected_creation_month,
    count(*) FILTER (
        WHERE business_month < (
            date_trunc('month', created_date) - interval '1 month'
        )::date
    ) AS selected_older_month,
    count(*) FILTER (
        WHERE business_month > date_trunc('month', created_date)::date
    ) AS selected_future_month,
    count(*) FILTER (
        WHERE created_date >= business_period_end_exclusive
          AND created_date < business_period_end_exclusive + interval '8 days'
    ) AS submitted_within_7_days_after_period_end,
    count(*) FILTER (
        WHERE created_date >= business_period_end_exclusive + interval '31 days'
    ) AS submitted_over_30_days_after_period_end,
    round(
        100.0 * count(*) FILTER (
            WHERE business_month = (
                date_trunc('month', created_date) - interval '1 month'
            )::date
        ) / NULLIF(count(*), 0),
        2
    ) AS previous_month_pct
FROM rtn005_submission
WHERE routine_role = 'stocktake'
  AND NOT deleted_flag
  AND deleted_at IS NULL
GROUP BY date_trunc('month', created_date)::date, template_version_no
ORDER BY submission_created_month, template_version_no;

\echo 'RTN005-08 receipt recorded movement date versus submission time'
SELECT
    template_version_no,
    CASE
        WHEN business_date IS NULL OR created_date IS NULL
            THEN 'missing_movement_or_created_time'
        WHEN business_date > created_date::date
            THEN 'recorded_movement_date_after_submission_date'
        WHEN business_date = created_date::date
            THEN 'submitted_on_recorded_movement_date'
        WHEN created_date::date - business_date <= 7
            THEN 'submitted_1_to_7_days_after_recorded_movement'
        WHEN created_date::date - business_date <= 30
            THEN 'submitted_8_to_30_days_after_recorded_movement'
        WHEN created_date::date - business_date <= 90
            THEN 'submitted_31_to_90_days_after_recorded_movement'
        ELSE 'submitted_over_90_days_after_recorded_movement'
    END AS movement_submission_timing,
    count(*) AS submissions,
    min(created_date::date - business_date) AS min_submission_day_lag,
    max(created_date::date - business_date) AS max_submission_day_lag,
    min(business_date) AS min_recorded_movement_date,
    max(business_date) AS max_recorded_movement_date
FROM rtn005_submission
WHERE routine_role = 'receipt'
  AND NOT deleted_flag
  AND deleted_at IS NULL
GROUP BY
    template_version_no,
    CASE
        WHEN business_date IS NULL OR created_date IS NULL
            THEN 'missing_movement_or_created_time'
        WHEN business_date > created_date::date
            THEN 'recorded_movement_date_after_submission_date'
        WHEN business_date = created_date::date
            THEN 'submitted_on_recorded_movement_date'
        WHEN created_date::date - business_date <= 7
            THEN 'submitted_1_to_7_days_after_recorded_movement'
        WHEN created_date::date - business_date <= 30
            THEN 'submitted_8_to_30_days_after_recorded_movement'
        WHEN created_date::date - business_date <= 90
            THEN 'submitted_31_to_90_days_after_recorded_movement'
        ELSE 'submitted_over_90_days_after_recorded_movement'
    END
ORDER BY template_version_no, min_submission_day_lag;

\echo 'RTN005-09 operational submissions created after current selector build'
WITH build AS (
    SELECT max(snapshot_selection_build_timestamp) AS built_at
    FROM supply_work.supply_routine_stocktake_snapshot_selection
), post_build_submission AS (
    SELECT s.*, b.built_at
    FROM rtn005_submission s
    CROSS JOIN build b
    WHERE s.routine_role = 'stocktake'
      AND NOT s.deleted_flag
      AND s.deleted_at IS NULL
      AND s.created_date > b.built_at::timestamp
)
SELECT
    count(*) AS stocktake_submissions_created_after_build,
    count(*) FILTER (
        WHERE business_month < date_trunc('month', built_at)::date
    ) AS already_calendar_elapsed_at_build,
    count(*) FILTER (
        WHERE business_month = date_trunc('month', built_at)::date
    ) AS build_calendar_month,
    count(*) FILTER (
        WHERE business_month > date_trunc('month', built_at)::date
    ) AS after_build_calendar_month,
    min(business_month) AS earliest_selected_business_month,
    max(business_month) AS latest_selected_business_month,
    min(created_date) AS first_post_build_submission_created_at,
    max(created_date) AS last_post_build_submission_created_at
FROM post_build_submission;

\echo 'RTN005-10 historical candidate groups from submissions created after build'
WITH build AS (
    SELECT max(snapshot_selection_build_timestamp) AS built_at
    FROM supply_work.supply_routine_stocktake_snapshot_selection
)
SELECT
    count(DISTINCT (
        c.holder_key,
        c.product_key,
        c.business_month
    )) AS candidate_groups_with_post_build_source,
    count(DISTINCT (
        c.holder_key,
        c.product_key,
        c.business_month
    )) FILTER (
        WHERE c.business_month < date_trunc('month', b.built_at)::date
    ) AS historical_groups_already_elapsed_at_build,
    count(DISTINCT c.submission_uid) AS submissions,
    min(c.business_month) AS earliest_business_month,
    max(c.business_month) AS latest_business_month
FROM rtn005_stocktake_product_candidate c
CROSS JOIN build b
WHERE c.created_date > b.built_at::timestamp;

\echo 'RTN005-11 materialized period-state is build-relative, not finality'
WITH materialized AS (
    SELECT
        'stocktake_snapshot_selection'::text AS surface,
        business_month,
        period_state,
        snapshot_selection_build_timestamp AS built_at
    FROM supply_work.supply_routine_stocktake_snapshot_selection
    UNION ALL
    SELECT
        'inventory_movement_handoff'::text,
        business_month,
        period_state,
        inventory_movement_handoff_build_timestamp
    FROM supply_work.supply_routine_inventory_movement_handoff
    UNION ALL
    SELECT
        'inventory_period_inference'::text,
        business_month,
        period_state,
        inventory_period_inference_build_timestamp
    FROM supply_work.supply_routine_inventory_period_inference
)
SELECT
    surface,
    min(built_at) AS built_at,
    period_state AS stored_period_state,
    CASE
        WHEN business_month >= date_trunc('month', current_date)::date
            THEN 'open'
        ELSE 'closed'
    END AS recomputed_calendar_state_today,
    count(*) AS rows,
    count(*) FILTER (
        WHERE period_state IS DISTINCT FROM CASE
            WHEN business_month >= date_trunc('month', current_date)::date
                THEN 'open'
            ELSE 'closed'
        END
    ) AS rows_whose_stored_state_is_stale_today,
    min(business_month) AS min_business_month,
    max(business_month) AS max_business_month
FROM materialized
GROUP BY
    surface,
    period_state,
    CASE
        WHEN business_month >= date_trunc('month', current_date)::date
            THEN 'open'
        ELSE 'closed'
    END
ORDER BY surface, stored_period_state, recomputed_calendar_state_today;

\echo 'RTN005-12 historical as-of and correction-state capability'
WITH uid_shape AS (
    SELECT
        routine_role,
        submission_uid,
        count(*) AS current_rows
    FROM rtn005_submission
    GROUP BY routine_role, submission_uid
), history_tables AS (
    SELECT table_schema, table_name
    FROM information_schema.tables
    WHERE lower(table_name) ~
        '(data_submission.*(history|version|audit))|((history|version|audit).*data_submission)'
)
SELECT
    s.routine_role,
    count(*) AS current_submission_rows,
    count(DISTINCT s.submission_uid) AS distinct_submission_uids,
    count(*) FILTER (WHERE u.current_rows > 1) AS duplicated_current_uid_rows,
    count(*) FILTER (WHERE s.submission_version > 1) AS version_gt_1,
    count(*) FILTER (WHERE s.last_modified_date IS DISTINCT FROM s.created_date)
        AS modified_timestamp_differs,
    count(*) FILTER (WHERE s.deleted_flag OR s.deleted_at IS NOT NULL)
        AS deleted_current_rows,
    (SELECT count(*) FROM history_tables) AS candidate_history_tables
FROM rtn005_submission s
JOIN uid_shape u
    ON u.routine_role = s.routine_role
   AND u.submission_uid = s.submission_uid
GROUP BY s.routine_role
ORDER BY s.routine_role;

\echo 'RTN005-13 transformed root-event timestamp lag is replay/backfill evidence'
SELECT
    routine_role,
    CASE
        WHEN root_event_created_at - created_date < interval '0'
            THEN 'root_before_submission_created'
        WHEN root_event_created_at - created_date < interval '1 minute'
            THEN 'root_within_1_minute_after_created'
        WHEN root_event_created_at - created_date < interval '1 hour'
            THEN 'root_1_minute_to_1_hour_after_created'
        WHEN root_event_created_at - created_date < interval '1 day'
            THEN 'root_1_hour_to_1_day_after_created'
        ELSE 'root_over_1_day_after_created'
    END AS root_creation_lag_bucket,
    count(*) AS submissions,
    min(root_event_created_at - created_date) AS min_lag,
    max(root_event_created_at - created_date) AS max_lag,
    count(*) FILTER (WHERE root_event_created_at > last_modified_date)
        AS root_created_after_submission_modified
FROM rtn005_submission
GROUP BY
    routine_role,
    CASE
        WHEN root_event_created_at - created_date < interval '0'
            THEN 'root_before_submission_created'
        WHEN root_event_created_at - created_date < interval '1 minute'
            THEN 'root_within_1_minute_after_created'
        WHEN root_event_created_at - created_date < interval '1 hour'
            THEN 'root_1_minute_to_1_hour_after_created'
        WHEN root_event_created_at - created_date < interval '1 day'
            THEN 'root_1_hour_to_1_day_after_created'
        ELSE 'root_over_1_day_after_created'
    END
ORDER BY routine_role, min(root_event_created_at - created_date);

\echo 'RTN005-14 transformed event time sensitivity in the legacy selector'
WITH legacy_candidate AS (
    SELECT
        q.target_hf_code,
        q.product_key,
        q.business_month,
        q.submission_uid,
        min(ds.created_date) AS submission_created_date,
        min(ds.last_modified_date) AS submission_last_modified_date,
        min(e.created_at) FILTER (WHERE e.deleted_at IS NULL)
            AS transformed_root_event_created_at
    FROM supply_work.supply_routine_stock_product_quantity_projection q
    JOIN public.data_submission ds
        ON ds.uid = q.submission_uid
       AND ds.activity_uid = 'c1bnCUk9Ywi'
       AND ds.template_uid = 'eKCIxhng48k'
    LEFT JOIN public.events e
        ON e.submission_uid = q.submission_uid
       AND e.activity_uid = 'c1bnCUk9Ywi'
       AND e.template_uid = 'eKCIxhng48k'
       AND e.parent_event_id IS NULL
    WHERE q.movement_type = 'stocktake'
      AND q.authority_status IN ('valid', 'valid_with_warning')
      AND q.product_quantity_eligible_flag
    GROUP BY
        q.target_hf_code,
        q.product_key,
        q.business_month,
        q.submission_uid
), ranked AS (
    SELECT
        c.*,
        count(*) OVER (
            PARTITION BY
                target_hf_code,
                product_key,
                business_month,
                submission_last_modified_date
        ) AS same_modified_candidate_count,
        row_number() OVER (
            PARTITION BY target_hf_code, product_key, business_month
            ORDER BY
                submission_last_modified_date DESC,
                transformed_root_event_created_at DESC,
                submission_uid DESC
        ) AS legacy_rank,
        row_number() OVER (
            PARTITION BY target_hf_code, product_key, business_month
            ORDER BY
                submission_last_modified_date DESC,
                submission_created_date DESC,
                submission_uid DESC
        ) AS server_modified_rank,
        row_number() OVER (
            PARTITION BY target_hf_code, product_key, business_month
            ORDER BY submission_created_date DESC, submission_uid DESC
        ) AS adr004_created_rank
    FROM legacy_candidate c
), selected AS (
    SELECT
        target_hf_code,
        product_key,
        business_month,
        max(submission_uid) FILTER (WHERE legacy_rank = 1) AS legacy_uid,
        max(submission_uid) FILTER (WHERE server_modified_rank = 1)
            AS server_modified_uid,
        max(submission_uid) FILTER (WHERE adr004_created_rank = 1)
            AS adr004_uid,
        max(same_modified_candidate_count) FILTER (WHERE legacy_rank = 1)
            AS selected_top_modified_tie
    FROM ranked
    GROUP BY target_hf_code, product_key, business_month
)
SELECT
    count(*) AS materialized_candidate_groups,
    count(*) FILTER (
        WHERE legacy_uid IS DISTINCT FROM server_modified_uid
    ) AS transformed_event_tiebreak_disagreements,
    count(*) FILTER (
        WHERE legacy_uid IS DISTINCT FROM adr004_uid
    ) AS legacy_vs_adr004_created_disagreements,
    count(*) FILTER (
        WHERE selected_top_modified_tie > 1
    ) AS groups_where_transformed_event_can_break_top_modified_tie
FROM selected;

ROLLBACK;
