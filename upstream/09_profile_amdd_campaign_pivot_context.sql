-- Profile AMDD campaign pivot context as provenance/compatibility evidence.
--
-- Read-only except for temporary tables. This profile checks whether pivot
-- facts expose any missed assumptions before AMDD inventory/accountability
-- input profiling begins.
--
-- Contract boundary:
-- - durable source authority remains public metadata + active data_submission
--   + events + tall_canonical;
-- - pivot.* is used only for field discovery, normalized label context,
--   compatibility checks, and possible drift/lag detection;
-- - no target list, holder role, product unit, inventory sign, or stock effect
--   may be accepted from a pivot table by this script.

\pset null 'NULL'
\pset pager off

DROP TABLE IF EXISTS amdd_pivot_target_template;
CREATE TEMP TABLE amdd_pivot_target_template (
    template_uid text PRIMARY KEY,
    template_code text NOT NULL,
    pivot_table text,
    current_amdd_handling text NOT NULL
);

INSERT INTO amdd_pivot_target_template (
    template_uid,
    template_code,
    pivot_table,
    current_amdd_handling
)
VALUES
    ('z0xxGWenaov', 'hf_receipt_902', 'fact_hf_receipt_902',
        'active_amdd_observed_status_input'),
    ('m47cGQCkrKC', 'hf_return_904', 'fact_hf_return_904',
        'active_amdd_observed_status_input'),
    ('QBVcGxiko2q', 'wh_stocktake_901', 'fact_wh_stocktake_901',
        'active_amdd_observed_status_input'),
    ('eKCIxhng48k', 'wh_stocktake_hf_901', 'fact_wh_stocktake_hf_901',
        'routine_hf_stocktake_template_not_amdd_input'),
    ('KyX2QVNHAy5', 'wh_team_receipt_902', 'fact_wh_team_receipt_902',
        'active_amdd_observed_status_input'),
    ('PBPpagrcHRm', 'wh_team_returns_904', 'fact_wh_team_returns_904',
        'active_amdd_observed_status_input'),
    ('TL8aYAW2SkP', 'disbursement_invoice_903',
        'fact_disbursement_invoice_903', 'parked_middle_context'),
    ('c8cIacTgINs', 'inbound_receipt_902', 'fact_inbound_receipt_902',
        'parked_middle_context'),
    ('liQui5RJ2Lh', 'stock_transfer_905', 'fact_stock_transfer_905',
        'parked_middle_context');

\echo '1) Template dictionary and pivot availability'
SELECT
    t.template_code,
    t.template_uid,
    dt.name AS template_name,
    t.pivot_table,
    to_regclass(format('pivot.%I', t.pivot_table)) IS NOT NULL
        AS pivot_exists,
    t.current_amdd_handling
FROM amdd_pivot_target_template t
LEFT JOIN public.data_template dt
    ON dt.uid = t.template_uid
ORDER BY t.template_code;

