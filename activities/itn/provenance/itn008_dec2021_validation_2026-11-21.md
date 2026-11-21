# 2021–22 household history: validation (2026-11-21)

This is stage 6 for the 2021–22 campaign (method in
[itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)). It
measures only and corrects nothing.

- **Built by:** [validate_dec2021.py](../scripts/legacy/validate_dec2021.py).
- **Outputs**, in `<drive>/itns-campaign-legacy-dbs/history/dec2021/`:
  - `validation_team_totals.tsv`: one row per phase and team, with kept households, warehouse receipts and returns, and the plan.
  - `validation_households.tsv`: row checks with lineage.

"Kept" means rows the review did not exclude. Phase 1 has no removal flag, so every row is kept.

## References used

Each kind of reference is compared separately, per phase.

| Type | Source |
| --- | --- |
| Reported | The village report's own totals of houses, people and nets |
| Supply | The monitoring workbooks' warehouse reports: Kobo rows giving the nets each team received per day and returned on its last day |
| Plan | The locality facts sheets' plan columns for localities on the route (`target type` = 1) |

**Counting warehouse rows.** Every distinct warehouse row is counted; only exact copies of one submission row are dropped (10 rows in phase 2, all without quantities).

The operation-room `duplicate` flag marks every row of a team-day that appears more than once, so it can't separate a copy from the original. Those repeated team-days come from separate submissions in all 18 phase 1 cases and in 4 of the 7 phase 2 cases.

## Results

**Reported totals.**

- **Phase 1: the house count is not just the form's count.** It equals the number of households under the report on only 3,917 of the 4,612 DONE or IN_PROGRESS reports.
- **Phase 2.** The house count matches on 4,145 of 4,289 reports.
- **Totals.**

  | | Phase 1 | Phase 2 |
  | --- | --- | --- |
  | Reported houses / people / nets | 113,191 / 820,633 / 415,685 | 148,652 / 1,230,401 / 602,493 |
  | Kept households under those reports: houses / people / nets | 111,134 / 808,363 / 410,400 | 146,977 / 1,215,708 / 596,069 |

**Supply (warehouse reports).**

| | Phase 1 | Phase 2 |
| --- | --- | --- |
| Teams with warehouse reports and kept households | 185 of 185 | 225 of 225 |
| Kept nets equal to received minus returned | 86 | 184 |
| Within 1% | 43 | 22 |
| Beyond 1% | 56 | 19 |
| Kept nets | 438,709 | 606,600 |
| Received | 436,884 | 615,730 |
| Returned | 2,598 | 4,722 |

- **Totals.** Kept nets are 4,423 above received minus returned in phase 1, and 4,408 below it in phase 2.
- **Teams beyond 1%:**
  - Phase 1: 25 hold fewer kept nets, by up to 506; 23 of them have no return recorded. 31 hold more, by up to 679.
  - Phase 2: 15 hold fewer, by up to 1,323; 14 of them have no return recorded. 4 hold more, by up to 136.

**Plan (route localities).**

| | Phase 1 | Phase 2 |
| --- | --- | --- |
| Kept nets / planned nets | 438,709 / 420,709 | 606,600 / 586,424 |
| Kept people / planned people | 863,624 / 841,545 | 1,233,604 / 1,185,395 |
| Kept households / planned houses | 119,277 / 135,557 | 148,655 / 201,341 |
| Planned localities with a village report | 4,086 of 4,275 | 3,698 of 3,848 |
| Planned localities with kept households | 4,077 | 3,596 |
| Localities with kept households that are not on the route | 24 | 24 |

**Nets per household.** For odd household sizes of three or more, phase 1 mostly rounded up and phase 2 mostly rounded down.

| Kept rows | Phase 1 | Phase 2 |
| --- | --- | --- |
| `ceil(people/2)` | 30,405 | 15,702 |
| `floor(people/2)`, minimum 1 | 15,250 | 39,489 |
| Below the floor | 3,351 | 2,342 |
| Above the ceiling | 1,062 | 955 |
| More nets than people | 40 | 2 |
| Count missing | 39 | 165 |

**Internal counts.**

- Males plus females fail to equal the population on 0 kept rows in phase 1 and 18 in phase 2.
- The children and pregnant check fails on 39 and 1.
- The displaced check fails on 1 and 1.

**Locality codes.** Codes are checked against all DataRun org units, fetched on 2026-11-21.

| Kept rows | Phase 1 | Phase 2 |
| --- | --- | --- |
| Code is a DataRun org unit | 117,964 | 142,653 |
| Not a DataRun org unit: village recorded as outside the route (placeholder codes) | 894 (22 codes) | 1,320 (24 codes) |
| Not a DataRun org unit: a route locality | 417 (1 code) | 4,671 (8 codes) |
| Not a DataRun org unit: placeholder code, village not recorded as outside the route | 2 | 0 |
| No code | 0 | 11 |

- **Phase 1 placeholder codes.** These are the facts sheet's "outside the route" rows (`target type` 0).
- **Phase 2 placeholder codes.** These 8-digit codes are on no facts row.

**Duplicates.**

- **No duplicate flag:** the review left none.
- **Card numbers:** almost every kept row has one: 119,228 of 119,277 in phase 1 and 148,628 of 148,655 in phase 2.
- **Repeated household ids in phase 2:** these are in [itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md).

The tiers are defined as in [itn005](itn005_dec2024_validation_2026-11-21.md).

| Kept rows | Phase 1 | Phase 2 |
| --- | --- | --- |
| Tier 1: same card number and name in one locality (strongest) | 45 | 34 |
| Tier 2: same card number in one locality, different names | 997 | 741 |
| Tier 3: same name in one locality, different card numbers | 1,581 | 1,100 |
| Tier 4: same card number, name and team in another locality | 46 | 18 |

## Open items, with the default carried until stage 7

- **Placeholder codes for households outside the route** (2,216 kept rows). Keep them as recorded. Migration needs an org unit for each; the team's assignment is the likely anchor.
- **Route localities that are not DataRun org units** (9 codes, 5,088 kept rows). Keep them as recorded.
- **Phase 1 reported houses differ from the households on 695 reports.** Record as found.
- **Supply gaps, nets-rule differences and internal-count failures.** Record them as found.
- **Duplicate candidates.** Carry them as flags only. Nothing is removed.
