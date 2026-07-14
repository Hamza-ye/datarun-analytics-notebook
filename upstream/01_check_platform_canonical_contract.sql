-- Read-only checks for the platform canonical source contract.
--
-- These checks validate the generic source-contract assumptions for all
-- downstream work. They do not create or modify database objects.

\echo '1) Source table inventory and sync freshness'
SELECT 'canonical_element' AS table_name,
       count(*) AS rows,
       count(DISTINCT id) AS distinct_key,
       min(_airbyte_extracted_at) AS min_extracted_at,
       max(_airbyte_extracted_at) AS max_extracted_at
FROM public.canonical_element
UNION ALL
SELECT 'canonical_element_config',
       count(*),
       count(DISTINCT canonical_element_id),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM public.canonical_element_config
UNION ALL
SELECT 'data_submission',
       count(*),
       count(DISTINCT uid),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM public.data_submission
UNION ALL
SELECT 'data_template',
       count(*),
       count(DISTINCT uid),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM public.data_template
UNION ALL
SELECT 'data_template_version',
       count(*),
       count(DISTINCT uid),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM public.data_template_version
UNION ALL
SELECT 'events',
       count(*),
       count(DISTINCT event_id),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM public.events
UNION ALL
SELECT 'tall_canonical',
       count(*),
       count(DISTINCT tall_id::text),
       min(_airbyte_extracted_at),
       max(_airbyte_extracted_at)
FROM public.tall_canonical
ORDER BY table_name;

\echo '2) Deletion source consistency'
SELECT 'submissions_total' AS measure, count(*) AS row_count
FROM public.data_submission
UNION ALL
SELECT 'submissions_deleted_boolean', count(*)
FROM public.data_submission
WHERE COALESCE(deleted, false)
UNION ALL
SELECT 'submissions_deleted_at_not_null', count(*)
FROM public.data_submission
WHERE deleted_at IS NOT NULL
UNION ALL
SELECT 'submissions_deleted_boolean_no_deleted_at', count(*)
FROM public.data_submission
WHERE COALESCE(deleted, false)
  AND deleted_at IS NULL
UNION ALL
SELECT 'submissions_deleted_at_not_boolean', count(*)
FROM public.data_submission
WHERE deleted_at IS NOT NULL
  AND NOT COALESCE(deleted, false)
UNION ALL
SELECT 'events_total', count(*)
FROM public.events
UNION ALL
SELECT 'events_deleted_at_not_null', count(*)
FROM public.events
WHERE deleted_at IS NOT NULL
UNION ALL
SELECT 'active_submission_events_deleted_at_not_null', count(*)
FROM public.events e
JOIN public.data_submission ds
    ON ds.uid = e.submission_uid
WHERE NOT COALESCE(ds.deleted, false)
  AND ds.deleted_at IS NULL
  AND e.deleted_at IS NOT NULL
UNION ALL
SELECT 'deleted_submission_events_not_deleted_at', count(*)
FROM public.events e
JOIN public.data_submission ds
    ON ds.uid = e.submission_uid
WHERE (COALESCE(ds.deleted, false) OR ds.deleted_at IS NOT NULL)
  AND e.deleted_at IS NULL;

\echo '3) Metadata integrity'
WITH ce AS (
    SELECT ce.*, dt.uid AS dt_uid
    FROM public.canonical_element ce
    LEFT JOIN public.data_template dt
        ON dt.uid = ce.template_uid
),
cfg AS (
    SELECT
        cec.*,
        ce.id AS ce_id,
        ce.template_uid AS ce_template_uid
    FROM public.canonical_element_config cec
    LEFT JOIN public.canonical_element ce
        ON ce.id = cec.canonical_element_id
)
SELECT 'canonical_element_missing_template' AS check_name, count(*) AS issue_count
FROM ce
WHERE dt_uid IS NULL
UNION ALL
SELECT 'canonical_element_missing_path', count(*)
FROM ce
WHERE canonical_path IS NULL OR btrim(canonical_path) = ''
UNION ALL
SELECT 'canonical_element_missing_safe_name', count(*)
FROM ce
WHERE safe_name IS NULL OR btrim(safe_name) = ''
UNION ALL
SELECT 'config_missing_canonical_element', count(*)
FROM cfg
WHERE ce_id IS NULL
UNION ALL
SELECT 'config_template_mismatch', count(*)
FROM cfg
WHERE ce_id IS NOT NULL
  AND template_uid IS DISTINCT FROM ce_template_uid
