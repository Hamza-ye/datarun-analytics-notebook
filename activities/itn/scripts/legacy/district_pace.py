"""Past pace per district: people served per team per day in earlier ITN campaigns (contract: past pace).

People, not nets, because the nets-per-person rule changed: 0.42-0.48 nets per person in 2018-2020, about 0.50 in
2021-2024, 0.52 in the 2026 plan. Nets and households per team-day are written too, for reference.

Sources, both counted per reported day (`workday`), never per calendar date (see itn010):
  household records  the conformed household histories (2021-22, Dec 2023, Mar 2024, Dec 2024), rows the review
                     kept; a team-day is one campaign, phase, team and reported day;
  village reports    the 2018-2021 village reports (`c_itns_data_old`, campaigns 201801-202102; 2021-22 is in the
                     household records); a team-day is one campaign, district, team and day, summing its villages.
The district is the first four digits of the locality code. A 2026 district's pace is the median people per team-day
of the first of these with at least 20 team-days: its household records, its village reports, its governorate's
household records, its governorate's village reports; otherwise all household records. Households per team-day
come from household records only (district, then governorate, then all).

Also prints, per 2026 district, the plan beside the past pace, and how many days each 2026 team's planned
nets need at its district's pace. The pace is a median of past teams, a guide rather than a capacity.

Writes <OUT> (comma-separated if it ends in .csv, else tab-separated): district, district_name, pace_people,
pace_nets, pace_households, household_team_days, village_team_days, pace_source. The tracked input is
activities/itn/inputs/itn_district_pace.csv, loaded by `itn.py load-inputs`.

The assignments CSV is one row per active ITNS2026 assignment, exported read-only, for example from datarun_meta:
  \\copy (select t.code team_code, ou.code ou_code, ou.level, asg.start_day,
          nullif(asg.properties_map::text, '')::jsonb->>'phase' phase, nullif(asg.properties_map::text, '')::jsonb->>'itns' itns,
          nullif(asg.properties_map::text, '')::jsonb->>'population' population
          from public.assignment asg join public.team t on t.id = asg.team_id join public.activity a on a.id = t.activity_id
          join public.org_unit ou on ou.id = asg.org_unit_id
          where a.uid = 'xuWrotiHywD' and not coalesce(asg.deleted, false) and asg.deleted_at is null) to stdout with csv header

Requires duckdb. Usage: python district_pace.py <EXTRACTED_ROOT> <HISTORY_ROOT> <ASSIGNMENTS_CSV> <OUT>
  (org units: <EXTRACTED_ROOT>/datarun_org_unit_2026-11-21/org_unit.tsv; histories: <HISTORY_ROOT>/<campaign>/households.tsv)
"""
import os
import sys

import duckdb

ROOT, HIST, ASG, OUT = sys.argv[1:5]
CAMPAIGNS = ['dec2021', 'dec2023', 'mar2024', 'dec2024']
VILLAGE_REPORTS = 'nmcpsysdb_2024-07-30/public.c_itns_data_old.tsv'
VILLAGE_CAMPAIGNS_IN_HOUSEHOLDS = ('202103', '202201')  # 2021-22, already in the household records
MIN_TEAM_DAYS = 20
con = duckdb.connect()


def tsv(path):
    return (f"read_csv('{path}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")


def show(title, sql):
    print(f'\n== {title}')
    r = con.execute(sql)
    print(' | '.join(d[0] for d in r.description))
    for row in r.fetchall():
        print(' | '.join('' if v is None else str(v) for v in row))


con.execute(f"""CREATE TABLE dist AS SELECT org_unit_code district, org_unit_name district_name
    FROM {tsv(os.path.join(ROOT, 'datarun_org_unit_2026-11-21/org_unit.tsv'))} WHERE org_unit_level = '3'""")
con.execute("CREATE TABLE td AS SELECT camp, phase, team, workday, count(*) households, sum(nets) nets, sum(people) people, mode(district) district FROM ("
            + " UNION ALL ".join(
                f"""SELECT '{c}' camp, phase, coalesce(nullif(assignment_team_code, ''), nullif(team_code_raw, '')) team,
                           nullif(workday, '') workday, TRY_CAST(nets AS DOUBLE) nets, TRY_CAST(population AS DOUBLE) people,
                           substr(org_unit_code, 1, 4) district
                    FROM {tsv(os.path.join(HIST, c, 'households.tsv'))} WHERE coalesce(removed_by_review, '') <> 'yes'"""
                for c in CAMPAIGNS)
            + ") WHERE team IS NOT NULL AND workday IS NOT NULL GROUP BY 1, 2, 3, 4")
con.execute(f"""CREATE TABLE vtd AS SELECT report_campaign_id camp, substr(report_ppc_code, 1, 4) district,
       report_team_no team, report_day_id workday, sum(TRY_CAST(report_itns_distributed AS DOUBLE)) nets,
       sum(coalesce(TRY_CAST(report_males AS DOUBLE), 0) + coalesce(TRY_CAST(report_females AS DOUBLE), 0)) people, count(*) villages
    FROM {tsv(os.path.join(ROOT, VILLAGE_REPORTS))}
    WHERE report_campaign_id NOT IN {VILLAGE_CAMPAIGNS_IN_HOUSEHOLDS} AND coalesce(report_team_no, '') <> ''
      AND coalesce(report_day_id, '') <> '' GROUP BY 1, 2, 3, 4""")
