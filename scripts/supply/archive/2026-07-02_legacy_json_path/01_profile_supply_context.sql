-- Supply lane read-only source profile.
-- Purpose: refresh source counts, relationship checks, and lane classification
-- before deciding durable ETL surfaces.
-- This script creates no database objects.

\pset null 'NULL'

-- 1) Supply-related activity/project context from pivot usage.
WITH pivot_activities AS (
    SELECT DISTINCT activity_uid
    FROM (
        SELECT activity_uid FROM pivot.fact_hf_receipt_902
        UNION ALL SELECT activity_uid FROM pivot.fact_wh_stocktake_hf_901
        UNION ALL SELECT activity_uid FROM pivot.fact_hf_return_904
        UNION ALL SELECT activity_uid FROM pivot.fact_wh_stocktake_901
        UNION ALL SELECT activity_uid FROM pivot.fact_wh_team_receipt_902
        UNION ALL SELECT activity_uid FROM pivot.fact_wh_team_returns_904
        UNION ALL SELECT activity_uid FROM pivot.fact_health_facility_supply_301
        UNION ALL SELECT activity_uid FROM pivot.fact_disbursement_invoice_903
        UNION ALL SELECT activity_uid FROM pivot.fact_return_invoice_904
        UNION ALL SELECT activity_uid FROM pivot.fact_facility_stock_reporting_801
    ) x
    WHERE activity_uid IS NOT NULL
),
team_counts AS (
    SELECT activity_id, count(*) AS teams
    FROM public.team
    GROUP BY activity_id
),
assignment_counts AS (
    SELECT
        activity_id,
        count(*) AS assignments,
        count(*) FILTER (WHERE COALESCE(deleted, false) = false) AS active_assignments
    FROM public.assignment
    GROUP BY activity_id
)
SELECT
    p.uid AS project_uid,
    p.id AS project_id,
    a.uid AS activity_uid,
    a.code AS activity_code,
    a.disabled AS activity_disabled,
    a.start_date,
    a.end_date,
    COALESCE(tc.teams, 0) AS teams,
    COALESCE(ac.assignments, 0) AS assignments,
    COALESCE(ac.active_assignments, 0) AS active_assignments
FROM pivot_activities pa
JOIN public.activity a
    ON a.uid = pa.activity_uid
LEFT JOIN public.project p
    ON p.id = a.project_id
LEFT JOIN team_counts tc
    ON tc.activity_id = a.id
LEFT JOIN assignment_counts ac
    ON ac.activity_id = a.id
ORDER BY
    p.uid,
    a.code;

