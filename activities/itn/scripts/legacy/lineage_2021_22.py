"""Measure the 2021-22 campaign lineage (stage 2): which tables are the same data at which point.

The campaign ran in two phases: phase 1 (Hudaydah, Mahwit; system database campaign 202103, Dec 2021 - Jan 2022)
and phase 2 (Hudaydah, Taizz; campaign 202201, Jan 2022). Sources:
  Access ITNSDEC2024 houses_2021_reviewed   phase 1 households with review columns (no house_uuid)
  Access ITNSDEC2024 houses_new_hamza       both phases' households, a later working copy (2024 planning columns)
  2021 monitoring workbooks                 raw village reports per phase; the phase 2 household sheet with review columns
  system database c_itns_data_old           village-level reports for campaigns 202103 and 202201
Measures only; prints results.

Requires duckdb. Usage: python lineage_2021_22.py <EXTRACTED_ROOT>
"""
import os
import sys

import duckdb

ROOT = sys.argv[1]
M1 = 'xlsx/ملف المتابعة_حملة 2021، المرحلة 1، الحديدة والمحويت/'
M2 = 'xlsx/ملف المتابعة_حملة 2021، المرحلة 2، الحديدة وتعز/'
con = duckdb.connect()


def t(path):
    return (f"read_csv('{os.path.join(ROOT, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")


def show(title, sql):
    print('==', title)
    for r in con.sql(sql).fetchall():
        print('  ', r)


con.sql("CREATE MACRO i(x) AS TRY_CAST(TRY_CAST(x AS DOUBLE) AS BIGINT)")
for name, path in [('rev', 'ITNSDEC2024/houses_2021_reviewed.tsv'), ('hamza', 'ITNSDEC2024/houses_new_hamza.tsv'),
                   ('mon2', M2 + 'على مستوى المنزل.tsv'), ('v1', M1 + 'تقرير القرى.tsv'), ('v2', M2 + 'تقرير القرى.tsv'),
                   ('f1', M1 + 'Facts.tsv'), ('old', 'nmcpsysdb_2024-07-30/public.c_itns_data_old.tsv')]:
    con.sql(f"CREATE TABLE {name} AS SELECT * FROM {t(path)}")

# --- periods ------------------------------------------------------------------------------------
show('system DB village reports by campaign (2020 onward): campaign, reports, localities, first / last month', """
  SELECT report_campaign_id, count(*), count(DISTINCT report_ppc_code), min(report_date_started), max(report_date_started)
  FROM old WHERE report_campaign_id >= '202001' GROUP BY 1 ORDER BY 1""")
show('monitoring village reports: phase, rows, distinct _uuid, first / last submission', """
  SELECT 1, count(*), count(DISTINCT _uuid), min(_submission_time), max(_submission_time) FROM v1
  UNION ALL SELECT 2, count(*), count(DISTINCT _uuid), min(_submission_time), max(_submission_time) FROM v2""")

# --- households ---------------------------------------------------------------------------------
show('reviewed phase 1 households: rows, governorates, exclude values, distinct (submission, position), coverage_status x targeted x code-problem flag', """
  SELECT count(*), list(DISTINCT gov_da), list(DISTINCT exclude), count(DISTINCT (_submission__uuid, position)),
         (SELECT list((coverage_status, targeted, "احتمال مشكلة في الكود = 1", n) ORDER BY n DESC) FROM
            (SELECT coverage_status, targeted, "احتمال مشكلة في الكود = 1", count(*) n FROM rev GROUP BY ALL)) FROM rev""")
show('phase 2 household sheet: rows, distinct house_uuid, governorates, exclude 0 / 1, months of dtime', """
  SELECT count(*), count(DISTINCT house_uuid), list(DISTINCT gov_da), count(*) FILTER (WHERE exclude = '0'), count(*) FILTER (WHERE exclude = '1'),
         list(DISTINCT left(dtime, 7)) FROM mon2""")
show('houses_new_hamza by part: has house_uuid, has dtime, governorates, rows, exclude values', """
  SELECT house_uuid IS NOT NULL, dtime IS NOT NULL, list(DISTINCT gov_da), count(*), list(DISTINCT exclude) FROM hamza GROUP BY ALL ORDER BY 1, 2""")
show('phase 1: reviewed rows found in houses_new_hamza by (submission, position) | value differences on shared rows (first copy): name, population, nets, card, ucode, ppcc', """
  WITH a AS (SELECT * FROM rev QUALIFY row_number() OVER (PARTITION BY _submission__uuid, position ORDER BY i(_src_row)) = 1),
       b AS (SELECT * FROM hamza QUALIFY row_number() OVER (PARTITION BY _submission__uuid, position ORDER BY i(_src_row)) = 1)
  SELECT (SELECT count(*) FROM rev WHERE (_submission__uuid, position) IN (SELECT (_submission__uuid, position) FROM hamza)),
         count(*), count(*) FILTER (WHERE a.hname IS DISTINCT FROM b.hname), count(*) FILTER (WHERE i(a.population) IS DISTINCT FROM i(b.population)),
         count(*) FILTER (WHERE i(a.bednet) IS DISTINCT FROM i(b.bednet)), count(*) FILTER (WHERE a.couponid IS DISTINCT FROM b.couponid),
         count(*) FILTER (WHERE a.ucode IS DISTINCT FROM b.ucode), count(*) FILTER (WHERE a.ppcc IS DISTINCT FROM b.ppcc)
  FROM a JOIN b USING (_submission__uuid, position)""")
