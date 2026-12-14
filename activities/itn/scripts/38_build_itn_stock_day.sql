-- ITN stock by team and workday, and by warehouse pile and workday (roadmap C1, C2).
-- Each side of a comparison is first summed to the same grain, then set beside the other, never added (drilling
-- across; contract, Stock lines):
-- - itn_stock_team_day: the team's receipts, the warehouse's issues to it and returns from it, the nets it gave
--   households (its own counted rows), its running stock by each side, and the supervisor's daily matching report
--   (pBLU5LcKCVF) beside the computed figures;
-- - itn_stock_transfer: each ledger line with another party, paired where it matches the opposite line of another pile
--   (an OUT to other and an IN from other with equal nets, in the same phase, at most a day apart): a transfer between
--   the campaign's warehouses. An unpaired line is a flow with the outside, such as replenishment from a main
--   warehouse, or one whose counterpart was not recorded. Pairing uses the numbers, since names are typed by hand;
--   each line takes its closest partner, and a pair holds only when each is the other's first choice;
-- - itn_stock_warehouse_day: a supervisor's warehouse pile per workday: opening, IN, OUT and closing, flows with other
--   parties split into campaign transfers and outside flows, and the book balance (the latest opening count plus the
--   movements since) against the counted closing.
-- Declared tests are left out. Gaps are leads to check, not errors: either side can be the one that is wrong.
-- Column labels and descriptions: inputs/itn_column_descriptions.csv, set as comments by step 48.
-- Psql variables: src, tgt, activity_uid.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
SET LOCAL enable_nestloop = off;

DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_stock_team_day CASCADE;
DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_stock_warehouse_day CASCADE;
DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_stock_transfer CASCADE;