-- 2) Compact table profile for the stock-movement-style tables.
WITH facts AS (
    SELECT
        'fact_hf_receipt_902' AS fact_table,
        activity_uid,
        template_uid,
        activity_name,
        count(*) AS rows,
        count(DISTINCT event_id) AS events,
        count(DISTINCT submission_uid) AS submissions,
        count(DISTINCT assigned_team_uid) AS teams,
        count(DISTINCT assigned_org_unit_uid) AS org_units,
        min(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END) AS min_business_date,
        max(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END) AS max_business_date,
        min(created_at)::date AS min_created_date,
        max(created_at)::date AS max_created_date
    FROM pivot.fact_hf_receipt_902
    GROUP BY 1, 2, 3, 4
    UNION ALL
    SELECT
        'fact_wh_stocktake_hf_901',
        activity_uid,
        template_uid,
        activity_name,
        count(*),
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        count(DISTINCT assigned_team_uid),
        count(DISTINCT assigned_org_unit_uid),
        min(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END),
        max(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END),
        min(created_at)::date,
        max(created_at)::date
    FROM pivot.fact_wh_stocktake_hf_901
    GROUP BY 1, 2, 3, 4
    UNION ALL
    SELECT
        'fact_hf_return_904',
        activity_uid,
        template_uid,
        activity_name,
        count(*),
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        count(DISTINCT assigned_team_uid),
        count(DISTINCT assigned_org_unit_uid),
        min(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END),
        max(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END),
        min(created_at)::date,
        max(created_at)::date
    FROM pivot.fact_hf_return_904
    GROUP BY 1, 2, 3, 4
    UNION ALL
    SELECT
        'fact_wh_stocktake_901',
        activity_uid,
        template_uid,
        activity_name,
        count(*),
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        count(DISTINCT assigned_team_uid),
        count(DISTINCT assigned_org_unit_uid),
        min(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END),
        max(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END),
        min(created_at)::date,
        max(created_at)::date
    FROM pivot.fact_wh_stocktake_901
    GROUP BY 1, 2, 3, 4
    UNION ALL
    SELECT
        'fact_wh_team_receipt_902',
        activity_uid,
        template_uid,
        activity_name,
        count(*),
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        count(DISTINCT assigned_team_uid),
        count(DISTINCT assigned_org_unit_uid),
        min(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END),
        max(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END),
        min(created_at)::date,
        max(created_at)::date
    FROM pivot.fact_wh_team_receipt_902
    GROUP BY 1, 2, 3, 4
    UNION ALL
    SELECT
        'fact_wh_team_returns_904',
        activity_uid,
        template_uid,
        activity_name,
        count(*),
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        count(DISTINCT assigned_team_uid),
        count(DISTINCT assigned_org_unit_uid),
        min(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END),
        max(CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END),
        min(created_at)::date,
        max(created_at)::date
    FROM pivot.fact_wh_team_returns_904
    GROUP BY 1, 2, 3, 4
)
SELECT
    f.fact_table,
    f.rows,
    f.events,
    f.submissions,
    f.teams,
    f.org_units,
    f.min_business_date,
    f.max_business_date,
    f.min_created_date,
    f.max_created_date,
    f.activity_uid,
    a.code AS activity_code,
    a.disabled AS activity_disabled,
    p.uid AS project_uid,
    f.template_uid,
    dt.name AS template_name
FROM facts f
LEFT JOIN public.activity a
    ON a.uid = f.activity_uid
LEFT JOIN public.project p
    ON p.id = a.project_id
LEFT JOIN public.data_template dt
    ON dt.uid = f.template_uid
ORDER BY
    f.fact_table,
    f.rows DESC;

-- 3) Compact table profile for older/invoice-shaped tables.
WITH facts AS (
    SELECT
        'fact_disbursement_invoice_903' AS fact_table,
        activity_uid,
        template_uid,
        activity_name,
        count(*) AS rows,
        count(DISTINCT event_id) AS events,
        count(DISTINCT submission_uid) AS submissions,
        count(DISTINCT assigned_team_uid) AS teams,
        count(DISTINCT assigned_org_unit_uid) AS org_units,
        min(CASE WHEN dateonly ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN dateonly::date END) AS min_business_date,
        max(CASE WHEN dateonly ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN dateonly::date END) AS max_business_date,
        min(created_at)::date AS min_created_date,
        max(created_at)::date AS max_created_date
    FROM pivot.fact_disbursement_invoice_903
    GROUP BY 1, 2, 3, 4
    UNION ALL
    SELECT
        'fact_return_invoice_904',
        activity_uid,
        template_uid,
        activity_name,
        count(*),
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        count(DISTINCT assigned_team_uid),
        count(DISTINCT assigned_org_unit_uid),
        min(CASE WHEN dateonly ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN dateonly::date END),
        max(CASE WHEN dateonly ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN dateonly::date END),
        min(created_at)::date,
        max(created_at)::date
    FROM pivot.fact_return_invoice_904
    GROUP BY 1, 2, 3, 4
    UNION ALL
    SELECT
        'fact_facility_stock_reporting_801',
        activity_uid,
        template_uid,
        activity_name,
        count(*),
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        count(DISTINCT assigned_team_uid),
        count(DISTINCT assigned_org_unit_uid),
        min(CASE WHEN month ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN month::date END),
        max(CASE WHEN month ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN month::date END),
        min(created_at)::date,
        max(created_at)::date
    FROM pivot.fact_facility_stock_reporting_801
    GROUP BY 1, 2, 3, 4
    UNION ALL
    SELECT
        'fact_health_facility_supply_301',
        activity_uid,
        template_uid,
        activity_name,
        count(*),
        count(DISTINCT event_id),
        count(DISTINCT submission_uid),
        count(DISTINCT assigned_team_uid),
        count(DISTINCT assigned_org_unit_uid),
        min(CASE WHEN supply_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN supply_date::date END),
        max(CASE WHEN supply_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN supply_date::date END),
        min(created_at)::date,
        max(created_at)::date
    FROM pivot.fact_health_facility_supply_301
    GROUP BY 1, 2, 3, 4
)
SELECT
    f.fact_table,
    f.rows,
    f.events,
    f.submissions,
    f.teams,
    f.org_units,
    f.min_business_date,
    f.max_business_date,
    f.min_created_date,
    f.max_created_date,
    f.activity_uid,
    a.code AS activity_code,
    a.disabled AS activity_disabled,
    p.uid AS project_uid,
    f.template_uid,
    dt.name AS template_name
