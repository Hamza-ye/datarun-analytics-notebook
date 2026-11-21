"""Validate the conformed 2021-22 household history (stage 6). Measures only; corrects nothing.

References, compared separately, per phase:
  reported   the village report's own totals (houses, people, nets)
  supply     the monitoring workbooks' warehouse reports (Kobo rows): nets each team received per day and returned on
             its last day. Every distinct row counts; only exact copies of one submission row are dropped. (The operation-room
             `duplicate` flag marks every row of a repeated team-day, and those rows come from separate submissions.)
  plan       the locality facts sheets' plan columns for localities on the route (`target type` = 1)
Row checks: nets rule, internal counts, locality code among DataRun's org units, duplicate tiers.

Writes <HISTORY>/validation_team_totals.tsv and <HISTORY>/validation_households.tsv; prints summaries.

Requires duckdb. Usage: python validate_dec2021.py <EXTRACTED_ROOT> <HISTORY_DIR>  (org units: datarun_org_unit_2026-11-21/)
"""
import os
import sys

import duckdb

ROOT, HIST = sys.argv[1], sys.argv[2]
M1 = 'xlsx/ملف المتابعة_حملة 2021، المرحلة 1، الحديدة والمحويت/'
M2 = 'xlsx/ملف المتابعة_حملة 2021، المرحلة 2، الحديدة وتعز/'
OUS = 'datarun_org_unit_2026-11-21/org_unit.tsv'
con = duckdb.connect()


def t(path, root=ROOT):
    return (f"read_csv('{os.path.join(root, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")


def facts_file(folder):
    """The workbook's locality facts sheet, found by its columns (one phase's sheet is named after a reviewer)."""
    hits = []
    for name in sorted(os.listdir(os.path.join(ROOT, folder))):
        if name.endswith('.tsv'):
            with open(os.path.join(ROOT, folder, name), encoding='utf-8') as f:
                cols = f.readline().rstrip('\n').split('\t')
            if 'target type' in cols and '000-Code' in cols:
                hits.append(name)
    assert len(hits) == 1, (folder, hits)
    return folder + hits[0]


def show(title, sql):
    print('==', title)
    for r in con.sql(sql).fetchall():
        print('  ', r)


con.sql("CREATE MACRO i(x) AS TRY_CAST(TRY_CAST(x AS DOUBLE) AS BIGINT)")
con.sql(r"""CREATE MACRO nname(x) AS nullif(trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(
            coalesce(x, ''), '[\x{064B}-\x{0652}\x{0640}]', '', 'g'), '[أإآ]', 'ا', 'g'), 'ى', 'ي', 'g'), 'ة', 'ه', 'g'), '\s+', ' ', 'g')), '')""")
con.sql(f"CREATE TABLE hh AS SELECT * FROM {t('households.tsv', HIST)}")
con.sql(f"CREATE TABLE vi AS SELECT * FROM {t('visits.tsv', HIST)}")
kept = "removed_by_review = 'no'"

# --- reported totals ----------------------------------------------------------------------------
show('reported vs households, village reports DONE / IN_PROGRESS: phase | visits | equal to all households: houses, people, nets | '
     'equal to kept households: houses, people, nets | totals reported houses, people, nets | totals kept houses, people, nets', f"""
  WITH s AS (SELECT visit_key, count(*) h, sum(i(population)) p, sum(i(nets)) n, count(*) FILTER (WHERE {kept}) kh,
                    sum(i(population)) FILTER (WHERE {kept}) kp, sum(i(nets)) FILTER (WHERE {kept}) kn FROM hh GROUP BY 1)
  SELECT v.phase, count(*),
         count(*) FILTER (WHERE i(v.reported_houses) = s.h), count(*) FILTER (WHERE i(v.reported_population) = s.p), count(*) FILTER (WHERE i(v.reported_nets) = s.n),
         count(*) FILTER (WHERE i(v.reported_houses) = s.kh), count(*) FILTER (WHERE i(v.reported_population) = s.kp), count(*) FILTER (WHERE i(v.reported_nets) = s.kn),
         sum(i(v.reported_houses)), sum(i(v.reported_population)), sum(i(v.reported_nets)), sum(s.kh), sum(s.kp), sum(s.kn)
  FROM vi v LEFT JOIN s USING (visit_key) WHERE v.visit_source = 'village report' AND v.visit_status IN ('DONE', 'IN_PROGRESS')
  GROUP BY 1 ORDER BY 1""")

# --- team totals ----------------------------------------------------------------------------------
con.sql(f"""CREATE TABLE wh AS SELECT '1' AS phase, * FROM {t(M1 + 'تقارير امين المخزن (السيرفر).tsv')}
            UNION ALL BY NAME SELECT '2' AS phase, * FROM {t(M2 + 'تقارير امين المخزن (السيرفر).tsv')}""")
