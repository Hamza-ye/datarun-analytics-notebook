"""Link (stage 4) and conform (stage 5) the Oct 2022 Hajjah and Amran household history to HOUSEHOLD_HISTORY_SCHEMA.md.

Campaign code 2022-10, one phase (phase 1 for both governorates in the workbook's campaign sheet). System of record
(itn018):
  households  the monitoring workbook's household sheet, `excluded = 1` as removed by the review (owner, 2026-11-26)
  visits      the village reports (one per Kobo submission `_uuid`), plus the submissions households reference that the
              report sheet lacks (the reports the review removed)
Households join visits by parent submission (`_submission__uuid` = report `_uuid`). Every household row is kept,
including repeated ones and the 9 rows without a key or locality. The household locality is `ucode`, else `ppcc`.
The review's corrected team (`Team id Fixed`) is kept beside the recorded one; its corrected day equals the recorded day.
Each row also says whether the Amran and Hajjah 2026 planning file copies it, and with which exclusion marks, matched
by household key, then by review flag (a removed copy meets the row carrying `excluded = 1`), then by position.

Writes <OUT>/households.tsv and <OUT>/visits.tsv, and prints counts.

Requires duckdb. Usage: python conform_oct2022.py <EXTRACTED_ROOT> <OUT_DIR>
"""
import os
import sys

import duckdb

ROOT, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
M = 'xlsx/ملف متابعة حملة الناموسيات حجة، وعمران، اكتوبر 2022/'
PLAN = 'xlsx/ملف التخطيط عمران حجة 2026/على مستوى المنزل.tsv'
con = duckdb.connect()


def t(path):
    return (f"read_csv('{os.path.join(ROOT, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")


con.sql("CREATE MACRO i(x) AS TRY_CAST(TRY_CAST(x AS DOUBLE) AS BIGINT)")
con.sql(r"""CREATE MACRO ts(x) AS CASE WHEN regexp_matches(coalesce(x, ''), '^\d{4}[-/]\d{2}[-/]\d{2}[ T]\d{2}:\d{2}:\d{2}')
    THEN regexp_replace(x, '^(\d{4})[-/](\d{2})[-/](\d{2})[ T](\d{2}:\d{2}:\d{2}).*$', '\1-\2-\3 \4') END""")
# copies of one household key pair with the planning copy's rows by review flag first, so a removed copy meets the row
# that carries its removal, then by position
con.sql(f"""CREATE TABLE src AS SELECT *, row_number() OVER (PARTITION BY house_uuid
                ORDER BY coalesce("excluded = 1", '0') = '1', i(_src_row)) AS key_pos
            FROM {t(M + 'على مستوى المنزل.tsv')}""")
con.sql(f"""CREATE TABLE plan AS SELECT house_uuid,
                row_number() OVER (PARTITION BY house_uuid ORDER BY coalesce("excluded = 1", '0') NOT IN ('', '0'), i(_src_row)) AS key_pos,
                concat_ws('+', CASE WHEN coalesce(exclude, '') NOT IN ('', '0') THEN 'exclude=' || exclude END,
                               CASE WHEN coalesce("excluded = 1", '') NOT IN ('', '0') THEN 'excluded=' || "excluded = 1" END,
                               CASE WHEN coalesce(excludefinal, '') NOT IN ('', '0') THEN 'excludefinal=' || excludefinal END) AS marks
            FROM {t(PLAN)} WHERE house_uuid IS NOT NULL""")
con.sql(f"CREATE TABLE vr AS SELECT *, count(*) OVER (PARTITION BY _uuid) AS copies FROM {t(M + 'تقرير القرى.tsv')}")

