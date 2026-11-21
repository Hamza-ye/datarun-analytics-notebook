"""Link (stage 4) and conform (stage 5) the Mar 2024 household history to HOUSEHOLD_HISTORY_SCHEMA.md.

System of record (itn004): the 2024-07-30 system database's Kobo import — households
(c_itns_kobo_houses_team_staging) and village reports (c_itns_kobo_main_team_staging, campaign 202403) —
with its `deleted` flags as the review's removals. Links: Access ITNSMarch2024 (teamhouses, teammain),
the review's target links, the day-1 monitoring snapshot, and the 2026 planning copy and target list.

Writes <OUT>/households.tsv and <OUT>/visits.tsv, and prints basic counts.

Requires duckdb. Usage: python conform_mar2024.py <EXTRACTED_ROOT> <OUT_DIR>
"""
import os
import sys

import duckdb

ROOT, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
con = duckdb.connect()


def t(path):
    return (f"read_csv('{os.path.join(ROOT, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")


SYS = 'nmcpsysdb_2024-07-30/'
PLAN = 'xlsx/ملف التخطيط حملة حجة الحديدة تعزز مارس 2024/'
MON = 'xlsx/legacy-manual-summarize-ملف متابعة الناموسيات مارس 2024/'
con.sql(r"""CREATE MACRO ts(x) AS CASE WHEN regexp_matches(coalesce(x, ''), '^\d{4}[-/]\d{2}[-/]\d{2}[ T]\d{2}:\d{2}:\d{2}')
    THEN regexp_replace(x, '^(\d{4})[-/](\d{2})[-/](\d{2})[ T](\d{2}:\d{2}:\d{2}).*$', '\1-\2-\3 \4') END""")

con.sql(f"CREATE TABLE mn AS SELECT * FROM {t(SYS + 'public.c_itns_kobo_main_team_staging.tsv')} WHERE campaign_code = '202403'")
con.sql(f"CREATE TABLE sy AS SELECT * FROM {t(SYS + 'public.c_itns_kobo_houses_team_staging.tsv')}")
con.sql(f"CREATE TABLE rv AS SELECT _uuid, _review_target_id FROM {t(SYS + 'review._r_itns_kobo_main_team_staging_review_all.tsv')}")
con.sql(f"CREATE TABLE ax AS SELECT house_uuid, _src_row FROM {t('ITNSMarch2024/teamhouses.tsv')}")
con.sql(f"CREATE TABLE am AS SELECT _uuid, _src_row FROM {t('ITNSMarch2024/teammain.tsv')}")
con.sql(f"CREATE TABLE mo AS SELECT DISTINCT _uuid FROM {t(MON + 'تقارير القرى (الفريق).tsv')}")
con.sql(f"CREATE TABLE pl AS SELECT house_uuid, ppcc, couponid, exclude FROM {t(PLAN + 'teamhouses.tsv')}")
con.sql(f"CREATE TABLE pt AS SELECT DISTINCT ppcc, couponid FROM {t(PLAN + 'منازل مستهدف حملة 2026.tsv')}")

con.sql("""CREATE TABLE visits_base AS SELECT m.*,
    CASE WHEN m.reporttype <> 'not_targeting' AND m.progress_status = 'full' THEN 'DONE'
         WHEN m.reporttype <> 'not_targeting' AND m.progress_status = 'partial' THEN 'DONE'
         WHEN m.reporttype <> 'not_targeting' AND m.progress_status = 'ongoing' THEN 'IN_PROGRESS'
         WHEN m.reporttype = 'not_targeting' AND m.reporttype_details = 'merged' THEN 'MERGED'
         WHEN m.reporttype = 'not_targeting' AND m.reporttype_details = 'targetedbyotherteam' THEN 'REASSIGNED'
         WHEN m.reporttype = 'not_targeting' THEN 'CANCELLED' END AS visit_status,
    CASE m.progress_status WHEN 'full' THEN 'FULL' WHEN 'partial' THEN 'PARTIAL' END AS completion_status,
    CASE m.reporttype_details WHEN 'deserted' THEN 'DESERTED' WHEN 'displaced' THEN 'DISPLACED'
         WHEN 'nosuchvillage' THEN 'DOESNOTEXIST' WHEN 'otherreason' THEN 'OTHER' END AS notargeting_reason
    FROM mn m""")