con.sql('CREATE TABLE whu AS SELECT DISTINCT phase, _submission__uuid, _index, "Team No.", "Day", "Day-Team No.", "LLINs received", "returned last day", duplicate FROM wh')
show('warehouse reports: phase | rows | exact copies dropped | rows flagged duplicate | repeated team-day keys | of those, all rows flagged | '
     'of those, rows from more than one submission | received, returned (distinct rows)', """
  WITH k AS (SELECT phase, "Day-Team No." key, count(*) n, count(*) FILTER (WHERE duplicate = 'duplicate') d, count(DISTINCT _submission__uuid) subs
             FROM whu GROUP BY ALL HAVING count(*) > 1)
  SELECT u.phase, (SELECT count(*) FROM wh WHERE wh.phase = u.phase), (SELECT count(*) FROM wh WHERE wh.phase = u.phase) - count(*),
         count(*) FILTER (WHERE duplicate = 'duplicate'), (SELECT count(*) FROM k WHERE k.phase = u.phase),
         (SELECT count(*) FROM k WHERE k.phase = u.phase AND d = n), (SELECT count(*) FROM k WHERE k.phase = u.phase AND subs > 1),
         sum(i("LLINs received")), sum(i("returned last day"))
  FROM whu u GROUP BY 1 ORDER BY 1""")
con.sql(f"""CREATE TABLE kt AS SELECT phase, team_code_raw AS team, count(*) FILTER (WHERE {kept}) kept_rows, sum(i(nets)) FILTER (WHERE {kept}) kept_nets,
              sum(i(population)) FILTER (WHERE {kept}) kept_people FROM hh GROUP BY ALL""")
con.sql("""CREATE TABLE wt AS SELECT phase, "Team No." AS team, sum(i("LLINs received")) received, sum(i("returned last day")) returned
           FROM whu GROUP BY ALL""")
con.sql(f"""CREATE TABLE fa AS SELECT '1' AS phase, * FROM {t(facts_file(M1))}
            UNION ALL BY NAME SELECT '2' AS phase, * FROM {t(facts_file(M2))}""")
con.sql("""CREATE TABLE pl AS SELECT phase, "Team no" AS team, sum(i("LLINs (plnd)")) plan_nets, sum(i("total Population planned")) plan_people,
              sum(i("Houses Planned")) plan_houses, count(DISTINCT "000-Code") plan_localities FROM fa WHERE "target type" = '1' GROUP BY ALL""")
con.sql("""CREATE TABLE teams AS
    SELECT phase, team, k.kept_rows, k.kept_nets, k.kept_people, w.received, w.returned, w.received - coalesce(w.returned, 0) AS net_issued,
           p.plan_nets, p.plan_people, p.plan_houses, p.plan_localities
    FROM kt k FULL JOIN wt w USING (phase, team) FULL JOIN pl p USING (phase, team)""")
con.sql(f"COPY (SELECT * FROM teams ORDER BY phase, i(team)) TO '{os.path.join(HIST, 'validation_team_totals.tsv')}' (DELIMITER '\t', HEADER)")
show('teams: phase | with kept households | with warehouse reports | with a plan | kept households but no warehouse report | warehouse report but no kept households', """
  SELECT phase, count(kept_nets), count(received), count(plan_nets),
         list(team ORDER BY i(team)) FILTER (WHERE kept_nets IS NOT NULL AND received IS NULL), list(team ORDER BY i(team)) FILTER (WHERE received IS NOT NULL AND kept_nets IS NULL)
  FROM teams GROUP BY 1 ORDER BY 1""")
show('supply: phase | teams with both | kept nets = received - returned | within 1% | beyond 1% | kept above received - returned | totals kept, received, returned', """
  SELECT phase, count(*), count(*) FILTER (WHERE kept_nets = net_issued),
         count(*) FILTER (WHERE kept_nets <> net_issued AND abs(kept_nets - net_issued) <= 0.01 * net_issued),
         count(*) FILTER (WHERE abs(kept_nets - net_issued) > 0.01 * net_issued), count(*) FILTER (WHERE kept_nets > net_issued),
         sum(kept_nets), sum(received), sum(returned)
  FROM teams WHERE kept_nets IS NOT NULL AND received IS NOT NULL GROUP BY 1 ORDER BY 1""")