con.sql("""CREATE TABLE hh AS SELECT
    '2022-10' AS campaign, '1' AS phase, 'kobo' AS source_system, 'reviewed' AS record_stage,
    h._submission__uuid AS visit_key, h._submission__uuid AS submission_uid, h.house_uuid AS household_row_id,
    NULL AS raw_item_id, 'record' AS raw_link_rule,
    coalesce(h.ucode, h.ppcc) AS org_unit_code,
    CASE WHEN h.ucode IS NOT NULL THEN 'household row (ucode)' WHEN h.ppcc IS NOT NULL THEN 'household row (ppcc)' END AS org_unit_code_source,
    h.ppcc AS ppcc_raw, NULL AS org_unit_matches_assignment,
    NULL AS assignment_uid, coalesce(h.target_tid, r.target_team_id) AS assignment_team_code, NULL AS team_uid, h.team_id AS team_code_raw,
    h.wh_id AS warehouse_id, NULL AS warehouse_name,
    coalesce(TRY_CAST(regexp_extract(h."Day Fixed", '^(\\d)', 1) AS INTEGER), TRY_CAST(h.wday AS INTEGER)) AS workday,
    CASE WHEN h."Day Fixed" IS NOT NULL THEN 'review' ELSE 'household row' END AS workday_source,
    h.couponid AS card_number, h.hname AS household_name, NULL AS household_reference,
    NULL AS input_method, h.add_house AS input_method_raw,
    h.population, h.male, h.female, h.pregnant, h.male_child AS children_male, h.female_child AS children_female,
    h.displaced, h.bednet AS nets,
    CASE WHEN h."excluded = 1" = '1' THEN 'yes' ELSE 'no' END AS removed_by_review,
    CASE WHEN h."excluded = 1" = '1' THEN 'excluded = 1' END AS removal_marks,
    NULL AS duplicate_flag, NULL AS duplicate_group, NULL AS duplicate_group_size, NULL AS review_category,
    NULL AS need_check, NULL AS lost_and_found, NULL AS new_added, NULL AS source_batch,
    ts(h.dtime) AS entered_at, NULL AS entry_finished_at, ts(h._submission__submission_time) AS created_at, NULL AS modified_at,
    h._src_row AS raw_src_row, NULL AS access_src_row,
    CASE WHEN h.house_uuid IS NOT NULL THEN count(*) OVER (PARTITION BY h.house_uuid) END AS house_uuid_rows,
    h._index AS kobo_index, h."Team id Fixed" AS review_team_code, h.coverage_status AS review_coverage_status,
    h."التقارير التي إجمالياتها لا تساوي الإجمالي في القرى، التعديلات في القرى تعكس عليها" AS review_totals_flag,
    CASE WHEN p.house_uuid IS NOT NULL THEN 'yes' ELSE 'no' END AS in_2026_planning_copy, nullif(p.marks, '') AS planning_exclude,
    h._src_file, h._src_object, h._src_row
    FROM src h
    LEFT JOIN (SELECT * FROM vr QUALIFY row_number() OVER (PARTITION BY _uuid ORDER BY i(_src_row)) = 1) r ON r._uuid = h._submission__uuid
    LEFT JOIN plan p ON p.house_uuid = h.house_uuid AND p.key_pos = h.key_pos""")
con.sql(f"COPY (SELECT * FROM hh ORDER BY i(_src_row)) TO '{os.path.join(OUT, 'households.tsv')}' (DELIMITER '\t', HEADER)")

con.sql("""CREATE TABLE hs AS SELECT visit_key, count(*) n, count(*) FILTER (WHERE removed_by_review = 'no') k,
             sum(i(nets)) FILTER (WHERE removed_by_review = 'no') kn, sum(i(population)) FILTER (WHERE removed_by_review = 'no') kp,
             count(DISTINCT org_unit_code) codes, mode(team_code_raw) team, mode(warehouse_id) wh, mode(org_unit_code) code,
             mode(workday) wday, min(entered_at) first_entry, min(created_at) first_created
           FROM hh GROUP BY ALL""")
