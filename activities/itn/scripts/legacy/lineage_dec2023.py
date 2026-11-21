"""Measure the Dec 2023 (Hajjah, Kobo) lineage (stage 2): which tables are the same data at which point.

Sources: Access ITNSHajjaDec2023 (mainhouse = village reports, houses = households, both with `excluded`),
the 2024-07-30 system database's village reports (campaign 202312), import errors and campaign days, the
Dec 2023 monitoring workbook's raw sheets, and the 2026 Hajjah planning workbook built from Dec 2023 data.
A report's `excluded` status counts as excluded only when every copy of it is excluded.
Measures only; prints results.

Requires duckdb. Usage: python lineage_dec2023.py <EXTRACTED_ROOT>
"""
import os
import sys

import duckdb

ROOT = sys.argv[1]
ACC, SYS = 'ITNSHajjaDec2023/', 'nmcpsysdb_2024-07-30/'
MON = 'xlsx/legacy-manual-summarize-ملف متابعة الناموسيات حجة ديسمبر 2023/'
PLAN = 'xlsx/ملف التخطيط لحجة 2026 بيانات 2023/'
con = duckdb.connect()


def t(path):
    return (f"read_csv('{os.path.join(ROOT, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")


def show(title, sql):
    print('==', title)
    for r in con.sql(sql).fetchall():
        print('  ', r)


con.sql("CREATE MACRO i(x) AS TRY_CAST(TRY_CAST(x AS DOUBLE) AS BIGINT)")
con.sql(f"CREATE TABLE mh AS SELECT * FROM {t(ACC + 'mainhouse.tsv')}")
con.sql(f"CREATE TABLE ho AS SELECT * FROM {t(ACC + 'houses.tsv')}")
con.sql(f"CREATE TABLE sm AS SELECT * FROM {t(SYS + 'public.c_itns_kobo_main_team_staging.tsv')} WHERE campaign_code = '202312'")
con.sql(f"CREATE TABLE er AS SELECT * FROM {t(SYS + 'public.e_kobo_itns_team_main_import_errors.tsv')}")
con.sql(f"CREATE TABLE cd AS SELECT * FROM {t(SYS + 'public.m_campaigndays.tsv')}")
con.sql(f"CREATE TABLE mr AS SELECT * FROM {t(MON + 'raw-تقرير القرى.tsv')}")
con.sql(f"CREATE TABLE mhh AS SELECT * FROM {t(MON + 'على مستوى المنزل-raw-details.tsv')}")
con.sql(f"CREATE TABLE pl AS SELECT * FROM {t(PLAN + 'على مستوى المنزل.tsv')}")
# one row per report and per household (first copy), with the report excluded only if every copy is
con.sql("""CREATE TABLE r1 AS SELECT * REPLACE (ex AS excluded) FROM (
             SELECT *, min(excluded) OVER (PARTITION BY report_uid) ex FROM mh) QUALIFY row_number() OVER (PARTITION BY report_uid ORDER BY i(_src_row)) = 1""")
con.sql("CREATE TABLE h1 AS SELECT * FROM ho QUALIFY row_number() OVER (PARTITION BY house_uuid ORDER BY excluded, i(_src_row)) = 1")

# --- village reports ----------------------------------------------------------------------------
show('Access report rows: rows | distinct report_uid | distinct _uuid | excluded rows | not sent | first / last submission', """
  SELECT count(*), count(DISTINCT report_uid), count(DISTINCT _uuid), count(*) FILTER (WHERE excluded = '1'), count(*) FILTER (WHERE sent = '0'),
         min(_submission_time), max(_submission_time) FROM mh""")
show('reports imported twice: copies kept / excluded, reports', """
  SELECT ex, count(*) FROM (SELECT report_uid, list(excluded ORDER BY excluded) ex FROM mh GROUP BY 1 HAVING count(*) > 1) GROUP BY ex""")
show('reports: distinct | excluded (every copy) | not sent | not sent with a Kobo id', """
  SELECT count(*), count(*) FILTER (WHERE excluded = '1'), count(*) FILTER (WHERE sent = '0'), count(*) FILTER (WHERE sent = '0' AND _id IS NOT NULL) FROM r1""")