\echo '2) AMDD activity assignment/submission/event footprint by target template'
WITH amdd AS (
    SELECT id AS activity_id, uid AS activity_uid
    FROM public.activity
    WHERE uid = 'JD0PHjVL1r5'
),
assignment_form AS (
    SELECT
        t.template_uid,
        count(*) AS assignment_rows,
        count(*) FILTER (
            WHERE COALESCE(ass.deleted, false) = false
              AND ass.deleted_at IS NULL
        ) AS active_assignment_rows,
        count(DISTINCT ass.team_id) AS assignment_teams,
        count(DISTINCT ass.org_unit_id) AS assignment_org_units
    FROM amdd a
    JOIN public.assignment ass
        ON ass.activity_id = a.activity_id
    JOIN amdd_pivot_target_template t
        ON COALESCE(NULLIF(ass.forms, '')::jsonb, '[]'::jsonb)
           ? t.template_uid
    GROUP BY t.template_uid
),
submission AS (
    SELECT
        ds.template_uid,
        count(*) AS submissions,
        count(*) FILTER (
            WHERE COALESCE(ds.deleted, false) = false
              AND ds.deleted_at IS NULL
        ) AS active_submissions,
        count(DISTINCT ds.assignment_uid) FILTER (
            WHERE COALESCE(ds.deleted, false) = false
              AND ds.deleted_at IS NULL
        ) AS active_submission_assignments,
        count(DISTINCT ds.team_uid) FILTER (
            WHERE COALESCE(ds.deleted, false) = false
              AND ds.deleted_at IS NULL
        ) AS active_submission_teams,
        count(DISTINCT ds.org_unit_uid) FILTER (
            WHERE COALESCE(ds.deleted, false) = false
              AND ds.deleted_at IS NULL
        ) AS active_submission_org_units
    FROM amdd a
    JOIN public.data_submission ds
        ON ds.activity_uid = a.activity_uid
    JOIN amdd_pivot_target_template t
        ON t.template_uid = ds.template_uid
    GROUP BY ds.template_uid
),
event AS (
    SELECT
        ds.template_uid,
        count(DISTINCT e.event_id) AS active_events,
        count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NULL)
            AS active_root_events,
        count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NOT NULL)
            AS active_detail_events
    FROM amdd a
    JOIN public.data_submission ds
        ON ds.activity_uid = a.activity_uid
    JOIN amdd_pivot_target_template t
        ON t.template_uid = ds.template_uid
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.deleted_at IS NULL
    WHERE COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
    GROUP BY ds.template_uid
)
SELECT
    t.template_code,
    t.current_amdd_handling,
    COALESCE(af.assignment_rows, 0) AS amdd_assignment_rows,
    COALESCE(af.active_assignment_rows, 0) AS amdd_active_assignment_rows,
    COALESCE(af.assignment_teams, 0) AS amdd_assignment_teams,
    COALESCE(af.assignment_org_units, 0) AS amdd_assignment_org_units,
    COALESCE(s.submissions, 0) AS amdd_submissions,
    COALESCE(s.active_submissions, 0) AS amdd_active_submissions,
    COALESCE(s.active_submission_assignments, 0)
        AS amdd_active_submission_assignments,
    COALESCE(s.active_submission_teams, 0) AS amdd_active_submission_teams,
    COALESCE(s.active_submission_org_units, 0)
        AS amdd_active_submission_org_units,
    COALESCE(e.active_events, 0) AS amdd_active_events,
    COALESCE(e.active_root_events, 0) AS amdd_active_root_events,
    COALESCE(e.active_detail_events, 0) AS amdd_active_detail_events
FROM amdd_pivot_target_template t
LEFT JOIN assignment_form af
    ON af.template_uid = t.template_uid
LEFT JOIN submission s
    ON s.template_uid = t.template_uid
LEFT JOIN event e
    ON e.template_uid = t.template_uid
ORDER BY t.template_code;

\echo '3) Canonical fields and pivot-compatible output names'
SELECT
    t.template_code,
    ce.safe_name,
    ce.semantic_type,
    ce.parent_repeat_id IS NOT NULL AS in_repeat,
    COALESCE(cec.safe_name_override, cec.safe_name) AS pivot_output_name,
    count(tc.*) FILTER (
        WHERE ds.activity_uid = 'JD0PHjVL1r5'
          AND COALESCE(ds.deleted, false) = false
          AND ds.deleted_at IS NULL
    ) AS amdd_tall_value_rows
FROM amdd_pivot_target_template t
JOIN public.canonical_element ce
    ON ce.template_uid = t.template_uid
LEFT JOIN public.canonical_element_config cec
    ON cec.canonical_element_id = ce.id
   AND COALESCE(cec.disabled, false) = false
LEFT JOIN public.tall_canonical tc
    ON tc.template_uid = t.template_uid
   AND tc.canonical_element_id = ce.id
LEFT JOIN public.data_submission ds
    ON ds.uid = tc.submission_uid
   AND ds.activity_uid = tc.activity_uid
   AND ds.template_uid = tc.template_uid
