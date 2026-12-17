# itn022: can teams and supervisors be assessed fairly? (2026-12-14)

Roadmap W5. Measured on Dec 2024: the replay on its own configuration (410,572 households, 677 teams) and the
supervisor forms extracted from DataRun's first version. Counts only.

**Answer:** yes for attention ("look at this team today"), not yet for a ranking or a single score. What teams actually
recorded separates them. What supervisors tick about them does not.

## What each supervisor form means

| Form | What it records | Dec 2024 | Use |
| --- | --- | --- | --- |
| Field supervision `RtnmK39VXTY` | A visit to a team: ten yes/no items, and three houses recounted | 1,207 visits to 517 teams, median 2 per team | Yes answers run from 93% to 99.7%: the items can't separate teams. Recounts agree on 96% of houses for people and 99% for nets. 65 of the 113 supervisors with five or more visits never reported a difference. Use it to see whether supervision happened, and the recounts that differ |
| Technical follow-up `Tfc3K9sZRpB` | The supervisor's own view of each village: status, households, people, nets, approval | 6,663 submissions in two shapes | Approved almost always. Useful as a second count beside the team's, not as a score |
| Quantity matching `pBLU5LcKCVF` | Nets issued, given out and left, per team and day | 1,330 team-days, 245 teams, 54 supervisors | "Instructions followed" and "records clean" are both 96% yes. The figures are the useful part: issued agrees with the ledger on 73% of days, given out with the households on 53% (68% within 5 nets) |
| Warehouse ledger `A3Ao5Dsxyac` | The supervisor's own stock work | [itn015](itn015_past_stock_records_2026-11-25.md) | Judges the supervisor's stock keeping, not the teams |

So the forms are not interchangeable. Two describe the team, one describes the supervisor's own work, and one is a
second count.

## What separates teams

Each rate was computed on odd and on even workdays. A measure that says something about the team repeats between them.

| Measure | Repeats (correlation) | Share of the difference that is the district, not the team |
| --- | --- | --- |
| Nets off the rule | 0.86 | 44% |
| Work on a different day than planned | 0.74 | not measured |
| Identical numbers | 0.56 | not measured |
| People reached per day: the route's, not the team's, since help comes in under the team leader ([itn025](itn025_plan_against_execution_2026-12-18.md)) | 0.53 | 35% |
| Duplicate checks | 0.42 | 16% |

- **They point at real problems.** The tenth of teams with most duplicate flags held 65% of all rows the reviewers later
  removed (5,452 of 8,380). 10.9% of those teams' rows were removed, against 2.5% or less in every other tenth.
- **Early warning is weaker.** Flags from days 1 and 2 found teams whose later rows were removed three times as often
  (3.0% against 0.9%), but only 30% of the later removals. Enough to call a team, not to judge it.
- **Upload delay** rarely matters: median 20 minutes, 2% over a day.
- **Supervisors:** only a fifth of the difference between teams' removed rows lies between supervisors, so a
  supervisor's score should not be the average of the teams'. This uses phase 3 only, the one with supervisor links.

## What follows

1. **No single score.** A short card per team with separate parts: reporting, data quality, stock, and whether its
   route keeps to plan. One number would hide which part to act on. Pace is not a part: it carries hidden help and
   the route's load ([itn025](itn025_plan_against_execution_2026-12-18.md)).
2. **Compare within the district.** A third or more of the difference is the place.
3. **A minimum amount of work** before a team is compared at all (the figures above use teams with 200 households or
   more).
4. **Assess supervisors on their own duties:** matching reports sent on each day, teams visited, ledger kept, and how
   often their figures agree with the records. Never on yes/no answers.
5. **Show why:** every mark opens the rows behind it.

Not measured: whether a different supervisor or district team would mark the same team alike, and anything about
phases 1 and 2 supervisors.

## First names for teams

Management asked for `user.firstName` beside each team. On 14 December, 235 of the 604 field teams have a linked user,
each exactly one with a first name; no supervisor team has one yet. Across DataRun, 98% of teams with users have one.
`ref_core.team_user_occupancy` already holds the link, and the LSM facts join several names the same way.