FROM facts f
LEFT JOIN public.activity a
    ON a.uid = f.activity_uid
LEFT JOIN public.project p
    ON p.id = a.project_id
LEFT JOIN public.data_template dt
    ON dt.uid = f.template_uid
ORDER BY
    f.fact_table,
    f.rows DESC;

-- 4) Freshness comparison for priority and known campaign/old lanes.
WITH template_map(fact_table, activity_uid, template_uid) AS (
    VALUES
        ('fact_hf_receipt_902', 'OKP7MWeEEZe', 'z0xxGWenaov'),
        ('fact_wh_stocktake_hf_901', 'c1bnCUk9Ywi', 'eKCIxhng48k'),
        ('fact_hf_receipt_902_campaign', 'JD0PHjVL1r5', 'z0xxGWenaov'),
        ('fact_wh_stocktake_901_campaign', 'JD0PHjVL1r5', 'QBVcGxiko2q'),
        ('fact_hf_return_904_campaign', 'JD0PHjVL1r5', 'm47cGQCkrKC'),
        ('fact_wh_team_receipt_902_campaign', 'JD0PHjVL1r5', 'KyX2QVNHAy5'),
        ('fact_wh_team_returns_904_campaign', 'JD0PHjVL1r5', 'PBPpagrcHRm'),
        ('fact_health_facility_supply_301_old', 'OKP7MWeEEZe', 'M3fdtzBSpn8')
),
pivot_events AS (
    SELECT 'fact_hf_receipt_902' AS fact_table, activity_uid, template_uid, event_id, created_at
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
    UNION ALL
    SELECT 'fact_wh_stocktake_hf_901', activity_uid, template_uid, event_id, created_at
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
    UNION ALL
    SELECT 'fact_hf_receipt_902_campaign', activity_uid, template_uid, event_id, created_at
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'JD0PHjVL1r5'
    UNION ALL
    SELECT 'fact_wh_stocktake_901_campaign', activity_uid, template_uid, event_id, created_at
    FROM pivot.fact_wh_stocktake_901
    WHERE activity_uid = 'JD0PHjVL1r5'
    UNION ALL
    SELECT 'fact_hf_return_904_campaign', activity_uid, template_uid, event_id, created_at
    FROM pivot.fact_hf_return_904
    WHERE activity_uid = 'JD0PHjVL1r5'
    UNION ALL
    SELECT 'fact_wh_team_receipt_902_campaign', activity_uid, template_uid, event_id, created_at
    FROM pivot.fact_wh_team_receipt_902
    WHERE activity_uid = 'JD0PHjVL1r5'
    UNION ALL
    SELECT 'fact_wh_team_returns_904_campaign', activity_uid, template_uid, event_id, created_at
    FROM pivot.fact_wh_team_returns_904
    WHERE activity_uid = 'JD0PHjVL1r5'
    UNION ALL
    SELECT 'fact_health_facility_supply_301_old', activity_uid, template_uid, event_id, created_at
    FROM pivot.fact_health_facility_supply_301
    WHERE activity_uid = 'OKP7MWeEEZe'
),
public_events AS (
    SELECT
        tm.fact_table,
        e.activity_uid,
        e.template_uid,
        e.event_id,
        e.created_at
    FROM template_map tm
    JOIN public.events e
        ON e.activity_uid = tm.activity_uid
       AND e.template_uid = tm.template_uid
),
pivot_counts AS (
    SELECT fact_table, count(DISTINCT event_id) AS pivot_events, max(created_at) AS pivot_max_created
    FROM pivot_events
    GROUP BY fact_table
),
public_counts AS (
    SELECT fact_table, count(DISTINCT event_id) AS public_events, max(created_at) AS public_max_created
    FROM public_events
    GROUP BY fact_table
),
public_missing AS (
    SELECT pue.fact_table, count(DISTINCT pue.event_id) AS public_missing_from_pivot
    FROM public_events pue
    LEFT JOIN pivot_events pe
        ON pe.fact_table = pue.fact_table
       AND pe.event_id = pue.event_id
    WHERE pe.event_id IS NULL
    GROUP BY pue.fact_table
),
pivot_missing AS (
    SELECT pe.fact_table, count(DISTINCT pe.event_id) AS pivot_missing_from_public
    FROM pivot_events pe
    LEFT JOIN public_events pue
        ON pue.fact_table = pe.fact_table
       AND pue.event_id = pe.event_id
    WHERE pue.event_id IS NULL
    GROUP BY pe.fact_table
)
SELECT
    tm.fact_table,
    COALESCE(pc.pivot_events, 0) AS pivot_events,
    COALESCE(puc.public_events, 0) AS public_events,
    COALESCE(pm.public_missing_from_pivot, 0) AS public_missing_from_pivot,
    COALESCE(pim.pivot_missing_from_public, 0) AS pivot_missing_from_public,
    pc.pivot_max_created,
    puc.public_max_created