WHERE ce.safe_name IN (
        'wh_category',
        'wh_category_hf',
        'wh_quantity',
        'consumed_quantity',
        'wh_uom',
        'wh_entry_type',
        'wh_expirydate',
        'expiry_date',
        'date',
        'tx_date',
        'team'
    )
   OR ce.semantic_type IN ('Team', 'OrgUnit', 'Repeat')
GROUP BY
    t.template_code,
    ce.safe_name,
    ce.semantic_type,
    ce.parent_repeat_id,
    COALESCE(cec.safe_name_override, cec.safe_name)
ORDER BY t.template_code, ce.safe_name;

\echo '4) Pivot row count compared to AMDD active public events'
DROP TABLE IF EXISTS amdd_pivot_count;
CREATE TEMP TABLE amdd_pivot_count (
    template_uid text NOT NULL,
    template_code text NOT NULL,
    pivot_table text,
    pivot_exists boolean NOT NULL,
    pivot_rows_total bigint,
    pivot_rows_amdd bigint,
    pivot_rows_amdd_active bigint,
    pivot_submission_uids_amdd bigint,
    pivot_event_ids_amdd bigint
);

DO $$
DECLARE
    r record;
    has_deleted_at boolean;
    amdd_filter text;
    active_filter text;
    pivot_rows_total bigint;
    pivot_rows_amdd bigint;
    pivot_rows_amdd_active bigint;
    pivot_submission_uids_amdd bigint;
    pivot_event_ids_amdd bigint;
BEGIN
    FOR r IN SELECT * FROM amdd_pivot_target_template LOOP
        IF to_regclass(format('pivot.%I', r.pivot_table)) IS NULL THEN
            INSERT INTO amdd_pivot_count (
                template_uid,
                template_code,
                pivot_table,
                pivot_exists
            )
            VALUES (r.template_uid, r.template_code, r.pivot_table, false);
        ELSE
            SELECT EXISTS (
                SELECT 1
                FROM information_schema.columns
                WHERE table_schema = 'pivot'
                  AND table_name = r.pivot_table
                  AND column_name = 'deleted_at'
            )
            INTO has_deleted_at;

            amdd_filter := format('activity_uid = %L', 'JD0PHjVL1r5');
            active_filter := amdd_filter
                || CASE WHEN has_deleted_at THEN ' AND deleted_at IS NULL'
                        ELSE '' END;

            EXECUTE format(
                'SELECT count(*), '
                || 'count(*) FILTER (WHERE %s), '
                || 'count(*) FILTER (WHERE %s), '
                || 'count(DISTINCT submission_uid) FILTER (WHERE %s), '
                || 'count(DISTINCT event_id) FILTER (WHERE %s) '
                || 'FROM pivot.%I',
                amdd_filter,
                active_filter,
                active_filter,
                active_filter,
                r.pivot_table
            )
            INTO
                pivot_rows_total,
                pivot_rows_amdd,
                pivot_rows_amdd_active,
                pivot_submission_uids_amdd,
                pivot_event_ids_amdd;

            INSERT INTO amdd_pivot_count (
                template_uid,
                template_code,
                pivot_table,
                pivot_exists,
                pivot_rows_total,
                pivot_rows_amdd,
                pivot_rows_amdd_active,
                pivot_submission_uids_amdd,
                pivot_event_ids_amdd
            )
            VALUES (
                r.template_uid,
                r.template_code,
                r.pivot_table,
                true,
                pivot_rows_total,
                pivot_rows_amdd,
                pivot_rows_amdd_active,
                pivot_submission_uids_amdd,
                pivot_event_ids_amdd
            );
        END IF;
    END LOOP;
END $$;