CREATE MATERIALIZED VIEW :"tgt".itn_stock_team_day AS
WITH stock AS (
    SELECT * FROM :"tgt".itn_stock_movement_fact WHERE NOT declared_test AND workday IS NOT NULL
),
team_side AS (  -- the team's own receipt lines
    SELECT team_uid, workday,
           sum(nets) FILTER (WHERE line_type = 'receive') AS received,
           sum(nets) FILTER (WHERE line_type = 'return') AS returned,
           count(*) FILTER (WHERE line_type = 'receive' AND uom = 'pale50itns') AS bales_received
    FROM stock WHERE form = 'team receipt' AND team_uid IS NOT NULL
    GROUP BY 1, 2
),
warehouse_side AS (  -- the warehouse ledger's lines naming the team
    SELECT team_uid, workday,
           sum(nets) FILTER (WHERE line_type = 'OUT') AS issued,
           sum(nets) FILTER (WHERE line_type = 'IN') AS taken_back
    FROM stock WHERE form = 'warehouse ledger' AND other_party = 'team' AND team_uid IS NOT NULL
    GROUP BY 1, 2
),
given AS (  -- nets the team gave households that workday: its own counted household rows
    SELECT team_uid, workday, count(*) AS households, sum(nets) AS nets_given
    FROM :"tgt".itn_household_fact
    WHERE NOT before_start AND workday IS NOT NULL AND team_uid IS NOT NULL
    GROUP BY 1, 2
),
msub AS (  -- the supervisor's daily matching reports
    SELECT ds.uid AS submission_uid, ds.team_uid AS reporter_team_uid, ds.created_date, ds.form_data
    FROM :"src".data_submission ds
    WHERE ds.activity_uid = :'activity_uid' AND ds.template_uid = 'pBLU5LcKCVF'
      AND NOT coalesce(ds.deleted, false) AND ds.deleted_at IS NULL
      AND ds.uid NOT IN (SELECT scope FROM :"tgt".itn_parameter WHERE parameter = 'declared_test')
),
mrows AS MATERIALIZED (  -- report rows still in each current payload
    SELECT msub.submission_uid, r ->> '_id' AS row_id
    FROM msub
    CROSS JOIN LATERAL (SELECT msub.form_data::jsonb -> 'dataReview' AS rows) x
    CROSS JOIN LATERAL jsonb_array_elements(CASE WHEN jsonb_typeof(x.rows) = 'array' THEN x.rows ELSE '[]' END) r
),
mfield AS (
    SELECT ce.id, ce.canonical_path
    FROM :"src".canonical_element ce
    JOIN (VALUES ('workday'), ('dataReview.teamnumber'), ('dataReview.itns_dispensed'), ('dataReview.itns_distributed'),
                 ('dataReview.itns_remainingrecords'), ('dataReview.itns_remainingactual'),
                 ('dataReview.itns_differences'), ('dataReview.instructionscompliance'),
                 ('dataReview.recordscleanliness')) AS p(path)
      ON ce.canonical_path = p.path
    WHERE ce.template_uid = 'pBLU5LcKCVF'
),
mval AS (
    SELECT tc.submission_uid, tc.instance_key, f.canonical_path, tc.value_text, tc.value_number, tc.value_ref_uid,
           (e.parent_event_id IS NOT NULL) AS in_repeat
    FROM :"src".tall_canonical tc
    JOIN mfield f ON f.id = tc.canonical_element_id
    JOIN :"src".events e
      ON e.event_id = tc.instance_key AND e.submission_uid = tc.submission_uid AND e.deleted_at IS NULL
    WHERE tc.activity_uid = :'activity_uid' AND tc.template_uid = 'pBLU5LcKCVF'
      AND tc.submission_uid IN (SELECT submission_uid FROM msub)
),
mreport AS (  -- one row per report row: the team it is about and the figures the supervisor reported
    SELECT v.submission_uid, v.instance_key AS row_id,
           max(v.value_ref_uid) FILTER (WHERE v.canonical_path = 'dataReview.teamnumber') AS team_uid,
           round(max(v.value_number) FILTER (WHERE v.canonical_path = 'dataReview.itns_dispensed'))::int AS reported_issued,
           round(max(v.value_number) FILTER (WHERE v.canonical_path = 'dataReview.itns_distributed'))::int
               AS reported_distributed,
           round(max(v.value_number) FILTER (WHERE v.canonical_path = 'dataReview.itns_remainingrecords'))::int
               AS reported_remaining_records,
           round(max(v.value_number) FILTER (WHERE v.canonical_path = 'dataReview.itns_remainingactual'))::int
               AS reported_remaining_actual,
           round(max(v.value_number) FILTER (WHERE v.canonical_path = 'dataReview.itns_differences'))::int
               AS reported_differences,
           max(v.value_text) FILTER (WHERE v.canonical_path = 'dataReview.instructionscompliance') AS instructions,
           max(v.value_text) FILTER (WHERE v.canonical_path = 'dataReview.recordscleanliness') AS cleanliness
    FROM mval v
    JOIN mrows r ON r.submission_uid = v.submission_uid AND r.row_id = v.instance_key
    WHERE v.in_repeat
    GROUP BY v.submission_uid, v.instance_key
),
matching AS (  -- the latest report row per team and workday
    SELECT DISTINCT ON (m.team_uid, w.workday) m.team_uid, w.workday, m.reported_issued, m.reported_distributed,
           m.reported_remaining_records, m.reported_remaining_actual, m.reported_differences,
           (m.instructions = 'yes') AS instructions_followed, (m.cleanliness = 'yes') AS records_clean,
           t.code AS reporter_team_code
    FROM mreport m
    JOIN msub s ON s.submission_uid = m.submission_uid
    JOIN (SELECT submission_uid, CASE WHEN max(value_text) ~ '^[1-6]$' THEN max(value_text)::smallint END AS workday
          FROM mval WHERE NOT in_repeat AND canonical_path = 'workday' GROUP BY 1) w ON w.submission_uid = m.submission_uid
    LEFT JOIN :"src".team t ON t.uid = s.reporter_team_uid
    WHERE m.team_uid IS NOT NULL AND w.workday IS NOT NULL
    ORDER BY m.team_uid, w.workday, s.created_date DESC, m.row_id DESC
),
days AS (
    SELECT team_uid, workday FROM team_side
    UNION SELECT team_uid, workday FROM warehouse_side
    UNION SELECT team_uid, workday FROM given
    UNION SELECT team_uid, workday FROM matching
),
team_label AS (  -- each field team's labels from its plan shares (the input interface)
    SELECT team_uid, min(team_code) AS team_code, min(phase) AS phase, min(supervisor_team) AS supervisor_team,
           min(officer_code) AS officer_code, min(warehouse) AS warehouse, min(team_user_names) AS team_user_names,
           min(supervisor_user_names) AS supervisor_user_names,
           mode() WITHIN GROUP (ORDER BY district) AS district
    FROM :"tgt".itn_assignment_context
    GROUP BY team_uid
),
joined AS (
    SELECT d.team_uid, d.workday,
           ts.received, ts.returned, ts.bales_received, ws.issued, ws.taken_back,
           g.households, coalesce(g.nets_given, 0) AS nets_given,
           m.reported_issued, m.reported_distributed, m.reported_remaining_records, m.reported_remaining_actual,
           m.reported_differences, m.instructions_followed, m.records_clean, m.reporter_team_code,
           (ts.team_uid IS NOT NULL) AS team_reported, (ws.team_uid IS NOT NULL) AS warehouse_reported
    FROM days d
    LEFT JOIN team_side ts ON ts.team_uid = d.team_uid AND ts.workday = d.workday
    LEFT JOIN warehouse_side ws ON ws.team_uid = d.team_uid AND ws.workday = d.workday
    LEFT JOIN given g ON g.team_uid = d.team_uid AND g.workday = d.workday
    LEFT JOIN matching m ON m.team_uid = d.team_uid AND m.workday = d.workday
),
sides AS (  -- whether each side recorded anything for the team: a side with no records gives no stock figure
    SELECT j.*, bool_or(j.team_reported) OVER (PARTITION BY j.team_uid) AS team_side_used,
           bool_or(j.warehouse_reported) OVER (PARTITION BY j.team_uid) AS warehouse_side_used
    FROM joined j
),
running AS (
    SELECT j.*,
           CASE WHEN j.team_side_used
                THEN sum(coalesce(j.received, 0) - coalesce(j.returned, 0) - j.nets_given)
                         OVER (PARTITION BY j.team_uid ORDER BY j.workday) END AS stock_by_receipts,
           CASE WHEN j.warehouse_side_used
                THEN sum(coalesce(j.issued, 0) - coalesce(j.taken_back, 0) - j.nets_given)
                         OVER (PARTITION BY j.team_uid ORDER BY j.workday) END AS stock_by_issue
    FROM sides j
)
SELECT
    r.team_uid,
    r.workday,
    tl.team_code,
    tl.team_user_names,
    tl.phase,
    tl.district,
    tl.supervisor_team,
    tl.supervisor_user_names,
    tl.officer_code,
    tl.warehouse,
    r.received,
    r.returned,
    r.bales_received,
    r.issued,
    r.taken_back,
    CASE WHEN r.team_reported AND r.warehouse_reported THEN 'both'
         WHEN r.team_reported THEN 'team only' WHEN r.warehouse_reported THEN 'warehouse only' END AS handover_sides,
    CASE WHEN r.team_reported AND r.warehouse_reported THEN coalesce(r.received, 0) - coalesce(r.issued, 0) END
        AS handover_gap,
    r.households,
    r.nets_given,
    r.stock_by_receipts,
    r.stock_by_issue,
    r.reported_issued,
    r.reported_distributed,
    r.reported_remaining_records,
    r.reported_remaining_actual,
    r.reported_differences,
    r.instructions_followed,
    r.records_clean,
    r.reporter_team_code,
    r.reported_issued - coalesce(r.issued, 0) AS issued_gap,
    r.reported_distributed - r.nets_given AS distributed_gap,
    r.reported_remaining_records - r.stock_by_issue AS remaining_gap,
    r.reported_remaining_actual - r.reported_remaining_records AS count_gap,
    coalesce(r.team_reported AND r.warehouse_reported AND coalesce(r.received, 0) <> coalesce(r.issued, 0), false)
        AS flag_handover_mismatch,
    coalesce(r.stock_by_receipts < 0 OR r.stock_by_issue < 0, false) AS flag_stock_negative,
    coalesce(r.reported_issued <> coalesce(r.issued, 0) OR r.reported_distributed <> r.nets_given
             OR r.reported_remaining_records <> r.stock_by_issue, false) AS flag_report_mismatch,
    :'src'::text AS source_schema,
    now() AS built_at