con.sql("""CREATE TABLE hh AS SELECT
    '2024-03' AS campaign, s.phase, 'kobo' AS source_system, 'raw' AS record_stage,
    s.parent_report_uid AS visit_key, s._uuid AS submission_uid, s.house_uuid AS household_row_id,
    s.house_uuid AS raw_item_id, 'record' AS raw_link_rule,
    s.ppcc AS org_unit_code, 'household row' AS org_unit_code_source, NULL AS org_unit_matches_assignment,
    NULL AS assignment_uid, v.target_team_id AS assignment_team_code, NULL AS team_uid, s.tnum AS team_code_raw,
    s.wh_id AS warehouse_id, v.whname AS warehouse_name, s.work_day_id AS workday, 'household row' AS workday_source,
    s.couponid AS card_number, s.hname AS household_name, NULL AS household_reference,
    NULL AS input_method, s.add_house AS input_method_raw,
    s.population, s.male, s.female, s.pregnant, s.male_child AS children_male, s.female_child AS children_female,
    s.displaced, s.itns AS nets,
    CASE WHEN s.deleted = 't' THEN 'yes' ELSE 'no' END AS removed_by_review,
    CASE WHEN s.deleted = 't' THEN concat_ws(';', 'deleted', CASE WHEN v.deleted = 't' THEN 'report_deleted' END) END AS removal_marks,
    NULL AS duplicate_flag, NULL AS duplicate_group, NULL AS duplicate_group_size,
    CASE WHEN v.surveytype = 'testreport' THEN 'test report' END AS review_category,
    NULL AS need_check, NULL AS lost_and_found, NULL AS new_added, NULL AS source_batch,
    ts(s.dtime) AS entered_at, NULL AS entry_finished_at, ts(s._submission_time) AS created_at, NULL AS modified_at,
    s._src_row AS raw_src_row, a._src_row AS access_src_row,
    CASE WHEN p.house_uuid IS NOT NULL THEN 'yes' ELSE 'no' END AS in_2026_planning_copy,
    p.exclude AS planning_exclude,
    CASE WHEN p.house_uuid IS NOT NULL AND EXISTS (SELECT 1 FROM pt WHERE pt.ppcc = p.ppcc AND pt.couponid = p.couponid) THEN 'yes' ELSE 'no' END AS in_2026_target_list,
    s._src_file, s._src_object, s._src_row
    FROM sy s
    LEFT JOIN visits_base v ON v.report_uid = s.parent_report_uid
    LEFT JOIN ax a ON a.house_uuid = s.house_uuid
    LEFT JOIN pl p ON p.house_uuid = s.house_uuid""")
con.sql(f"COPY (SELECT * FROM hh ORDER BY TRY_CAST(_src_row AS INT)) TO '{os.path.join(OUT, 'households.tsv')}' (DELIMITER '\t', HEADER)")

