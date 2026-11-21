"""Validate the conformed Dec 2023 household history (stage 6). Measures only; corrects nothing.

References, compared separately:
  reported   the village report's own totals (houses, people, nets)
  supply     Access `warehouse`: the Kobo warehouse reports, nets each team received per day and returned on its
             last day, with the review's `excluded` flag applied
  derived    Access `receivedvsdelivered` (per team) and `TargetUnified` (per locality): summaries of the same data
  plan       Access `ITNTarget` (team x locality, `exclude` = 0) and the system database's daily team targets (campaign 1)
Row checks: nets rule, internal counts, locality code among DataRun's org units, duplicate tiers.

Writes <HISTORY>/validation_team_totals.tsv and <HISTORY>/validation_households.tsv; prints summaries.

Requires duckdb. Usage: python validate_dec2023.py <EXTRACTED_ROOT> <HISTORY_DIR>  (org units: datarun_org_unit_2026-11-21/)
"""
import os
import sys

import duckdb

ROOT, HIST = sys.argv[1], sys.argv[2]
ACC, SYS, OUS = 'ITNSHajjaDec2023/', 'nmcpsysdb_2024-07-30/', 'datarun_org_unit_2026-11-21/org_unit.tsv'
con = duckdb.connect()


def t(path, root=ROOT):
    return (f"read_csv('{os.path.join(root, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")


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
show('reported vs households, kept reports (DONE / IN_PROGRESS): visits | equal to all households: houses, people, nets | '
     'equal to kept households: houses, people, nets | totals reported houses, people, nets | totals kept houses, people, nets', f"""
  WITH s AS (SELECT visit_key, count(*) h, sum(i(population)) p, sum(i(nets)) n, count(*) FILTER (WHERE {kept}) kh,
                    sum(i(population)) FILTER (WHERE {kept}) kp, sum(i(nets)) FILTER (WHERE {kept}) kn FROM hh GROUP BY 1)
  SELECT count(*),
         count(*) FILTER (WHERE i(v.reported_houses) = s.h), count(*) FILTER (WHERE i(v.reported_population) = s.p), count(*) FILTER (WHERE i(v.reported_nets) = s.n),
         count(*) FILTER (WHERE i(v.reported_houses) = s.kh), count(*) FILTER (WHERE i(v.reported_population) = s.kp), count(*) FILTER (WHERE i(v.reported_nets) = s.kn),
         sum(i(v.reported_houses)), sum(i(v.reported_population)), sum(i(v.reported_nets)), sum(s.kh), sum(s.kp), sum(s.kn)
  FROM vi v LEFT JOIN s USING (visit_key) WHERE v.visit_removed_by_review = 'no' AND v.visit_status IN ('DONE', 'IN_PROGRESS')""")

# --- team totals ----------------------------------------------------------------------------------
con.sql(f"CREATE TABLE wh AS SELECT * FROM {t(ACC + 'warehouse.tsv')}")
show('warehouse reports: rows | excluded | repeated (submission, index) rows | teams | received / returned (kept rows) | received / returned (excluded rows)', """
  SELECT count(*), count(*) FILTER (WHERE excluded = '1'),
         (SELECT count(*) FROM (SELECT _submission__uuid, _index FROM wh GROUP BY ALL HAVING count(*) > 1)),
         count(DISTINCT "Team No#"), sum(i("LLINs received")) FILTER (WHERE excluded = '0'), sum(i("returned last day")) FILTER (WHERE excluded = '0'),
         sum(i("LLINs received")) FILTER (WHERE excluded = '1'), sum(i("returned last day")) FILTER (WHERE excluded = '1') FROM wh""")
con.sql(f"""CREATE TABLE kt AS SELECT team_code_raw AS team, count(*) FILTER (WHERE {kept}) kept_rows, sum(i(nets)) FILTER (WHERE {kept}) kept_nets,
              sum(i(population)) FILTER (WHERE {kept}) kept_people FROM hh GROUP BY 1""")
