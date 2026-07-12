-- RTN-002 read-only source/reference evidence for routine hf_receipt_902 and
-- wh_stocktake_hf_901 holder, submitting-team, MU context, and stocktake period
-- semantics. This profile does not assign correction/supersession meaning to
-- competing stocktakes and does not modify current contracts or objects.

\pset null 'NULL'
\pset pager off
\timing on

BEGIN TRANSACTION READ ONLY;

\echo 'RTN002HS-01 source watermarks and bounded template parameters'
WITH parameters AS (
    SELECT *
    FROM (VALUES
        ('receipt', 'OKP7MWeEEZe', 'z0xxGWenaov'),
        ('stocktake', 'c1bnCUk9Ywi', 'eKCIxhng48k')
    ) p(domain_role, activity_uid, template_uid)
)
SELECT
    date '2026-07-13' AS assessment_date,
    (
        SELECT max(ds._airbyte_extracted_at)
        FROM public.data_submission ds
        JOIN parameters p
            ON p.activity_uid = ds.activity_uid
           AND p.template_uid = ds.template_uid
    ) AS submission_source_watermark,
    (
        SELECT max(e._airbyte_extracted_at)
        FROM public.events e
        JOIN parameters p
            ON p.activity_uid = e.activity_uid
           AND p.template_uid = e.template_uid
    ) AS event_source_watermark,
    (
        SELECT max(tc._airbyte_extracted_at)
        FROM public.tall_canonical tc
        JOIN parameters p
            ON p.activity_uid = tc.activity_uid
           AND p.template_uid = tc.template_uid
    ) AS canonical_source_watermark;

\echo 'RTN002HS-02 source field population by routine role'
WITH parameters AS (
    SELECT *
    FROM (VALUES
        ('receipt', 'OKP7MWeEEZe', 'z0xxGWenaov'),
        ('stocktake', 'c1bnCUk9Ywi', 'eKCIxhng48k')
    ) p(domain_role, activity_uid, template_uid)
)
SELECT
    p.domain_role,
    ce.safe_name,
    ce.canonical_path,
    ce.data_type,
    ce.semantic_type,
    count(*) AS tall_rows,
    count(DISTINCT tc.submission_uid) AS submissions,
    count(*) FILTER (WHERE tc.value_number IS NOT NULL) AS numeric_rows,
    count(*) FILTER (
        WHERE tc.value_text IS NOT NULL AND btrim(tc.value_text) <> ''
    ) AS populated_text_rows,
    count(*) FILTER (WHERE tc.value_ref_uid IS NOT NULL) AS reference_rows
FROM parameters p
JOIN public.tall_canonical tc
    ON tc.activity_uid = p.activity_uid
   AND tc.template_uid = p.template_uid
JOIN public.canonical_element ce
    ON ce.id = tc.canonical_element_id
   AND ce.template_uid = tc.template_uid
JOIN public.data_submission ds
    ON ds.uid = tc.submission_uid
   AND ds.activity_uid = tc.activity_uid
   AND ds.template_uid = tc.template_uid
WHERE NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL
GROUP BY
    p.domain_role,
    ce.safe_name,
    ce.canonical_path,
    ce.data_type,
    ce.semantic_type
ORDER BY p.domain_role, ce.canonical_path;