show('supply, beyond 1%: phase | teams below received - returned | of which no return recorded | largest shortfall | teams above | largest excess', """
  SELECT phase, count(*) FILTER (WHERE kept_nets < net_issued), count(*) FILTER (WHERE kept_nets < net_issued AND coalesce(returned, 0) = 0),
         max(net_issued - kept_nets), count(*) FILTER (WHERE kept_nets > net_issued), max(kept_nets - net_issued)
  FROM teams WHERE kept_nets IS NOT NULL AND received IS NOT NULL AND abs(kept_nets - net_issued) > 0.01 * net_issued GROUP BY 1 ORDER BY 1""")
show('plan (facts sheets, route localities): phase | teams with a plan | kept nets, planned nets | kept people, planned people | planned houses', """
  SELECT phase, count(plan_nets), sum(kept_nets) FILTER (WHERE plan_nets IS NOT NULL), sum(plan_nets),
         sum(kept_people) FILTER (WHERE plan_nets IS NOT NULL), sum(plan_people), sum(plan_houses) FROM teams GROUP BY 1 ORDER BY 1""")
show('plan localities: phase | planned (route) | with a village report | with kept households | localities with kept households that are not planned', f"""
  WITH p AS (SELECT DISTINCT phase, "000-Code" code FROM fa WHERE "target type" = '1'),
       v AS (SELECT DISTINCT phase, org_unit_code code FROM vi WHERE visit_source = 'village report'),
       k AS (SELECT DISTINCT phase, org_unit_code code FROM hh WHERE {kept} AND org_unit_code IS NOT NULL)
  SELECT p.phase, count(*), count(*) FILTER (WHERE (p.phase, p.code) IN (SELECT (phase, code) FROM v)),
         count(*) FILTER (WHERE (p.phase, p.code) IN (SELECT (phase, code) FROM k)),
         (SELECT count(*) FROM k WHERE k.phase = p.phase AND (k.phase, k.code) NOT IN (SELECT (phase, code) FROM p))
  FROM p GROUP BY 1 ORDER BY 1""")

# --- row checks ---------------------------------------------------------------------------------
con.sql(f"CREATE TABLE ous AS SELECT org_unit_code AS code, org_unit_level AS level FROM {t(OUS)} WHERE org_unit_code IS NOT NULL")
con.sql("""CREATE TABLE chk AS SELECT h.*,
      CASE WHEN i(population) IS NULL OR i(nets) IS NULL THEN 'missing'
           WHEN i(nets) = (i(population) + 1) // 2 AND i(nets) = greatest(1, i(population) // 2) THEN 'both rules'
           WHEN i(nets) = (i(population) + 1) // 2 THEN 'ceil(people/2)'
           WHEN i(nets) = greatest(1, i(population) // 2) THEN 'floor(people/2), min 1'
           WHEN i(nets) > i(population) THEN 'nets > people'
           WHEN i(nets) < greatest(1, i(population) // 2) THEN 'below floor'
           ELSE 'above ceil' END AS nets_rule,
      (i(population) = i(male) + i(female)) AS sexes_sum_ok,
      (i(children_male) <= i(male) AND i(children_female) + coalesce(i(pregnant), 0) <= i(female)) AS children_ok,
      (coalesce(i(displaced), 0) <= i(population)) AS displaced_ok,
      (org_unit_code IN (SELECT code FROM ous)) AS code_in_datarun,
      nullif(card_number, '') AS card, nname(household_name) AS nm FROM hh h""")
con.sql(f"""CREATE TABLE d AS SELECT *,
      CASE WHEN {kept} AND card IS NOT NULL AND nm IS NOT NULL
           THEN count(*) FILTER (WHERE {kept}) OVER (PARTITION BY phase, org_unit_code, card, nm) END AS c_t1,
      CASE WHEN {kept} AND card IS NOT NULL THEN count(*) FILTER (WHERE {kept}) OVER (PARTITION BY phase, org_unit_code, card) END AS c_card,
      CASE WHEN {kept} AND nm IS NOT NULL THEN count(*) FILTER (WHERE {kept}) OVER (PARTITION BY phase, org_unit_code, nm) END AS c_name,
      CASE WHEN {kept} AND card IS NOT NULL AND nm IS NOT NULL
           THEN count(DISTINCT CASE WHEN {kept} THEN org_unit_code END) OVER (PARTITION BY phase, team_code_raw, card, nm) END AS c_t4
      FROM chk""")
con.sql(f"""COPY (SELECT phase, visit_key, household_row_id, org_unit_code, team_code_raw, removed_by_review, nets_rule, sexes_sum_ok, children_ok,
                  displaced_ok, code_in_datarun, c_t1 AS same_card_name_in_locality, c_card AS same_card_in_locality, c_name AS same_name_in_locality,
                  c_t4 AS localities_with_same_card_name_team, _src_file, _src_object, _src_row
           FROM d ORDER BY phase, i(_src_row)) TO '{os.path.join(HIST, 'validation_households.tsv')}' (DELIMITER '\t', HEADER)""")