WITH public_events AS (
    SELECT
        ds.template_uid,
        count(DISTINCT e.event_id) AS public_active_events,
        count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NULL)
            AS public_active_root_events,
        count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NOT NULL)
            AS public_active_detail_events,
        count(DISTINCT ds.uid) AS public_active_submissions
    FROM public.data_submission ds
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.deleted_at IS NULL
    JOIN amdd_pivot_target_template t
        ON t.template_uid = ds.template_uid
    WHERE ds.activity_uid = 'JD0PHjVL1r5'
      AND COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
    GROUP BY ds.template_uid
)
SELECT
    pc.template_code,
    pc.pivot_table,
    pc.pivot_exists,
    pc.pivot_rows_total,
    pc.pivot_rows_amdd_active,
    pc.pivot_submission_uids_amdd,
    pc.pivot_event_ids_amdd,
    COALESCE(pe.public_active_submissions, 0) AS public_active_submissions,
    COALESCE(pe.public_active_events, 0) AS public_active_events,
    COALESCE(pe.public_active_root_events, 0) AS public_active_root_events,
    COALESCE(pe.public_active_detail_events, 0) AS public_active_detail_events,
    CASE
        WHEN NOT pc.pivot_exists THEN NULL
        ELSE COALESCE(pe.public_active_events, 0)
             - COALESCE(pc.pivot_event_ids_amdd, 0)
    END AS public_minus_pivot_event_ids
FROM amdd_pivot_count pc
LEFT JOIN public_events pe
    ON pe.template_uid = pc.template_uid
ORDER BY pc.template_code;

\echo '5) Pivot AMDD category/quantity summary'
DROP TABLE IF EXISTS amdd_pivot_category_summary;
CREATE TEMP TABLE amdd_pivot_category_summary (
    template_code text NOT NULL,
    pivot_table text NOT NULL,
    source_category_value text,
    source_category_uid text,
    rows bigint,
    submissions bigint,
    quantity_sum numeric,
    rows_with_quantity bigint,
    rows_without_quantity bigint,
    distinct_uom_values bigint
);

DO $$
DECLARE
    r record;
    category_col text;
    category_uid_col text;
    qty_col text;
    uom_col text;
    has_deleted_at boolean;
    active_filter text;
BEGIN
    FOR r IN SELECT * FROM amdd_pivot_target_template LOOP
        IF to_regclass(format('pivot.%I', r.pivot_table)) IS NULL THEN
            CONTINUE;
        END IF;

        SELECT column_name
        INTO category_col
        FROM information_schema.columns
        WHERE table_schema = 'pivot'
          AND table_name = r.pivot_table
          AND column_name IN ('category', 'wh_category')
        ORDER BY CASE column_name WHEN 'category' THEN 1 ELSE 2 END
        LIMIT 1;

        SELECT column_name
        INTO category_uid_col
        FROM information_schema.columns
        WHERE table_schema = 'pivot'
          AND table_name = r.pivot_table
          AND column_name IN ('category_uid', 'wh_category_uid')
        ORDER BY CASE column_name WHEN 'category_uid' THEN 1 ELSE 2 END
        LIMIT 1;

        SELECT column_name
        INTO qty_col
        FROM information_schema.columns
        WHERE table_schema = 'pivot'
          AND table_name = r.pivot_table
          AND column_name IN ('qty', 'wh_quantity')
        ORDER BY CASE column_name WHEN 'qty' THEN 1 ELSE 2 END
        LIMIT 1;

        SELECT column_name
        INTO uom_col
        FROM information_schema.columns
        WHERE table_schema = 'pivot'
          AND table_name = r.pivot_table
          AND column_name IN ('wh_uom', 'uom')
        ORDER BY column_name
        LIMIT 1;

        SELECT EXISTS (
            SELECT 1
            FROM information_schema.columns
            WHERE table_schema = 'pivot'
              AND table_name = r.pivot_table
              AND column_name = 'deleted_at'
        )
        INTO has_deleted_at;

        IF category_col IS NULL OR qty_col IS NULL THEN
            CONTINUE;
        END IF;

        active_filter := format('activity_uid = %L', 'JD0PHjVL1r5')
            || CASE WHEN has_deleted_at THEN ' AND deleted_at IS NULL'
                    ELSE '' END;

        EXECUTE format(
            'INSERT INTO amdd_pivot_category_summary '
            || 'SELECT %L, %L, %I::text, %s, count(*), '
            || 'count(DISTINCT submission_uid), sum(%I), '
            || 'count(*) FILTER (WHERE %I IS NOT NULL), '
            || 'count(*) FILTER (WHERE %I IS NULL), '
            || '%s '
            || 'FROM pivot.%I '
            || 'WHERE %s '
            || 'GROUP BY %I, %s',
            r.template_code,
            r.pivot_table,
            category_col,
            CASE
                WHEN category_uid_col IS NULL THEN 'NULL::text'
                ELSE format('%I::text', category_uid_col)
            END,
            qty_col,
            qty_col,
            qty_col,
            CASE
                WHEN uom_col IS NULL THEN '0::bigint'
                ELSE format('count(DISTINCT %I::text)', uom_col)
            END,
            r.pivot_table,
            active_filter,
            category_col,
            CASE
                WHEN category_uid_col IS NULL THEN 'NULL::text'
                ELSE format('%I::text', category_uid_col)
            END
        );
    END LOOP;