\echo 'RTN002HS-03 submission root, assignment target, and source-MU coverage'
WITH parameters AS (
    SELECT *
    FROM (VALUES
        (
            'receipt',
            'OKP7MWeEEZe',
            'z0xxGWenaov',
            'supply_routine_receipt_scope'
        ),
        (
            'stocktake',
            'c1bnCUk9Ywi',
            'eKCIxhng48k',
            'supply_hf_stocktake_reporting_scope'
        )
    ) p(domain_role, activity_uid, template_uid, target_source_authority)
), roots AS (
    SELECT
        p.domain_role,
        p.target_source_authority,
        ds.uid AS submission_uid,
        ds.activity_uid,
        ds.template_uid,
        ds.assignment_uid,
        ds.team_uid,
        ds.org_unit_uid,
        ds.created_date,
        ds.last_modified_date,
        ds.template_version_no,
        ds.template_version_uid
    FROM parameters p
    JOIN public.data_submission ds
        ON ds.activity_uid = p.activity_uid
       AND ds.template_uid = p.template_uid
    WHERE NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
), root_events AS (
    SELECT
        e.submission_uid,
        count(*) AS root_event_rows,
        count(DISTINCT e.assignment_uid) AS root_event_assignments,
        count(DISTINCT e.team_uid) AS root_event_teams,
        count(DISTINCT e.org_unit_uid) AS root_event_org_units
    FROM public.events e
    JOIN roots r
        ON r.submission_uid = e.submission_uid
       AND r.activity_uid = e.activity_uid
       AND r.template_uid = e.template_uid
    WHERE e.parent_event_id IS NULL
      AND e.deleted_at IS NULL
    GROUP BY e.submission_uid
)
SELECT
    r.domain_role,
    count(*) AS submissions,
    count(DISTINCT r.assignment_uid) AS assignments,
    count(DISTINCT r.team_uid) AS submitting_teams,
    count(DISTINCT tl.target_entity_key) AS target_holders,
    count(*) FILTER (WHERE tl.target_list_key IS NULL)
        AS missing_current_target_scope,
    count(*) FILTER (
        WHERE tl.target_list_key IS NOT NULL
          AND r.team_uid IS DISTINCT FROM tl.team_uid
    ) AS submission_team_target_assignment_team_mismatch,
    count(*) FILTER (
        WHERE tl.target_list_key IS NOT NULL
          AND r.org_unit_uid IS DISTINCT FROM tl.target_org_unit_uid
    ) AS submission_org_unit_target_org_unit_mismatch,
    count(*) FILTER (WHERE re.root_event_rows = 1)
        AS submissions_with_one_root_event,
    count(*) FILTER (
        WHERE re.root_event_rows IS NULL OR re.root_event_rows <> 1
    ) AS submissions_without_exactly_one_root_event,
    count(*) FILTER (
        WHERE r.domain_role = 'receipt'
          AND mu.relationship_key IS NOT NULL
    ) AS receipt_source_mu_context_matches,
    count(DISTINCT mu.right_entity_key) FILTER (
        WHERE r.domain_role = 'receipt'
    ) AS receipt_source_mu_contexts,
    min(r.created_date) AS min_submission_created_date,
    max(r.created_date) AS max_submission_created_date
FROM roots r
LEFT JOIN ref_core.target_list tl
    ON tl.source_authority_key = r.target_source_authority
   AND tl.assignment_uid = r.assignment_uid
LEFT JOIN ref_core.relationship mu
    ON r.domain_role = 'receipt'
   AND mu.relationship_type = 'team_position_source_mu_context'
   AND mu.source_authority = 'supply_routine_receipt_source_mu_context'
   AND mu.activity_uid = r.activity_uid
   AND mu.template_uid = r.template_uid
   AND mu.team_uid = r.team_uid
LEFT JOIN root_events re ON re.submission_uid = r.submission_uid
GROUP BY r.domain_role
ORDER BY r.domain_role;

\echo 'RTN002HS-04 receipt submitting-team MU accountability evidence'
WITH receipt_roots AS (
    SELECT DISTINCT
        ds.uid AS submission_uid,
        ds.team_uid,
        ds.assignment_uid
    FROM public.data_submission ds
    WHERE ds.activity_uid = 'OKP7MWeEEZe'
      AND ds.template_uid = 'z0xxGWenaov'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
)
SELECT
    COALESCE(mu.quality_status, 'missing_relationship')
        AS source_mu_quality_status,
    COALESCE(mu.notes, 'missing_relationship') AS source_mu_quality_reason,
    count(*) AS submissions,
    count(DISTINCT r.team_uid) AS submitting_teams,
    count(DISTINCT mu.right_entity_key) AS source_mu_org_units,
    count(DISTINCT r.assignment_uid) AS target_assignments
