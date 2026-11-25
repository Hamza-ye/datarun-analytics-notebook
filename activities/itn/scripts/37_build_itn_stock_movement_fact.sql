-- ITN stock movement fact (roadmap C1): one row per active stock line of ITNS2026 (key line_id, the repeat row's id).
-- Two forms see each handover from its two sides (contract, Stock lines):
-- - oHpNiSgUOT4, the team leader's warehouse receipt: receive or return lines, one per bale (uom pale50itns, 50 nets)
--   or single net (uom itn), with the bale's barcode;
-- - A3Ao5Dsxyac version 3, the supervisor's warehouse ledger: opening and closing counts, and IN and OUT lines in
--   nets, OUT to a team (from_to = team, naming it) or to another party.
-- Lines that bring nets to their holder add (receive, IN) and lines that take them away subtract (return, OUT);
-- opening and closing are counts, kept apart with no signed quantity. The two sides of a handover are compared, never
-- added. "Fact" in the limited meaning of upstream/REFERENCE_LIST_LAYERING_CONTRACT.md: observed source-grain rows.
-- Stock lines carry the distribution workday they are for, so no date rule marks them as training; only submissions
-- the owner declares as tests are marked.
-- Column labels and descriptions: inputs/itn_column_descriptions.csv, set as comments by step 44.
-- Psql variables: src, tgt, activity_uid.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
SET LOCAL enable_nestloop = off;

DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_stock_movement_fact CASCADE;

CREATE MATERIALIZED VIEW :"tgt".itn_stock_movement_fact AS
WITH sub AS (
    SELECT ds.uid AS submission_uid, ds.template_uid, ds.template_version_no, ds.team_uid, ds.org_unit_uid,
           ds.created_date, ds.form_data
    FROM :"src".data_submission ds
    WHERE ds.activity_uid = :'activity_uid'
      AND ds.template_uid IN ('oHpNiSgUOT4', 'A3Ao5Dsxyac')
      AND NOT coalesce(ds.deleted, false)
      AND ds.deleted_at IS NULL
),
current_rows AS MATERIALIZED (  -- repeat rows still in each current payload (the repeats sit at its root)
    SELECT sub.submission_uid, r ->> '_id' AS line_id
    FROM sub
    CROSS JOIN LATERAL (SELECT sub.form_data::jsonb
                               -> CASE sub.template_uid WHEN 'oHpNiSgUOT4' THEN 'transactions' ELSE 'dtsitnsledger' END
                               AS rows) x
    CROSS JOIN LATERAL jsonb_array_elements(CASE WHEN jsonb_typeof(x.rows) = 'array' THEN x.rows ELSE '[]' END) r
),
field AS (  -- fields by exact template and canonical path
    SELECT ce.id, ce.canonical_path
    FROM :"src".canonical_element ce
    JOIN (VALUES ('oHpNiSgUOT4', 'workday'), ('oHpNiSgUOT4', 'transactions.barcode'),
                 ('oHpNiSgUOT4', 'transactions.transactiontype'), ('oHpNiSgUOT4', 'transactions.uom'),
                 ('A3Ao5Dsxyac', 'workday'), ('A3Ao5Dsxyac', 'dtsitnsledger.transaction'),
                 ('A3Ao5Dsxyac', 'dtsitnsledger.from_to'), ('A3Ao5Dsxyac', 'dtsitnsledger.team'),
                 ('A3Ao5Dsxyac', 'dtsitnsledger.othersideinfo'), ('A3Ao5Dsxyac', 'dtsitnsledger.itns_wh_quantity'))
         AS p(template_uid, path)
      ON ce.template_uid = p.template_uid AND ce.canonical_path = p.path
),
val AS (  -- active values (platform contract's active value join): the root on the root event, lines on repeat events
    SELECT tc.submission_uid, tc.instance_key, f.canonical_path, tc.value_text, tc.value_number, tc.value_ref_uid,
           (e.parent_event_id IS NOT NULL) AS in_repeat
    FROM :"src".tall_canonical tc
    JOIN field f ON f.id = tc.canonical_element_id
    JOIN :"src".events e
      ON e.event_id = tc.instance_key AND e.submission_uid = tc.submission_uid AND e.deleted_at IS NULL
    WHERE tc.activity_uid = :'activity_uid'
      AND tc.template_uid IN ('oHpNiSgUOT4', 'A3Ao5Dsxyac')
      AND tc.submission_uid IN (SELECT submission_uid FROM sub)
),
root AS (
    SELECT submission_uid, max(value_text) FILTER (WHERE canonical_path = 'workday') AS workday_raw
    FROM val WHERE NOT in_repeat
    GROUP BY submission_uid
),
line AS (
    SELECT submission_uid, instance_key AS line_id,
           max(value_text) FILTER (WHERE canonical_path = 'transactions.barcode') AS barcode,
           max(value_text) FILTER (WHERE canonical_path IN ('transactions.transactiontype',
                                                            'dtsitnsledger.transaction')) AS line_type,
           max(value_text) FILTER (WHERE canonical_path = 'transactions.uom') AS uom,
           max(value_text) FILTER (WHERE canonical_path = 'dtsitnsledger.from_to') AS from_to,
           max(value_ref_uid) FILTER (WHERE canonical_path = 'dtsitnsledger.team') AS line_team_uid,
           max(value_text) FILTER (WHERE canonical_path = 'dtsitnsledger.othersideinfo') AS other_side_info,
           round(max(value_number) FILTER (WHERE canonical_path = 'dtsitnsledger.itns_wh_quantity'))::int AS quantity
    FROM val WHERE in_repeat
    GROUP BY submission_uid, instance_key
),
held AS (  -- a released upload's arrival time stays on its held row (contract, Timings)
    SELECT h.uid AS submission_uid, min(h.received_at AT TIME ZONE 'UTC') AS held_received_at
    FROM :"src".held_submission h
    WHERE h.activity_uid = :'activity_uid' AND h.state = 'RELEASED'
    GROUP BY h.uid
),
team_label AS (  -- each field team's labels from its plan shares (the input interface)
    SELECT team_uid, min(team_code) AS team_code, min(phase) AS phase, min(supervisor_team) AS supervisor_team,
           min(officer_code) AS officer_code
    FROM :"tgt".itn_assignment_context
    GROUP BY team_uid
),
supervisor_label AS (  -- a supervisor team's phase and officer, from the field teams it manages
    SELECT supervisor_team, min(phase) AS phase, min(officer_code) AS officer_code
    FROM team_label
    GROUP BY supervisor_team
),
declared AS (
    SELECT scope AS submission_uid FROM :"tgt".itn_parameter WHERE parameter = 'declared_test'
),
lines AS (
    SELECT l.*, s.template_uid, s.template_version_no, s.team_uid AS reporter_team_uid, s.org_unit_uid,
           s.created_date, r.workday_raw,
           CASE s.template_uid WHEN 'oHpNiSgUOT4' THEN s.team_uid
                               WHEN 'A3Ao5Dsxyac' THEN CASE WHEN l.from_to = 'team' THEN l.line_team_uid END
           END AS team_uid,
           CASE WHEN s.template_uid = 'oHpNiSgUOT4'
                THEN CASE l.uom WHEN 'pale50itns' THEN 50 WHEN 'itn' THEN 1 END
                ELSE l.quantity END AS nets
    FROM line l
    JOIN current_rows cr ON cr.submission_uid = l.submission_uid AND cr.line_id = l.line_id
    JOIN sub s ON s.submission_uid = l.submission_uid
    LEFT JOIN root r ON r.submission_uid = l.submission_uid
)
SELECT
    x.line_id,
    x.submission_uid,
    CASE x.template_uid WHEN 'oHpNiSgUOT4' THEN 'team receipt' ELSE 'warehouse ledger' END AS form,
    x.template_version_no,
    coalesce(tl.phase, rl.phase, sl.phase) AS phase,
    CASE WHEN x.workday_raw ~ '^[1-6]$' THEN x.workday_raw::smallint END AS workday,
    coalesce(h.held_received_at, x.created_date) AS received_at,
    (coalesce(h.held_received_at, x.created_date) AT TIME ZONE 'UTC' AT TIME ZONE 'Asia/Aden')::date AS received_date,
    (h.submission_uid IS NOT NULL) AS released_from_hold,
    (d.submission_uid IS NOT NULL) AS declared_test,
    wh.code AS warehouse,
    wh.name AS warehouse_name,
    x.org_unit_uid AS warehouse_uid,
    rt.code AS reporter_team_code,
    CASE x.template_uid WHEN 'oHpNiSgUOT4' THEN 'team' ELSE 'warehouse' END AS holder,
    x.team_uid,
    coalesce(tl.team_code, CASE WHEN x.template_uid = 'oHpNiSgUOT4' THEN rt.code END) AS team_code,
    CASE x.template_uid WHEN 'oHpNiSgUOT4' THEN rl.supervisor_team ELSE rt.code END AS supervisor_team,
    coalesce(tl.officer_code, rl.officer_code, sl.officer_code) AS officer_code,
    x.line_type,
    CASE WHEN x.template_uid = 'oHpNiSgUOT4' THEN 'warehouse'
         WHEN x.line_type IN ('IN', 'OUT') THEN x.from_to END AS other_party,
    x.other_side_info,
    x.barcode,
    -- the bale the scan names: its SSCC (GS1 AI 00), or its GTIN with a serial (AI 01 and 21); a scan of product and
    -- batch alone names no single bale (itn015). The scanner's symbology prefix ]C1 is dropped.
    CASE WHEN regexp_replace(x.barcode, '^\]C1', '') ~ '^00\d{18}'
         THEN substr(regexp_replace(x.barcode, '^\]C1', ''), 1, 20)
         WHEN x.barcode ~ (chr(29) || '21') AND regexp_replace(x.barcode, '^\]C1', '') ~ '^01\d{14}'
         THEN substr(regexp_replace(x.barcode, '^\]C1', ''), 1, 16) || '|'
              || split_part(substring(x.barcode FROM chr(29) || '21(.*)$'), chr(29), 1)
    END AS bale_id,
    x.uom,
    x.nets,
    CASE WHEN x.line_type IN ('receive', 'IN') THEN x.nets
         WHEN x.line_type IN ('return', 'OUT') THEN -x.nets END AS signed_nets,
    (x.line_type IN ('opening', 'closing')) AS is_count,
    :'src'::text AS source_schema,
    now() AS built_at
FROM lines x
LEFT JOIN held h ON h.submission_uid = x.submission_uid
LEFT JOIN declared d ON d.submission_uid = x.submission_uid
LEFT JOIN :"src".org_unit wh ON wh.uid = x.org_unit_uid
LEFT JOIN :"src".team rt ON rt.uid = x.reporter_team_uid
LEFT JOIN team_label tl ON tl.team_uid = x.team_uid
LEFT JOIN team_label rl ON rl.team_uid = x.reporter_team_uid AND x.template_uid = 'oHpNiSgUOT4'
LEFT JOIN supervisor_label sl ON sl.supervisor_team = rt.code AND x.template_uid = 'A3Ao5Dsxyac';

CREATE UNIQUE INDEX itn_stock_movement_fact_line_key ON :"tgt".itn_stock_movement_fact (line_id);
CREATE INDEX itn_stock_movement_fact_team_day_idx ON :"tgt".itn_stock_movement_fact (team_uid, workday);
CREATE INDEX itn_stock_movement_fact_warehouse_idx ON :"tgt".itn_stock_movement_fact (warehouse_uid, workday);

-- fresh statistics, so the builds that read it next plan with real row counts
ANALYZE :"tgt".itn_stock_movement_fact;

COMMENT ON MATERIALIZED VIEW :"tgt".itn_stock_movement_fact IS
  'ITN stock lines, one per active line of the team receipt (oHpNiSgUOT4) and of the warehouse ledger (A3Ao5Dsxyac '
  'version 3) (key line_id). Receive and IN add to their holder, return and OUT subtract, opening and closing are '
  'counts. The two sides of a handover are compared, never added (contract, Stock lines).';

COMMIT;