FROM running r
LEFT JOIN team_label tl ON tl.team_uid = r.team_uid;

CREATE UNIQUE INDEX itn_stock_team_day_key ON :"tgt".itn_stock_team_day (team_uid, workday);
CREATE INDEX itn_stock_team_day_officer_idx ON :"tgt".itn_stock_team_day (officer_code);

COMMENT ON MATERIALIZED VIEW :"tgt".itn_stock_team_day IS
  'ITN stock per field team and workday (key team_uid, workday): its receipts, the warehouse''s issues to it and '
  'returns from it, nets it gave households, running stock by each side, and the supervisor''s daily matching report '
  'beside the computed figures. Each side is summed first, then compared (contract, Stock lines).';

CREATE MATERIALIZED VIEW :"tgt".itn_stock_transfer AS
WITH other AS (  -- ledger lines whose counterparty is not one of the pile's teams
    SELECT line_id, submission_uid, warehouse_uid, warehouse, supervisor_team, phase, workday, line_type, nets,
           other_side_info
    FROM :"tgt".itn_stock_movement_fact
    WHERE form = 'warehouse ledger' AND NOT declared_test AND workday IS NOT NULL
      AND line_type IN ('IN', 'OUT') AND other_party IS DISTINCT FROM 'team' AND nets > 0
),
candidate AS (  -- an OUT at one pile and an IN at another: equal nets, same phase, at most a day apart
    SELECT o.line_id AS out_line_id, i.line_id AS in_line_id, abs(i.workday - o.workday) AS day_gap
    FROM other o
    JOIN other i
      ON o.line_type = 'OUT' AND i.line_type = 'IN' AND i.nets = o.nets AND i.phase IS NOT DISTINCT FROM o.phase
     AND abs(i.workday - o.workday) <= 1
     AND (i.warehouse_uid, i.supervisor_team) IS DISTINCT FROM (o.warehouse_uid, o.supervisor_team)
),
ranked AS (
    SELECT c.*,
           row_number() OVER (PARTITION BY c.out_line_id ORDER BY c.day_gap, c.in_line_id) AS out_choice,
           row_number() OVER (PARTITION BY c.in_line_id ORDER BY c.day_gap, c.out_line_id) AS in_choice
    FROM candidate c
),
paired AS (  -- each is the other's first choice
    SELECT out_line_id, in_line_id FROM ranked WHERE out_choice = 1 AND in_choice = 1
),
partner AS (
    SELECT out_line_id AS line_id, in_line_id AS partner_line_id FROM paired
    UNION ALL
    SELECT in_line_id, out_line_id FROM paired
)
SELECT
    x.line_id,
    x.submission_uid,
    x.line_type,
    x.phase,
    x.workday,
    x.warehouse_uid,
    x.warehouse,
    x.supervisor_team,
    x.nets,
    x.other_side_info,
    p.partner_line_id,
    y.warehouse AS partner_warehouse,
    y.supervisor_team AS partner_supervisor_team,
    y.workday AS partner_workday,
    (p.partner_line_id IS NOT NULL) AS campaign_transfer,
    :'src'::text AS source_schema,
    now() AS built_at
