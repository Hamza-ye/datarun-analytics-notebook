"""Validate the conformed Mar 2024 household history (stage 6). Measures only; corrects nothing.

References, compared separately:
  reported   the village report's own totals (houses, people, nets)
  supply     warehouse movement reports (review copy in the system database; its delete flag applied):
             nets delivered to and returned by each team
  sheets     Access teamwarehouse_allphsess (team) and whbalancesheet (warehouse): derived summaries
  plan       Access ITNTargetFinal (team x locality) and the system database's daily team targets (campaign 16)
Row checks: nets rule, internal counts, locality code among DataRun's org units (the maintained location master;
the legacy system database's location list is a static copy), duplicate tiers.

Writes <HISTORY>/validation_team_totals.tsv and <HISTORY>/validation_households.tsv; prints summaries.

Requires duckdb. Usage: python validate_mar2024.py <EXTRACTED_ROOT> <HISTORY_DIR>  (org units: datarun_org_unit_2026-11-21/, see fetch_datarun_org_units.py)
"""
import os
import sys

import duckdb

ROOT, HIST = sys.argv[1], sys.argv[2]
SYS, ACC, OUS = 'nmcpsysdb_2024-07-30/', 'ITNSMarch2024/', 'datarun_org_unit_2026-11-21/org_unit.tsv'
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
show('reported vs household rows, actual reports kept (DONE / IN_PROGRESS): visits | equal to all submitted rows: houses, people, nets | '
     'equal to kept rows: houses, people, nets | totals reported houses, people, nets | totals kept houses, people, nets', f"""
  WITH s AS (SELECT visit_key, count(*) h, sum(i(population)) p, sum(i(nets)) n, count(*) FILTER (WHERE {kept}) kh,
                    sum(i(population)) FILTER (WHERE {kept}) kp, sum(i(nets)) FILTER (WHERE {kept}) kn FROM hh GROUP BY 1)
  SELECT v.phase, count(*),
         count(*) FILTER (WHERE i(v.reported_houses) = s.h), count(*) FILTER (WHERE i(v.reported_population) = s.p), count(*) FILTER (WHERE i(v.reported_nets) = s.n),
         count(*) FILTER (WHERE i(v.reported_houses) = s.kh), count(*) FILTER (WHERE i(v.reported_population) = s.kp), count(*) FILTER (WHERE i(v.reported_nets) = s.kn),
         sum(i(v.reported_houses)), sum(i(v.reported_population)), sum(i(v.reported_nets)), sum(s.kh), sum(s.kp), sum(s.kn)
  FROM vi v LEFT JOIN s USING (visit_key)
  WHERE v.visit_removed_by_review = 'no' AND v.survey_type = 'actualreport' AND v.visit_status IN ('DONE', 'IN_PROGRESS')
  GROUP BY 1 ORDER BY 1""")

show('status follow-ups, kept actual reports: raw status, reports, followed by a later kept actual report of the same team and locality', """
  SELECT v.visit_status_raw, count(*), count(*) FILTER (WHERE EXISTS (SELECT 1 FROM vi x WHERE x.visit_removed_by_review = 'no' AND x.survey_type = 'actualreport'
           AND x.team_code_raw = v.team_code_raw AND x.org_unit_code = v.org_unit_code AND x.entered_at > v.entered_at))
  FROM vi v WHERE v.visit_removed_by_review = 'no' AND v.survey_type = 'actualreport' GROUP BY 1 ORDER BY 2 DESC""")

# --- team totals: supply (movement reports), sheets, plan --------------------------------------
con.sql(f"""CREATE TABLE mv AS SELECT * FROM {t(SYS + 'review.r_itns_kobo_region_wh_movement_staging_review_all.tsv')}
            WHERE campaign_code = '202403'""")
show('movement reports (kept / deleted by review): phase, movement type, rows, nets', """
  SELECT phase, movementtype, count(*) FILTER (WHERE deleted <> 't'), count(*) FILTER (WHERE deleted = 't'),
         sum(coalesce(i(dispensed), i(received), i(returned))) FILTER (WHERE deleted <> 't'),
         sum(coalesce(i(dispensed), i(received), i(returned))) FILTER (WHERE deleted = 't')
  FROM mv WHERE movementtype NOT IN ('initialbalance', 'closingbalance') GROUP BY ALL ORDER BY 1, 2""")
