-- Supply regular-lane contract profile.
-- Purpose: validate grains, keys, row roles, org-unit hierarchy, and date flags
-- before building regular supply surfaces.
-- This script creates no database objects.

\pset null 'NULL'

-- 1) Candidate atomic grain: event row uniqueness across regular receipt and
-- stocktake rows.
WITH facts AS (
    SELECT
        'pivot.fact_hf_receipt_902' AS source_table,
        'receipt' AS movement_type,
        event_id,
        parent_event_id,
        submission_uid,
        assigned_team_uid,
        assigned_assignment_uid,
        assigned_org_unit_uid,
        tx_date,
        CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END AS business_date,
        created_at
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
    UNION ALL
    SELECT
        'pivot.fact_wh_stocktake_hf_901',
        'stocktake',
        event_id,
        parent_event_id,
        submission_uid,
        assigned_team_uid,
        assigned_assignment_uid,
        assigned_org_unit_uid,
        tx_date,
        CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END,
        created_at
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
)
SELECT
    source_table,
    movement_type,
    count(*) AS rows,
    count(DISTINCT event_id) AS distinct_event_ids,
    count(*) - count(DISTINCT event_id) AS duplicate_event_id_delta,
    count(DISTINCT source_table || ':' || event_id) AS distinct_source_row_ids,
    count(*) - count(DISTINCT source_table || ':' || event_id) AS duplicate_source_row_id_delta,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT assigned_assignment_uid) AS assignments,
    count(DISTINCT assigned_org_unit_uid) AS org_units
FROM facts
GROUP BY source_table, movement_type
ORDER BY source_table;

-- 2) Root/detail parent consistency.
WITH facts AS (
    SELECT
        'pivot.fact_hf_receipt_902' AS source_table,
        event_id,
        parent_event_id,
        submission_uid
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
    UNION ALL
    SELECT
        'pivot.fact_wh_stocktake_hf_901',
        event_id,
        parent_event_id,
        submission_uid
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
),
roots AS (
    SELECT source_table, event_id, submission_uid
    FROM facts
    WHERE parent_event_id IS NULL
),
details AS (
    SELECT source_table, event_id, parent_event_id, submission_uid
    FROM facts
    WHERE parent_event_id IS NOT NULL
),
per_submission AS (
    SELECT
        source_table,
        submission_uid,
        count(*) FILTER (WHERE parent_event_id IS NULL) AS root_rows,
        count(*) FILTER (WHERE parent_event_id IS NOT NULL) AS detail_rows,
        count(DISTINCT event_id) FILTER (WHERE parent_event_id IS NULL) AS root_event_ids
    FROM facts
    GROUP BY source_table, submission_uid
)
SELECT
    ps.source_table,
    count(*) AS submissions,
    count(*) FILTER (WHERE root_rows = 1) AS submissions_with_one_root,
    count(*) FILTER (WHERE root_rows = 0) AS submissions_without_root,
    count(*) FILTER (WHERE root_rows > 1) AS submissions_with_multiple_roots,
    min(detail_rows) AS min_detail_rows,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY detail_rows) AS median_detail_rows,
    max(detail_rows) AS max_detail_rows,
    (
        SELECT count(*)
        FROM details d
        LEFT JOIN roots r
            ON r.source_table = d.source_table
           AND r.event_id = d.parent_event_id
        WHERE d.source_table = ps.source_table
          AND r.event_id IS NULL
    ) AS detail_rows_without_root_parent,
    (
        SELECT count(*)
        FROM details d
        LEFT JOIN roots r
            ON r.source_table = d.source_table
           AND r.event_id = d.parent_event_id
        WHERE d.source_table = ps.source_table
          AND r.event_id IS NOT NULL
          AND r.submission_uid IS DISTINCT FROM d.submission_uid
    ) AS detail_rows_parent_in_other_submission
FROM per_submission ps
GROUP BY ps.source_table
ORDER BY ps.source_table;

-- 3) Regular assignment context candidate grain.
WITH regular_activities AS (
    SELECT id AS activity_id, uid AS activity_uid, code AS activity_code, project_id
    FROM public.activity
    WHERE uid IN ('OKP7MWeEEZe', 'c1bnCUk9Ywi')
),
assignment_rows AS (
    SELECT
        ra.activity_uid,
        ra.activity_code,
        ass.uid AS assignment_uid,
        ass.team_id,
        ass.org_unit_id,
        ass.deleted,
        t.uid AS team_uid,
        t.code AS team_code,
        ou.uid AS org_unit_uid,
        ou.code AS org_unit_code,
        ou.level AS org_unit_level
    FROM regular_activities ra
    JOIN public.assignment ass
        ON ass.activity_id = ra.activity_id
    LEFT JOIN public.team t
        ON t.id = ass.team_id
    LEFT JOIN public.org_unit ou
        ON ou.id = ass.org_unit_id
)
SELECT
    activity_uid,
    activity_code,
    count(*) AS assignment_rows,
    count(DISTINCT assignment_uid) AS distinct_assignments,
    count(*) - count(DISTINCT assignment_uid) AS duplicate_assignment_delta,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT org_unit_uid) AS org_units,
    count(*) FILTER (WHERE COALESCE(deleted, false)) AS deleted_assignments,
    count(*) FILTER (WHERE team_uid IS NULL) AS rows_without_team,
    count(*) FILTER (WHERE org_unit_uid IS NULL) AS rows_without_org_unit,
    count(*) FILTER (WHERE org_unit_level IS NULL) AS rows_without_org_unit_level,
    count(*) FILTER (WHERE org_unit_level = 4) AS level_4_rows
