"""Link (stage 4) and conform (stage 5) the Dec 2023 household history to HOUSEHOLD_HISTORY_SCHEMA.md.

System of record (itn004): Access ITNSHajjaDec2023 — households (`houses`, one row per house_uuid) and
village reports (`mainhouse`, one row per report_uid) — with `excluded` as the review's removals. Reports and
households imported twice are kept once; the kept copy is preferred, and a row counts as removed only when
every copy is excluded. Links: the system database's reports (campaign 202312), the monitoring snapshot and
the 2026 Hajjah planning copy. The household locality is `ucode` (it matches the report; `ppcc` is kept raw).

Writes <OUT>/households.tsv and <OUT>/visits.tsv, and prints basic counts.

Requires duckdb. Usage: python conform_dec2023.py <EXTRACTED_ROOT> <OUT_DIR>
"""
import os
import sys

import duckdb

ROOT, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
ACC, SYS = 'ITNSHajjaDec2023/', 'nmcpsysdb_2024-07-30/'
MON = 'xlsx/legacy-manual-summarize-ملف متابعة الناموسيات حجة ديسمبر 2023/'
PLAN = 'xlsx/ملف التخطيط لحجة 2026 بيانات 2023/'
con = duckdb.connect()


def t(path):
    return (f"read_csv('{os.path.join(ROOT, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")


con.sql("CREATE MACRO i(x) AS TRY_CAST(TRY_CAST(x AS DOUBLE) AS BIGINT)")
con.sql(r"""CREATE MACRO ts(x) AS CASE WHEN regexp_matches(coalesce(x, ''), '^\d{4}[-/]\d{2}[-/]\d{2}[ T]\d{2}:\d{2}:\d{2}')
    THEN regexp_replace(x, '^(\d{4})[-/](\d{2})[-/](\d{2})[ T](\d{2}:\d{2}:\d{2}).*$', '\1-\2-\3 \4') END""")
con.sql(f"CREATE TABLE mh AS SELECT * FROM {t(ACC + 'mainhouse.tsv')}")
con.sql(f"CREATE TABLE ho AS SELECT * FROM {t(ACC + 'houses.tsv')}")
con.sql(f"CREATE TABLE sm AS SELECT _uuid, vcode, _src_row FROM {t(SYS + 'public.c_itns_kobo_main_team_staging.tsv')} WHERE campaign_code = '202312'")
con.sql(f"CREATE TABLE mo AS SELECT DISTINCT _uuid FROM {t(MON + 'raw-تقرير القرى.tsv')}")
con.sql(f"CREATE TABLE pl AS SELECT house_uuid, exclude, \"TARGETED\" AS targeted FROM {t(PLAN + 'على مستوى المنزل.tsv')}")

# one row per report and per household; the kept copy first; removed only when every copy is excluded
con.sql("""CREATE TABLE r1 AS SELECT * FROM (
             SELECT *, min(excluded) OVER (PARTITION BY report_uid) AS all_excluded, count(*) OVER (PARTITION BY report_uid) AS copies FROM mh)
           QUALIFY row_number() OVER (PARTITION BY report_uid ORDER BY excluded, i(_src_row)) = 1""")
con.sql("""CREATE TABLE h1 AS SELECT * FROM (
             SELECT *, count(*) OVER (PARTITION BY house_uuid) AS copies FROM ho)
           QUALIFY row_number() OVER (PARTITION BY house_uuid ORDER BY excluded, i(_src_row)) = 1""")

con.sql("""CREATE TABLE visits_base AS SELECT r.*,
    CASE WHEN r."Status" = 'full' THEN 'DONE'
         WHEN r."Status" = 'partial' THEN 'IN_PROGRESS'
         WHEN r."Status" = 'otherteam' THEN 'REASSIGNED'
         WHEN r."Status" = 'merged' THEN 'MERGED'
         WHEN r."Status" IN ('untargeted', 'deserted', 'nosuchname', 'stockout') THEN 'CANCELLED'
         WHEN r."Status" IS NULL AND r."Select the type of report" = 'not_targeting' THEN 'CANCELLED' END AS visit_status,
    CASE WHEN r."Status" = 'full' THEN 'FULL' END AS completion_status,
    TRY_CAST(regexp_extract(r.workday, '^(\\d)', 1) AS INTEGER) AS workday_num
    FROM r1 r""")