FROM receipt_roots r
LEFT JOIN ref_core.relationship mu
    ON mu.relationship_type = 'team_position_source_mu_context'
   AND mu.source_authority = 'supply_routine_receipt_source_mu_context'
   AND mu.activity_uid = 'OKP7MWeEEZe'
   AND mu.template_uid = 'z0xxGWenaov'
   AND mu.team_uid = r.team_uid
GROUP BY
    COALESCE(mu.quality_status, 'missing_relationship'),
    COALESCE(mu.notes, 'missing_relationship')
ORDER BY submissions DESC, source_mu_quality_status;

\echo 'RTN002HS-05 stocktake selected-period date versus submission time by template version'
WITH stocktake_root AS (
    SELECT
        ds.uid AS submission_uid,
        ds.assignment_uid,
        ds.team_uid,
        ds.created_date,
        ds.last_modified_date,
        ds.template_version_no,
        ds.template_version_uid,
        max(
            CASE
                WHEN ce.safe_name = 'dateonly'
                 AND left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
                    THEN left(tc.value_text, 10)::date
            END
        ) AS business_date
    FROM public.data_submission ds
    LEFT JOIN public.tall_canonical tc
        ON tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.submission_uid = ds.uid
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    WHERE ds.activity_uid = 'c1bnCUk9Ywi'
      AND ds.template_uid = 'eKCIxhng48k'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        ds.uid,
        ds.assignment_uid,
        ds.team_uid,
        ds.created_date,
        ds.last_modified_date,
        ds.template_version_no,
        ds.template_version_uid
), classified AS (
    SELECT
        r.*,
        date_trunc('month', r.business_date)::date AS business_month,
        (
            date_trunc('month', r.business_date)
            + interval '1 month - 1 day'
        )::date AS closing_month_end
    FROM stocktake_root r
)
SELECT
    template_version_no,
    template_version_uid,
    count(*) AS submissions,
    count(*) FILTER (WHERE business_date IS NULL) AS missing_or_unparsed_date,
    count(*) FILTER (
        WHERE business_date = date_trunc('month', business_date)::date
    ) AS first_of_month_dates,
    count(*) FILTER (
        WHERE business_date IS NOT NULL
          AND business_date <> date_trunc('month', business_date)::date
    ) AS non_first_of_month_dates,
    min(business_date) AS min_business_date,
    max(business_date) AS max_business_date,
    min(created_date) AS min_created_date,
    max(created_date) AS max_created_date,
    count(*) FILTER (
        WHERE created_date::date < closing_month_end
    ) AS submitted_before_selected_month_end,
    count(*) FILTER (
        WHERE created_date::date >= closing_month_end
    ) AS submitted_on_or_after_selected_month_end,
    min(created_date::date - closing_month_end) FILTER (
        WHERE business_date IS NOT NULL
    ) AS min_days_from_selected_month_end,
    max(created_date::date - closing_month_end) FILTER (
        WHERE business_date IS NOT NULL
    ) AS max_days_from_selected_month_end
FROM classified
GROUP BY template_version_no, template_version_uid
ORDER BY template_version_no, template_version_uid;