FROM template_map tm
LEFT JOIN pivot_counts pc
    ON pc.fact_table = tm.fact_table
LEFT JOIN public_counts puc
    ON puc.fact_table = tm.fact_table
LEFT JOIN public_missing pm
    ON pm.fact_table = tm.fact_table
LEFT JOIN pivot_missing pim
    ON pim.fact_table = tm.fact_table
ORDER BY tm.fact_table;

-- 5) Priority regular lane grain and public relationship coverage.
WITH facts AS (
    SELECT
        'hf_receipt_regular' AS lane,
        event_id,
        submission_uid,
        tx_date,
        CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END AS business_date,
        category,
        category_uid,
        qty,
        assigned_team_uid,
        assigned_team_code,
        assigned_org_unit_uid,
        assigned_org_unit_code,
        assigned_assignment_uid,
        created_at,
        start_time,
        submission_creation_time
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
    UNION ALL
    SELECT
        'hf_stocktake_regular',
        event_id,
        submission_uid,
        tx_date,
        CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END,
        category,
        category_uid,
        qty,
        assigned_team_uid,
        assigned_team_code,
        assigned_org_unit_uid,
        assigned_org_unit_code,
        assigned_assignment_uid,
        created_at,
        start_time,
        submission_creation_time
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
),
per_submission AS (
    SELECT
        lane,
        submission_uid,
        count(*) AS rows_per_submission,
        count(DISTINCT category_uid) AS categories_per_submission,
        count(DISTINCT business_date) AS dates_per_submission,
        count(DISTINCT assigned_org_unit_uid) AS org_units_per_submission
    FROM facts
    GROUP BY lane, submission_uid
),
joined AS (
    SELECT
        f.*,
        a.id AS activity_id_match,
        t.id AS team_id_match,
        ass.id AS assignment_id_match,
        ou.id AS org_unit_id_match,
        e.event_id AS event_id_match,
        ds.id AS data_submission_id_match,
        ass.team_id AS assignment_team_id,
        ass.org_unit_id AS assignment_org_unit_id,
        t.id AS public_team_id,
        ou.id AS public_org_unit_id
    FROM facts f
    LEFT JOIN public.activity a
        ON a.uid = CASE
            WHEN f.lane = 'hf_receipt_regular' THEN 'OKP7MWeEEZe'
            ELSE 'c1bnCUk9Ywi'
        END
    LEFT JOIN public.team t
        ON t.uid = f.assigned_team_uid
    LEFT JOIN public.assignment ass
        ON ass.uid = f.assigned_assignment_uid
    LEFT JOIN public.org_unit ou
        ON ou.uid = f.assigned_org_unit_uid
    LEFT JOIN public.events e
        ON e.event_id = f.event_id
    LEFT JOIN public.data_submission ds
        ON ds.uid = f.submission_uid
)
SELECT
    j.lane,
    count(*) AS rows,
    count(DISTINCT event_id) AS events,
    count(DISTINCT j.submission_uid) AS submissions,
    count(DISTINCT j.assigned_team_uid) AS teams,
    count(DISTINCT j.assigned_org_unit_uid) AS org_units,
    count(DISTINCT j.category_uid) AS categories,
    min(business_date) AS min_business_date,
    max(business_date) AS max_business_date,
    percentile_cont(0.5) WITHIN GROUP (ORDER BY ps.rows_per_submission) AS median_rows_per_submission,
    max(ps.rows_per_submission) AS max_rows_per_submission,
    count(*) FILTER (WHERE activity_id_match IS NULL) AS rows_missing_activity,
    count(*) FILTER (WHERE team_id_match IS NULL) AS rows_missing_team,
    count(*) FILTER (WHERE assignment_id_match IS NULL) AS rows_missing_assignment,
    count(*) FILTER (WHERE org_unit_id_match IS NULL) AS rows_missing_org_unit,
    count(*) FILTER (WHERE event_id_match IS NULL) AS rows_missing_public_event,
    count(*) FILTER (WHERE data_submission_id_match IS NULL) AS rows_missing_submission,
    count(*) FILTER (
        WHERE assignment_id_match IS NOT NULL
          AND assignment_team_id IS DISTINCT FROM public_team_id
    ) AS assignment_team_mismatch_rows,
    count(*) FILTER (
        WHERE assignment_id_match IS NOT NULL
          AND assignment_org_unit_id IS DISTINCT FROM public_org_unit_id
    ) AS assignment_org_unit_mismatch_rows
