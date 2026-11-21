"""Link (stage 4) and conform (stage 5) the 2021-22 household history to HOUSEHOLD_HISTORY_SCHEMA.md.

Campaign code 2021-12; phase 1 (Hudaydah, Mahwit; Dec 2021 - Jan 2022) and phase 2 (Hudaydah, Taizz; Jan 2022).
System of record (itn004):
  households, phase 1  Access ITNSDEC2024 houses_2021_reviewed, every row kept (it has no removal flag)
  households, phase 2  the phase 2 monitoring workbook's household sheet, `exclude` = 1 as removed by the review
  visits               the monitoring workbooks' village reports (one per Kobo submission _uuid), plus the submissions
                       households reference that the village sheets lack (visits without a report)
Households join visits by parent submission (Kobo `_submission__uuid` = report `_uuid`). Every household row is kept,
including repeated ones. The household locality is `ucode` (it matches the report best; `ppcc` is kept raw). Links to
the later working copy houses_new_hamza (2024 planning columns) are by parent submission and repeat index.
Where `ucode` is empty the household takes `ppcc`, and `org_unit_code_source` says which.

Writes <OUT>/households.tsv and <OUT>/visits.tsv, and prints counts and the facts behind the mapping.

Requires duckdb. Usage: python conform_dec2021.py <EXTRACTED_ROOT> <OUT_DIR>
"""
import os
import sys

import duckdb

ROOT, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
M1 = 'xlsx/ملف المتابعة_حملة 2021، المرحلة 1، الحديدة والمحويت/'
M2 = 'xlsx/ملف المتابعة_حملة 2021، المرحلة 2، الحديدة وتعز/'
con = duckdb.connect()


def t(path):
    return (f"read_csv('{os.path.join(ROOT, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")


con.sql("CREATE MACRO i(x) AS TRY_CAST(TRY_CAST(x AS DOUBLE) AS BIGINT)")
con.sql(r"""CREATE MACRO ts(x) AS CASE WHEN regexp_matches(coalesce(x, ''), '^\d{4}[-/]\d{2}[-/]\d{2}[ T]\d{2}:\d{2}:\d{2}')
    THEN regexp_replace(x, '^(\d{4})[-/](\d{2})[-/](\d{2})[ T](\d{2}:\d{2}:\d{2}).*$', '\1-\2-\3 \4') END""")
con.sql(f"CREATE TABLE rev AS SELECT * FROM {t('ITNSDEC2024/houses_2021_reviewed.tsv')}")
con.sql(f"CREATE TABLE mon2 AS SELECT * FROM {t(M2 + 'على مستوى المنزل.tsv')}")
con.sql(f"CREATE TABLE hamza AS SELECT _submission__uuid, _index, ppc2024, ppc2024target, _src_row FROM {t('ITNSDEC2024/houses_new_hamza.tsv')}")
con.sql(f"""CREATE TABLE vr AS
    SELECT '1' AS phase, * FROM {t(M1 + 'تقرير القرى.tsv')}
    UNION ALL BY NAME SELECT '2' AS phase, * FROM {t(M2 + 'تقرير القرى.tsv')}""")
# one report per Kobo submission (the phase 2 sheet repeats 24 reports with identical values)
con.sql("CREATE TABLE r1 AS SELECT *, count(*) OVER (PARTITION BY _uuid) AS copies FROM vr QUALIFY row_number() OVER (PARTITION BY _uuid ORDER BY i(_src_row)) = 1")
# the 2024 working copy: first row per (parent submission, repeat index)
con.sql("""CREATE TABLE hz AS SELECT * FROM hamza WHERE _submission__uuid IS NOT NULL
           QUALIFY row_number() OVER (PARTITION BY _submission__uuid, _index ORDER BY i(_src_row)) = 1""")