con.sql("""CREATE TABLE wt AS SELECT "Team No#" AS team, sum(i("LLINs received")) received, sum(i("returned last day")) returned
           FROM wh WHERE excluded = '0' GROUP BY 1""")
con.sql(f"""CREATE TABLE rd AS SELECT teamleaders_teamid AS team, sum(i(totalrecieved)) sheet_received, sum(i(totaldelivered)) sheet_delivered
            FROM {t(ACC + 'receivedvsdelivered.tsv')} GROUP BY 1""")
con.sql(f"""CREATE TABLE pl AS SELECT teamid AS team, sum(i(lins)) plan_nets, sum(i(pop)) plan_people, count(DISTINCT code) plan_localities
            FROM {t(ACC + 'ITNTarget.tsv')} WHERE exclude = '0' GROUP BY 1""")
con.sql("""CREATE TABLE teams AS
    SELECT team, k.kept_rows, k.kept_nets, k.kept_people, w.received, w.returned, w.received - coalesce(w.returned, 0) AS net_issued,
           r.sheet_received, r.sheet_delivered, p.plan_nets, p.plan_people, p.plan_localities
    FROM kt k FULL JOIN wt w USING (team) FULL JOIN rd r USING (team) FULL JOIN pl p USING (team)""")
con.sql(f"COPY (SELECT * FROM teams ORDER BY i(team)) TO '{os.path.join(HIST, 'validation_team_totals.tsv')}' (DELIMITER '\t', HEADER)")
show('teams: with kept households | with warehouse reports | with a received-vs-delivered row | with a plan | kept households but no warehouse report | warehouse report but no kept households', """
  SELECT count(kept_nets), count(received), count(sheet_received), count(plan_nets),
         list(team ORDER BY i(team)) FILTER (WHERE kept_nets IS NOT NULL AND received IS NULL), list(team ORDER BY i(team)) FILTER (WHERE received IS NOT NULL AND kept_nets IS NULL)
  FROM teams""")
show('supply: teams with both | kept nets = received - returned | within 1% | beyond 1% | kept above received - returned | totals kept, received, returned', """
  SELECT count(*), count(*) FILTER (WHERE kept_nets = net_issued),
         count(*) FILTER (WHERE kept_nets <> net_issued AND abs(kept_nets - net_issued) <= 0.01 * net_issued),
         count(*) FILTER (WHERE abs(kept_nets - net_issued) > 0.01 * net_issued), count(*) FILTER (WHERE kept_nets > net_issued),
         sum(kept_nets), sum(received), sum(returned)
  FROM teams WHERE kept_nets IS NOT NULL AND received IS NOT NULL""")
show('supply, beyond 1%: teams below received - returned | of which no return recorded | largest shortfall | teams above | largest excess', """
  SELECT count(*) FILTER (WHERE kept_nets < net_issued), count(*) FILTER (WHERE kept_nets < net_issued AND coalesce(returned, 0) = 0),
         max(net_issued - kept_nets), count(*) FILTER (WHERE kept_nets > net_issued), max(kept_nets - net_issued)
  FROM teams WHERE kept_nets IS NOT NULL AND received IS NOT NULL AND abs(kept_nets - net_issued) > 0.01 * net_issued""")
show('received-vs-delivered sheet: teams | received = warehouse reports | delivered = kept nets | totals received, delivered', """
  SELECT count(*), count(*) FILTER (WHERE sheet_received = received), count(*) FILTER (WHERE sheet_delivered = kept_nets), sum(sheet_received), sum(sheet_delivered)
  FROM teams WHERE sheet_received IS NOT NULL""")