FROM joined j
JOIN per_submission ps
    ON ps.lane = j.lane
   AND ps.submission_uid = j.submission_uid
GROUP BY j.lane
ORDER BY j.lane;

-- 6) Priority regular lane root/detail and date/quantity quality profile.
WITH facts AS (
    SELECT
        'hf_receipt_regular' AS lane,
        event_id,
        parent_event_id,
        category,
        qty,
        tx_date,
        CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END AS business_date,
        created_at,
        submission_uid
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
    UNION ALL
    SELECT
        'hf_stocktake_regular',
        event_id,
        parent_event_id,
        category,
        qty,
        tx_date,
        CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END,
        created_at,
        submission_uid
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
)
SELECT
    lane,
    CASE WHEN parent_event_id IS NULL THEN 'root' ELSE 'detail' END AS row_role,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    count(DISTINCT event_id) AS events,
    count(*) FILTER (WHERE category IS NULL) AS rows_without_category,
    count(*) FILTER (WHERE qty IS NULL) AS rows_without_qty,
    count(*) FILTER (WHERE business_date IS NULL) AS rows_without_parsed_date,
    count(*) FILTER (WHERE business_date > CURRENT_DATE) AS future_business_date_rows,
    count(*) FILTER (WHERE business_date < DATE '2025-01-01') AS pre_2025_business_date_rows,
    count(*) FILTER (
        WHERE business_date IS NOT NULL
          AND created_at IS NOT NULL
          AND abs(business_date - created_at::date) > 45
    ) AS business_created_gt_45d_rows
