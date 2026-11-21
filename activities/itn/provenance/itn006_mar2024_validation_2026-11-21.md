# Mar 2024 household history: validation (2026-11-21)

This is stage 6 for Mar 2024 (method in
[itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)). It
measures only and corrects nothing.

- **Built by:** [validate_mar2024.py](../scripts/legacy/validate_mar2024.py).
- **Outputs**, in `<drive>/itns-campaign-legacy-dbs/history/mar2024/`:
  - `validation_team_totals.tsv`: one row per phase and team, with kept households, deliveries and returns, the sheet values and the plan.
  - `validation_households.tsv`: row checks with lineage.

"Kept" means rows the review did not remove. The review removed rows one by one or by deleting their village report.

## References used

Each kind of reference is compared separately.

| Type | Source |
| --- | --- |
| Reported | The village report's own totals of houses, people and nets |
| Supply | Warehouse movement reports (Kobo): nets delivered to each team and returned by it. The review's copy in the system database is used, with its delete flag applied. |
| Supply sheets | Access `teamwarehouse_allphsess` (per team) and `whbalancesheet` (per warehouse) |
| Plan | Access `ITNTargetFinal` (team × locality, `exclude` = 0) and the system database's `c_daily_teams_targets` (campaign 16) |

The two plan sources agree in total. Their nets are equal in both phases, and their people differ only by one excluded phase 2 row of 361 people. The daily targets use a different team identifier, so the team comparisons below use `ITNTargetFinal`.

The monitoring workbook's team-matching and warehouse-balance sheets were not compared.

## Results

**Reported totals.**

- **The house count is the form's own count, not an independent check.** On every kept actual report (DONE or IN_PROGRESS), it equals the number of household rows submitted under the report: 3,984 of 3,984 reports in phase 2 and 2,371 of 2,371 in phase 3.
- **People and nets.** These differ from the submitted rows on 37 and 68 reports in phase 2, and on 21 and 26 in phase 3. The cause is not determined.
- **Against kept rows.** Reported houses exceed kept rows by 62 in phase 2 and 43 in phase 3. These are the 105 households the review removed one by one.

**Status follow-ups.** These are the shares of kept actual reports followed by a later kept report from the same team for the same locality:

- `ongoing`: 703 of 776.
- `partial`: 27 of 35.
- `full`: 152 of 5,544.

The mapping keeps the form's labels ([schema](../HOUSEHOLD_HISTORY_SCHEMA.md)).

**Supply (movement reports).**

| | Phase 2 | Phase 3 |
| --- | --- | --- |
| Teams with deliveries and kept households | 212 | 149 |
| Kept nets equal to delivered minus returned | 157 | 130 |
| Within 1% | 24 | 19 |
| Beyond 1% | 31 | 0 |
| Kept nets | 542,475 | 376,288 |
| Delivered to teams | 548,412 | 385,503 |
| Returned by teams | 5,015 | 9,228 |

- **Totals.** Kept nets are 922 below delivered minus returned in phase 2 and 13 above it in phase 3.
- **Phase 2's 31 teams beyond 1%:**
  - 20 hold fewer kept nets than delivered minus returned, by up to 608. 17 of these have no return recorded.
  - 11 hold more, by up to 1,048.
  - The movement reports have no type for transfers between teams.
- **Deleted deliveries.** The review deleted 122 delivery reports (36,703 nets) in phase 2 and 44 (14,890 nets) in phase 3. They are left out above.

**Supply sheets.** Both Access sheets summarise the movement reports and the household data, so they add no independent reference.

| Team sheet | Phase 2 | Phase 3 |
| --- | --- | --- |
| Teams | 212 | 149 |
| Received equals the movement deliveries | 205 | 148 |
| Returned equals the movement returns | 204 | 148 |
| Distributed equals the kept nets | 209 | 147 |