FROM assignment_rows
GROUP BY activity_uid, activity_code
ORDER BY activity_code;

-- 4) Org-unit hierarchy profile for regular-lane assigned org units observed in
-- source rows.
WITH fact_org_units AS (
    SELECT DISTINCT
        'receipt' AS movement_type,
        assigned_org_unit_uid
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
    UNION ALL
    SELECT DISTINCT
        'stocktake',
        assigned_org_unit_uid
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
),
joined AS (
    SELECT
        fou.movement_type,
        ou.uid AS org_unit_uid,
        ou.code AS org_unit_code,
        ou.level AS org_unit_level,
        p1.uid AS parent_uid,
        p1.code AS parent_code,
        p1.level AS parent_level,
        p2.uid AS grandparent_uid,
        p2.code AS grandparent_code,
        p2.level AS grandparent_level,
        p3.uid AS great_grandparent_uid,
        p3.code AS great_grandparent_code,
        p3.level AS great_grandparent_level,
        p4.uid AS root_uid,
        p4.code AS root_code,
        p4.level AS root_level
    FROM fact_org_units fou
    LEFT JOIN public.org_unit ou
        ON ou.uid = fou.assigned_org_unit_uid
    LEFT JOIN public.org_unit p1
        ON p1.id = ou.parent_id
    LEFT JOIN public.org_unit p2
        ON p2.id = p1.parent_id
    LEFT JOIN public.org_unit p3
        ON p3.id = p2.parent_id
    LEFT JOIN public.org_unit p4
        ON p4.id = p3.parent_id
),
rollups AS (
    SELECT
        *,
        CASE
            WHEN org_unit_level = 3 THEN org_unit_uid
            WHEN parent_level = 3 THEN parent_uid
            WHEN grandparent_level = 3 THEN grandparent_uid
            WHEN great_grandparent_level = 3 THEN great_grandparent_uid
            WHEN root_level = 3 THEN root_uid
        END AS district_uid,
        CASE
            WHEN org_unit_level = 2 THEN org_unit_uid
            WHEN parent_level = 2 THEN parent_uid
            WHEN grandparent_level = 2 THEN grandparent_uid
            WHEN great_grandparent_level = 2 THEN great_grandparent_uid
            WHEN root_level = 2 THEN root_uid
        END AS governorate_uid
    FROM joined
)
SELECT
    movement_type,
    count(*) AS org_units,
    count(*) FILTER (WHERE org_unit_uid IS NULL) AS org_units_missing,
    count(*) FILTER (WHERE org_unit_level IS NULL) AS org_units_without_level,
    count(*) FILTER (WHERE org_unit_level = 4) AS level_4_org_units,
    count(*) FILTER (WHERE district_uid IS NULL) AS org_units_without_district_rollup,
    count(*) FILTER (WHERE governorate_uid IS NULL) AS org_units_without_governorate_rollup,
    count(DISTINCT district_uid) AS districts,
    count(DISTINCT governorate_uid) AS governorates
FROM rollups
GROUP BY movement_type
ORDER BY movement_type;

-- 5) Date-quality bucket profile for contract flags.
WITH facts AS (
    SELECT
        'receipt' AS movement_type,
        event_id,
        parent_event_id,
        tx_date,
        CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END AS business_date,
        created_at
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
    UNION ALL
    SELECT
        'stocktake',
        event_id,
        parent_event_id,
        tx_date,
        CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END,
        created_at
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
),
flagged AS (
    SELECT
        movement_type,
        CASE WHEN parent_event_id IS NULL THEN 'root' ELSE 'detail' END AS row_role,
        CASE
            WHEN tx_date IS NULL OR btrim(tx_date) = '' THEN 'BLANK'
            WHEN business_date IS NULL THEN 'UNPARSEABLE'
            WHEN business_date > CURRENT_DATE THEN 'FUTURE_DATE'
            WHEN business_date < DATE '2025-01-01' THEN 'PRE_2025_DATE'
            WHEN created_at IS NOT NULL AND abs(business_date - created_at::date) > 45 THEN 'FAR_FROM_CREATED_DATE'
            ELSE 'OK'
        END AS business_date_quality_flag
    FROM facts
)
SELECT
    movement_type,
    row_role,
    business_date_quality_flag,
    count(*) AS rows
FROM flagged
GROUP BY movement_type, row_role, business_date_quality_flag
ORDER BY movement_type, row_role, business_date_quality_flag;