FROM facts
GROUP BY
    lane,
    CASE WHEN parent_event_id IS NULL THEN 'root' ELSE 'detail' END
ORDER BY lane, row_role;

-- 7) Priority regular lane commodity/category profile.
WITH categories AS (
    SELECT
        'hf_receipt_regular' AS lane,
        category,
        category_uid,
        count(*) AS rows,
        count(DISTINCT submission_uid) AS submissions,
        sum(qty) AS total_qty,
        min(qty) AS min_qty,
        max(qty) AS max_qty
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT
        'hf_stocktake_regular',
        category,
        category_uid,
        count(*),
        count(DISTINCT submission_uid),
        sum(qty),
        min(qty),
        max(qty)
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
    GROUP BY 1, 2, 3
)
SELECT
    lane,
    category,
    category_uid,
    rows,
    submissions,
    total_qty,
    min_qty,
    max_qty
FROM categories
ORDER BY lane, rows DESC, category;

-- 8) Priority regular lane root submissions by entered business month.
WITH root_submissions AS (
    SELECT
        'hf_receipt_regular' AS lane,
        submission_uid,
        assigned_org_unit_uid,
        CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END AS business_date,
        created_at::date AS created_date
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
      AND parent_event_id IS NULL
    UNION ALL
    SELECT
        'hf_stocktake_regular',
        submission_uid,
        assigned_org_unit_uid,
        CASE WHEN tx_date ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN tx_date::date END,
        created_at::date
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
      AND parent_event_id IS NULL
)
SELECT
    lane,
    date_trunc('month', business_date)::date AS business_month,
    count(*) AS root_submissions,
    count(DISTINCT assigned_org_unit_uid) AS org_units,
    min(created_date) AS min_created_date,
    max(created_date) AS max_created_date
FROM root_submissions
GROUP BY lane, date_trunc('month', business_date)::date
ORDER BY lane, business_month;

-- 9) Priority regular lane team/org-unit role profile.
WITH root_submissions AS (
    SELECT
        'hf_receipt_regular' AS lane,
        assigned_team_uid,
        assigned_team_code,
        assigned_org_unit_uid,
        assigned_org_unit_code,
        assigned_assignment_uid
    FROM pivot.fact_hf_receipt_902
    WHERE activity_uid = 'OKP7MWeEEZe'
      AND parent_event_id IS NULL
    UNION ALL
    SELECT
        'hf_stocktake_regular',
        assigned_team_uid,
        assigned_team_code,
        assigned_org_unit_uid,
        assigned_org_unit_code,
        assigned_assignment_uid
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE activity_uid = 'c1bnCUk9Ywi'
      AND parent_event_id IS NULL
),
joined AS (
    SELECT
        rs.*,
        ou.level AS org_unit_level,
        ass.deleted AS assignment_deleted
    FROM root_submissions rs
    LEFT JOIN public.org_unit ou
        ON ou.uid = rs.assigned_org_unit_uid
    LEFT JOIN public.assignment ass
        ON ass.uid = rs.assigned_assignment_uid
)
SELECT
    lane,
    org_unit_level,
    count(*) AS root_submissions,
    count(DISTINCT assigned_team_uid) AS teams,
    count(DISTINCT assigned_org_unit_uid) AS org_units,
    count(DISTINCT assigned_assignment_uid) AS assignments,
    count(*) FILTER (WHERE assigned_team_code = assigned_org_unit_code) AS rows_team_code_equals_org_unit_code,
    count(*) FILTER (WHERE COALESCE(assignment_deleted, false)) AS rows_deleted_assignment
FROM joined
GROUP BY lane, org_unit_level
ORDER BY lane, org_unit_level;