con.sql("""CREATE TABLE hraw AS
    SELECT '1' AS phase, h._submission__uuid AS visit_key, NULL AS house_uuid, h.team_id, h."Team id in plan" AS plan_team, h.wh_id,
           h."work day" AS wday, h.ucode, h.ppcc, h.couponid, h.hname, h.add_house, h.population, h.male, h.female, h.pregnant,
           h.male_child, h.female_child, h.displaced, h.bednet, '0' AS exclude, h.dtime, h._submission__submission_time, h._index,
           h.coverage_status AS review_coverage_status, h.targeted AS review_targeted, h."احتمال مشكلة في الكود = 1" AS review_code_problem,
           h."target type" AS review_target_type, h._src_file, h._src_object, h._src_row
    FROM rev h
    UNION ALL
    SELECT '2', h._submission__uuid, h.house_uuid, h.team_id, NULL, h.wh_id, h.wday, h.ucode, h.ppcc, h.couponid, h.hname, h.add_house,
           h.population, h.male, h.female, h.pregnant, h.male_child, h.female_child, h.displaced, h.bednet, h.exclude, h.dtime,
           h._submission__submission_time, h._index, NULL, NULL, NULL, NULL, h._src_file, h._src_object, h._src_row
    FROM mon2 h""")

con.sql("""CREATE TABLE hh AS SELECT
    '2021-12' AS campaign, h.phase, 'kobo' AS source_system, 'reviewed' AS record_stage,
    h.visit_key, h.visit_key AS submission_uid, h.house_uuid AS household_row_id,
    NULL AS raw_item_id, 'record' AS raw_link_rule,
    coalesce(h.ucode, h.ppcc) AS org_unit_code,
    CASE WHEN h.ucode IS NOT NULL THEN 'household row (ucode)' WHEN h.ppcc IS NOT NULL THEN 'household row (ppcc)' END AS org_unit_code_source,
    h.ppcc AS ppcc_raw, NULL AS org_unit_matches_assignment,
    NULL AS assignment_uid, coalesce(h.plan_team, r.target_team_id) AS assignment_team_code, NULL AS team_uid, h.team_id AS team_code_raw,
    h.wh_id AS warehouse_id, r.whname AS warehouse_name, h.wday AS workday, 'household row' AS workday_source,
    h.couponid AS card_number, h.hname AS household_name, NULL AS household_reference,
    NULL AS input_method, h.add_house AS input_method_raw,
    h.population, h.male, h.female, h.pregnant, h.male_child AS children_male, h.female_child AS children_female,
    h.displaced, h.bednet AS nets,
    CASE WHEN h.exclude = '1' THEN 'yes' ELSE 'no' END AS removed_by_review,
    CASE WHEN h.exclude = '1' THEN 'excluded' END AS removal_marks,
    NULL AS duplicate_flag, NULL AS duplicate_group, NULL AS duplicate_group_size, NULL AS review_category,
    NULL AS need_check, NULL AS lost_and_found, NULL AS new_added, NULL AS source_batch,
    ts(h.dtime) AS entered_at, NULL AS entry_finished_at, ts(h._submission__submission_time) AS created_at, NULL AS modified_at,
    h._src_row AS raw_src_row, NULL AS access_src_row,
    CASE WHEN h.house_uuid IS NOT NULL THEN count(*) OVER (PARTITION BY h.phase, h.house_uuid) END AS house_uuid_rows,
    h._index AS kobo_index, h.review_coverage_status, h.review_targeted, h.review_code_problem, h.review_target_type,
    z._src_row AS copy_2024_src_row, z.ppc2024, z.ppc2024target,
    h._src_file, h._src_object, h._src_row
    FROM hraw h
    LEFT JOIN r1 r ON r._uuid = h.visit_key
    LEFT JOIN hz z ON z._submission__uuid = h.visit_key AND z._index = h._index""")
con.sql(f"COPY (SELECT * FROM hh ORDER BY phase, i(_src_row)) TO '{os.path.join(OUT, 'households.tsv')}' (DELIMITER '\t', HEADER)")

# visits: village reports, then submissions that only households reference
con.sql("""CREATE TABLE hs AS SELECT phase, visit_key, count(*) n, count(*) FILTER (WHERE removed_by_review = 'no') k,
             sum(i(nets)) FILTER (WHERE removed_by_review = 'no') kn, sum(i(population)) FILTER (WHERE removed_by_review = 'no') kp,
             count(DISTINCT org_unit_code) codes, mode(team_code_raw) team, mode(warehouse_id) wh, mode(org_unit_code) code,
             mode(workday) wday, min(entered_at) first_entry, min(created_at) first_created
           FROM hh GROUP BY ALL""")
