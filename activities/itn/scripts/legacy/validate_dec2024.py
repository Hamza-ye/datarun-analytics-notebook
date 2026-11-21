"""Validate the conformed Dec 2024 household history (stage 6). Measures only; corrects nothing.

Team totals are compared with each kind of reference separately:
  reproduction  the reviewers' pivot sums (filter deleted = 0; phase 3 also the reviewer delete flag)
  paper         typed distribution totals beside the pivots (phase 1 توزيع فعلي, phase 2 وزع بالدفتر)
  supply        typed warehouse issues (phase 1 مصروف من المخزن, phase 2 استلم من المخزن) and returns
  plan          Access teamtarget (planned nets) and target_ppd_level (planned localities and nets)
Row checks: nets rule, internal counts, locality code among all DataRun org units (fetch_datarun_org_units.py),
duplicate candidates by card number and
by normalised name within a locality, against the review's Power BI duplicate flag.

Writes <HISTORY>/validation_team_totals.tsv and <HISTORY>/validation_households.tsv; prints summaries.

Requires duckdb. Usage: python validate_dec2024.py <EXTRACTED_ROOT> <HISTORY_DIR>
"""
import os
import sys

import duckdb

ROOT, HIST = sys.argv[1], sys.argv[2]
con = duckdb.connect()


def t(path, root=ROOT):
    return (f"read_csv('{os.path.join(root, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")


def show(title, sql):
    print('==', title)
    for r in con.sql(sql).fetchall():
        print('  ', r)


con.sql(f"CREATE TABLE hh AS SELECT * FROM {t('households.tsv', HIST)}")
con.sql("CREATE MACRO i(x) AS TRY_CAST(x AS INTEGER)")
con.sql(r"""CREATE MACRO nname(x) AS nullif(trim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(
            coalesce(x, ''), '[\x{064B}-\x{0652}\x{0640}]', '', 'g'), '[أإآ]', 'ا', 'g'), 'ى', 'ي', 'g'), 'ة', 'ه', 'g'), '\s+', ' ', 'g')), '')""")

# --- team totals -------------------------------------------------------------------------------
con.sql("""CREATE TABLE kept AS SELECT phase, warehouse_id, team_code_raw AS team,
              sum(i(nets)) FILTER (WHERE removed_by_review = 'no') AS kept_nets,
              sum(i(nets)) FILTER (WHERE coalesce(removal_marks, '') NOT LIKE '%deleted%'
                                    AND (phase <> '3' OR coalesce(removal_marks, '') NOT LIKE '%reviewer_delete_flag%')) AS pivot_filter_nets,
              sum(i(population)) FILTER (WHERE removed_by_review = 'no') AS kept_people
           FROM hh GROUP BY ALL""")
con.sql(f"""CREATE TABLE piv AS
    SELECT '1' AS phase, whid AS warehouse_id, teamCode AS team, i("Sum of itns") AS pivot_sum,
           i("توزيع فعلي") AS paper_distributed, i("مصروف من المخزن") AS wh_issued, i("مرتجع") AS returned
      FROM {t('xlsx/datarun_v1_review_data_phase1_final/phase1_pivot.tsv')} WHERE teamCode IS NOT NULL
    UNION ALL
    SELECT '2', whid, teamCode, i("Sum of itns"), i("وزع بالدفتر"), i("استلم من المخزن"), NULL
      FROM {t('xlsx/datarun_v1_review_data_phase2_final/phase2_pivot.tsv')} WHERE teamCode IS NOT NULL
    UNION ALL
    SELECT '3', NULL, "فريق", i("ناموسيات"), NULL, NULL, NULL
      FROM {t('xlsx/datarun_v1_review_data_phase3_final/إجماليات.tsv')} WHERE "فريق" IS NOT NULL""")
con.sql(f"""CREATE TABLE plan AS SELECT phase, teamid AS team, i(itns_gis) AS plan_nets_gis, i(itnscalc) AS plan_nets_calc,
              i(population) AS plan_people, i(itns_distributed) AS access_nets_distributed
           FROM {t('ITNSDEC2024/teamtarget.tsv')}""")
con.sql("""CREATE TABLE teams AS
    SELECT k.phase, k.warehouse_id, k.team, k.kept_nets, k.pivot_filter_nets, k.kept_people,
           p.pivot_sum, p.paper_distributed, p.wh_issued, p.returned,
           pl.plan_nets_gis, pl.plan_nets_calc, pl.plan_people, pl.access_nets_distributed
    FROM kept k
    LEFT JOIN (SELECT phase, team, sum(pivot_sum) pivot_sum, sum(paper_distributed) paper_distributed,
                      sum(wh_issued) wh_issued, sum(returned) returned FROM piv GROUP BY ALL) p ON p.phase = k.phase AND p.team = k.team
    LEFT JOIN plan pl ON pl.phase = k.phase AND pl.team = k.team""")