END $$;

SELECT *
FROM amdd_pivot_category_summary
ORDER BY template_code, source_category_value;

\echo '6) Pivot AMDD assignment/team/org-unit context summary'
DROP TABLE IF EXISTS amdd_pivot_assignment_context_summary;
CREATE TEMP TABLE amdd_pivot_assignment_context_summary (
    template_code text NOT NULL,
    pivot_table text NOT NULL,
    rows bigint,
    submissions bigint,
    assignments bigint,
    assigned_teams bigint,
    assigned_team_codes bigint,
    assigned_org_units bigint,
    assigned_org_unit_codes bigint,
    detail_event_rows bigint,
    root_event_rows bigint
);

DO $$
DECLARE
    r record;
    has_deleted_at boolean;
    active_filter text;
BEGIN
    FOR r IN SELECT * FROM amdd_pivot_target_template LOOP
        IF to_regclass(format('pivot.%I', r.pivot_table)) IS NULL THEN
            CONTINUE;
        END IF;

        SELECT EXISTS (
            SELECT 1
            FROM information_schema.columns
            WHERE table_schema = 'pivot'
              AND table_name = r.pivot_table
              AND column_name = 'deleted_at'
        )
        INTO has_deleted_at;

        active_filter := format('activity_uid = %L', 'JD0PHjVL1r5')
            || CASE WHEN has_deleted_at THEN ' AND deleted_at IS NULL'
                    ELSE '' END;

        EXECUTE format(
            'INSERT INTO amdd_pivot_assignment_context_summary '
            || 'SELECT %L, %L, count(*), count(DISTINCT submission_uid), '
            || 'count(DISTINCT assigned_assignment_uid), '
            || 'count(DISTINCT assigned_team_uid), '
            || 'count(DISTINCT assigned_team_code), '
            || 'count(DISTINCT assigned_org_unit_uid), '
            || 'count(DISTINCT assigned_org_unit_code), '
            || 'count(*) FILTER (WHERE parent_event_id IS NOT NULL), '
            || 'count(*) FILTER (WHERE parent_event_id IS NULL) '
            || 'FROM pivot.%I '
            || 'WHERE %s',
            r.template_code,
            r.pivot_table,
            r.pivot_table,
            active_filter
        );
    END LOOP;
END $$;

SELECT *
FROM amdd_pivot_assignment_context_summary
ORDER BY template_code;

\echo '7) Team-field pivot context for wh_team_*'
SELECT
    'wh_team_receipt_902' AS template_code,
    assigned_team_code AS submitting_team_code,
    assigned_org_unit_code AS store_org_unit_code,
    assigned_org_unit_name AS store_org_unit_name,
    team_uid AS selected_team_uid,
    team AS selected_team_label,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    sum(qty) AS quantity_sum
FROM pivot.fact_wh_team_receipt_902
WHERE activity_uid = 'JD0PHjVL1r5'
  AND deleted_at IS NULL
GROUP BY
    assigned_team_code,
    assigned_org_unit_code,
    assigned_org_unit_name,
    team_uid,
    team