con.sql(f"""CREATE TABLE kt AS SELECT phase, team_code_raw AS team, count(*) FILTER (WHERE {kept}) AS kept_rows,
              sum(i(nets)) FILTER (WHERE {kept}) AS kept_nets, sum(i(population)) FILTER (WHERE {kept}) AS kept_people
            FROM hh GROUP BY ALL""")
con.sql("""CREATE TABLE mvt AS SELECT phase, team_id AS team,
              sum(i(dispensed)) FILTER (WHERE movementtype = 'deliveredtoteams') AS delivered,
              sum(i(returned)) FILTER (WHERE movementtype = 'returnfromteams') AS returned
            FROM mv WHERE deleted <> 't' AND movementtype IN ('deliveredtoteams', 'returnfromteams') GROUP BY ALL""")
con.sql(f"""CREATE TABLE sht AS SELECT phase, teamid AS team, sum(i(received)) sheet_received, sum(i(distributedqty)) sheet_distributed,
              sum(i("return")) sheet_returned FROM {t(ACC + 'teamwarehouse_allphsess.tsv')} GROUP BY ALL""")
con.sql(f"""CREATE TABLE pln AS SELECT phase, coalesce(teamidupdated, teamid) AS team, sum(i(itns)) plan_nets, sum(i(population)) plan_people,
              count(DISTINCT ppc) plan_localities FROM {t(ACC + 'ITNTargetFinal.tsv')} WHERE exclude = '0' GROUP BY ALL""")
con.sql("""CREATE TABLE teams AS
    SELECT phase, team, k.kept_rows, k.kept_nets, k.kept_people, m.delivered, m.returned, m.delivered - coalesce(m.returned, 0) AS net_issued,
           s.sheet_received, s.sheet_distributed, s.sheet_returned, p.plan_nets, p.plan_people, p.plan_localities
    FROM kt k FULL JOIN mvt m USING (phase, team) FULL JOIN sht s USING (phase, team) FULL JOIN pln p USING (phase, team)""")
con.sql(f"COPY (SELECT * FROM teams ORDER BY phase, i(team)) TO '{os.path.join(HIST, 'validation_team_totals.tsv')}' (DELIMITER '\t', HEADER)")
show('teams: with kept households | with deliveries | with a sheet row | with a plan | kept households but no delivery | delivery but no kept households', """
  SELECT phase, count(kept_nets), count(delivered), count(sheet_received), count(plan_nets),
         list(team ORDER BY i(team)) FILTER (WHERE kept_nets IS NOT NULL AND delivered IS NULL), list(team ORDER BY i(team)) FILTER (WHERE delivered IS NOT NULL AND kept_nets IS NULL)
  FROM teams GROUP BY 1 ORDER BY 1""")
show('teams with kept households but no delivery: phase, team, kept rows, kept nets, workdays, first / last entry date, warehouses, localities, '
     "localities in this team's plan (any phase), localities planned for another team in this phase", f"""
  WITH x AS (SELECT phase, team FROM teams WHERE kept_nets IS NOT NULL AND delivered IS NULL),
       p AS (SELECT phase, coalesce(teamidupdated, teamid) AS team, ppc FROM {t(ACC + 'ITNTargetFinal.tsv')} WHERE exclude = '0')
  SELECT h.phase, h.team_code_raw, count(*), sum(i(nets)), list(DISTINCT workday), min(left(entered_at, 10)), max(left(entered_at, 10)),
         list(DISTINCT warehouse_id), count(DISTINCT org_unit_code),
         count(DISTINCT org_unit_code) FILTER (WHERE EXISTS (SELECT 1 FROM p WHERE p.team = h.team_code_raw AND p.ppc = h.org_unit_code)),
         count(DISTINCT org_unit_code) FILTER (WHERE EXISTS (SELECT 1 FROM p WHERE p.phase = h.phase AND p.team <> h.team_code_raw AND p.ppc = h.org_unit_code))
  FROM hh h JOIN x ON x.phase = h.phase AND x.team = h.team_code_raw WHERE {kept} GROUP BY ALL""")
