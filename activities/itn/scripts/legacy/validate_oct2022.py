"""Validate (stage 6) the conformed Oct 2022 Hajjah and Amran history (itn018): reports against households, kept
households against the plan, and locality codes against DataRun's org units and the 2026 route.

Sources: <HIST>/households.tsv and visits.tsv (conform_oct2022.py); the plan, from the workbook's locality facts sheet
(`target type` = 1, as for 2021-22); DataRun's org units (datarun_org_unit_2026-11-21); route edition 7. Prints counts only.

Requires duckdb. Usage: python validate_oct2022.py <EXTRACTED_ROOT> <HIST_DIR>
"""
import os
import sys

import duckdb

ROOT, HIST = sys.argv[1], sys.argv[2]
FACTS = 'xlsx/ملف متابعة حملة الناموسيات حجة، وعمران، اكتوبر 2022/Dr.Ghamdan.tsv'
ROUTE = 'xlsx/خط السير للثلاث المراحل 2026 اخير 7/Sheet3.tsv'
OUS = 'datarun_org_unit_2026-11-21/org_unit.tsv'
con = duckdb.connect()


def t(path, root=ROOT):
    return (f"read_csv('{os.path.join(root, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")


def show(title, sql):
    print('==', title)
    for r in con.sql(sql).fetchall():
        print('  ', r)


con.sql("CREATE MACRO i(x) AS TRY_CAST(TRY_CAST(x AS DOUBLE) AS BIGINT)")
con.sql(f"CREATE TABLE hh AS SELECT * FROM {t('households.tsv', HIST)}")
con.sql(f"CREATE TABLE vi AS SELECT * FROM {t('visits.tsv', HIST)}")
con.sql(f"CREATE TABLE fa AS SELECT * FROM {t(FACTS)} WHERE \"target type\" = '1'")
con.sql(f"CREATE TABLE ou AS SELECT org_unit_code AS code, org_unit_level AS level FROM {t(OUS)}")
con.sql(f"CREATE TABLE rt AS SELECT DISTINCT PPC AS code FROM {t(ROUTE)} WHERE exclude = '0'")
kept = "removed_by_review = 'no'"

show('reports against their kept households: reports with households | houses equal | nets equal | people equal', """
  SELECT count(*), count(*) FILTER (WHERE i(reported_houses) = i(household_rows_kept)),
         count(*) FILTER (WHERE i(reported_nets) = i(nets_kept)), count(*) FILTER (WHERE i(reported_population) = i(population_kept))
  FROM vi WHERE visit_source = 'village report' AND i(household_rows_kept) > 0""")
show('plan against kept households: planned localities | planned houses, people, nets | kept households, people, nets', f"""
  SELECT (SELECT count(DISTINCT "000-Code") FROM fa), (SELECT sum(i("Houses Planned")) FROM fa),
         (SELECT sum(i("total Population planned")) FROM fa), (SELECT sum(i("LLINs (plnd)")) FROM fa),
         count(*), sum(i(population)), sum(i(nets)) FROM hh WHERE {kept}""")
show('planned localities: with kept households | localities with kept households that are not planned', f"""
  WITH k AS (SELECT DISTINCT org_unit_code c FROM hh WHERE {kept})
  SELECT (SELECT count(DISTINCT "000-Code") FROM fa WHERE "000-Code" IN (SELECT c FROM k)),
         (SELECT count(*) FROM k WHERE c NOT IN (SELECT "000-Code" FROM fa))""")
show('kept household localities by code: DataRun level (5 = locality), on route edition 7 | localities | kept households', f"""
  SELECT coalesce(ou.level, 'not in DataRun') AS level, h.org_unit_code IN (SELECT code FROM rt) AS on_route_7,
         count(DISTINCT h.org_unit_code), count(*)
  FROM hh h LEFT JOIN ou ON ou.code = h.org_unit_code WHERE {kept} GROUP BY ALL ORDER BY 4 DESC""")
show('kept code lengths not 11 digits: length | localities | kept households', f"""
  SELECT length(org_unit_code), count(DISTINCT org_unit_code), count(*) FROM hh WHERE {kept} AND length(org_unit_code) <> 11
  GROUP BY 1 ORDER BY 3 DESC""")
show('duplicate household keys: keys on 2 rows | one copy removed | both kept | both removed', """
  SELECT count(*), count(*) FILTER (WHERE k = 1), count(*) FILTER (WHERE k = 2), count(*) FILTER (WHERE k = 0) FROM (
    SELECT household_row_id, count(*) FILTER (WHERE removed_by_review = 'no') k FROM hh
    WHERE household_row_id IS NOT NULL GROUP BY 1 HAVING count(*) = 2)""")