show('nets rule on kept rows: phase, rule, rows', f"SELECT phase, nets_rule, count(*) FROM d WHERE {kept} GROUP BY ALL ORDER BY 1, 3 DESC")
show('counts on kept rows: phase | sexes ok / not | children ok / not | displaced ok / not', f"""
  SELECT phase, count(*) FILTER (WHERE sexes_sum_ok), count(*) FILTER (WHERE NOT sexes_sum_ok), count(*) FILTER (WHERE children_ok),
         count(*) FILTER (WHERE NOT children_ok), count(*) FILTER (WHERE displaced_ok), count(*) FILTER (WHERE NOT displaced_ok)
  FROM d WHERE {kept} GROUP BY 1 ORDER BY 1""")
show('locality code among DataRun org units, kept rows: phase | yes | no | no code', f"""
  SELECT phase, count(*) FILTER (WHERE code_in_datarun), count(*) FILTER (WHERE NOT code_in_datarun), count(*) FILTER (WHERE org_unit_code IS NULL)
  FROM d WHERE {kept} GROUP BY 1 ORDER BY 1""")
show('kept rows with codes not among DataRun org units: phase, code length, codes, rows, longest DataRun code each starts with (length, level), codes planned', f"""
  WITH c AS (SELECT phase, org_unit_code code, count(*) n FROM d WHERE {kept} AND NOT code_in_datarun GROUP BY ALL),
       pre AS (SELECT c.code, max_by(o.level, length(o.code)) lvl, max(length(o.code)) len FROM c JOIN ous o ON starts_with(c.code, o.code) GROUP BY 1)
  SELECT phase, length(code), count(*), sum(n), list(DISTINCT (pre.len, pre.lvl)),
         count(*) FILTER (WHERE (phase, code) IN (SELECT (phase, "000-Code") FROM fa WHERE "target type" = '1'))
  FROM c LEFT JOIN pre USING (code) GROUP BY ALL ORDER BY 1, 2""")
con.sql(f"""CREATE TABLE src_village AS
    SELECT '1' AS phase, _src_row, village_da FROM {t('ITNSDEC2024/houses_2021_reviewed.tsv')}
    UNION ALL SELECT '2', _src_row, village_da FROM {t(M2 + 'على مستوى المنزل.tsv')}""")
show('kept rows with codes not among DataRun org units, by kind: phase | facts type 0 (outside the route) | facts type 1 (route) | '
     'village recorded as outside the route | rows | codes', f"""
  SELECT d.phase, (d.phase, d.org_unit_code) IN (SELECT (phase, "000-Code") FROM fa WHERE "target type" = '0'),
         (d.phase, d.org_unit_code) IN (SELECT (phase, "000-Code") FROM fa WHERE "target type" = '1'),
         s.village_da = 'خارج خط السير', count(*), count(DISTINCT d.org_unit_code)
  FROM d LEFT JOIN src_village s ON s.phase = d.phase AND s._src_row = d._src_row
  WHERE {kept} AND NOT d.code_in_datarun GROUP BY ALL ORDER BY 1, 5 DESC""")
show('kept rows whose village is recorded as outside the route: phase | rows | nets | codes | of those codes, DataRun org units', f"""
  SELECT d.phase, count(*), sum(i(d.nets)), count(DISTINCT d.org_unit_code), count(DISTINCT d.org_unit_code) FILTER (WHERE d.code_in_datarun)
  FROM d JOIN src_village s ON s.phase = d.phase AND s._src_row = d._src_row WHERE {kept} AND s.village_da = 'خارج خط السير' GROUP BY 1 ORDER BY 1""")
show('card number on kept rows: phase | rows | with a card | top lengths (length, rows)', f"""
  SELECT phase, count(*), count(card), (SELECT list((l, n) ORDER BY n DESC)[1:4] FROM (SELECT length(card) l, count(*) n FROM d d2
         WHERE d2.phase = d.phase AND {kept} AND card IS NOT NULL GROUP BY 1)) FROM d WHERE {kept} GROUP BY 1 ORDER BY 1""")
show('duplicate tiers on kept rows: phase | T1 card+name+locality | T2 card+locality, not T1 | T3 name+locality, no shared card | T4 card+name+team in more than one locality', f"""
  SELECT phase, count(*) FILTER (WHERE c_t1 > 1), count(*) FILTER (WHERE c_card > 1 AND NOT coalesce(c_t1 > 1, false)),
         count(*) FILTER (WHERE c_name > 1 AND NOT coalesce(c_card > 1, false)), count(*) FILTER (WHERE c_t4 > 1)
  FROM d WHERE {kept} GROUP BY 1 ORDER BY 1""")