\echo 'RTN002HS-06 stocktake target-HF/month competing submission evidence'
WITH stocktake_root AS (
    SELECT
        ds.uid AS submission_uid,
        ds.assignment_uid,
        ds.created_by,
        ds.created_date,
        ds.last_modified_date,
        ds.template_version_no,
        max(
            CASE
                WHEN ce.safe_name = 'dateonly'
                 AND left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
                    THEN left(tc.value_text, 10)::date
            END
        ) AS business_date
    FROM public.data_submission ds
    LEFT JOIN public.tall_canonical tc
        ON tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.submission_uid = ds.uid
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    WHERE ds.activity_uid = 'c1bnCUk9Ywi'
      AND ds.template_uid = 'eKCIxhng48k'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        ds.uid,
        ds.assignment_uid,
        ds.created_by,
        ds.created_date,
        ds.last_modified_date,
        ds.template_version_no
), holder_month AS (
    SELECT
        tl.target_entity_key AS target_hf_key,
        date_trunc('month', r.business_date)::date AS business_month,
        count(*) AS submissions,
        count(DISTINCT r.created_by) AS creators,
        count(DISTINCT r.template_version_no) AS template_versions,
        min(r.created_date) AS first_created_date,
        max(r.created_date) AS last_created_date,
        max(r.last_modified_date) AS last_modified_date
    FROM stocktake_root r
    LEFT JOIN ref_core.target_list tl
        ON tl.source_authority_key = 'supply_hf_stocktake_reporting_scope'
       AND tl.assignment_uid = r.assignment_uid
    WHERE r.business_date IS NOT NULL
    GROUP BY
        tl.target_entity_key,
        date_trunc('month', r.business_date)::date
)
SELECT
    count(*) AS target_hf_month_groups,
    count(*) FILTER (WHERE target_hf_key IS NULL)
        AS groups_without_current_target_hf,
    count(*) FILTER (WHERE submissions = 1)
        AS single_submission_groups,
    count(*) FILTER (WHERE submissions > 1)
        AS competing_submission_groups,
    sum(submissions) FILTER (WHERE submissions > 1)
        AS submissions_in_competing_groups,
    max(submissions) AS max_submissions_in_one_group,
    count(*) FILTER (
        WHERE submissions > 1 AND creators > 1
    ) AS competing_groups_with_multiple_creators,
    count(*) FILTER (
        WHERE submissions > 1 AND template_versions > 1
    ) AS competing_groups_with_multiple_template_versions,
    max(last_created_date - first_created_date) FILTER (
        WHERE submissions > 1
    ) AS max_competing_creation_span
FROM holder_month;

\echo 'RTN002HS-07 selected stocktake month relative to submission month'
WITH stocktake_root AS (
    SELECT
        ds.uid AS submission_uid,
        ds.created_date,
        ds.template_version_no,
        ds.template_version_uid,
        max(
            CASE
                WHEN ce.safe_name = 'dateonly'
                 AND left(tc.value_text, 10) ~ '^\d{4}-\d{2}-\d{2}$'
                    THEN left(tc.value_text, 10)::date
            END
        ) AS business_date
    FROM public.data_submission ds
    LEFT JOIN public.tall_canonical tc
        ON tc.activity_uid = ds.activity_uid
       AND tc.template_uid = ds.template_uid
       AND tc.submission_uid = ds.uid
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
       AND ce.template_uid = tc.template_uid
    WHERE ds.activity_uid = 'c1bnCUk9Ywi'
      AND ds.template_uid = 'eKCIxhng48k'
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY
        ds.uid,
        ds.created_date,
        ds.template_version_no,
        ds.template_version_uid
), classified AS (
    SELECT
        r.*,
        date_trunc('month', r.business_date)::date AS selected_month,
        date_trunc('month', r.created_date)::date AS submission_month
    FROM stocktake_root r
)
SELECT
    template_version_no,
    template_version_uid,
    count(*) AS submissions,
    count(*) FILTER (
        WHERE selected_month = (submission_month - interval '1 month')::date
    ) AS selected_previous_month,
    count(*) FILTER (
        WHERE selected_month = submission_month
    ) AS selected_submission_month,
    count(*) FILTER (
        WHERE selected_month < (submission_month - interval '1 month')::date
    ) AS selected_older_month,
    count(*) FILTER (
        WHERE selected_month > submission_month
    ) AS selected_future_month,
    min(
        (
            extract(year FROM submission_month)
            - extract(year FROM selected_month)
        )::int * 12
        + (
            extract(month FROM submission_month)
            - extract(month FROM selected_month)
        )::int
    ) AS min_submission_minus_selected_months,
    max(
        (
            extract(year FROM submission_month)
            - extract(year FROM selected_month)
        )::int * 12
        + (
            extract(month FROM submission_month)
            - extract(month FROM selected_month)
        )::int
    ) AS max_submission_minus_selected_months
FROM classified
GROUP BY template_version_no, template_version_uid
ORDER BY template_version_no, template_version_uid;

ROLLBACK;
