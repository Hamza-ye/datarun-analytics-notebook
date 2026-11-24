"""Past pace per district: nets and households per team per day in earlier ITN campaigns (contract: past pace).

Source: the conformed household histories (Dec 2021-22, Dec 2023, Mar 2024, Dec 2024), rows the review kept.
A team-day is one campaign, phase, team and reported day (`workday`); the district is the first four digits of
the locality code. A district's pace is the median over its team-days. A 2026 district with fewer than 20 past
team-days takes its governorate's median, and one in a governorate without past data the median of all past
team-days.

Also prints, per 2026 district, the plan beside the past pace, and how many days each 2026 team's planned
nets need at its district's pace. Reported days are not calendar days (see itn010), so the pace is a guide.

Writes <OUT_TSV>: district, district_name, pace_nets, pace_households, team_days, pace_source.

The assignments CSV is one row per active ITNS2026 assignment, exported read-only, for example from datarun_meta:
  \\copy (select t.code team_code, ou.code ou_code, ou.level, asg.start_day,
          nullif(asg.properties_map::text, '')::jsonb->>'phase' phase, nullif(asg.properties_map::text, '')::jsonb->>'itns' itns
          from public.assignment asg join public.team t on t.id = asg.team_id join public.activity a on a.id = t.activity_id
          join public.org_unit ou on ou.id = asg.org_unit_id
          where a.uid = 'xuWrotiHywD' and not coalesce(asg.deleted, false) and asg.deleted_at is null) to stdout with csv header

Requires duckdb. Usage: python district_pace.py <EXTRACTED_ROOT> <HISTORY_ROOT> <ASSIGNMENTS_CSV> <OUT_TSV>
  (org units: <EXTRACTED_ROOT>/datarun_org_unit_2026-11-21/org_unit.tsv; histories: <HISTORY_ROOT>/<campaign>/households.tsv)
"""
import os
import sys

import duckdb

ROOT, HIST, ASG, OUT = sys.argv[1:5]
CAMPAIGNS = ['dec2021', 'dec2023', 'mar2024', 'dec2024']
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
con.execute("CREATE TABLE td AS SELECT camp, phase, team, workday, count(*) households, sum(nets) nets, mode(district) district FROM ("
            + " UNION ALL ".join(
                f"""SELECT '{c}' camp, phase, coalesce(nullif(assignment_team_code, ''), nullif(team_code_raw, '')) team,
                           nullif(workday, '') workday, TRY_CAST(nets AS DOUBLE) nets, substr(org_unit_code, 1, 4) district
                    FROM {tsv(os.path.join(HIST, c, 'households.tsv'))} WHERE coalesce(removed_by_review, '') <> 'yes'"""
                for c in CAMPAIGNS)
            + ") WHERE team IS NOT NULL AND workday IS NOT NULL GROUP BY 1, 2, 3, 4")
con.execute(f"""CREATE TABLE y26 AS SELECT team_code, phase, TRY_CAST(itns AS DOUBLE) nets, substr(ou_code, 1, 4) district
    FROM read_csv('{ASG}', header=true, all_varchar=true) WHERE level = '5'""")
con.execute(f"""CREATE TABLE pace AS
WITH d AS (SELECT district, count(*) n, median(nets) p, median(households) h FROM td GROUP BY 1),
     g AS (SELECT substr(district, 1, 2) gov, median(nets) p, median(households) h FROM td GROUP BY 1),
     a AS (SELECT median(nets) p, median(households) h FROM td)
SELECT y.district, dist.district_name,
       round(CASE WHEN d.n >= {MIN_TEAM_DAYS} THEN d.p WHEN g.p IS NOT NULL THEN g.p ELSE a.p END) pace_nets,
       round(CASE WHEN d.n >= {MIN_TEAM_DAYS} THEN d.h WHEN g.p IS NOT NULL THEN g.h ELSE a.h END) pace_households,
       coalesce(d.n, 0) team_days,
       CASE WHEN d.n >= {MIN_TEAM_DAYS} THEN 'district' WHEN g.p IS NOT NULL THEN 'governorate' ELSE 'all' END pace_source
FROM (SELECT DISTINCT district FROM y26) y LEFT JOIN dist USING (district) LEFT JOIN d USING (district)
     LEFT JOIN g ON g.gov = substr(y.district, 1, 2) CROSS JOIN a""")

show('Past team-days per campaign: median and quartiles of households and nets', """
SELECT camp, count(*) team_days, quantile_cont(households, 0.25)::INT hh_p25, median(households)::INT hh_median,
       quantile_cont(households, 0.75)::INT hh_p75, median(nets)::INT nets_median FROM td GROUP BY 1 ORDER BY 1""")
show('2026 districts: plan beside past pace (plan = planned nets per team per day over 6 days)', """
WITH p26 AS (SELECT district, min(phase) phase, count(DISTINCT team_code) teams, sum(nets) nets FROM y26 GROUP BY 1),
     src AS (SELECT district, string_agg(camp || ' ' || n, ', ' ORDER BY camp) past FROM
             (SELECT district, camp, count(*) n FROM td GROUP BY 1, 2) GROUP BY 1)
SELECT p26.phase, p26.district, pace.district_name, p26.teams, round(p26.nets / p26.teams / 6)::INT plan_nets_per_team_day,
       src.past past_team_days, pace.pace_nets, pace.pace_households, pace.pace_source
FROM p26 JOIN pace USING (district) LEFT JOIN src USING (district) ORDER BY 1, 2""")
show('Pace sources', "SELECT pace_source, count(*) districts, min(pace_nets)::INT, max(pace_nets)::INT FROM pace GROUP BY 1 ORDER BY 1")
show('2026 teams: days their planned nets need at their district pace', """
WITH t AS (SELECT team_code, min(phase) phase, sum(nets) nets, mode(district) district FROM y26 GROUP BY 1),
     x AS (SELECT t.phase, t.nets / pace.pace_nets need FROM t JOIN pace USING (district))
SELECT phase, count(*) teams, count(*) FILTER (WHERE need < 4) under_4, count(*) FILTER (WHERE need >= 4 AND need < 5) d4_5,
       count(*) FILTER (WHERE need >= 5 AND need <= 6) d5_6, count(*) FILTER (WHERE need > 6 AND need <= 7) d6_7,
       count(*) FILTER (WHERE need > 7) over_7, round(median(need), 1) median_days, round(max(need), 1) max_days
FROM x GROUP BY ROLLUP (phase) ORDER BY phase NULLS LAST""")
con.execute(f"COPY (SELECT * FROM pace ORDER BY district) TO '{OUT}' (HEADER, DELIMITER '\t')")
print(f'\nWrote {OUT}')
