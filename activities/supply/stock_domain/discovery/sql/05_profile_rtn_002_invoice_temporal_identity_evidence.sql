-- RTN-002 read-only evidence for disbursement_invoice_903 timing, activity
-- context, and entered receiver identity. Temporal and identity signals are
-- review evidence only: they do not prove a row is training/test data, assign
-- a movement direction, identify a counterparty, or authorize stock effect.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN TRANSACTION READ ONLY;

\echo 'RTN002I-01 current platform range and assessment parameters'
WITH parameters AS (
    SELECT
        date '2026-07-13' AS assessment_date,
        date '2026-01-09' AS campaign_start_date,
        date '2026-01-15' AS campaign_end_date,
        date '2026-06-01' AS recent_review_start_date
)
SELECT
    p.*,
    count(ds.uid) AS current_submission_rows,
    min(ds.created_date) AS first_platform_created_at,
    max(ds.created_date) AS latest_platform_created_at,
    max(ds.last_modified_date) AS latest_platform_modified_at
FROM parameters p
LEFT JOIN public.data_submission ds
    ON ds.template_uid = 'TL8aYAW2SkP'
GROUP BY
    p.assessment_date,
    p.campaign_start_date,
    p.campaign_end_date,
    p.recent_review_start_date;

\echo 'RTN002I-02 invoice submissions by activity and creation-time relation to AMDD window'
WITH parameters AS (
    SELECT
        date '2026-01-09' AS campaign_start_date,
        date '2026-01-15' AS campaign_end_date
), invoice AS (
    SELECT
        ds.uid AS submission_uid,
        ds.activity_uid,
        ds.created_date,
        ds.last_modified_date
    FROM public.data_submission ds
    WHERE ds.template_uid = 'TL8aYAW2SkP'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
)
SELECT
    i.activity_uid,
    a.code AS activity_code,
    a.name AS activity_name,
    a.start_date AS activity_start_date,
    a.end_date AS activity_end_date,
    count(*) AS submissions,
    min(i.created_date) AS min_submission_created_date,
    max(i.created_date) AS max_submission_created_date,
    count(*) FILTER (
        WHERE i.created_date::date < p.campaign_start_date
    ) AS created_before_campaign,
    count(*) FILTER (
        WHERE i.created_date::date BETWEEN
            p.campaign_start_date AND p.campaign_end_date
    ) AS created_during_campaign,
    count(*) FILTER (
        WHERE i.created_date::date > p.campaign_end_date
    ) AS created_after_campaign
FROM invoice i
CROSS JOIN parameters p
LEFT JOIN public.activity a ON a.uid = i.activity_uid
GROUP BY
    i.activity_uid,
    a.code,
    a.name,
    a.start_date,
    a.end_date
ORDER BY min_submission_created_date, i.activity_uid;

\echo 'RTN002I-03 routine invoice creation date versus entered business dates'
WITH parameters AS (
    SELECT
        date '2026-01-09' AS campaign_start_date,
        date '2026-01-15' AS campaign_end_date,
        date '2026-06-01' AS recent_review_start_date
), root_values AS (
    SELECT
        ds.uid AS submission_uid,
        ds.created_date,
        ds.last_modified_date,
        max(left(tc.value_text, 10)::date) FILTER (
            WHERE ce.safe_name = 'dateonly'
              AND left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
        ) AS business_date,
        max(left(tc.value_text, 10)::date) FILTER (
            WHERE ce.safe_name = 'wh_voucherdate'
              AND left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
        ) AS voucher_date
    FROM public.data_submission ds
    LEFT JOIN public.tall_canonical tc
        ON tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.submission_uid = ds.uid
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'TL8aYAW2SkP'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY ds.uid, ds.created_date, ds.last_modified_date
), classified AS (
    SELECT
        r.*,
        CASE
            WHEN r.created_date::date < p.campaign_start_date
                THEN 'created_before_campaign'
            WHEN r.created_date::date <= p.campaign_end_date
                THEN 'created_during_campaign'
            WHEN r.created_date::date >= p.recent_review_start_date
                THEN 'created_recent_post_campaign'
            ELSE 'created_older_post_campaign'
        END AS creation_bucket,
        CASE
            WHEN r.business_date IS NULL THEN 'business_date_missing'
            WHEN r.business_date < p.campaign_start_date
                THEN 'business_date_before_campaign'
            WHEN r.business_date <= p.campaign_end_date
                THEN 'business_date_during_campaign'
            ELSE 'business_date_after_campaign'
        END AS business_date_bucket
    FROM root_values r
    CROSS JOIN parameters p
)
SELECT
    creation_bucket,
    business_date_bucket,
    count(*) AS submissions,
    min(created_date) AS min_created_date,
    max(created_date) AS max_created_date,
    min(business_date) AS min_business_date,
    max(business_date) AS max_business_date,
    min(created_date::date - business_date) AS min_creation_lag_days,
    max(created_date::date - business_date) AS max_creation_lag_days