UNION ALL
SELECT 'config_missing_name', count(*)
FROM cfg
WHERE COALESCE(NULLIF(safe_name_override, ''), NULLIF(safe_name, '')) IS NULL;

\echo '4) Metadata uniqueness'
WITH dup_path AS (
    SELECT template_uid, canonical_path, count(*) AS n
    FROM public.canonical_element
    GROUP BY template_uid, canonical_path
    HAVING count(*) > 1
),
dup_safe AS (
    SELECT template_uid, safe_name, count(*) AS n
    FROM public.canonical_element
    GROUP BY template_uid, safe_name
    HAVING count(*) > 1
),
dup_config_name AS (
    SELECT
        template_uid,
        COALESCE(NULLIF(safe_name_override, ''), NULLIF(safe_name, '')) AS pivot_name,
        count(*) AS n
    FROM public.canonical_element_config
    GROUP BY template_uid, COALESCE(NULLIF(safe_name_override, ''), NULLIF(safe_name, ''))
    HAVING count(*) > 1
),
dup_ce_config AS (
    SELECT canonical_element_id, count(*) AS n
    FROM public.canonical_element_config
    GROUP BY canonical_element_id
    HAVING count(*) > 1
)
SELECT 'duplicate_canonical_path_per_template' AS check_name,
       count(*) AS duplicate_groups,
       COALESCE(sum(n), 0) AS rows_in_duplicate_groups
FROM dup_path
UNION ALL
SELECT 'duplicate_safe_name_per_template',
       count(*),
       COALESCE(sum(n), 0)
FROM dup_safe
UNION ALL
SELECT 'duplicate_config_pivot_name_per_template',
       count(*),
       COALESCE(sum(n), 0)
FROM dup_config_name
UNION ALL
SELECT 'duplicate_config_rows_per_element',
       count(*),
       COALESCE(sum(n), 0)
FROM dup_ce_config;

\echo '5) Template version coverage'
WITH joins AS (
    SELECT
        dtv.uid AS version_uid,
        dtv.template_uid AS version_template_uid,
        dtv.data_template_id,
        dt.uid AS joined_template_uid,
        dt.code AS template_code,
        dtv.version_number
    FROM public.data_template_version dtv
    LEFT JOIN public.data_template dt
        ON dt.uid = dtv.template_uid
        OR dt.id = dtv.data_template_id
)
SELECT 'versions' AS check_name, count(*) AS issue_or_row_count
FROM joins
UNION ALL
SELECT 'versions_without_template', count(*)
FROM joins
WHERE joined_template_uid IS NULL
UNION ALL
SELECT 'versions_template_uid_id_conflict', count(*)
FROM joins
WHERE version_template_uid IS NOT NULL
  AND data_template_id IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM public.data_template dt
      WHERE dt.uid = joins.version_template_uid
        AND dt.id = joins.data_template_id
  )
UNION ALL
SELECT 'templates_without_versions', count(*)
FROM public.data_template dt
WHERE NOT EXISTS (
    SELECT 1
    FROM public.data_template_version dtv
    WHERE dtv.template_uid = dt.uid
       OR dtv.data_template_id = dt.id
)
UNION ALL
SELECT 'templates_current_version_not_in_versions', count(*)
FROM public.data_template dt
WHERE NOT EXISTS (
    SELECT 1
    FROM public.data_template_version dtv
    WHERE (dtv.template_uid = dt.uid OR dtv.data_template_id = dt.id)
      AND dtv.version_number = dt.version_number
);

\echo '6) Tall canonical metadata joins'
WITH t AS (
    SELECT
        tc.*,
        ds.uid AS ds_uid,
        dt.uid AS dt_uid,
        dtv.uid AS dtv_uid,
        ce.id AS ce_id,
        ce.template_uid AS ce_template_uid,
        ce.canonical_path
    FROM public.tall_canonical tc
    LEFT JOIN public.data_submission ds
        ON ds.uid = tc.submission_uid
    LEFT JOIN public.data_template dt
        ON dt.uid = tc.template_uid
    LEFT JOIN public.data_template_version dtv
        ON dtv.uid = tc.template_version_uid
    LEFT JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
)
SELECT count(*) AS tall_rows,
       count(*) FILTER (WHERE ds_uid IS NULL) AS missing_submission,
       count(*) FILTER (WHERE dt_uid IS NULL) AS missing_template,
       count(*) FILTER (WHERE dtv_uid IS NULL AND template_version_uid IS NOT NULL)
           AS unresolved_template_version,
       count(*) FILTER (WHERE template_version_uid IS NULL) AS missing_template_version_uid,
       count(*) FILTER (WHERE ce_id IS NULL AND canonical_element_id IS NOT NULL)
           AS unresolved_canonical_element,
       count(*) FILTER (WHERE canonical_element_id IS NULL) AS missing_canonical_element_id,
       count(*) FILTER (WHERE ce_id IS NOT NULL AND ce_template_uid <> template_uid)
           AS canonical_template_mismatch,
       count(DISTINCT submission_uid) AS submissions,
       count(DISTINCT template_uid) AS templates,
       count(DISTINCT template_version_uid) AS template_versions,
       count(DISTINCT canonical_element_id) AS canonical_elements