show('phase 2: sheet rows found in houses_new_hamza by house_uuid (exclude 0 / 1) | value differences on shared households (first copy): name, population, nets, card, ucode, ppcc', """
  WITH a AS (SELECT * FROM mon2 QUALIFY row_number() OVER (PARTITION BY house_uuid ORDER BY i(_src_row)) = 1),
       b AS (SELECT * FROM hamza WHERE house_uuid IS NOT NULL QUALIFY row_number() OVER (PARTITION BY house_uuid ORDER BY i(_src_row)) = 1)
  SELECT (SELECT count(*) FILTER (WHERE exclude = '0') FROM mon2 WHERE house_uuid IN (SELECT house_uuid FROM hamza)),
         (SELECT count(*) FILTER (WHERE exclude = '1') FROM mon2 WHERE house_uuid IN (SELECT house_uuid FROM hamza)),
         count(*), count(*) FILTER (WHERE a.hname IS DISTINCT FROM b.hname), count(*) FILTER (WHERE i(a.population) IS DISTINCT FROM i(b.population)),
         count(*) FILTER (WHERE i(a.bednet) IS DISTINCT FROM i(b.bednet)), count(*) FILTER (WHERE a.couponid IS DISTINCT FROM b.couponid),
         count(*) FILTER (WHERE a.ucode IS DISTINCT FROM b.ucode), count(*) FILTER (WHERE a.ppcc IS DISTINCT FROM b.ppcc)
  FROM a JOIN b USING (house_uuid)""")
show('households linked to a monitoring village report (parent submission = report _uuid): reviewed phase 1 rows | of N | phase 2 sheet rows | of N', """
  SELECT (SELECT count(*) FILTER (WHERE _submission__uuid IN (SELECT _uuid FROM v1)) FROM rev), (SELECT count(*) FROM rev),
         (SELECT count(*) FILTER (WHERE _submission__uuid IN (SELECT _uuid FROM v2)) FROM mon2), (SELECT count(*) FROM mon2)""")
show('reviewed phase 1 rows whose parent submission is not in the monitoring snapshot: rows | first / last household submission | rows with no parent submission id | snapshot ends', """
  SELECT count(*) FILTER (WHERE _submission__uuid IS NOT NULL), min(_submission__submission_time) FILTER (WHERE _submission__uuid IS NOT NULL),
         max(_submission__submission_time) FILTER (WHERE _submission__uuid IS NOT NULL), count(*) FILTER (WHERE _submission__uuid IS NULL),
         (SELECT max(_submission_time) FROM v1)
  FROM rev WHERE _submission__uuid IS NULL OR _submission__uuid NOT IN (SELECT _uuid FROM v1)""")

# --- village-level aggregates -------------------------------------------------------------------
show('phase 1 totals: system DB 202103 nets | reviewed households nets | houses_new_hamza phase-1 part nets | Facts sheet nets | monitoring reports nets', """
  SELECT (SELECT sum(i(report_itns_distributed)) FROM old WHERE report_campaign_id = '202103'), (SELECT sum(i(bednet)) FROM rev),
         (SELECT sum(i(bednet)) FROM hamza WHERE house_uuid IS NULL), (SELECT sum(i("distributed LLINs")) FROM f1), (SELECT sum(i("012-LLINs (rprtd)")) FROM v1)""")
show('phase 1 per locality: system DB 202103 localities | nets equal to reviewed households grouped by ppcc | by ucode', """
  WITH s AS (SELECT report_ppc_code code, sum(i(report_itns_distributed)) n FROM old WHERE report_campaign_id = '202103' GROUP BY 1),
       a AS (SELECT ppcc code, sum(i(bednet)) n FROM rev GROUP BY 1), b AS (SELECT ucode code, sum(i(bednet)) n FROM rev GROUP BY 1)
  SELECT count(*), count(*) FILTER (WHERE s.n = a.n), count(*) FILTER (WHERE s.n = b.n) FROM s LEFT JOIN a USING (code) LEFT JOIN b USING (code)""")
show('phase 2 totals: system DB 202201 nets | sheet nets, all rows | sheet nets, exclude 0 | houses_new_hamza phase-2 part nets | monitoring reports nets', """
  SELECT (SELECT sum(i(report_itns_distributed)) FROM old WHERE report_campaign_id = '202201'), (SELECT sum(i(bednet)) FROM mon2),
         (SELECT sum(i(bednet)) FROM mon2 WHERE exclude = '0'), (SELECT sum(i(bednet)) FROM hamza WHERE house_uuid IS NOT NULL),
         (SELECT sum(i("012-LLINs (rprtd)")) FROM v2)""")
show('phase 2 per locality: system DB 202201 localities | nets equal to the sheet (all rows, by ucode) | equal to the sheet without excluded rows', """
  WITH s AS (SELECT report_ppc_code code, sum(i(report_itns_distributed)) n FROM old WHERE report_campaign_id = '202201' GROUP BY 1),
       a AS (SELECT ucode code, sum(i(bednet)) n_all, sum(i(bednet)) FILTER (WHERE exclude = '0') n_kept FROM mon2 GROUP BY 1)
  SELECT count(*), count(*) FILTER (WHERE s.n = a.n_all), count(*) FILTER (WHERE s.n = a.n_kept) FROM s LEFT JOIN a USING (code)""")
show('phase 1 Facts sheet vs monitoring reports: localities | Facts houses protected and nets | monitoring houses covered and nets', """
  SELECT (SELECT count(*) FROM f1), (SELECT sum(i("Houses protected")) FROM f1), (SELECT sum(i("distributed LLINs")) FROM f1),
         (SELECT sum(i(houses_covered)) FROM v1), (SELECT sum(i("012-LLINs (rprtd)")) FROM v1)""")
