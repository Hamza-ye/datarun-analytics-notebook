-- ITN visit fact (roadmap A4): one row per active ITNS2026 distribution submission (key submission_uid).
-- "fact" in the limited meaning of upstream/REFERENCE_LIST_LAYERING_CONTRACT.md: observed source-grain rows, not final
-- business truth. Plan values appear only as labels from the locality's share, never as measures.
-- Contract: activities/itn/ITN_OPERATIONAL_ANALYTICS_CONTRACT.md (Accepted source path, Observed rules).
-- Psql variables: src, tgt. Reads the source through step 15 only. Materialized so readers keep data during a concurrent refresh; the unique
-- index is the grain test. The build drops and recreates it while nothing reads it; once Superset or Excel read it,
-- a definition change becomes a planned migration (refreshes never drop it).
-- Column labels and descriptions: inputs/itn_column_descriptions.csv, set as comments by step 48.

\set ON_ERROR_STOP on
BEGIN;
SET LOCAL statement_timeout = '15min';
-- Hash joins suit these batch aggregations over millions of rows; the planner misjudges the small field lists and
-- would otherwise nest loops over the value rows (measured on the full-volume rehearsal).
SET LOCAL enable_nestloop = off;

DROP MATERIALIZED VIEW IF EXISTS :"tgt".itn_visit_fact CASCADE;
CREATE MATERIALIZED VIEW :"tgt".itn_visit_fact AS
WITH sub AS (  -- active distribution submissions of the activity
    SELECT * FROM :"tgt".itn_submission WHERE template_uid = 'Tcf3Ks9ZRpB'
),
root AS (  -- the form's own values
    SELECT submission_uid,
           max(value_text) FILTER (WHERE field = 'status') AS status,
           max(value_text) FILTER (WHERE field = 'workday') AS workday_raw,
           max(value_text) FILTER (WHERE field = 'completionstatus') AS completion_status,
           round(max(value_number) FILTER (WHERE field = 'completionpercentage'))::int AS completion_percentage,
           max(value_text) FILTER (WHERE field = 'notargetingreasons') AS notargeting_reason,
           max(value_text) FILTER (WHERE field = 'otherreasonfornotargeting') AS notargeting_other,
           max(value_text) FILTER (WHERE field = 'rescheduledto') AS rescheduled_to_raw,
           max(value_text) FILTER (WHERE field = 'mergedwithothervillage') AS merged_with,
           max(value_text) FILTER (WHERE field = 'targetedbyotherteamnum') AS other_team_num,
           max(value_text) FILTER (WHERE field = 'targetedbyotherteamname') AS other_team_name,
           max(value_text) FILTER (WHERE field = 'settlement') AS settlement
    FROM :"tgt".itn_submission_value
    WHERE template_uid = 'Tcf3Ks9ZRpB'
      AND field IN ('status', 'workday', 'completionstatus', 'completionpercentage', 'notargetingreasons',
                    'otherreasonfornotargeting', 'rescheduledto', 'mergedwithothervillage', 'targetedbyotherteamnum',
                    'targetedbyotherteamname', 'settlement')
    GROUP BY submission_uid
),
report AS (  -- what each report itself recorded: its household rows, people and nets (the household fact's rows)
    SELECT r.submission_uid, count(DISTINCT r.row_id) AS households,
           sum(round(v.value_number)) FILTER (WHERE v.field = 'householdnames.population') AS people,
           sum(round(v.value_number)) FILTER (WHERE v.field = 'householdnames.itns') AS nets
    FROM :"tgt".itn_submission_row r
    LEFT JOIN :"tgt".itn_submission_value v
      ON v.submission_uid = r.submission_uid AND v.row_id = r.row_id AND v.template_uid = 'Tcf3Ks9ZRpB'
     AND v.field IN ('householdnames.population', 'householdnames.itns')
    WHERE r.template_uid = 'Tcf3Ks9ZRpB'
    GROUP BY r.submission_uid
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
    SELECT DISTINCT ON (team_uid) team_uid, team_code, supervisor_team, officer_code, warehouse, team_user_names,
           supervisor_user_names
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
    coalesce(ta.team_code, sub.team_code) AS team_code,
    ta.team_user_names,
    ta.supervisor_team,
    ta.supervisor_user_names,
    ta.officer_code,
    ta.warehouse,
    -- the report's own numbers, then its place among the village's reports and the village's running total after it
    -- (counted reports only; training and tests keep their own sequence)
    coalesce(rp.households, 0) AS report_households,
    coalesce(rp.people, 0) AS report_people,
    coalesce(rp.nets, 0) AS report_nets,
    row_number() OVER village_reports AS report_no,
    sum(coalesce(rp.households, 0)) OVER village_reports AS so_far_households,
    sum(coalesce(rp.people, 0)) OVER village_reports AS so_far_people,
    sum(coalesce(rp.nets, 0)) OVER village_reports AS so_far_nets,
    round(sum(coalesce(rp.nets, 0)) OVER village_reports / nullif(pl.planned_nets, 0), 3) AS so_far_nets_of_plan,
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
    (sub.held_received_at IS NOT NULL) AS released_from_hold,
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
LEFT JOIN report rp ON rp.submission_uid = sub.submission_uid
LEFT JOIN picked ON picked.submission_uid = sub.submission_uid
LEFT JOIN ctx pl ON pl.assignment_uid = picked.share_assignment_uid
LEFT JOIN team_attr ta ON ta.team_uid = sub.team_uid
LEFT JOIN declared dc ON dc.submission_uid = sub.submission_uid
LEFT JOIN day1 d1 ON d1.phase = pl.phase
CROSS JOIN LATERAL (
    SELECT CASE WHEN root.workday_raw ~ '^[1-6]$' THEN root.workday_raw::smallint END AS workday
) wd
CROSS JOIN LATERAL (
    SELECT coalesce(sub.held_received_at, sub.saved_at) AS received_at,
           ((coalesce(sub.held_received_at, sub.saved_at) AT TIME ZONE 'UTC') AT TIME ZONE 'Asia/Aden')::date
               AS received_date
) rv
WINDOW village_reports AS (
    PARTITION BY picked.share_assignment_uid,
                 coalesce(dc.submission_uid IS NOT NULL OR rv.received_date < d1.distribution_date, false)
    ORDER BY wd.workday NULLS LAST, sub.finished_at, sub.submission_uid ROWS UNBOUNDED PRECEDING);

CREATE UNIQUE INDEX itn_visit_fact_submission_uid_key ON :"tgt".itn_visit_fact (submission_uid);
CREATE INDEX itn_visit_fact_locality_idx ON :"tgt".itn_visit_fact (locality_uid);
CREATE INDEX itn_visit_fact_team_day_idx ON :"tgt".itn_visit_fact (team_code, workday);

-- fresh statistics, so the builds that read it next plan with real row counts
ANALYZE :"tgt".itn_visit_fact;

COMMENT ON MATERIALIZED VIEW :"tgt".itn_visit_fact IS
  'ITN visit fact: one row per active ITNS2026 distribution submission (key submission_uid). "Fact" means observed '
  'source-grain rows, not final truth. Team columns are the submitting team (credit follows the record); place and '
  'plan columns are labels from the locality''s share (the submitting team''s own share, else the first one).';

-- A plain view over the materialized view, for Excel's Power Query (as for the other materialized views).
CREATE VIEW :"tgt".itn_visit_fact_v AS SELECT * FROM :"tgt".itn_visit_fact;
COMMENT ON VIEW :"tgt".itn_visit_fact_v IS
  'The rows of itn_visit_fact (one per report), as a plain view for Excel''s Power Query (roadmap B8).';

COMMIT;