- **Where the team sheet's distributed differs.** In phase 2, the database holds 47 more nets than the sheet across teams 60, 108 and 199. In phase 3, it holds 10 more for team 312; team 250 is covered below.
- **The warehouse sheet.** Its distributed equals the kept nets for 24 of 27 warehouses in phase 2 and 14 of 15 in phase 3. The differences are 47 and 10 nets, the same amounts as on the team sheet.

**Team 250.** It is a phase 3 team, but 103 of its kept households (254 nets) are recorded under phase 2.

- **When and where:** all on workday 6 (2024-04-18), under warehouses 21705 and 21706, in four localities.
- **Plans:** none of the four localities is in team 250's plan; three are planned for other phase 2 teams.
- **Missing rows:** phase 2 has no delivery, sheet row or plan for team 250.
- **The team sheet:** its phase 3 row for team 250 shows 3,254 distributed. That equals the team's 3,000 kept phase 3 nets plus these 254.

**Plan.** The comparison covers teams with a plan, so team 250's phase 2 households are outside it.

| | Phase 2 | Phase 3 |
| --- | --- | --- |
| Teams with a plan | 212 | 149 |
| Kept nets / planned nets | 542,475 / 560,450 | 376,288 / 406,500 |
| Kept people / planned people | 1,114,722 / 1,016,948 | 769,656 / 755,314 |
| Planned localities with a kept actual report | 3,492 of 3,505 | 2,020 of 2,033 |
| Localities with a kept actual report that are not planned | 41 | 42 |

**Nets per household.** For odd household sizes of three or more, Mar 2024 mostly rounded down, as the 2026 lists do. Dec 2024 mostly rounded up ([itn005](itn005_dec2024_validation_2026-11-21.md)).

| Kept rows | Phase 2 | Phase 3 |
| --- | --- | --- |
| `floor(people/2)`, minimum 1 | 38,968 | 25,060 |
| `ceil(people/2)` | 9,482 | 5,686 |
| Below the floor | 1,662 | 326 |
| Above the ceiling | 606 | 408 |

The other kept rows (87,456 and 59,132) are even-sized or one-person households, where both rules agree.

**Internal counts.**

- Males plus females equal the population on every kept row.
- The children and pregnant check fails on 141 rows in phase 2 and 61 in phase 3.
- The displaced check never fails.

**Locality codes.** Codes are checked against all DataRun org units, the maintained location master, fetched on 2026-11-21 ([fetch_datarun_org_units.py](../scripts/legacy/fetch_datarun_org_units.py)). 2,092 kept rows (1,590 in phase 2, 502 in phase 3) carry 22 codes that are neither DataRun org units nor in the plan.

- All 22 codes have nine digits.
- Each starts with a six-digit DataRun subdistrict code (level 4), and with no longer DataRun code.
- The village report carries the same code on 2,042 of these rows.
- The review removed none of them.

**Duplicates.**

- **No review flag:** Mar 2024 has no duplicate flag from the review.
- **Card numbers:** every kept row has one, from one to nine digits long. Six-digit numbers make up 65,306 of 138,174 kept rows in phase 2 and 79,192 of 90,612 in phase 3.

The tiers are defined as in [itn005](itn005_dec2024_validation_2026-11-21.md).

| Kept rows | Phase 2 | Phase 3 |
| --- | --- | --- |
| Tier 1: same card number and name in one locality (strongest) | 276 | 0 |
| Tier 2: same card number in one locality, different names | 750 | 16 |
| Tier 3: same name in one locality, different card numbers | 2,829 | 721 |
| Tier 4: same card number, name and team in another locality | 24 | 4 |

## Open items, with the default carried until stage 7

- **Codes that are not DataRun org units** (22 codes, 2,092 kept rows). Keep them as recorded. Migration needs a DataRun org unit for each one.
- **Team 250's phase 2 households.** Keep them as recorded: phase 2, team 250.
- **Supply gaps, reported people and nets differences, nets-rule differences and internal-count failures.** Record them as found.
- **Duplicate candidates.** Carry them as flags only. Nothing is removed.