con.sql("""CREATE TABLE visits AS
    SELECT '2021-12' AS campaign, r.phase, 'kobo' AS source_system, 'raw' AS record_stage, 'village report' AS visit_source,
        r._uuid AS visit_key, r._uuid AS submission_uid, NULL AS assignment_uid, r.target_team_id AS assignment_team_code,
        r.team_id AS team_code_raw, r.whid AS warehouse_id, r.whname AS warehouse_name,
        r.vcode AS org_unit_code, s.codes AS org_unit_codes, 'report' AS org_unit_code_source,
        TRY_CAST(regexp_extract(r."004-day (rprtd)", '^(\\d)', 1) AS INTEGER) AS workday,
        CASE WHEN r."Status" = 'full' THEN 'DONE'
             WHEN r."Status" = 'partial' THEN 'IN_PROGRESS'
             WHEN r."Select the type of report" = 'not_targeting' AND r.other_report_type = 'by_another_team' THEN 'REASSIGNED'
             WHEN r."Select the type of report" = 'not_targeting' THEN 'CANCELLED' END AS visit_status,
        1 AS visit_status_values, r."Select the type of report" AS status_top_raw, coalesce(r."Status", r.other_report_type) AS visit_status_raw,
        CASE WHEN r."Status" = 'full' THEN 'FULL' END AS completion_status, NULL AS completion_percentage,
        r.hsremaining AS houses_remaining, r.rsnotcomplete AS not_complete_reason,
        CASE WHEN r."Select the type of report" = 'not_targeting' AND r.other_report_type = 'displaced' THEN 'DISPLACED'
             WHEN r."Select the type of report" = 'not_targeting' AND r.other_report_type = 'war_zone' THEN 'OTHER' END AS notargeting_reason,
        CASE WHEN r.other_report_type = 'war_zone' THEN 'war_zone' END AS notargeting_other, NULL AS merged_with,
        r.the_other_team_covered AS other_team_num, NULL AS other_team_name, NULL AS rescheduled_to_raw, NULL AS settlement,
        r.houses_covered AS reported_houses, r."population protected" AS reported_population, r."012-LLINs (rprtd)" AS reported_nets,
        coalesce(s.n, 0) AS household_rows, coalesce(s.k, 0) AS household_rows_kept, s.kn AS nets_kept, s.kp AS population_kept,
        NULL AS visit_removed_by_review, ts(r.start) AS entered_at, NULL AS modified_at, ts(r._submission_time) AS submitted_at,
        'yes' AS in_raw_export, r.copies AS report_copies, r._src_file, r._src_object, r._src_row
    FROM r1 r LEFT JOIN hs s ON s.phase = r.phase AND s.visit_key = r._uuid
    UNION ALL BY NAME
    SELECT '2021-12' AS campaign, s.phase, 'kobo' AS source_system, 'raw' AS record_stage, 'households only' AS visit_source,
        s.visit_key, s.visit_key AS submission_uid, NULL AS assignment_uid, NULL AS assignment_team_code,
        s.team AS team_code_raw, s.wh AS warehouse_id, NULL AS warehouse_name, s.code AS org_unit_code, s.codes AS org_unit_codes,
        'household rows' AS org_unit_code_source, TRY_CAST(s.wday AS INTEGER) AS workday,
        NULL AS visit_status, 0 AS visit_status_values, NULL AS status_top_raw, NULL AS visit_status_raw,
        s.n AS household_rows, s.k AS household_rows_kept, s.kn AS nets_kept, s.kp AS population_kept,
        NULL AS visit_removed_by_review, s.first_entry AS entered_at, s.first_created AS submitted_at, 'no' AS in_raw_export
    FROM hs s WHERE s.visit_key IS NULL OR s.visit_key NOT IN (SELECT _uuid FROM r1)""")
con.sql(f"COPY (SELECT * FROM visits ORDER BY phase, visit_source DESC, i(_src_row)) TO '{os.path.join(OUT, 'visits.tsv')}' (DELIMITER '\t', HEADER)")