FROM t;

\echo '7) Element type and typed value behavior'
WITH active_tall AS (
    SELECT
        tc.*,
        ce.data_type,
        ce.semantic_type
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
    JOIN public.data_submission ds
        ON ds.uid = tc.submission_uid
    JOIN public.events e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
    WHERE e.deleted_at IS NULL
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
)
SELECT
    data_type,
    COALESCE(semantic_type, 'NULL') AS semantic_type,
    COALESCE(value_ref_type, 'NULL') AS value_ref_type,
    count(*) AS rows,
    count(*) FILTER (WHERE value_text IS NOT NULL) AS value_text_rows,
    count(*) FILTER (WHERE value_number IS NOT NULL) AS value_number_rows,
    count(*) FILTER (WHERE value_bool IS NOT NULL) AS value_bool_rows,
    count(*) FILTER (WHERE value_json IS NOT NULL) AS value_json_rows,
    count(*) FILTER (WHERE value_ref_uid IS NOT NULL) AS value_ref_uid_rows
FROM active_tall
GROUP BY data_type, COALESCE(semantic_type, 'NULL'), COALESCE(value_ref_type, 'NULL')
ORDER BY rows DESC, data_type, semantic_type, value_ref_type;

\echo '8) Reference UID resolution'
WITH active_tall AS (
    SELECT
        tc.*,
        ce.data_type,
        ce.semantic_type
    FROM public.tall_canonical tc
    JOIN public.canonical_element ce
        ON ce.id = tc.canonical_element_id
    JOIN public.data_submission ds
        ON ds.uid = tc.submission_uid
    JOIN public.events e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
    WHERE e.deleted_at IS NULL
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
),
option_refs AS (
    SELECT at.*, ov.uid AS resolved_option_uid
    FROM active_tall at
    LEFT JOIN public.option_value ov
        ON ov.uid = at.value_ref_uid
    WHERE at.value_ref_uid IS NOT NULL
      AND at.semantic_type = 'Option'
),
team_refs AS (
    SELECT at.*, tm.uid AS resolved_team_uid
    FROM active_tall at
    LEFT JOIN public.team tm
        ON tm.uid = at.value_ref_uid
    WHERE at.value_ref_uid IS NOT NULL
      AND at.semantic_type = 'Team'
),
org_refs AS (
    SELECT at.*, ou.uid AS resolved_org_unit_uid
    FROM active_tall at
    LEFT JOIN public.org_unit ou
        ON ou.uid = at.value_ref_uid
    WHERE at.value_ref_uid IS NOT NULL
      AND at.semantic_type = 'OrgUnit'
)
SELECT 'Option' AS ref_semantic,
       count(*) AS rows,
       count(*) FILTER (WHERE resolved_option_uid IS NOT NULL) AS resolved_rows,
       count(*) FILTER (WHERE resolved_option_uid IS NULL) AS unresolved_rows,
       count(DISTINCT canonical_element_id) AS elements
FROM option_refs
UNION ALL
SELECT 'Team',
       count(*),
       count(*) FILTER (WHERE resolved_team_uid IS NOT NULL),
       count(*) FILTER (WHERE resolved_team_uid IS NULL),
       count(DISTINCT canonical_element_id)
FROM team_refs
UNION ALL
SELECT 'OrgUnit',
       count(*),
       count(*) FILTER (WHERE resolved_org_unit_uid IS NOT NULL),
       count(*) FILTER (WHERE resolved_org_unit_uid IS NULL),
       count(DISTINCT canonical_element_id)
FROM org_refs;