con.sql(f"COPY (SELECT * FROM teams ORDER BY phase, i(team)) TO '{os.path.join(HIST, 'validation_team_totals.tsv')}' (DELIMITER '\t', HEADER)")

show('teams per phase: in data / with pivot row / with paper value / with plan row', """SELECT phase, count(*), count(pivot_sum), count(paper_distributed), count(plan_nets_gis) FROM teams GROUP BY 1 ORDER BY 1""")
show('reproduction: teams where nets under the pivot filter equal the pivot sum / differ; totals', """
     SELECT phase, count(*) FILTER (WHERE pivot_filter_nets = pivot_sum), count(*) FILTER (WHERE pivot_filter_nets <> pivot_sum),
            sum(pivot_filter_nets) FILTER (WHERE pivot_sum IS NOT NULL), sum(pivot_sum) FROM teams GROUP BY 1 ORDER BY 1""")
show('paper: teams with a paper value; kept nets equal / within 1% / beyond; totals kept vs paper', """
     SELECT phase, count(*), count(*) FILTER (WHERE kept_nets = paper_distributed),
            count(*) FILTER (WHERE kept_nets <> paper_distributed AND abs(kept_nets - paper_distributed) <= 0.01 * paper_distributed),
            count(*) FILTER (WHERE abs(kept_nets - paper_distributed) > 0.01 * paper_distributed),
            sum(kept_nets), sum(paper_distributed) FROM teams WHERE paper_distributed IS NOT NULL GROUP BY 1 ORDER BY 1""")
show('supply: teams with an issued value; kept nets above issued; totals kept vs issued vs returned', """
     SELECT phase, count(*), count(*) FILTER (WHERE kept_nets > wh_issued), sum(kept_nets), sum(wh_issued), sum(returned)
     FROM teams WHERE wh_issued IS NOT NULL GROUP BY 1 ORDER BY 1""")
show('plan (teamtarget): teams with plan; totals kept nets vs planned nets (gis / calc) vs Access distributed at the time', """
     SELECT phase, count(*), sum(kept_nets), sum(plan_nets_gis), sum(plan_nets_calc), sum(access_nets_distributed), sum(kept_people), sum(plan_people)
     FROM teams WHERE plan_nets_gis IS NOT NULL GROUP BY 1 ORDER BY 1""")

# plan by locality
con.sql(f"CREATE TABLE tgt AS SELECT phase, ppc, i(population) AS population, i(itns) AS itns FROM {t('ITNSDEC2024/target_ppd_level.tsv')} WHERE ppc IS NOT NULL")
show('plan (target_ppd_level): target localities, with kept households, kept localities not in targets; planned vs kept nets', """
     WITH k AS (SELECT phase, org_unit_code, sum(i(nets)) nets FROM hh WHERE removed_by_review = 'no' GROUP BY ALL)
     SELECT t.phase, count(DISTINCT t.ppc), count(DISTINCT t.ppc) FILTER (WHERE k.org_unit_code IS NOT NULL),
            (SELECT count(*) FROM k k2 WHERE k2.phase = t.phase AND k2.org_unit_code NOT IN (SELECT ppc FROM tgt t2 WHERE t2.phase = t.phase)),
            sum(t.itns), (SELECT sum(nets) FROM k k3 WHERE k3.phase = t.phase)
     FROM tgt t LEFT JOIN k ON k.phase = t.phase AND k.org_unit_code = t.ppc GROUP BY 1 ORDER BY 1""")

# --- row checks ---------------------------------------------------------------------------------
con.sql(f"CREATE TABLE ous AS SELECT DISTINCT org_unit_code FROM {t('datarun_org_unit_2026-11-21/org_unit.tsv')}")  # all DataRun org units
con.sql("""CREATE TABLE chk AS SELECT h.*,
      CASE WHEN i(population) IS NULL OR i(nets) IS NULL THEN 'missing'
           WHEN i(nets) = (i(population) + 1) // 2 AND i(nets) = greatest(1, i(population) // 2) THEN 'both rules'
           WHEN i(nets) = (i(population) + 1) // 2 THEN 'ceil(people/2)'
           WHEN i(nets) = greatest(1, i(population) // 2) THEN 'floor(people/2), min 1'
           WHEN i(nets) > i(population) THEN 'nets > people'
           ELSE 'other' END AS nets_rule,
      (i(population) = i(male) + i(female)) AS sexes_sum_ok,
      (i(children_male) <= i(male) AND i(children_female) + coalesce(i(pregnant), 0) <= i(female)) AS children_ok,
      (coalesce(i(displaced), 0) <= i(population)) AS displaced_ok,
      (org_unit_code IN (SELECT org_unit_code FROM ous)) AS code_in_datarun,
      nname(household_name) AS name_norm
    FROM hh h""")