con.execute(f"""CREATE TABLE y26 AS SELECT team_code, phase, TRY_CAST(itns AS DOUBLE) nets, TRY_CAST(population AS DOUBLE) people,
           substr(ou_code, 1, 4) district
    FROM read_csv('{ASG}', header=true, all_varchar=true) WHERE level = '5'""")
con.execute(f"""CREATE TABLE pace AS
WITH dh AS (SELECT district, count(*) n, median(people) q, median(nets) p, median(households) h FROM td GROUP BY 1),
     dv AS (SELECT district, count(*) n, median(people) q, median(nets) p FROM vtd GROUP BY 1),
     gh AS (SELECT substr(district, 1, 2) gov, count(*) n, median(people) q, median(nets) p, median(households) h FROM td GROUP BY 1),
     gv AS (SELECT substr(district, 1, 2) gov, count(*) n, median(people) q, median(nets) p FROM vtd GROUP BY 1),
     a AS (SELECT median(people) q, median(nets) p, median(households) h FROM td)
SELECT y.district, dist.district_name,
       round(CASE WHEN dh.n >= {MIN_TEAM_DAYS} THEN dh.q WHEN dv.n >= {MIN_TEAM_DAYS} THEN dv.q
                  WHEN gh.n >= {MIN_TEAM_DAYS} THEN gh.q WHEN gv.n >= {MIN_TEAM_DAYS} THEN gv.q ELSE a.q END) pace_people,
       round(CASE WHEN dh.n >= {MIN_TEAM_DAYS} THEN dh.p WHEN dv.n >= {MIN_TEAM_DAYS} THEN dv.p
                  WHEN gh.n >= {MIN_TEAM_DAYS} THEN gh.p WHEN gv.n >= {MIN_TEAM_DAYS} THEN gv.p ELSE a.p END) pace_nets,
       round(CASE WHEN dh.n >= {MIN_TEAM_DAYS} THEN dh.h WHEN gh.n >= {MIN_TEAM_DAYS} THEN gh.h ELSE a.h END) pace_households,
       coalesce(dh.n, 0) household_team_days, coalesce(dv.n, 0) village_team_days,
       CASE WHEN dh.n >= {MIN_TEAM_DAYS} THEN 'district, household records' WHEN dv.n >= {MIN_TEAM_DAYS} THEN 'district, village reports'
            WHEN gh.n >= {MIN_TEAM_DAYS} THEN 'governorate, household records' WHEN gv.n >= {MIN_TEAM_DAYS} THEN 'governorate, village reports'
            ELSE 'all household records' END pace_source
FROM (SELECT DISTINCT district FROM y26) y LEFT JOIN dist USING (district) LEFT JOIN dh USING (district)
     LEFT JOIN dv USING (district) LEFT JOIN gh ON gh.gov = substr(y.district, 1, 2)
     LEFT JOIN gv ON gv.gov = substr(y.district, 1, 2) CROSS JOIN a""")

show('Past team-days per campaign (household records): medians', """
SELECT camp, count(*) team_days, median(people)::INT people_median, median(households)::INT hh_median, median(nets)::INT nets_median,
       round(sum(nets) / sum(people), 3) nets_per_person FROM td GROUP BY 1 ORDER BY 1""")
show('Past team-days per campaign (village reports): medians', """
SELECT camp, count(*) team_days, median(people)::INT people_median, median(nets)::INT nets_median,
       round(sum(nets) / nullif(sum(people), 0), 3) nets_per_person FROM vtd GROUP BY 1 ORDER BY 1""")
show('2026 districts: plan beside past pace (plan = planned people per team per day over 6 days)', """
WITH p26 AS (SELECT district, min(phase) phase, count(DISTINCT team_code) teams, sum(people) people FROM y26 GROUP BY 1),
     src AS (SELECT district, string_agg(camp || ' ' || n, ', ' ORDER BY camp) past FROM
             (SELECT district, camp, count(*) n FROM td GROUP BY 1, 2) GROUP BY 1)
SELECT p26.phase, p26.district, pace.district_name, p26.teams, round(p26.people / p26.teams / 6)::INT plan_people_per_team_day,
       src.past household_team_days, pace.village_team_days, pace.pace_people, pace.pace_nets, pace.pace_source
FROM p26 JOIN pace USING (district) LEFT JOIN src USING (district) ORDER BY 1, 2""")
show('Pace sources', "SELECT pace_source, count(*) districts, min(pace_people)::INT min_people, max(pace_people)::INT max_people FROM pace GROUP BY 1 ORDER BY 1")
show('2026 teams: days their planned people need at their district pace', """
WITH t AS (SELECT team_code, min(phase) phase, sum(people) people, mode(district) district FROM y26 GROUP BY 1),
     x AS (SELECT t.phase, t.people / pace.pace_people need FROM t JOIN pace USING (district))
SELECT phase, count(*) teams, count(*) FILTER (WHERE need < 4) under_4, count(*) FILTER (WHERE need >= 4 AND need < 5) d4_5,
       count(*) FILTER (WHERE need >= 5 AND need <= 6) d5_6, count(*) FILTER (WHERE need > 6 AND need <= 7) d6_7,
       count(*) FILTER (WHERE need > 7) over_7, round(median(need), 1) median_days, round(min(need), 1) min_days, round(max(need), 1) max_days
FROM x GROUP BY ROLLUP (phase) ORDER BY phase NULLS LAST""")
DELIM = ',' if OUT.endswith('.csv') else '\t'
con.execute(f"COPY (SELECT * FROM pace ORDER BY district) TO '{OUT}' (HEADER, DELIMITER '{DELIM}')")
print(f'\nWrote {OUT}')