show('campaign days (system DB): first / last day date, days', "SELECT min(campaign_daydate), max(campaign_daydate), count(*) FROM cd")
show('reports by submission date before / from day 1 (2023-12-05): reports, excluded', """
  SELECT _submission_time < '2023-12-05', count(*), count(*) FILTER (WHERE excluded = '1') FROM r1 GROUP BY 1 ORDER BY 1""")
show('report type and status (distinct reports): type, status, reports, excluded', """
  SELECT "Select the type of report", "Status", count(*), count(*) FILTER (WHERE excluded = '1') FROM r1 GROUP BY ALL ORDER BY 3 DESC""")
show('system DB reports (202312): rows | in Access | deleted | rows with review fields | first / last submission', """
  SELECT count(*), count(*) FILTER (WHERE _uuid IN (SELECT _uuid FROM mh)), count(*) FILTER (WHERE deleted = 't'),
         count(*) FILTER (WHERE coalesce(_reviewed_team_leader, _reviewed_team_no, _reviewed_or) IS NOT NULL), min(_submission_time), max(_submission_time) FROM sm""")
show('Access reports by presence in the system DB: in system DB?, submitted before 2023-12-05 / 2023-12-05 to 12-10 / after, reports, excluded', """
  SELECT _uuid IN (SELECT _uuid FROM sm), CASE WHEN _submission_time < '2023-12-05' THEN 'before' WHEN _submission_time < '2023-12-11' THEN 'Dec 5-10' ELSE 'after' END,
         count(*), count(*) FILTER (WHERE excluded = '1') FROM r1 GROUP BY ALL ORDER BY 1, 2""")
show('shared reports, system DB vs Access: shared | locality code equal | team equal | houses equal | nets equal | status equal', """
  SELECT count(*), count(*) FILTER (WHERE s.vcode = a.vcode), count(*) FILTER (WHERE s.team_id = a.team_id),
         count(*) FILTER (WHERE i(s.report_houses) = i(a.houses_covered)), count(*) FILTER (WHERE i(s.report_itns) = i(a.bednets)),
         count(*) FILTER (WHERE s.progress_status = a."Status")
  FROM sm s JOIN r1 a USING (_uuid)""")
show('import errors that are Dec 2023 reports: rows | also in the system DB staging table', """
  SELECT count(*), count(*) FILTER (WHERE _uuid IN (SELECT _uuid FROM sm)) FROM er WHERE _uuid IN (SELECT _uuid FROM mh)""")
show('monitoring raw reports: rows | in Access | submission time of those not in Access', """
  SELECT count(*), count(*) FILTER (WHERE _uuid IN (SELECT _uuid FROM mh)), list(_submission_time) FILTER (WHERE _uuid NOT IN (SELECT _uuid FROM mh)) FROM mr""")

# --- households ---------------------------------------------------------------------------------
show('Access household rows: rows | distinct house_uuid | excluded rows | attached to an Access report | first / last entry', """
  SELECT count(*), count(DISTINCT house_uuid), count(*) FILTER (WHERE excluded = '1'),
         count(*) FILTER (WHERE parent_report_uid IN (SELECT report_uid FROM mh)), min(dtime), max(dtime) FROM ho""")
show('households imported twice: under a report imported twice? | copies kept / excluded | values identical | households', """
  SELECT bool_and(dup_report), ex, bool_and(same), count(*) FROM (
    SELECT house_uuid, bool_or(parent_report_uid IN (SELECT report_uid FROM mh GROUP BY 1 HAVING count(*) > 1)) dup_report,
           list(excluded ORDER BY excluded) ex, count(DISTINCT (hname, population, bednet, couponid, ppcc)) = 1 same
    FROM ho GROUP BY 1 HAVING count(*) > 1) GROUP BY ex ORDER BY 4 DESC""")
show('household rows by report status: report excluded?, household excluded?, rows', """
  SELECT r.excluded, h.excluded, count(*) FROM ho h LEFT JOIN r1 r ON r.report_uid = h.parent_report_uid GROUP BY ALL ORDER BY 1, 2""")
