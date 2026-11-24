-- ITN visit fact (roadmap A4): one row per active ITNS2026 distribution submission (key submission_uid).
-- "fact" in the limited meaning of upstream/REFERENCE_LIST_LAYERING_CONTRACT.md: observed source-grain rows, not final
-- business truth. Plan values appear only as labels from the locality's share, never as measures.
-- Contract: activities/itn/ITN_OPERATIONAL_ANALYTICS_CONTRACT.md (Accepted source path, Observed rules).
-- Psql variables: src, tgt, activity_uid. Materialized so readers keep data during a concurrent refresh; the unique
-- index is the grain test. The build drops and recreates it while nothing reads it; once Superset or Excel read it,
-- a definition change becomes a planned migration (refreshes never drop it).

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
-- Hash joins suit these batch aggregations over millions of rows; the planner misjudges the small field lists and
-- would otherwise nest loops over the value rows (measured on the full-volume rehearsal).
SET LOCAL enable_nestloop = off;

DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_visit_fact CASCADE;
CREATE MATERIALIZED VIEW :"tgt".itn_visit_fact AS
WITH sub AS (  -- active distribution submissions of the activity
    SELECT ds.uid AS submission_uid, ds.template_uid, ds.template_version_uid, ds.template_version_no,
           ds.activity_uid, ds.assignment_uid, ds.team_uid, ds.team_code AS submitted_team_code, ds.org_unit_uid,
           ds.start_entry_time AS entered_at, ds.finished_entry_time AS finished_at, ds.created_date
    FROM :"src".data_submission ds
    WHERE ds.activity_uid = :'activity_uid'
      AND ds.template_uid = 'Tcf3Ks9ZRpB'
      AND NOT coalesce(ds.deleted, false)
      AND ds.deleted_at IS NULL
),
root_field AS (  -- root fields by exact canonical path: equality keeps the planner's row estimates sound
    SELECT ce.id, ce.canonical_path
    FROM :"src".canonical_element ce
    JOIN (VALUES ('status'), ('workday'), ('completionstatus'), ('completionpercentage'), ('notargetingreasons'),
                 ('otherreasonfornotargeting'), ('rescheduledto'), ('mergedwithothervillage'),
                 ('targetedbyotherteamnum'), ('targetedbyotherteamname'), ('settlement')) AS p(path)
      ON ce.canonical_path = p.path
    WHERE ce.template_uid = 'Tcf3Ks9ZRpB'
),
root AS (  -- root values from active events (platform contract's active value join)
    SELECT tc.submission_uid,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'status') AS status,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'workday') AS workday_raw,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'completionstatus') AS completion_status,
           round(max(tc.value_number) FILTER (WHERE f.canonical_path = 'completionpercentage'))::int
               AS completion_percentage,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'notargetingreasons') AS notargeting_reason,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'otherreasonfornotargeting') AS notargeting_other,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'rescheduledto') AS rescheduled_to_raw,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'mergedwithothervillage') AS merged_with,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'targetedbyotherteamnum') AS other_team_num,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'targetedbyotherteamname') AS other_team_name,
           max(tc.value_text) FILTER (WHERE f.canonical_path = 'settlement') AS settlement
    FROM :"src".tall_canonical tc
    JOIN root_field f ON f.id = tc.canonical_element_id
    JOIN :"src".events e
      ON e.event_id = tc.instance_key AND e.submission_uid = tc.submission_uid AND e.deleted_at IS NULL
    WHERE tc.template_uid = 'Tcf3Ks9ZRpB'
      AND tc.activity_uid = :'activity_uid'
      AND tc.submission_uid IN (SELECT submission_uid FROM sub)
    GROUP BY tc.submission_uid
),
held AS (  -- a released upload is saved again at release; its arrival time stays on the held row (contract, Timings)
    SELECT h.uid AS submission_uid, min(h.received_at AT TIME ZONE 'UTC') AS held_received_at
    FROM :"src".held_submission h
    WHERE h.activity_uid = :'activity_uid' AND h.state = 'RELEASED'
    GROUP BY h.uid
),
ctx AS (
    SELECT * FROM :"tgt".itn_assignment_context
),
share AS (  -- plan-carrying assignments; a split locality has several
    SELECT assignment_uid, locality_uid, team_uid,
           row_number() OVER (PARTITION BY locality_uid
                              ORDER BY planned_day NULLS LAST, assignment_created_at, assignment_uid) AS share_rank
    FROM ctx
    WHERE has_plan
),
first_share AS (
    SELECT locality_uid, assignment_uid FROM share WHERE share_rank = 1
),
team_share AS (
    SELECT DISTINCT ON (locality_uid, team_uid) locality_uid, team_uid, assignment_uid
    FROM share
    ORDER BY locality_uid, team_uid, share_rank
),
first_any AS (  -- a locality with no plan-carrying assignment: its first assignment stands as its share (as in B1)
    SELECT DISTINCT ON (locality_uid) locality_uid, assignment_uid
    FROM ctx
    ORDER BY locality_uid, planned_day NULLS LAST, assignment_created_at, assignment_uid
),
picked AS (  -- the submitting team's own share, else the locality's first share, else its first assignment
    SELECT sub.submission_uid, coalesce(ts.assignment_uid, fs.assignment_uid, fa.assignment_uid) AS share_assignment_uid
    FROM sub
    LEFT JOIN team_share ts ON ts.locality_uid = sub.org_unit_uid AND ts.team_uid = sub.team_uid
    LEFT JOIN first_share fs ON fs.locality_uid = sub.org_unit_uid
    LEFT JOIN first_any fa ON fa.locality_uid = sub.org_unit_uid
),
team_attr AS (  -- team-level labels of the submitting team
    SELECT DISTINCT ON (team_uid) team_uid, team_code, supervisor_team, officer_code, warehouse
    FROM ctx
    ORDER BY team_uid, assignment_uid
),
day1 AS (
    SELECT phase, distribution_date FROM :"tgt".itn_distribution_day WHERE day = 1
),
declared AS (
    SELECT scope AS submission_uid FROM :"tgt".itn_parameter WHERE parameter = 'declared_test'
)
SELECT
    sub.submission_uid,
    pl.phase,
    pl.governorate,
    pl.district,
    pl.subdistrict,
    pl.locality_code,
    pl.locality_name,
    pl.locality_uid,
    pl.team_code AS planned_team_code,
    pl.planned_day,
    pl.expected_end_day,
    picked.share_assignment_uid,
    coalesce(ta.team_code, sub.submitted_team_code) AS team_code,
    ta.supervisor_team,
    ta.officer_code,
    ta.warehouse,
    root.status,
    CASE upper(root.status)
        WHEN 'DONE' THEN 'done'
        WHEN 'IN_PROGRESS' THEN 'in progress'
        WHEN 'RESCHEDULED' THEN 'rescheduled'
        WHEN 'MERGED' THEN 'closed elsewhere'
        WHEN 'REASSIGNED' THEN 'closed elsewhere'
        WHEN 'CANCELLED' THEN 'not targeted'
        ELSE 'unmapped'
    END AS coverage_state,
    root.completion_status,
    root.completion_percentage,
    root.notargeting_reason,
    root.notargeting_other,
    CASE WHEN root.rescheduled_to_raw ~ '^[1-6]$' THEN root.rescheduled_to_raw::smallint END AS rescheduled_to,
    root.merged_with,
    root.other_team_num,
    root.other_team_name,
    root.settlement,
    wd.workday,
    sub.entered_at,
    sub.finished_at,
    rv.received_at,
    rv.received_date,
    round(extract(epoch FROM rv.received_at - sub.finished_at) / 3600.0, 2) AS late_hours,
    (rv.received_at < sub.finished_at) AS clock_warning,
    (wd.workday IS DISTINCT FROM pl.planned_day) AS different_day,
    coalesce(dc.submission_uid IS NOT NULL OR rv.received_date < d1.distribution_date, false) AS before_start,
    (held.submission_uid IS NOT NULL) AS released_from_hold,
    sub.template_uid,
    sub.template_version_uid,
    sub.template_version_no,
    (sub.template_version_no BETWEEN 30 AND 32) AS version_mapped,
    sub.activity_uid,
    sub.team_uid,
    sub.assignment_uid,
    sub.org_unit_uid,
    :'src'::text AS source_schema,
    now() AS built_at