FROM classified
GROUP BY creation_bucket, business_date_bucket
ORDER BY min_created_date, creation_bucket, business_date_bucket;

\echo 'RTN002I-04 recent routine invoice identity and placeholder signals'
WITH parameters AS (
    SELECT date '2026-06-01' AS recent_review_start_date
), root_values AS (
    SELECT
        ds.uid AS submission_uid,
        ds.created_date,
        ds.created_by,
        ds.team_uid,
        ds.assignment_uid,
        ds.org_unit_uid,
        max(tc.value_text) FILTER (
            WHERE ce.safe_name = 'wh_recievedby'
        ) AS received_by,
        max(tc.value_text) FILTER (
            WHERE ce.safe_name = 'wh_vouchernumber'
        ) AS voucher_number,
        max(left(tc.value_text, 10)::date) FILTER (
            WHERE ce.safe_name = 'dateonly'
              AND left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
        ) AS business_date
    FROM public.data_submission ds
    LEFT JOIN public.tall_canonical tc
        ON tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.submission_uid = ds.uid
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    CROSS JOIN parameters p
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'TL8aYAW2SkP'
      AND ds.created_date::date >= p.recent_review_start_date
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        ds.uid,
        ds.created_date,
        ds.created_by,
        ds.team_uid,
        ds.assignment_uid,
        ds.org_unit_uid
), team_users AS (
    SELECT
        t.uid AS team_uid,
        string_agg(
            DISTINCT nullif(btrim(concat_ws(' ', au.first_name, au.last_name)), ''),
            ' | '
            ORDER BY nullif(btrim(concat_ws(' ', au.first_name, au.last_name)), '')
        ) AS current_team_user_names
    FROM public.team t
    LEFT JOIN junction_relations.junction_team_user tu ON tu.team_id = t.id
    LEFT JOIN public.app_user au ON au.id = tu.user_id
    GROUP BY t.uid
), evidence AS (
    SELECT
        r.*,
        tu.current_team_user_names,
        EXISTS (
            SELECT 1
            FROM public.team t
            JOIN junction_relations.junction_team_user x ON x.team_id = t.id
            JOIN public.app_user au ON au.id = x.user_id
            WHERE t.uid = r.team_uid
              AND lower(regexp_replace(btrim(r.received_by), '\s+', ' ', 'g'))
                  IN (
                      lower(regexp_replace(btrim(au.first_name), '\s+', ' ', 'g')),
                      lower(regexp_replace(btrim(au.last_name), '\s+', ' ', 'g')),
                      lower(regexp_replace(
                          btrim(concat_ws(' ', au.first_name, au.last_name)),
                          '\s+',
                          ' ',
                          'g'
                      ))
                  )
        ) AS received_by_exact_current_team_user_name,
        EXISTS (
            SELECT 1
            FROM public.app_user au
            WHERE r.created_by IN (au.id, au.uid, au.login, au.mobile)
              AND lower(regexp_replace(btrim(r.received_by), '\s+', ' ', 'g'))
                  IN (
                      lower(regexp_replace(btrim(au.first_name), '\s+', ' ', 'g')),
                      lower(regexp_replace(btrim(au.last_name), '\s+', ' ', 'g')),
                      lower(regexp_replace(
                          btrim(concat_ws(' ', au.first_name, au.last_name)),
                          '\s+',
                          ' ',
                          'g'
                      ))
                  )
        ) AS received_by_exact_creator_name,
        COALESCE(r.received_by, '')
            ~* '(test|train|demo|تجرب|تدريب|اختبار)'
            AS received_by_placeholder_pattern
    FROM root_values r
    LEFT JOIN team_users tu ON tu.team_uid = r.team_uid
)
SELECT
    count(*) AS recent_submissions,
    count(*) FILTER (
        WHERE received_by IS NULL OR btrim(received_by) = ''
    ) AS received_by_missing,
    count(*) FILTER (
        WHERE received_by_exact_current_team_user_name
    ) AS received_by_matches_current_team_user,
    count(*) FILTER (
        WHERE received_by_exact_creator_name
    ) AS received_by_matches_creator,
    count(*) FILTER (
        WHERE received_by_placeholder_pattern
    ) AS received_by_placeholder_pattern,
    count(DISTINCT received_by) AS distinct_received_by_values,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT org_unit_uid) AS target_org_units,
    min(created_date) AS min_created_date,
    max(created_date) AS max_created_date,
    min(business_date) AS min_business_date,
    max(business_date) AS max_business_date