FROM other x
LEFT JOIN partner p ON p.line_id = x.line_id
LEFT JOIN other y ON y.line_id = p.partner_line_id;

CREATE UNIQUE INDEX itn_stock_transfer_line_key ON :"tgt".itn_stock_transfer (line_id);

COMMENT ON MATERIALIZED VIEW :"tgt".itn_stock_transfer IS
  'ITN ledger lines with other parties (key line_id), each paired where it matches the opposite line of another pile '
  '(equal nets, same phase, at most a day apart): a transfer between the campaign''s warehouses. Unpaired lines are '
  'flows with the outside, or ones whose counterpart was not recorded (contract, Stock lines).';

CREATE MATERIALIZED VIEW :"tgt".itn_stock_warehouse_day AS
WITH ledger AS (
    SELECT * FROM :"tgt".itn_stock_movement_fact
    WHERE form = 'warehouse ledger' AND NOT declared_test AND workday IS NOT NULL
),
day AS (
    SELECT warehouse_uid, supervisor_team, workday, min(warehouse) AS warehouse, min(warehouse_name) AS warehouse_name,
           min(phase) AS phase, min(officer_code) AS officer_code,
           sum(nets) FILTER (WHERE line_type = 'opening') AS opening,
           sum(nets) FILTER (WHERE line_type = 'IN' AND other_party = 'team') AS in_from_teams,
           sum(nets) FILTER (WHERE line_type = 'IN' AND other_party IS DISTINCT FROM 'team') AS in_from_other,
           sum(nets) FILTER (WHERE line_type = 'OUT' AND other_party = 'team') AS out_to_teams,
           sum(nets) FILTER (WHERE line_type = 'OUT' AND other_party IS DISTINCT FROM 'team') AS out_to_other,
           sum(nets) FILTER (WHERE line_type = 'IN' AND other_party IS DISTINCT FROM 'team'
                             AND line_id NOT IN (SELECT line_id FROM :"tgt".itn_stock_transfer WHERE campaign_transfer))
               AS in_from_outside,
           sum(nets) FILTER (WHERE line_type = 'OUT' AND other_party IS DISTINCT FROM 'team'
                             AND line_id NOT IN (SELECT line_id FROM :"tgt".itn_stock_transfer WHERE campaign_transfer))
               AS out_to_outside,
           sum(nets) FILTER (WHERE line_type = 'closing') AS closing
    FROM ledger
    GROUP BY warehouse_uid, supervisor_team, workday
),
run AS (  -- each opening count starts a run; the book balance carries the movements since it
    SELECT d.*,
           coalesce(d.in_from_teams, 0) + coalesce(d.in_from_other, 0) - coalesce(d.out_to_teams, 0)
               - coalesce(d.out_to_other, 0) AS net_movement,
           count(d.opening) OVER (PARTITION BY d.warehouse_uid, d.supervisor_team ORDER BY d.workday) AS run_no,
           lag(d.closing) OVER (PARTITION BY d.warehouse_uid, d.supervisor_team ORDER BY d.workday) AS previous_closing
    FROM day d
),
book AS (
    SELECT r.*,
           CASE WHEN r.run_no > 0
                THEN max(r.opening) OVER (PARTITION BY r.warehouse_uid, r.supervisor_team, r.run_no)
                     + sum(r.net_movement) OVER (PARTITION BY r.warehouse_uid, r.supervisor_team, r.run_no
                                                 ORDER BY r.workday) END AS book_balance
    FROM run r
)
SELECT
    b.warehouse_uid,
    b.supervisor_team,
    sn.supervisor_user_names,
    b.workday,
    b.phase,
    p.name AS district,
    b.warehouse,
    b.warehouse_name,
    b.officer_code,
    b.opening,
    b.in_from_teams,
    b.in_from_other,
    b.out_to_teams,
    b.out_to_other,
    b.in_from_outside,
    b.out_to_outside,
    b.closing,
    b.net_movement,
    b.book_balance,
    b.closing - b.book_balance AS count_gap,
    b.opening - b.previous_closing AS carry_gap,
    coalesce(b.closing IS NOT NULL AND b.book_balance IS NOT NULL AND b.closing <> b.book_balance, false)
        AS flag_count_mismatch,
    coalesce(b.opening IS NOT NULL AND b.previous_closing IS NOT NULL AND b.opening <> b.previous_closing, false)
        AS flag_carry_mismatch,
    :'src'::text AS source_schema,
    now() AS built_at
FROM book b
LEFT JOIN (SELECT supervisor_team, min(supervisor_user_names) AS supervisor_user_names
           FROM :"tgt".itn_assignment_context GROUP BY supervisor_team) sn ON sn.supervisor_team = b.supervisor_team
LEFT JOIN :"src".org_unit wh ON wh.uid = b.warehouse_uid
LEFT JOIN :"src".org_unit p ON p.id = wh.parent_id;

CREATE UNIQUE INDEX itn_stock_warehouse_day_key ON :"tgt".itn_stock_warehouse_day (warehouse_uid, supervisor_team, workday);
CREATE INDEX itn_stock_warehouse_day_officer_idx ON :"tgt".itn_stock_warehouse_day (officer_code);

COMMENT ON MATERIALIZED VIEW :"tgt".itn_stock_warehouse_day IS
  'ITN warehouse pile per supervisor and workday (key warehouse_uid, supervisor_team, workday): opening, IN, OUT and '
  'closing from the ledger, and the book balance (latest opening count plus movements since) against the counted '
  'closing (contract, Stock lines).';

COMMIT;