con.sql("""CREATE TABLE vb AS SELECT v.*,
    CASE WHEN v.visit_status <> 'CANCELLED' THEN NULL
         WHEN v."Status" = 'deserted' OR v.other_report_type = 'deserted' THEN 'DESERTED'
         WHEN v.other_report_type = 'displaced' THEN 'DISPLACED'
         WHEN v."Status" = 'nosuchname' THEN 'DOESNOTEXIST'
         WHEN v."Status" = 'stockout' OR v.other_report_type = 'otherreason' THEN 'OTHER' END AS notargeting_reason
    FROM visits_base v""")

con.sql("""CREATE TABLE hh AS SELECT
    '2023-12' AS campaign, NULL AS phase, 'kobo' AS source_system, 'raw' AS record_stage,
    h.parent_report_uid AS visit_key, h._submission__uuid AS submission_uid, h.house_uuid AS household_row_id,
    h.house_uuid AS raw_item_id, 'record' AS raw_link_rule,
    h.ucode AS org_unit_code, 'household row (ucode)' AS org_unit_code_source, h.ppcc AS ppcc_raw, NULL AS org_unit_matches_assignment,
    NULL AS assignment_uid, v.target_team_id AS assignment_team_code, NULL AS team_uid, h.tnum AS team_code_raw,
    h.wh_id AS warehouse_id, v.whname AS warehouse_name, h.wday AS workday, 'household row' AS workday_source,
    h.couponid AS card_number, h.hname AS household_name, NULL AS household_reference,
    NULL AS input_method, h.add_house AS input_method_raw,
    h.population, h.male, h.female, h.pregnant, h.male_child AS children_male, h.female_child AS children_female,
    h.displaced, h.bednet AS nets,
    CASE WHEN h.excluded = '1' THEN 'yes' ELSE 'no' END AS removed_by_review,
    CASE WHEN h.excluded = '1' THEN concat_ws(';', 'excluded', CASE WHEN v.all_excluded = '1' THEN 'report_excluded' END) END AS removal_marks,
    NULL AS duplicate_flag, NULL AS duplicate_group, NULL AS duplicate_group_size, NULL AS review_category,
    NULL AS need_check, NULL AS lost_and_found, NULL AS new_added, NULL AS source_batch,
    ts(h.dtime) AS entered_at, NULL AS entry_finished_at, ts(h._submission__submission_time) AS created_at, NULL AS modified_at,
    h._src_row AS raw_src_row, h._src_row AS access_src_row, h.copies AS access_copies,
    CASE WHEN p.house_uuid IS NOT NULL THEN 'yes' ELSE 'no' END AS in_2026_planning_copy,
    p.exclude AS planning_exclude, p.targeted AS planning_targeted,
    h._src_file, h._src_object, h._src_row
    FROM h1 h
    LEFT JOIN vb v ON v.report_uid = h.parent_report_uid
    LEFT JOIN pl p ON p.house_uuid = h.house_uuid""")
con.sql(f"COPY (SELECT * FROM hh ORDER BY i(_src_row)) TO '{os.path.join(OUT, 'households.tsv')}' (DELIMITER '\t', HEADER)")

con.sql("""CREATE TABLE hs AS SELECT visit_key, count(*) n, count(*) FILTER (WHERE removed_by_review = 'no') k,
             sum(i(nets)) FILTER (WHERE removed_by_review = 'no') kn, sum(i(population)) FILTER (WHERE removed_by_review = 'no') kp,
             count(DISTINCT org_unit_code) codes FROM hh GROUP BY 1""")