con.sql("""CREATE TABLE visits AS
    SELECT '2022-10' AS campaign, '1' AS phase, 'kobo' AS source_system, 'raw' AS record_stage, 'village report' AS visit_source,
        r._uuid AS visit_key, r._uuid AS submission_uid, NULL AS assignment_uid, r.target_team_id AS assignment_team_code,
        r.team_id AS team_code_raw, r.whid AS warehouse_id, NULL AS warehouse_name,
        r.vcode AS org_unit_code, s.codes AS org_unit_codes, 'report' AS org_unit_code_source,
        TRY_CAST(regexp_extract(r."004-day (rprtd)", '^(\\d)', 1) AS INTEGER) AS workday,
        CASE WHEN r."Status" = 'full' THEN 'DONE'
             WHEN r."Status" = 'partial' THEN 'IN_PROGRESS'
             WHEN r."Select the type of report" = 'not_targeting' AND r.other_report_type = 'by_another_team' THEN 'REASSIGNED'
             WHEN r."Select the type of report" = 'not_targeting' THEN 'CANCELLED' END AS visit_status,
        1 AS visit_status_values, r."Select the type of report" AS status_top_raw, coalesce(r."Status", r.other_report_type) AS visit_status_raw,
        CASE WHEN r."Status" = 'full' THEN 'FULL' END AS completion_status, NULL AS completion_percentage,
        r.hsremaining AS houses_remaining, r.rsnotcomplete AS not_complete_reason,
        CASE WHEN r."Select the type of report" = 'not_targeting' AND r.other_report_type = 'displaced' THEN 'DISPLACED' END AS notargeting_reason,
        NULL AS notargeting_other, NULL AS merged_with,
        r.the_other_team_covered AS other_team_num, NULL AS other_team_name, NULL AS rescheduled_to_raw, NULL AS settlement,
        r.houses_covered AS reported_houses, r."population protected" AS reported_population, r."012-LLINs (rprtd)" AS reported_nets,
        coalesce(s.n, 0) AS household_rows, coalesce(s.k, 0) AS household_rows_kept, s.kn AS nets_kept, s.kp AS population_kept,
        NULL AS visit_removed_by_review, ts(r.start) AS entered_at, NULL AS modified_at, ts(r._submission_time) AS submitted_at,
        'yes' AS in_raw_export, r.copies AS report_copies, r._src_file, r._src_object, r._src_row
    FROM (SELECT * FROM vr QUALIFY row_number() OVER (PARTITION BY _uuid ORDER BY i(_src_row)) = 1) r
    LEFT JOIN hs s ON s.visit_key = r._uuid
    UNION ALL BY NAME
    SELECT '2022-10' AS campaign, '1' AS phase, 'kobo' AS source_system, 'raw' AS record_stage, 'households only' AS visit_source,
        s.visit_key, s.visit_key AS submission_uid, NULL AS assignment_uid, NULL AS assignment_team_code,
        s.team AS team_code_raw, s.wh AS warehouse_id, NULL AS warehouse_name, s.code AS org_unit_code, s.codes AS org_unit_codes,
        'household rows' AS org_unit_code_source, s.wday AS workday,
        NULL AS visit_status, 0 AS visit_status_values, NULL AS status_top_raw, NULL AS visit_status_raw,
        s.n AS household_rows, s.k AS household_rows_kept, s.kn AS nets_kept, s.kp AS population_kept,
        NULL AS visit_removed_by_review, s.first_entry AS entered_at, s.first_created AS submitted_at, 'no' AS in_raw_export
    FROM hs s WHERE s.visit_key IS NULL OR s.visit_key NOT IN (SELECT _uuid FROM vr)""")
con.sql(f"COPY (SELECT * FROM visits ORDER BY visit_source DESC, i(_src_row)) TO '{os.path.join(OUT, 'visits.tsv')}' (DELIMITER '\t', HEADER)")


def show(title, sql):
    print(title)
    for r in con.sql(sql).fetchall():
        print('  ', r)


show('households: rows, kept, removed, kept nets, kept people, rows sharing a household key, with a village report, in the 2026 planning copy',
     """SELECT count(*), count(*) FILTER (WHERE removed_by_review = 'no'), count(*) FILTER (WHERE removed_by_review = 'yes'),
        sum(i(nets)) FILTER (WHERE removed_by_review = 'no'), sum(i(population)) FILTER (WHERE removed_by_review = 'no'),
        count(*) FILTER (WHERE house_uuid_rows > 1), count(*) FILTER (WHERE visit_key IN (SELECT _uuid FROM vr)),
        count(*) FILTER (WHERE in_2026_planning_copy = 'yes') FROM hh""")
show('visits by source and status: source, status, raw status, reason, visits, kept households',
     """SELECT visit_source, visit_status, visit_status_raw, notargeting_reason, count(*), sum(household_rows_kept)
        FROM visits GROUP BY ALL ORDER BY 1 DESC, 5 DESC""")
show('checks: households without a visit key; without locality; without workday; visits with >1 household locality; '
     'reports whose households carry another code; corrected team differs from the recorded one',
     """SELECT (SELECT count(*) FROM hh WHERE visit_key IS NULL), (SELECT count(*) FROM hh WHERE org_unit_code IS NULL),
        (SELECT count(*) FROM hh WHERE workday IS NULL), (SELECT count(*) FROM visits WHERE org_unit_codes > 1),
        (SELECT count(DISTINCT v.visit_key) FROM visits v JOIN hh h ON h.visit_key = v.visit_key
         WHERE v.visit_source = 'village report' AND h.org_unit_code <> v.org_unit_code),
        (SELECT count(*) FROM hh WHERE review_team_code IS DISTINCT FROM team_code_raw AND review_team_code IS NOT NULL)""")
show('review flag against the 2026 planning copy marks: removed by review, planning marks present, rows',
     """SELECT removed_by_review, planning_exclude IS NOT NULL, count(*) FROM hh GROUP BY ALL ORDER BY 3 DESC""")
