# itn025: plans against what teams did, by village, route and day (2026-12-18)

What past campaigns say about following a team's route against its plan, and where the plan itself is off. Evidence:
the five past campaigns' plans beside the people their reviews kept ([`itn_past_locality`](itn016_locality_lineage_2026-11-26.md)),
their records by team and workday, Dec 2024 replayed on its own configuration, and the 2026 configuration. Counts and
ratios only. A team is one team leader, who submits everything, help from other teams included
([operational context](../ITN_OPERATIONAL_CONTEXT.md#L159)), so help never shows in the data.

## How accurate past plans were

People kept against people planned:

| | Village | Team's whole route | One team-day (plan ÷ 6) |
| --- | --- | --- | --- |
| Within 20% of plan | 25–41% | 63–76% | 37–44% |
| 10th to 90th percentile | about 0.5 to 2–3 times | 0.82 to 1.46 times | 0.6 to 1.8 times |
| Average miss | 58–103% | 15–21% | 31–38% |

- **A route is planned well, a village and a day are not.** Village errors cancel over a route, which is why planning
  teams and budget by route works.
- **Every campaign found more people than planned:** 5% to 12% overall.
- **Village misses do not repeat:** between 2021-22 and Dec 2024, on 5,254 villages in both, a village's miss in one
  says nothing about the other (correlation −0.19). The past cannot say where a plan will be off.

## Following a route during the campaign (Dec 2024)

- **Single days swing:** a team-day is within 20% of the plan's daily share less than half the time.
- **The running total tells early:** teams at 45–60% of their route by the end of day 3 finished 93% of their villages
  and reached 106% of plan; the 18 teams below 35% finished 82% and reached 86%.
- **The route's day spacing adds nothing:** spreading a team's plan over its days by when each village starts misses a
  team-day by 222 people on average, an even split by 219.
- **Nets follow people:** per team, nets per day and people per day correlate at 0.98, at 0.49–0.54 nets per person.

## Heavy and light routes

- **2026 at past pace:** a team's route needs a median 5.5 days; 204 of 604 teams need more than 6, 23 more than 7.5, and
  74 fewer than 4. Within a district, one team can plan 2.5 times the people of another.
- **The GIS team used another measure than our past pace:** their spacing implies about 830 people per team per
  planned day, unrelated to the district's past pace (correlation 0.04).
- **Dec 2024:** teams on heavier routes reported more people per day (503 on routes needing under 4 days, 901 over 7.5),
  and those on light routes reached 123% of plan. Help is hidden, so this may be help rather than speed. A team's
  pace is the route's, not the team's.

## The 2026 plan

- **Built on what the last campaign kept:** per village, the 2026 plan is a median 1.08 times the people the latest past
  campaign kept (10th to 90th percentile 0.90 to 1.09; correlation 0.98, against 0.89 with that campaign's plan). Its
  villages should be closer than past plans were.
- **468 of 13,350 such villages are planned a third or more below** what the last campaign kept, and 43 half or more
  above. The planners' exclusions explain 210 of the 468 fully and 139 in part
  ([lineage](itn016_locality_lineage_2026-11-26.md)); 119, about 14,500 people, have no exclusion.

## The villages sheet against the past coverage summaries

The past operation rooms kept one row per target village, in sheets named "خلاصة التغطية على مستوى المحلة" and
"Facts" (Mar 2024: `.review/legacy/legacy-manual-summarize-ملف متابعة الناموسيات مارس 2024.xlsx`, kept outside the
repository; earlier campaigns under other names). Their purpose holds: plan, what was done, status, days taken, who
covered the village, quantities against plan, people by group, nets still needed or left over. Their files may be
broken, colours included, and their formulas were pasted over as values, so they show what was wanted, not how to
compute it. Tested on Dec 2024, as each evening's sheet would have shown it:

| Evening of day | Late start | of which finished anyway | Overrunning | of which finished anyway |
| --- | --- | --- | --- | --- |
| 1 | 528 | 81% | 659 | 66% |
| 2 | 769 | 83% | 1,015 | 64% |
| 3 | 956 | 83% | 1,257 | 63% |
| 4 | 1,065 | 79% | 1,474 | 59% |
| 5 | 981 | 69%, all on day 6 | 1,414 | 48%, all on day 6 |
| 6 | 395 never started | | 938 unfinished | |

- **Lateness per village is mostly the team's order, until the last days.** About half of the villages flagged on
  days 1 to 4 were done the next day.
- **Plan bands per village mark the plan:** 79% of finished villages fall outside 90–105% of planned nets, 57% outside
  80–120%.
- **Villages taking more than one day are few:** 626 of 19,867 (3.2%), 498 of them given one day by the route.
- **Report days:** uploads rarely come late (median 20 minutes, 2% over a day); a workday other than planned is common
  (30%), mostly the team's order ([itn022](itn022_team_supervisor_assessment_2026-12-14.md)).

## What follows

- **Measure:** a route's running total against its plan by day, in people and villages done; people reached against
  plan in finished villages, beside listed households without record ([itn024](itn024_household_metrics_questions_2026-12-15.md));
  each warehouse's nets given and still to give against its stock.
- **Do not measure:** a team's single-day target, or a village's; a team's pace as a judgement of the team; the
  route's day spacing.
- **Show numbers, not true or false:** percentages of plan and of list, days behind, so a follow-up officer reads the
  size of a gap at a glance. Village lateness follows the team's running total; a village alone is flagged when its
  team has moved on and left it, or at the end of the route. Plan bands colour only extreme villages.
- **Limits:** most of the route evidence is Dec 2024; tolerances should be set again on 2026 phase 1.