UNION ALL
SELECT
    'wh_team_returns_904' AS template_code,
    assigned_team_code AS submitting_team_code,
    assigned_org_unit_code AS store_org_unit_code,
    assigned_org_unit_name AS store_org_unit_name,
    team_uid AS selected_team_uid,
    team AS selected_team_label,
    count(*) AS rows,
    count(DISTINCT submission_uid) AS submissions,
    sum(qty) AS quantity_sum
FROM pivot.fact_wh_team_returns_904
WHERE activity_uid = 'JD0PHjVL1r5'
  AND deleted_at IS NULL
GROUP BY
    assigned_team_code,
    assigned_org_unit_code,
    assigned_org_unit_name,
    team_uid,
    team
ORDER BY template_code, submitting_team_code, selected_team_label;

\echo '8) wh_stocktake_hf_901 activity footprint outside AMDD'
WITH public_by_activity AS (
    SELECT
        ds.activity_uid,
        act.code AS activity_code,
        act.name AS activity_name,
        count(DISTINCT ds.uid) AS active_submissions,
        count(DISTINCT e.event_id) AS active_events,
        count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NULL)
            AS active_root_events,
        count(DISTINCT e.event_id) FILTER (WHERE e.parent_event_id IS NOT NULL)
            AS active_detail_events
    FROM public.data_submission ds
    JOIN public.activity act
        ON act.uid = ds.activity_uid
    JOIN public.events e
        ON e.submission_uid = ds.uid
       AND e.activity_uid = ds.activity_uid
       AND e.template_uid = ds.template_uid
       AND e.deleted_at IS NULL
    WHERE ds.template_uid = 'eKCIxhng48k'
      AND COALESCE(ds.deleted, false) = false
      AND ds.deleted_at IS NULL
    GROUP BY ds.activity_uid, act.code, act.name
),
pivot_by_activity AS (
    SELECT
        activity_uid,
        activity_name,
        count(DISTINCT submission_uid) AS pivot_submissions,
        count(DISTINCT event_id) AS pivot_events,
        count(*) AS pivot_rows
    FROM pivot.fact_wh_stocktake_hf_901
    WHERE deleted_at IS NULL
    GROUP BY activity_uid, activity_name
)
SELECT
    COALESCE(pba.activity_uid, piva.activity_uid) AS activity_uid,
    pba.activity_code,
    COALESCE(pba.activity_name, piva.activity_name) AS activity_name,
    COALESCE(pba.active_submissions, 0) AS public_active_submissions,
    COALESCE(pba.active_events, 0) AS public_active_events,
    COALESCE(pba.active_root_events, 0) AS public_active_root_events,
    COALESCE(pba.active_detail_events, 0) AS public_active_detail_events,
    COALESCE(piva.pivot_submissions, 0) AS pivot_submissions,
    COALESCE(piva.pivot_events, 0) AS pivot_events,
    COALESCE(piva.pivot_rows, 0) AS pivot_rows
FROM public_by_activity pba
FULL OUTER JOIN pivot_by_activity piva
    ON piva.activity_uid = pba.activity_uid
ORDER BY public_active_events DESC, pivot_events DESC, activity_uid;

\echo '9) Profile interpretation guardrails'
SELECT *
FROM (
    VALUES
        (
            'pivot_source_boundary',
            'Pivots are compatibility/provenance evidence only; public metadata, active submissions, events, and tall_canonical remain the source path.'
        ),
        (
            'wh_stocktake_hf_901_amdd_scope',
            'If section 2 shows zero AMDD assignments/submissions/events for wh_stocktake_hf_901, it is not part of the current AMDD surface.'
        ),
        (
            'stock_transfer_pivot',
            'If fact_stock_transfer_905 is absent, the parked stock_transfer_905 source question must start from public source tables, not pivot.'
        ),
        (
            'inventory_start',
            'Only current 53/54 observed/status surfaces may feed the AMDD inventory/accountability handoff unless a later contract revises that input list.'
        )
) AS v(guardrail, meaning);