show('supply: teams with both | kept nets = delivered - returned | within 1% | beyond 1% | kept nets above delivered - returned | totals kept, delivered, returned', """
  SELECT phase, count(*), count(*) FILTER (WHERE kept_nets = net_issued),
         count(*) FILTER (WHERE kept_nets <> net_issued AND abs(kept_nets - net_issued) <= 0.01 * net_issued),
         count(*) FILTER (WHERE abs(kept_nets - net_issued) > 0.01 * net_issued), count(*) FILTER (WHERE kept_nets > net_issued),
         sum(kept_nets), sum(delivered), sum(returned)
  FROM teams WHERE kept_nets IS NOT NULL AND delivered IS NOT NULL GROUP BY 1 ORDER BY 1""")
show('supply, beyond 1%: phase, team, kept nets, delivered, returned', """
  SELECT phase, team, kept_nets, delivered, returned FROM teams
  WHERE kept_nets IS NOT NULL AND delivered IS NOT NULL AND abs(kept_nets - net_issued) > 0.01 * net_issued ORDER BY 1, i(team)""")
show('supply, beyond 1%: teams below delivered - returned | of which no return recorded | largest shortfall | teams above | largest excess', """
  SELECT phase, count(*) FILTER (WHERE kept_nets < net_issued), count(*) FILTER (WHERE kept_nets < net_issued AND returned IS NULL),
         max(net_issued - kept_nets), count(*) FILTER (WHERE kept_nets > net_issued), max(kept_nets - net_issued)
  FROM teams WHERE kept_nets IS NOT NULL AND delivered IS NOT NULL AND abs(kept_nets - net_issued) > 0.01 * net_issued GROUP BY 1 ORDER BY 1""")
show('movement types (all reports): phase, types', "SELECT phase, list(DISTINCT movementtype ORDER BY movementtype) FROM mv GROUP BY 1 ORDER BY 1")
show('team sheet: teams | received = delivered | returned = returned | distributed = kept nets | teams where distributed <> kept: phase, team, kept, distributed', """
  SELECT phase, count(*), count(*) FILTER (WHERE sheet_received = delivered), count(*) FILTER (WHERE coalesce(sheet_returned, 0) = coalesce(returned, 0)),
         count(*) FILTER (WHERE sheet_distributed = kept_nets),
         list((team, kept_nets, sheet_distributed) ORDER BY i(team)) FILTER (WHERE sheet_distributed IS DISTINCT FROM kept_nets)
  FROM teams WHERE sheet_received IS NOT NULL GROUP BY 1 ORDER BY 1""")
show('warehouse sheet: warehouses | distributed = kept nets | totals kept, distributed', f"""
  WITH k AS (SELECT phase, warehouse_id, sum(i(nets)) FILTER (WHERE {kept}) n FROM hh GROUP BY ALL),
       w AS (SELECT phase, whid, sum(i(distributed)) d FROM {t(ACC + 'whbalancesheet.tsv')} GROUP BY ALL)
  SELECT w.phase, count(*), count(*) FILTER (WHERE k.n = w.d), sum(k.n), sum(w.d)
  FROM w LEFT JOIN k ON k.phase = w.phase AND k.warehouse_id = w.whid GROUP BY 1 ORDER BY 1""")
show('plan: ITNTargetFinal rows kept / excluded, nets, people | daily team targets (campaign 16) rows, teams, nets, people', f"""
  WITH a AS (SELECT phase, count(*) FILTER (WHERE exclude = '0') r, count(*) FILTER (WHERE exclude <> '0') x,
                    sum(i(itns)) FILTER (WHERE exclude = '0') n, sum(i(population)) FILTER (WHERE exclude = '0') p,
                    sum(i(population)) FILTER (WHERE exclude <> '0') xp FROM {t(ACC + 'ITNTargetFinal.tsv')} GROUP BY 1),
       d AS (SELECT phase, count(*) r, count(DISTINCT team_id) tm, sum(i(itns)) n, sum(i(population)) p
             FROM {t(SYS + 'public.c_daily_teams_targets.tsv')} WHERE campaign_id = '16' GROUP BY 1)
  SELECT phase, a.r, a.x, a.n, a.p, a.xp, d.r, d.tm, d.n, d.p FROM a JOIN d USING (phase) ORDER BY 1""")