con.sql("""CREATE TABLE visits AS SELECT
    '2024-03' AS campaign, v.phase, 'kobo' AS source_system, 'raw' AS record_stage,
    v.report_uid AS visit_key, v._uuid AS submission_uid, NULL AS assignment_uid, v.target_team_id AS assignment_team_code,
    v.team_id AS team_code_raw, v.whid AS warehouse_id, v.whname AS warehouse_name,
    v.vcode AS org_unit_code, (SELECT count(DISTINCT h.org_unit_code) FROM hh h WHERE h.visit_key = v.report_uid) AS org_unit_codes,
    'report' AS org_unit_code_source, v.work_day_id AS workday,
    v.visit_status, 1 AS visit_status_values, v.reporttype AS status_top_raw,
    coalesce(v.progress_status, v.reporttype_details) AS visit_status_raw,
    v.completion_status, NULL AS completion_percentage, v.hsremaining AS houses_remaining, v.rs_notcomplete AS not_complete_reason,
    v.notargeting_reason, coalesce(v.other_reason_comment, v.theotherreasonuntargeting) AS notargeting_other, NULL AS merged_with,
    v.other_team_id AS other_team_num, NULL AS other_team_name, NULL AS rescheduled_to_raw, v.settlement,
    v.report_houses AS reported_houses, v.report_population AS reported_population, v.report_itns AS reported_nets,
    (SELECT count(*) FROM hh h WHERE h.visit_key = v.report_uid) AS household_rows,
    (SELECT count(*) FROM hh h WHERE h.visit_key = v.report_uid AND h.removed_by_review = 'no') AS household_rows_kept,
    (SELECT sum(TRY_CAST(h.nets AS INT)) FROM hh h WHERE h.visit_key = v.report_uid AND h.removed_by_review = 'no') AS nets_kept,
    (SELECT sum(TRY_CAST(h.population AS INT)) FROM hh h WHERE h.visit_key = v.report_uid AND h.removed_by_review = 'no') AS population_kept,
    CASE WHEN v.deleted = 't' THEN 'yes' ELSE 'no' END AS visit_removed_by_review, v.surveytype AS survey_type,
    r._review_target_id AS plan_target_id,
    ts(coalesce(v.startz, v._start)) AS entered_at, NULL AS modified_at, 'yes' AS in_raw_export,
    a._src_row AS access_src_row, CASE WHEN mo._uuid IS NOT NULL THEN 'yes' ELSE 'no' END AS in_monitoring_snapshot,
    v._src_file, v._src_object, v._src_row
    FROM visits_base v
    LEFT JOIN rv r ON r._uuid = v._uuid
    LEFT JOIN am a ON a._uuid = v._uuid
    LEFT JOIN mo ON mo._uuid = v._uuid""")
con.sql(f"COPY (SELECT * FROM visits ORDER BY TRY_CAST(_src_row AS INT)) TO '{os.path.join(OUT, 'visits.tsv')}' (DELIMITER '\t', HEADER)")

print('households by phase: rows, kept, removed, kept nets, kept people, in Access, in 2026 planning copy, in 2026 target list')
for r in con.sql("""SELECT phase, count(*), count(*) FILTER (WHERE removed_by_review='no'), count(*) FILTER (WHERE removed_by_review='yes'),
      sum(TRY_CAST(nets AS INT)) FILTER (WHERE removed_by_review='no'), sum(TRY_CAST(population AS INT)) FILTER (WHERE removed_by_review='no'),
      count(access_src_row), count(*) FILTER (WHERE in_2026_planning_copy='yes'), count(*) FILTER (WHERE in_2026_target_list='yes')
      FROM hh GROUP BY 1 ORDER BY 1""").fetchall():
    print('  ', r)
print('visits by phase and status (actual reports not removed / removed)')
for r in con.sql("""SELECT phase, visit_status, count(*) FILTER (WHERE visit_removed_by_review='no'), count(*) FILTER (WHERE visit_removed_by_review='yes')
      FROM visits GROUP BY ALL ORDER BY 1, 3 DESC""").fetchall():
    print('  ', r)
print('checks: visits without status; visits with >1 household locality; households without locality code / workday; households without a visit')
print('  ', con.sql("SELECT count(*) FILTER (WHERE visit_status IS NULL), count(*) FILTER (WHERE org_unit_codes > 1) FROM visits").fetchall(),
      con.sql("SELECT count(*) FILTER (WHERE org_unit_code IS NULL), count(*) FILTER (WHERE workday IS NULL), count(*) FILTER (WHERE visit_key NOT IN (SELECT visit_key FROM visits)) FROM hh").fetchall())