FROM evidence;

\echo 'RTN002I-05 recent routine invoice rows for bounded manual review'
WITH parameters AS (
    SELECT date '2026-06-01' AS recent_review_start_date
), root_values AS (
    SELECT
        ds.uid AS submission_uid,
        ds.created_date,
        ds.created_by,
        ds.team_uid,
        ds.assignment_uid,
        ds.org_unit_uid,
        max(tc.value_text) FILTER (
            WHERE ce.safe_name = 'wh_recievedby'
        ) AS received_by,
        max(tc.value_text) FILTER (
            WHERE ce.safe_name = 'wh_vouchernumber'
        ) AS voucher_number,
        max(left(tc.value_text, 10)::date) FILTER (
            WHERE ce.safe_name = 'dateonly'
              AND left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
        ) AS business_date
    FROM public.data_submission ds
    LEFT JOIN public.tall_canonical tc
        ON tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.submission_uid = ds.uid
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    CROSS JOIN parameters p
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'TL8aYAW2SkP'
      AND ds.created_date::date >= p.recent_review_start_date
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        ds.uid,
        ds.created_date,
        ds.created_by,
        ds.team_uid,
        ds.assignment_uid,
        ds.org_unit_uid
), team_users AS (
    SELECT
        t.uid AS team_uid,
        string_agg(
            DISTINCT nullif(btrim(concat_ws(' ', au.first_name, au.last_name)), ''),
            ' | '
            ORDER BY nullif(btrim(concat_ws(' ', au.first_name, au.last_name)), '')
        ) AS current_team_user_names
    FROM public.team t
    LEFT JOIN junction_relations.junction_team_user tu ON tu.team_id = t.id
    LEFT JOIN public.app_user au ON au.id = tu.user_id
    GROUP BY t.uid
), detail AS (
    SELECT
        tc.submission_uid,
        count(*) FILTER (WHERE ce.safe_name = 'wh_quantity') AS detail_rows,
        min(tc.value_number) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS min_quantity,
        max(tc.value_number) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
        ) AS max_quantity,
        string_agg(
            DISTINCT tc.value_text,
            ',' ORDER BY tc.value_text
        ) FILTER (WHERE ce.safe_name = 'wh_category') AS category_values,
        bool_or(
            COALESCE(tc.value_text, '')
                ~* '(test|train|demo|تجرب|تدريب|اختبار)'
        ) FILTER (
            WHERE ce.safe_name IN (
                'wh_batchlotnumber',
                'wh_description'
            )
        ) AS detail_placeholder_pattern
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    WHERE tc.activity_uid = 'OKP7MWeEEZe'
      AND tc.template_uid = 'TL8aYAW2SkP'
    GROUP BY tc.submission_uid
)
SELECT
    r.submission_uid,
    r.created_date,
    r.business_date,
    r.voucher_number,
    r.received_by,
    creator.creator_names,
    tu.current_team_user_names,
    EXISTS (
        SELECT 1
        FROM public.team t
        JOIN junction_relations.junction_team_user x ON x.team_id = t.id
        JOIN public.app_user au ON au.id = x.user_id
        WHERE t.uid = r.team_uid
          AND lower(regexp_replace(btrim(r.received_by), '\s+', ' ', 'g'))
              IN (
                  lower(regexp_replace(btrim(au.first_name), '\s+', ' ', 'g')),
                  lower(regexp_replace(btrim(au.last_name), '\s+', ' ', 'g')),
                  lower(regexp_replace(
                      btrim(concat_ws(' ', au.first_name, au.last_name)),
                      '\s+',
                      ' ',
                      'g'
                  ))
              )
    ) AS received_by_exact_current_team_user_name,
    EXISTS (
        SELECT 1
        FROM public.app_user au
        WHERE r.created_by IN (au.id, au.uid, au.login, au.mobile)
          AND lower(regexp_replace(btrim(r.received_by), '\s+', ' ', 'g'))
              IN (
                  lower(regexp_replace(btrim(au.first_name), '\s+', ' ', 'g')),
                  lower(regexp_replace(btrim(au.last_name), '\s+', ' ', 'g')),
                  lower(regexp_replace(
                      btrim(concat_ws(' ', au.first_name, au.last_name)),
                      '\s+',
                      ' ',
                      'g'
                  ))
              )
    ) AS received_by_exact_creator_name,
    d.detail_rows,
    d.min_quantity,
    d.max_quantity,
    d.category_values,
    COALESCE(d.detail_placeholder_pattern, false)
        AS detail_placeholder_pattern,
    r.assignment_uid,
    r.org_unit_uid,
    r.team_uid,
    r.created_by