con.sql("""CREATE TABLE visits AS SELECT
    '2023-12' AS campaign, NULL AS phase, 'kobo' AS source_system, 'raw' AS record_stage,
    v.report_uid AS visit_key, v._uuid AS submission_uid, NULL AS assignment_uid, v.target_team_id AS assignment_team_code,
    v.team_id AS team_code_raw, v.whid AS warehouse_id, v.whname AS warehouse_name,
    v.vcode AS org_unit_code, s.codes AS org_unit_codes, 'report' AS org_unit_code_source, v.workday_num AS workday,
    v.visit_status, 1 AS visit_status_values, v."Select the type of report" AS status_top_raw, v."Status" AS visit_status_raw,
    v.completion_status, NULL AS completion_percentage, v.hsremaining AS houses_remaining, v.rsnotcomplete AS not_complete_reason,
    v.notargeting_reason, v.othreason AS notargeting_other, NULL AS merged_with, NULL AS other_team_num, NULL AS other_team_name,
    NULL AS rescheduled_to_raw, v.settlement,
    v.houses_covered AS reported_houses, v.protectedpop AS reported_population, v.bednets AS reported_nets,
    coalesce(s.n, 0) AS household_rows, coalesce(s.k, 0) AS household_rows_kept, s.kn AS nets_kept, s.kp AS population_kept,
    CASE WHEN v.all_excluded = '1' THEN 'yes' ELSE 'no' END AS visit_removed_by_review, NULL AS survey_type, NULL AS plan_target_id,
    ts(v.start) AS entered_at, NULL AS modified_at, ts(v._submission_time) AS submitted_at, 'yes' AS in_raw_export,
    v._src_row AS access_src_row, v.copies AS access_copies, v.sent AS sent_raw,
    CASE WHEN sm._uuid IS NOT NULL THEN 'yes' ELSE 'no' END AS in_system_db, sm._src_row AS system_db_src_row,
    CASE WHEN mo._uuid IS NOT NULL THEN 'yes' ELSE 'no' END AS in_monitoring_snapshot,
    v._src_file, v._src_object, v._src_row
    FROM vb v
    LEFT JOIN hs s ON s.visit_key = v.report_uid
    LEFT JOIN sm ON sm._uuid = v._uuid
    LEFT JOIN mo ON mo._uuid = v._uuid""")
con.sql(f"COPY (SELECT * FROM visits ORDER BY i(_src_row)) TO '{os.path.join(OUT, 'visits.tsv')}' (DELIMITER '\t', HEADER)")

print('households: rows, kept, removed, kept nets, kept people, imported twice, in 2026 planning copy (kept / removed)')
print('  ', con.sql("""SELECT count(*), count(*) FILTER (WHERE removed_by_review = 'no'), count(*) FILTER (WHERE removed_by_review = 'yes'),
      sum(i(nets)) FILTER (WHERE removed_by_review = 'no'), sum(i(population)) FILTER (WHERE removed_by_review = 'no'),
      count(*) FILTER (WHERE access_copies > 1), count(*) FILTER (WHERE in_2026_planning_copy = 'yes' AND removed_by_review = 'no'),
      count(*) FILTER (WHERE in_2026_planning_copy = 'yes' AND removed_by_review = 'yes') FROM hh""").fetchall())
print('households: removal marks, rows')
for r in con.sql("SELECT removal_marks, count(*) FROM hh WHERE removed_by_review = 'yes' GROUP BY 1 ORDER BY 2 DESC").fetchall():
    print('  ', r)
print('visits by status (kept / removed), with kept households')
for r in con.sql("""SELECT visit_status, visit_status_raw, notargeting_reason, count(*) FILTER (WHERE visit_removed_by_review = 'no'),
      count(*) FILTER (WHERE visit_removed_by_review = 'yes'), sum(household_rows_kept) FILTER (WHERE visit_removed_by_review = 'no')
      FROM visits GROUP BY ALL ORDER BY 4 DESC""").fetchall():
    print('  ', r)