show('distinct households: total | kept | excluded', "SELECT count(*), count(*) FILTER (WHERE excluded = '0'), count(*) FILTER (WHERE excluded = '1') FROM h1")
show('report houses vs distinct households under it: reports with households | houses_covered = all households | kept reports with kept households | = kept households | nets = kept nets', """
  WITH s AS (SELECT parent_report_uid, count(*) n, count(*) FILTER (WHERE excluded = '0') k, sum(i(bednet)) FILTER (WHERE excluded = '0') kn FROM h1 GROUP BY 1)
  SELECT count(*), count(*) FILTER (WHERE i(a.houses_covered) = s.n), count(*) FILTER (WHERE a.excluded = '0' AND s.k > 0),
         count(*) FILTER (WHERE a.excluded = '0' AND s.k > 0 AND i(a.houses_covered) = s.k), count(*) FILTER (WHERE a.excluded = '0' AND s.k > 0 AND i(a.bednets) = s.kn)
  FROM r1 a JOIN s ON s.parent_report_uid = a.report_uid""")
show('Access: population = males + females (distinct households)', "SELECT count(*), count(*) FILTER (WHERE i(population) = i(male) + i(female)) FROM h1")
show('monitoring household rows vs Access: rows | in Access | name / population / nets / card / locality differ', """
  SELECT count(*), count(h.house_uuid), count(*) FILTER (WHERE m.hname IS DISTINCT FROM h.hname), count(*) FILTER (WHERE i(m.population) IS DISTINCT FROM i(h.population)),
         count(*) FILTER (WHERE i(m.bednet) IS DISTINCT FROM i(h.bednet)), count(*) FILTER (WHERE m.couponid IS DISTINCT FROM h.couponid),
         count(*) FILTER (WHERE m.ppcc IS DISTINCT FROM h.ppcc)
  FROM mhh m LEFT JOIN h1 h USING (house_uuid)""")

# --- 2026 planning copy -------------------------------------------------------------------------
show('planning copy: rows | distinct house_uuid | in Access | Access households in it: kept, excluded | Access households not in it: kept, excluded', """
  SELECT count(*), count(DISTINCT house_uuid), count(*) FILTER (WHERE house_uuid IN (SELECT house_uuid FROM h1)),
         (SELECT count(*) FILTER (WHERE excluded = '0') FROM h1 WHERE house_uuid IN (SELECT house_uuid FROM pl)),
         (SELECT count(*) FILTER (WHERE excluded = '1') FROM h1 WHERE house_uuid IN (SELECT house_uuid FROM pl)),
         (SELECT count(*) FILTER (WHERE excluded = '0') FROM h1 WHERE house_uuid NOT IN (SELECT house_uuid FROM pl WHERE house_uuid IS NOT NULL)),
         (SELECT count(*) FILTER (WHERE excluded = '1') FROM h1 WHERE house_uuid NOT IN (SELECT house_uuid FROM pl WHERE house_uuid IS NOT NULL)) FROM pl""")
show('planning copy vs Access: shared | name / population / nets / card / locality differ | population differs and equals the sheet\'s resident + displaced columns', """
  SELECT count(*), count(*) FILTER (WHERE p.hname IS DISTINCT FROM h.hname), count(*) FILTER (WHERE i(p.population) IS DISTINCT FROM i(h.population)),
         count(*) FILTER (WHERE i(p.bednet) IS DISTINCT FROM i(h.bednet)), count(*) FILTER (WHERE p.couponid IS DISTINCT FROM h.couponid),
         count(*) FILTER (WHERE p.ppcc IS DISTINCT FROM h.ppcc),
         count(*) FILTER (WHERE i(p.population) IS DISTINCT FROM i(h.population) AND i(p.population) = coalesce(i(p."سكان مقيم"), 0) + coalesce(i(p."سكان نزوح"), 0))
  FROM pl p JOIN h1 h USING (house_uuid)""")
show('planning copy: exclude code, rows', "SELECT exclude, count(*) FROM pl GROUP BY 1 ORDER BY 2 DESC")