print('households by phase: rows, kept, removed, kept nets, kept people, rows sharing a house_uuid, linked to the 2024 copy, with a village report')
for r in con.sql("""SELECT h.phase, count(*), count(*) FILTER (WHERE removed_by_review = 'no'), count(*) FILTER (WHERE removed_by_review = 'yes'),
      sum(i(nets)) FILTER (WHERE removed_by_review = 'no'), sum(i(population)) FILTER (WHERE removed_by_review = 'no'),
      count(*) FILTER (WHERE house_uuid_rows > 1), count(copy_2024_src_row), count(*) FILTER (WHERE visit_key IN (SELECT _uuid FROM r1))
      FROM hh h GROUP BY 1 ORDER BY 1""").fetchall():
    print('  ', r)
print('phase 2 households sharing a house_uuid: copies kept / excluded, values identical, house_uuids')
for r in con.sql("""SELECT ex, same, count(*) FROM (SELECT household_row_id, list(removed_by_review ORDER BY removed_by_review) ex,
      count(DISTINCT (household_name, population, nets, card_number, org_unit_code)) = 1 same FROM hh WHERE phase = '2' AND house_uuid_rows > 1 GROUP BY 1)
      GROUP BY ALL ORDER BY 3 DESC LIMIT 6""").fetchall():
    print('  ', r)
print('visits by phase, source and status: phase, source, status, raw status, reason, visits, kept households')
for r in con.sql("""SELECT phase, visit_source, visit_status, visit_status_raw, notargeting_reason, count(*), sum(household_rows_kept)
      FROM visits GROUP BY ALL ORDER BY 1, 2 DESC, 6 DESC""").fetchall():
    print('  ', r)
print('checks: households without a visit key; visits with >1 household locality; reports whose households carry another code; households without locality / workday')
print('  ', con.sql("SELECT count(*) FILTER (WHERE visit_key IS NULL) FROM hh").fetchall(),
      con.sql("SELECT count(*) FILTER (WHERE org_unit_codes > 1) FROM visits").fetchall(),
      con.sql("""SELECT count(DISTINCT v.visit_key) FROM visits v JOIN hh h ON h.visit_key = v.visit_key
                 WHERE v.visit_source = 'village report' AND h.org_unit_code <> v.org_unit_code""").fetchall(),
      con.sql("SELECT count(*) FILTER (WHERE org_unit_code IS NULL), count(*) FILTER (WHERE workday IS NULL) FROM hh").fetchall())

# --- facts behind the mapping and the locality choice ----------------------------------------------
print('status follow-ups, village reports: phase, raw status, reports, followed by a later report of the same team and locality, of those by a full report')
for r in con.sql("""SELECT a.phase, coalesce(a."Status", a.other_report_type), count(*),
      count(*) FILTER (WHERE EXISTS (SELECT 1 FROM r1 x WHERE x.phase = a.phase AND x.team_id = a.team_id AND x.vcode = a.vcode AND x._submission_time > a._submission_time)),
      count(*) FILTER (WHERE EXISTS (SELECT 1 FROM r1 x WHERE x.phase = a.phase AND x.team_id = a.team_id AND x.vcode = a.vcode AND x._submission_time > a._submission_time AND x."Status" = 'full'))
      FROM r1 a GROUP BY ALL ORDER BY 1, 3 DESC""").fetchall():
    print('  ', r)
print('household locality vs the report code (households with a village report): phase, rows, ucode = report code, ppcc = report code')
for r in con.sql("""SELECT h.phase, count(*), count(*) FILTER (WHERE h.ucode = r.vcode), count(*) FILTER (WHERE h.ppcc = r.vcode)
      FROM hraw h JOIN r1 r ON r._uuid = h.visit_key GROUP BY 1 ORDER BY 1""").fetchall():
    print('  ', r)
print('kept partial reports with houses remaining > 0: phase, reports, with houses remaining')
for r in con.sql("""SELECT phase, count(*), count(*) FILTER (WHERE i(houses_remaining) > 0) FROM visits WHERE visit_status_raw = 'partial' GROUP BY 1 ORDER BY 1""").fetchall():
    print('  ', r)