show('TargetUnified (per locality): localities | distributed = kept nets | houses covered = kept households | totals distributed, houses covered', f"""
  WITH k AS (SELECT org_unit_code code, sum(i(nets)) FILTER (WHERE {kept}) n, count(*) FILTER (WHERE {kept}) h FROM hh GROUP BY 1),
       u AS (SELECT code, sum(i(distributeditns)) d, sum(i(housescovered)) hc FROM {t(ACC + 'TargetUnified.tsv')} GROUP BY 1)
  SELECT count(*), count(*) FILTER (WHERE u.d = k.n), count(*) FILTER (WHERE u.hc = k.h), sum(u.d), sum(u.hc) FROM u LEFT JOIN k USING (code)""")
show('plan: ITNTarget localities kept / excluded, nets, people | daily team targets (campaign 1): rows, teams, nets, people | '
     'daily-target team ids found among ITNTarget team ids', f"""
  WITH a AS (SELECT count(*) FILTER (WHERE exclude = '0') r, count(*) FILTER (WHERE exclude <> '0') x,
                    sum(i(lins)) FILTER (WHERE exclude = '0') n, sum(i(pop)) FILTER (WHERE exclude = '0') p FROM {t(ACC + 'ITNTarget.tsv')}),
       d AS (SELECT count(*) r, count(DISTINCT team_id) tm, sum(i(itns)) n, sum(i(population)) p,
                    count(DISTINCT team_id) FILTER (WHERE team_id IN (SELECT teamid FROM {t(ACC + 'ITNTarget.tsv')})) found
             FROM {t(SYS + 'public.c_daily_teams_targets.tsv')} WHERE campaign_id = '1')
  SELECT a.r, a.x, a.n, a.p, d.r, d.tm, d.n, d.p, d.found FROM a, d""")
show('plan vs kept: teams with a plan | kept nets, planned nets | kept people, planned people', """
  SELECT count(plan_nets), sum(kept_nets) FILTER (WHERE plan_nets IS NOT NULL), sum(plan_nets),
         sum(kept_people) FILTER (WHERE plan_nets IS NOT NULL), sum(plan_people) FROM teams""")