\echo '9) Active event to tall-instance parity'
WITH e AS (
    SELECT e.template_uid, e.submission_uid, e.event_id
    FROM public.events e
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
    WHERE e.deleted_at IS NULL
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
),
t AS (
    SELECT tc.template_uid, tc.submission_uid, tc.instance_key
    FROM public.tall_canonical tc
    JOIN public.data_submission ds
        ON ds.uid = tc.submission_uid
    JOIN public.events e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
    WHERE e.deleted_at IS NULL
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
),
event_missing_tall AS (
    SELECT e.*
    FROM e
    LEFT JOIN t
        ON t.template_uid = e.template_uid
       AND t.submission_uid = e.submission_uid
       AND t.instance_key = e.event_id
    WHERE t.instance_key IS NULL
),
tall_missing_event AS (
    SELECT t.*
    FROM t
    LEFT JOIN e
        ON e.template_uid = t.template_uid
       AND e.submission_uid = t.submission_uid
       AND e.event_id = t.instance_key
    WHERE e.event_id IS NULL
)
SELECT 'active_events' AS measure, count(*) AS row_count
FROM e
UNION ALL
SELECT 'active_distinct_tall_instances',
       count(DISTINCT template_uid || ':' || submission_uid || ':' || instance_key)
FROM t
UNION ALL
SELECT 'active_events_without_tall_instance', count(*)
FROM event_missing_tall
UNION ALL
SELECT 'active_tall_instances_without_event', count(*)
FROM tall_missing_event;

\echo '10) Active tall natural key duplicates'
WITH active_tall AS (
    SELECT tc.*
    FROM public.tall_canonical tc
    JOIN public.data_submission ds
        ON ds.uid = tc.submission_uid
    JOIN public.events e
        ON e.event_id = tc.instance_key
       AND e.submission_uid = tc.submission_uid
    WHERE e.deleted_at IS NULL
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
),
key_dups AS (
    SELECT submission_uid, canonical_element_id, instance_key, count(*) AS n
    FROM active_tall
    GROUP BY submission_uid, canonical_element_id, instance_key
    HAVING count(*) > 1
)
SELECT count(*) AS duplicate_groups,
       COALESCE(sum(n), 0) AS rows_in_duplicate_groups
FROM key_dups;

\echo '11) Representative pivot lag checks'
WITH map AS (
    SELECT 'pivot.fact_iccm_awarness_sessions'::text AS pivot_table,
           'RQlMiMcukid'::text AS template_uid
    UNION ALL SELECT 'pivot.fact_iccm_cases_register', 'KcsA3KETRbY'
    UNION ALL SELECT 'pivot.fact_iccm_stock_consumption', 'zglED4TsbTh'
    UNION ALL SELECT 'pivot.fact_hf_receipt_902', 'z0xxGWenaov'
    UNION ALL SELECT 'pivot.fact_wh_stocktake_hf_901', 'eKCIxhng48k'
),
pivot_counts AS (
    SELECT 'pivot.fact_iccm_awarness_sessions'::text AS pivot_table,
           count(DISTINCT event_id) AS pivot_events
    FROM pivot.fact_iccm_awarness_sessions
    UNION ALL SELECT 'pivot.fact_iccm_cases_register', count(DISTINCT event_id)
    FROM pivot.fact_iccm_cases_register
    UNION ALL SELECT 'pivot.fact_iccm_stock_consumption', count(DISTINCT event_id)
    FROM pivot.fact_iccm_stock_consumption
    UNION ALL SELECT 'pivot.fact_hf_receipt_902', count(DISTINCT event_id)
    FROM pivot.fact_hf_receipt_902
    UNION ALL SELECT 'pivot.fact_wh_stocktake_hf_901', count(DISTINCT event_id)
    FROM pivot.fact_wh_stocktake_hf_901
),
public_counts AS (
    SELECT
        m.pivot_table,
        count(DISTINCT e.event_id) AS public_active_events
    FROM map m
    JOIN public.events e
        ON e.template_uid = m.template_uid
    JOIN public.data_submission ds
        ON ds.uid = e.submission_uid
    WHERE e.deleted_at IS NULL
      AND NOT COALESCE(ds.deleted, false)
      AND ds.deleted_at IS NULL
    GROUP BY m.pivot_table
)
SELECT
    m.pivot_table,
    pc.pivot_events,
    pub.public_active_events,
    pub.public_active_events - pc.pivot_events AS public_minus_pivot
FROM map m
JOIN pivot_counts pc
    ON pc.pivot_table = m.pivot_table
JOIN public_counts pub
    ON pub.pivot_table = m.pivot_table
ORDER BY m.pivot_table;