kept = "removed_by_review = 'no'"
con.sql(f"""CREATE TABLE dups AS SELECT c.*,
      CASE WHEN {kept} AND card_number IS NOT NULL AND name_norm IS NOT NULL
           THEN count(*) FILTER (WHERE {kept}) OVER (PARTITION BY phase, org_unit_code, card_number, name_norm) END AS same_card_name_in_locality,
      CASE WHEN {kept} AND card_number IS NOT NULL
           THEN count(*) FILTER (WHERE {kept}) OVER (PARTITION BY phase, org_unit_code, card_number) END AS same_card_in_locality,
      CASE WHEN {kept} AND name_norm IS NOT NULL
           THEN count(*) FILTER (WHERE {kept}) OVER (PARTITION BY phase, org_unit_code, name_norm) END AS same_name_in_locality,
      CASE WHEN {kept} AND card_number IS NOT NULL AND name_norm IS NOT NULL
           THEN count(DISTINCT CASE WHEN {kept} THEN org_unit_code END) OVER (PARTITION BY phase, team_code_raw, card_number, name_norm) END
           AS localities_with_same_card_name_team
    FROM chk c""")
con.sql("""CREATE TABLE tiers AS SELECT *,
      coalesce(same_card_name_in_locality > 1, false) AS t1,
      coalesce(same_card_in_locality > 1, false) AND NOT coalesce(same_card_name_in_locality > 1, false) AS t2,
      coalesce(same_name_in_locality > 1, false) AND NOT coalesce(same_card_in_locality > 1, false) AS t3,
      coalesce(localities_with_same_card_name_team > 1, false) AS t4
    FROM dups""")
con.sql(f"""COPY (SELECT phase, visit_key, household_row_id, org_unit_code, team_code_raw, removed_by_review, nets_rule,
                  sexes_sum_ok, children_ok, displaced_ok, code_in_datarun, same_card_name_in_locality, same_card_in_locality,
                  same_name_in_locality, localities_with_same_card_name_team, duplicate_flag, _src_file, _src_object, _src_row
           FROM dups ORDER BY phase, i(_src_row)) TO '{os.path.join(HIST, 'validation_households.tsv')}' (DELIMITER '\t', HEADER)""")

show('nets rule on kept rows (phase, rule, rows)', "SELECT phase, nets_rule, count(*) FROM dups WHERE removed_by_review = 'no' GROUP BY ALL ORDER BY 1, 3 DESC")
show('counts on kept rows: sexes sum ok / not; children ok / not; displaced ok / not', """
     SELECT phase, count(*) FILTER (WHERE sexes_sum_ok), count(*) FILTER (WHERE NOT sexes_sum_ok), count(*) FILTER (WHERE children_ok), count(*) FILTER (WHERE NOT children_ok),
            count(*) FILTER (WHERE displaced_ok), count(*) FILTER (WHERE NOT displaced_ok) FROM dups WHERE removed_by_review = 'no' GROUP BY 1 ORDER BY 1""")
show('locality code in DataRun org units (all rows): yes / no; no by code length', """
     SELECT phase, count(*) FILTER (WHERE code_in_datarun), count(*) FILTER (WHERE NOT code_in_datarun),
            list(DISTINCT length(org_unit_code)) FILTER (WHERE NOT code_in_datarun) FROM dups GROUP BY 1 ORDER BY 1""")
show('duplicate tiers on kept rows, each as (rows, review-flagged): T1 card+name+locality | T2 card+locality, not T1 | '
     'T3 name+locality, no shared card | T4 card+name+team in more than one locality | review-flagged rows | flagged rows in no tier', f"""
     SELECT phase, (count(*) FILTER (WHERE t1), count(*) FILTER (WHERE t1 AND duplicate_flag = '1')),
            (count(*) FILTER (WHERE t2), count(*) FILTER (WHERE t2 AND duplicate_flag = '1')),
            (count(*) FILTER (WHERE t3), count(*) FILTER (WHERE t3 AND duplicate_flag = '1')),
            (count(*) FILTER (WHERE t4), count(*) FILTER (WHERE t4 AND duplicate_flag = '1')),
            count(*) FILTER (WHERE duplicate_flag = '1'), count(*) FILTER (WHERE duplicate_flag = '1' AND NOT (t1 OR t2 OR t3 OR t4))
     FROM tiers WHERE {kept} GROUP BY 1 ORDER BY 1""")