show('plan localities: planned (not excluded) | with a kept report | kept-report localities not planned', f"""
  WITH p AS (SELECT DISTINCT code FROM {t(ACC + 'ITNTarget.tsv')} WHERE exclude = '0'),
       v AS (SELECT DISTINCT org_unit_code FROM vi WHERE visit_removed_by_review = 'no')
  SELECT count(*), count(*) FILTER (WHERE p.code IN (SELECT org_unit_code FROM v)),
         (SELECT count(*) FROM v WHERE org_unit_code NOT IN (SELECT code FROM p)) FROM p""")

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
           THEN count(*) FILTER (WHERE {kept}) OVER (PARTITION BY org_unit_code, card, nm) END AS c_t1,
      CASE WHEN {kept} AND card IS NOT NULL THEN count(*) FILTER (WHERE {kept}) OVER (PARTITION BY org_unit_code, card) END AS c_card,
      CASE WHEN {kept} AND nm IS NOT NULL THEN count(*) FILTER (WHERE {kept}) OVER (PARTITION BY org_unit_code, nm) END AS c_name,
      CASE WHEN {kept} AND card IS NOT NULL AND nm IS NOT NULL
           THEN count(DISTINCT CASE WHEN {kept} THEN org_unit_code END) OVER (PARTITION BY team_code_raw, card, nm) END AS c_t4
      FROM chk""")
con.sql(f"""COPY (SELECT visit_key, household_row_id, org_unit_code, team_code_raw, removed_by_review, nets_rule, sexes_sum_ok, children_ok,
                  displaced_ok, code_in_datarun, c_t1 AS same_card_name_in_locality, c_card AS same_card_in_locality, c_name AS same_name_in_locality,
                  c_t4 AS localities_with_same_card_name_team, _src_file, _src_object, _src_row
           FROM d ORDER BY i(_src_row)) TO '{os.path.join(HIST, 'validation_households.tsv')}' (DELIMITER '\t', HEADER)""")
show('nets rule on kept rows', f"SELECT nets_rule, count(*) FROM d WHERE {kept} GROUP BY ALL ORDER BY 2 DESC")
show('counts on kept rows: sexes ok / not | children ok / not | displaced ok / not', f"""
  SELECT count(*) FILTER (WHERE sexes_sum_ok), count(*) FILTER (WHERE NOT sexes_sum_ok), count(*) FILTER (WHERE children_ok),
         count(*) FILTER (WHERE NOT children_ok), count(*) FILTER (WHERE displaced_ok), count(*) FILTER (WHERE NOT displaced_ok)
  FROM d WHERE {kept}""")
show('locality code among DataRun org units: all rows yes / no | kept rows yes / no', f"""
  SELECT count(*) FILTER (WHERE code_in_datarun), count(*) FILTER (WHERE NOT code_in_datarun),
         count(*) FILTER (WHERE {kept} AND code_in_datarun), count(*) FILTER (WHERE {kept} AND NOT code_in_datarun) FROM d""")
show('kept rows with codes not among DataRun org units: code length, codes, rows, longest DataRun code each starts with (length, level), codes in ITNTarget', f"""
  WITH c AS (SELECT org_unit_code code, count(*) n FROM d WHERE {kept} AND NOT code_in_datarun GROUP BY 1),
       pre AS (SELECT c.code, max_by(o.level, length(o.code)) lvl, max(length(o.code)) len FROM c JOIN ous o ON starts_with(c.code, o.code) GROUP BY 1)
  SELECT length(code), count(*), sum(n), list(DISTINCT (pre.len, pre.lvl)), count(*) FILTER (WHERE code IN (SELECT code FROM {t(ACC + 'ITNTarget.tsv')}))
  FROM c LEFT JOIN pre USING (code) GROUP BY 1 ORDER BY 1""")
show('card number on kept rows: rows with a card | top lengths (length, rows)', f"""
  SELECT count(card), (SELECT list((l, n) ORDER BY n DESC)[1:5] FROM (SELECT length(card) l, count(*) n FROM d WHERE {kept} AND card IS NOT NULL GROUP BY 1)) FROM d WHERE {kept}""")
show('duplicate tiers on kept rows: T1 card+name+locality | T2 card+locality, not T1 | T3 name+locality, no shared card | T4 card+name+team in more than one locality', f"""
  SELECT count(*) FILTER (WHERE c_t1 > 1), count(*) FILTER (WHERE c_card > 1 AND NOT coalesce(c_t1 > 1, false)),
         count(*) FILTER (WHERE c_name > 1 AND NOT coalesce(c_card > 1, false)), count(*) FILTER (WHERE c_t4 > 1)
  FROM d WHERE {kept}""")
show('the two plans per team (ITNTarget not excluded vs daily targets campaign 1): teams | nets equal | people equal', f"""
  WITH a AS (SELECT teamid team, sum(i(lins)) n, sum(i(pop)) p FROM {t(ACC + 'ITNTarget.tsv')} WHERE exclude = '0' GROUP BY 1),
       b AS (SELECT team_id team, sum(i(itns)) n, sum(i(population)) p FROM {t(SYS + 'public.c_daily_teams_targets.tsv')} WHERE campaign_id = '1' GROUP BY 1)
  SELECT count(*), count(*) FILTER (WHERE a.n = b.n), count(*) FILTER (WHERE a.p = b.p) FROM a FULL JOIN b USING (team)""")
show('ITNTarget exclude = 1 rows: rows | their localities also on a kept plan row | of those, kept row has another team', f"""
  WITH x AS (SELECT code, teamid FROM {t(ACC + 'ITNTarget.tsv')} WHERE exclude <> '0'),
       k AS (SELECT code, teamid FROM {t(ACC + 'ITNTarget.tsv')} WHERE exclude = '0')
  SELECT count(*), count(*) FILTER (WHERE x.code IN (SELECT code FROM k)),
         count(*) FILTER (WHERE EXISTS (SELECT 1 FROM k WHERE k.code = x.code AND k.teamid <> x.teamid)) FROM x""")