FROM sub
LEFT JOIN root ON root.submission_uid = sub.submission_uid
LEFT JOIN held ON held.submission_uid = sub.submission_uid
LEFT JOIN picked ON picked.submission_uid = sub.submission_uid
LEFT JOIN ctx pl ON pl.assignment_uid = picked.share_assignment_uid
LEFT JOIN team_attr ta ON ta.team_uid = sub.team_uid
LEFT JOIN declared dc ON dc.submission_uid = sub.submission_uid
LEFT JOIN day1 d1 ON d1.phase = pl.phase
CROSS JOIN LATERAL (
    SELECT CASE WHEN root.workday_raw ~ '^[1-6]$' THEN root.workday_raw::smallint END AS workday
) wd
CROSS JOIN LATERAL (
    SELECT coalesce(held.held_received_at, sub.created_date) AS received_at,
           ((coalesce(held.held_received_at, sub.created_date) AT TIME ZONE 'UTC') AT TIME ZONE 'Asia/Aden')::date
               AS received_date
) rv;

CREATE UNIQUE INDEX itn_visit_fact_submission_uid_key ON :"tgt".itn_visit_fact (submission_uid);
CREATE INDEX itn_visit_fact_locality_idx ON :"tgt".itn_visit_fact (locality_uid);
CREATE INDEX itn_visit_fact_team_day_idx ON :"tgt".itn_visit_fact (team_code, workday);

COMMENT ON MATERIALIZED VIEW :"tgt".itn_visit_fact IS
  'ITN visit fact: one row per active ITNS2026 distribution submission (key submission_uid). "Fact" means observed '
  'source-grain rows, not final truth. Team columns are the submitting team (credit follows the record); place and '
  'plan columns are labels from the locality''s share (the submitting team''s own share, else the first one).';
COMMENT ON COLUMN :"tgt".itn_visit_fact.received_at IS
  'Server arrival time in UTC: data_submission.created_date, or held_submission.received_at for a released upload.';
COMMENT ON COLUMN :"tgt".itn_visit_fact.before_start IS
  'Received before its phase''s first distribution day (Yemen date), or declared a test in itn_parameter.';

COMMIT;