FROM root_values r
LEFT JOIN team_users tu ON tu.team_uid = r.team_uid
LEFT JOIN LATERAL (
    SELECT string_agg(
        DISTINCT nullif(btrim(concat_ws(' ', au.first_name, au.last_name)), ''),
        ' | '
    ) AS creator_names
    FROM public.app_user au
    WHERE r.created_by IN (au.id, au.uid, au.login, au.mobile)
) creator ON true
LEFT JOIN detail d ON d.submission_uid = r.submission_uid
ORDER BY r.created_date, r.submission_uid;

\echo 'RTN002I-06 recent routine invoice cluster shape'
WITH parameters AS (
    SELECT date '2026-06-01' AS recent_review_start_date
), root_values AS (
    SELECT
        ds.uid AS submission_uid,
        ds.created_date,
        ds.created_by,
        ds.team_uid,
        max(tc.value_text) FILTER (
            WHERE ce.safe_name = 'wh_vouchernumber'
        ) AS voucher_number
    FROM public.data_submission ds
    LEFT JOIN public.tall_canonical tc
        ON tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.submission_uid = ds.uid
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    CROSS JOIN parameters p
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'TL8aYAW2SkP'
      AND ds.created_date::date >= p.recent_review_start_date
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        ds.uid,
        ds.created_date,
        ds.created_by,
        ds.team_uid
), detail AS (
    SELECT
        tc.submission_uid,
        count(*) FILTER (WHERE ce.safe_name = 'wh_quantity') AS detail_rows,
        count(*) FILTER (
            WHERE ce.safe_name = 'wh_quantity'
              AND tc.value_number = 1
        ) AS quantity_one_rows,
        count(DISTINCT tc.value_text) FILTER (
            WHERE ce.safe_name = 'wh_category'
        ) AS distinct_categories
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    WHERE tc.activity_uid = 'OKP7MWeEEZe'
      AND tc.template_uid = 'TL8aYAW2SkP'
    GROUP BY tc.submission_uid
)
SELECT
    count(*) AS recent_submissions,
    count(DISTINCT r.created_date::date) AS creation_dates,
    count(DISTINCT r.created_by) AS creators,
    count(DISTINCT r.team_uid) AS submitting_teams,
    count(DISTINCT r.voucher_number) AS distinct_voucher_numbers,
    count(*) - count(DISTINCT r.voucher_number)
        AS repeated_voucher_number_rows,
    count(*) FILTER (WHERE d.detail_rows = 1)
        AS one_detail_submissions,
    sum(d.quantity_one_rows) AS quantity_one_detail_rows,
    sum(d.detail_rows) AS total_detail_rows,
    max(r.created_date) - min(r.created_date) AS creation_span,
    sum(d.distinct_categories) AS submission_distinct_category_sum