print('checks: visits without status; visits with >1 household locality; visits whose households carry another code; '
      'households without locality / workday; households without a visit; kept households under removed visits')
print('  ', con.sql("""SELECT count(*) FILTER (WHERE visit_status IS NULL), count(*) FILTER (WHERE org_unit_codes > 1),
      count(*) FILTER (WHERE EXISTS (SELECT 1 FROM hh WHERE hh.visit_key = visits.visit_key AND hh.org_unit_code <> visits.org_unit_code)) FROM visits""").fetchall(),
      con.sql("""SELECT count(*) FILTER (WHERE org_unit_code IS NULL), count(*) FILTER (WHERE workday IS NULL),
      count(*) FILTER (WHERE visit_key NOT IN (SELECT visit_key FROM visits)),
      count(*) FILTER (WHERE removed_by_review = 'no' AND visit_key IN (SELECT visit_key FROM visits WHERE visit_removed_by_review = 'yes')) FROM hh""").fetchall())
print('links: visits in the system DB / in the monitoring snapshot; visits workday missing')
print('  ', con.sql("""SELECT count(*) FILTER (WHERE in_system_db = 'yes'), count(*) FILTER (WHERE in_monitoring_snapshot = 'yes'),
      count(*) FILTER (WHERE workday IS NULL) FROM visits""").fetchall())

# --- facts behind the mapping and the locality choice ----------------------------------------------
print('status follow-ups, kept reports: raw status, reports, followed by a later kept report of the same team and locality, '
      'later statuses of those follow-ups')
for r in con.sql("""SELECT v."Status", count(DISTINCT v.report_uid),
      count(DISTINCT v.report_uid) FILTER (WHERE x.report_uid IS NOT NULL), list(DISTINCT x."Status") FILTER (WHERE x.report_uid IS NOT NULL)
      FROM vb v LEFT JOIN vb x ON x.all_excluded = '0' AND x.team_id = v.team_id AND x.vcode = v.vcode AND x._submission_time > v._submission_time
      WHERE v.all_excluded = '0' GROUP BY 1 ORDER BY 2 DESC""").fetchall():
    print('  ', r)
print('household locality, all household rows: rows | ucode = report code | ppcc = report code | ppcc differs and is a 4-digit code | '
      'both differ from the report | of those, equal to the report code in the system DB')
print('  ', con.sql("""SELECT count(*), count(*) FILTER (WHERE h.ucode = r.vcode), count(*) FILTER (WHERE h.ppcc = r.vcode),
      count(*) FILTER (WHERE h.ppcc <> r.vcode AND length(h.ppcc) = 4), count(*) FILTER (WHERE h.ucode <> r.vcode AND h.ppcc <> r.vcode),
      count(*) FILTER (WHERE h.ucode <> r.vcode AND h.ppcc <> r.vcode AND sm.vcode = h.ucode)
      FROM ho h JOIN r1 r ON r.report_uid = h.parent_report_uid LEFT JOIN sm ON sm._uuid = r._uuid""").fetchall())
print('kept partial reports: reports, with houses remaining > 0')
print('  ', con.sql("""SELECT count(*), count(*) FILTER (WHERE i(houses_remaining) > 0) FROM visits
      WHERE visit_removed_by_review = 'no' AND visit_status_raw = 'partial'""").fetchall())
print('kept partial reports followed by a later kept full report of the same team and locality')
print('  ', con.sql("""SELECT count(DISTINCT v.report_uid) FROM vb v JOIN vb x ON x.all_excluded = '0' AND x.team_id = v.team_id AND x.vcode = v.vcode
      AND x._submission_time > v._submission_time AND x."Status" = 'full' WHERE v.all_excluded = '0' AND v."Status" = 'partial'""").fetchall())
