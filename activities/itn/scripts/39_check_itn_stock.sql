-- Checks of the stock relations (roadmap C1, C2): the stock lines and the team and warehouse days. Integrity rows
-- stop the build; quality rows are listed. Read-only.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
CREATE TEMP TABLE itn_check (check_name text, severity text, failing bigint, sample text) ON COMMIT DROP;
CREATE TEMP TABLE stock ON COMMIT DROP AS SELECT * FROM :"tgt".itn_stock_movement_fact;

INSERT INTO itn_check
SELECT 'stock line key is unique', 'integrity', count(*), string_agg(line_id, ', ')
FROM (SELECT line_id FROM stock GROUP BY 1 HAVING count(*) > 1) x;

INSERT INTO itn_check
SELECT 'stock lines have a known line type', 'quality', count(*), string_agg(DISTINCT coalesce(line_type, '(empty)'), ', ')
FROM stock
WHERE NOT (form = 'team receipt' AND line_type IN ('receive', 'return'))
  AND NOT (form = 'warehouse ledger' AND line_type IN ('opening', 'IN', 'OUT', 'closing'));

INSERT INTO itn_check
SELECT 'stock lines have a quantity', 'quality', count(*), string_agg(line_id, ', ')
FROM stock WHERE nets IS NULL;

INSERT INTO itn_check
SELECT 'stock lines have a workday', 'quality', count(*), string_agg(submission_uid, ', ')
FROM stock WHERE workday IS NULL;

INSERT INTO itn_check
SELECT 'bale lines carry a barcode', 'quality', count(*), string_agg(line_id, ', ')
FROM stock WHERE form = 'team receipt' AND uom = 'pale50itns' AND nullif(btrim(barcode), '') IS NULL;

INSERT INTO itn_check  -- a bale received twice is a lead: a re-scan, a re-sent form, or a mislabelled bale
SELECT 'a bale received once', 'quality', count(*), string_agg(bale_id, ', ')
FROM (SELECT bale_id FROM stock
      WHERE form = 'team receipt' AND line_type = 'receive' AND bale_id IS NOT NULL
      GROUP BY bale_id HAVING count(*) > 1) x;

INSERT INTO itn_check  -- teams draw on one issue until it runs out and return nets on their last day (owner)
SELECT 'returns come on the team''s last day', 'quality', count(*),
       string_agg(DISTINCT coalesce(s.team_code, s.team_uid), ', ')
FROM stock s
LEFT JOIN (SELECT team_uid, max(expected_end_day) AS last_day FROM :"tgt".itn_assignment_context GROUP BY 1) c
       ON c.team_uid = s.team_uid
WHERE s.team_uid IS NOT NULL AND s.workday < coalesce(c.last_day, 6)
  AND ((s.form = 'team receipt' AND s.line_type = 'return')
       OR (s.form = 'warehouse ledger' AND s.line_type = 'IN' AND s.other_party = 'team'));

INSERT INTO itn_check
SELECT 'bale scans name one bale', 'quality', count(*), string_agg(DISTINCT left(barcode, 40), ', ')
FROM stock WHERE form = 'team receipt' AND uom = 'pale50itns' AND nullif(btrim(barcode), '') IS NOT NULL
  AND bale_id IS NULL;

INSERT INTO itn_check
SELECT 'ledger lines to or from a team name the team', 'quality', count(*), string_agg(line_id, ', ')
FROM stock WHERE form = 'warehouse ledger' AND other_party = 'team' AND team_code IS NULL;

INSERT INTO itn_check
SELECT 'stock lines whose team has a plan share', 'quality', count(*), string_agg(DISTINCT coalesce(team_code, team_uid), ', ')
FROM stock s
WHERE team_uid IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM :"tgt".itn_assignment_context c WHERE c.team_uid = s.team_uid);

INSERT INTO itn_check
SELECT 'team-day key is unique', 'integrity', count(*), string_agg(team_uid || ' ' || workday, ', ')
FROM (SELECT team_uid, workday FROM :"tgt".itn_stock_team_day GROUP BY 1, 2 HAVING count(*) > 1) x;

INSERT INTO itn_check
SELECT 'warehouse-day key is unique', 'integrity', count(*), string_agg(warehouse_uid || ' ' || workday, ', ')
FROM (SELECT warehouse_uid, supervisor_team, workday FROM :"tgt".itn_stock_warehouse_day
      GROUP BY 1, 2, 3 HAVING count(*) > 1) x;

INSERT INTO itn_check
SELECT 'team days where the two sides of the handover agree', 'quality', count(*) FILTER (WHERE flag_handover_mismatch),
       format('%s of %s team days with both sides', count(*) FILTER (WHERE flag_handover_mismatch),
              count(*) FILTER (WHERE handover_sides = 'both'))
FROM :"tgt".itn_stock_team_day;

INSERT INTO itn_check
SELECT 'team stock never below zero', 'quality', count(*) FILTER (WHERE flag_stock_negative),
       string_agg(DISTINCT team_code, ', ') FILTER (WHERE flag_stock_negative)
FROM :"tgt".itn_stock_team_day;

INSERT INTO itn_check
SELECT 'supervisor reports match the computed figures', 'quality', count(*) FILTER (WHERE flag_report_mismatch),
       format('%s of %s reported team days', count(*) FILTER (WHERE flag_report_mismatch),
              count(*) FILTER (WHERE reported_issued IS NOT NULL))
FROM :"tgt".itn_stock_team_day;

INSERT INTO itn_check
SELECT 'ledger lines with other parties pair as campaign transfers', 'quality', count(*) FILTER (WHERE NOT campaign_transfer),
       format('%s of %s lines unpaired (%s nets in, %s out)', count(*) FILTER (WHERE NOT campaign_transfer), count(*),
              coalesce(sum(nets) FILTER (WHERE NOT campaign_transfer AND line_type = 'IN'), 0),
              coalesce(sum(nets) FILTER (WHERE NOT campaign_transfer AND line_type = 'OUT'), 0))
FROM :"tgt".itn_stock_transfer;

INSERT INTO itn_check
SELECT 'warehouse closing counts meet the book balance', 'quality', count(*) FILTER (WHERE flag_count_mismatch),
       format('%s of %s closing counts', count(*) FILTER (WHERE flag_count_mismatch), count(closing))
FROM :"tgt".itn_stock_warehouse_day;

SELECT check_name, severity, failing, coalesce(left(sample, 200), '') AS sample FROM itn_check ORDER BY severity, check_name;

\echo 'Stock by phase: the team side, the warehouse side and the nets given'
SELECT phase, count(*) AS team_days, sum(received) AS received, sum(returned) AS returned, sum(issued) AS issued,
       sum(taken_back) AS taken_back, sum(nets_given) AS nets_given,
       count(*) FILTER (WHERE handover_sides = 'both') AS both_sides,
       count(*) FILTER (WHERE reported_issued IS NOT NULL) AS reported
FROM :"tgt".itn_stock_team_day GROUP BY ROLLUP (phase) ORDER BY phase NULLS LAST;

\echo 'Stock lines by form and line type'
SELECT form, line_type, count(*) AS lines, sum(nets) AS nets, count(DISTINCT submission_uid) AS submissions
FROM stock GROUP BY 1, 2 ORDER BY 1, 2;

DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM itn_check WHERE severity = 'integrity' AND failing > 0) THEN
        RAISE EXCEPTION 'ITN stock checks failed: see the integrity rows above';
    END IF;
END $$;
ROLLBACK;