FROM root_values r
LEFT JOIN detail d ON d.submission_uid = r.submission_uid;

\echo 'RTN002I-07 receiver-name identity matches across activity contexts'
WITH parameters AS (
    SELECT
        date '2026-01-09' AS campaign_start_date,
        date '2026-01-15' AS campaign_end_date,
        date '2026-06-01' AS recent_review_start_date
), root_values AS (
    SELECT
        ds.uid AS submission_uid,
        ds.activity_uid,
        ds.created_date,
        ds.created_by,
        ds.team_uid,
        max(tc.value_text) FILTER (
            WHERE ce.safe_name = 'wh_recievedby'
        ) AS received_by
    FROM public.data_submission ds
    LEFT JOIN public.tall_canonical tc
        ON tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.submission_uid = ds.uid
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    WHERE ds.template_uid = 'TL8aYAW2SkP'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        ds.uid,
        ds.activity_uid,
        ds.created_date,
        ds.created_by,
        ds.team_uid
), evidence AS (
    SELECT
        r.*,
        CASE
            WHEN r.created_date::date < p.campaign_start_date
                THEN 'created_before_campaign'
            WHEN r.created_date::date <= p.campaign_end_date
                THEN 'created_during_campaign'
            WHEN r.created_date::date >= p.recent_review_start_date
                THEN 'created_recent_post_campaign'
            ELSE 'created_older_post_campaign'
        END AS creation_bucket,
        EXISTS (
            SELECT 1
            FROM public.team t
            JOIN junction_relations.junction_team_user x ON x.team_id = t.id
            JOIN public.app_user au ON au.id = x.user_id
            WHERE t.uid = r.team_uid
              AND lower(regexp_replace(btrim(r.received_by), '\s+', ' ', 'g'))
                  IN (
                      lower(regexp_replace(btrim(au.first_name), '\s+', ' ', 'g')),
                      lower(regexp_replace(btrim(au.last_name), '\s+', ' ', 'g')),
                      lower(regexp_replace(
                          btrim(concat_ws(' ', au.first_name, au.last_name)),
                          '\s+',
                          ' ',
                          'g'
                      ))
                  )
        ) AS received_by_exact_current_team_user_name,
        EXISTS (
            SELECT 1
            FROM public.app_user au
            WHERE r.created_by IN (au.id, au.uid, au.login, au.mobile)
              AND lower(regexp_replace(btrim(r.received_by), '\s+', ' ', 'g'))
                  IN (
                      lower(regexp_replace(btrim(au.first_name), '\s+', ' ', 'g')),
                      lower(regexp_replace(btrim(au.last_name), '\s+', ' ', 'g')),
                      lower(regexp_replace(
                          btrim(concat_ws(' ', au.first_name, au.last_name)),
                          '\s+',
                          ' ',
                          'g'
                      ))
                  )
        ) AS received_by_exact_creator_name
    FROM root_values r
    CROSS JOIN parameters p
)
SELECT
    e.activity_uid,
    a.code AS activity_code,
    e.creation_bucket,
    count(*) AS submissions,
    count(*) FILTER (
        WHERE e.received_by_exact_current_team_user_name
    ) AS receiver_matches_current_team_user,
    count(*) FILTER (
        WHERE e.received_by_exact_creator_name
    ) AS receiver_matches_creator
FROM evidence e
LEFT JOIN public.activity a ON a.uid = e.activity_uid
GROUP BY e.activity_uid, a.code, e.creation_bucket
ORDER BY e.activity_uid, e.creation_bucket;

ROLLBACK;