show('plan vs kept: teams with a plan | kept nets, planned nets | kept people, planned people', """
  SELECT phase, count(plan_nets), sum(kept_nets) FILTER (WHERE plan_nets IS NOT NULL), sum(plan_nets),
         sum(kept_people) FILTER (WHERE plan_nets IS NOT NULL), sum(plan_people) FROM teams GROUP BY 1 ORDER BY 1""")
show('plan localities: planned | with a kept actual report | localities with a kept actual report that are not planned', f"""
  WITH p AS (SELECT DISTINCT phase, ppc FROM {t(ACC + 'ITNTargetFinal.tsv')} WHERE exclude = '0'),
       v AS (SELECT DISTINCT phase, org_unit_code FROM vi WHERE visit_removed_by_review = 'no' AND survey_type = 'actualreport')
  SELECT p.phase, count(*), count(v.org_unit_code),
         (SELECT count(*) FROM v v2 WHERE v2.phase = p.phase AND NOT EXISTS (SELECT 1 FROM p p2 WHERE p2.phase = v2.phase AND p2.ppc = v2.org_unit_code))
  FROM p LEFT JOIN v ON v.phase = p.phase AND v.org_unit_code = p.ppc GROUP BY 1 ORDER BY 1""")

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
           FROM d ORDER BY i(_src_row)) TO '{os.path.join(HIST, 'validation_households.tsv')}' (DELIMITER '\t', HEADER)""")
show('nets rule on kept rows', f"SELECT phase, nets_rule, count(*) FROM d WHERE {kept} GROUP BY ALL ORDER BY 1, 3 DESC")
show('counts on kept rows: sexes ok / not | children ok / not | displaced ok / not', f"""
  SELECT phase, count(*) FILTER (WHERE sexes_sum_ok), count(*) FILTER (WHERE NOT sexes_sum_ok), count(*) FILTER (WHERE children_ok),
         count(*) FILTER (WHERE NOT children_ok), count(*) FILTER (WHERE displaced_ok), count(*) FILTER (WHERE NOT displaced_ok)
  FROM d WHERE {kept} GROUP BY 1 ORDER BY 1""")
show('locality code among DataRun org units (all rows): phase, yes, no', "SELECT phase, count(*) FILTER (WHERE code_in_datarun), count(*) FILTER (WHERE NOT code_in_datarun) FROM d GROUP BY 1 ORDER BY 1")
show('locality codes not among DataRun org units: phase, code length, codes, rows, kept rows, rows whose report has the same code, '
     'longest DataRun code each starts with (length, level), codes in the plan', f"""
  WITH c AS (SELECT phase, org_unit_code code, count(*) n, count(*) FILTER (WHERE {kept}) k,
                    count(*) FILTER (WHERE EXISTS (SELECT 1 FROM vi WHERE vi.visit_key = d.visit_key AND vi.org_unit_code = d.org_unit_code)) r
             FROM d WHERE NOT code_in_datarun GROUP BY ALL),
       pre AS (SELECT c.code, max_by(o.level, length(o.code)) lvl, max(length(o.code)) len FROM c JOIN ous o ON starts_with(c.code, o.code) GROUP BY 1)
  SELECT phase, length(code), count(*), sum(n), sum(k), sum(r), list(DISTINCT (pre.len, pre.lvl)),
         count(*) FILTER (WHERE code IN (SELECT ppc FROM {t(ACC + 'ITNTargetFinal.tsv')}))
  FROM c LEFT JOIN pre USING (code) GROUP BY ALL ORDER BY 1, 2""")
show('card number length on kept rows: phase, length, rows', f"SELECT phase, length(card), count(*) FROM d WHERE {kept} GROUP BY ALL ORDER BY 1, 3 DESC")
show('duplicate tiers on kept rows: T1 card+name+locality | T2 card+locality, not T1 | T3 name+locality, no shared card | T4 card+name+team in more than one locality', f"""
  SELECT phase, count(*) FILTER (WHERE c_t1 > 1), count(*) FILTER (WHERE c_card > 1 AND NOT coalesce(c_t1 > 1, false)),
         count(*) FILTER (WHERE c_name > 1 AND NOT coalesce(c_card > 1, false)), count(*) FILTER (WHERE c_t4 > 1)
  FROM d WHERE {kept} GROUP BY 1 ORDER BY 1""")
