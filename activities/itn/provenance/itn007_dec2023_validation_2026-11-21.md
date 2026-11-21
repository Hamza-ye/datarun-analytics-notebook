# Dec 2023 household history: validation (2026-11-21)

This is stage 6 for Dec 2023 (method in
[itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)). It
measures only and corrects nothing.

- **Built by:** [validate_dec2023.py](../scripts/legacy/validate_dec2023.py).
- **Outputs**, in `<drive>/itns-campaign-legacy-dbs/history/dec2023/`:
  - `validation_team_totals.tsv`: one row per team, with kept households, warehouse receipts and returns, the derived sheet and the plan.
  - `validation_households.tsv`: row checks with lineage.

"Kept" means rows the review did not exclude.

## References used

Each kind of reference is compared separately.

| Type | Source |
| --- | --- |
| Reported | The village report's own totals of houses, people and nets |
| Supply | Access `warehouse`: Kobo warehouse reports, with the nets each team received per day and returned on its last day. The review's `excluded` flag is applied. |
| Derived | Access `receivedvsdelivered` (per team) and `TargetUnified` (per locality) |
| Plan | Access `ITNTarget` (team × locality, `exclude` = 0) and the system database's daily team targets (campaign 1) |

The two plans agree on 206 of 207 teams. In total they differ by 123 nets and 223 people.

Each of `ITNTarget`'s 23 rows with `exclude` = 1 repeats the team and locality of a kept row, so the plan comparisons use the kept rows.

## Results

**Reported totals.**

- **The house count is mostly the form's count.** It equals the number of households under the report on 6,640 of the 6,649 kept DONE or IN_PROGRESS reports.
- **People and nets.** These equal the households' sums on 6,616 and 6,572 of those reports.
- **Totals.** The reports give 119,233 houses, 1,026,869 people and 512,970 nets. The kept households under them hold 119,184 houses, 1,026,614 people and 512,869 nets.

**Supply (warehouse reports).**

| | Dec 2023 |
| --- | --- |
| Teams with warehouse reports and kept households | 207 of 207 |
| Kept nets equal to received minus returned | 120 |
| Within 1% | 71 |
| Beyond 1% | 16 |
| Kept nets | 512,874 |
| Received | 515,723 |
| Returned | 2,632 |

- **Totals.** Kept nets are 217 below received minus returned.
- **The 16 teams beyond 1%:**
  - 10 hold fewer kept nets, by up to 131. 9 of them have no return recorded.
  - 6 hold more, by up to 159.
- **Excluded reports.** The review excluded 61 of the 1,291 warehouse report rows; between them they record 22,885 nets received. No report row appears twice.

**Derived tables.** Both summarise the warehouse reports and the household data, so they add no independent reference.

- **`receivedvsdelivered`.** Its received equals the warehouse reports for 196 of 207 teams. Its delivered equals the kept nets for 167 teams. Its totals are 515,752 received and 512,702 delivered.
- **`TargetUnified`.** Its distributed nets equal the kept nets in 6,391 of 6,609 localities, and its houses covered equal the kept households in 6,392. Its totals are 512,861 nets and 119,186 houses.

**Plan.**

| | Dec 2023 |
| --- | --- |
| Teams with a plan | 207 |
| Kept nets / planned nets | 512,874 / 512,516 |
| Kept people / planned people | 1,026,624 / 929,326 |
| Planned localities with a kept report | 6,605 of 6,609 |
| Localities with a kept report that are not planned | 0 |

**Nets per household.** For odd household sizes of three or more, Dec 2023 rounded up more often than down.

| Kept rows | Dec 2023 |
| --- | --- |
| `ceil(people/2)` | 25,521 |
| `floor(people/2)`, minimum 1 | 16,326 |
| Below the floor | 4,424 |
| Above the ceiling | 718 |

The other 72,196 kept rows are even-sized or one-person households, where both rules agree.

**Internal counts.**

- Males plus females equal the population on every kept row.
- The children and pregnant check fails on 151 rows.
- The displaced check never fails.

**Locality codes.** Codes are checked against all DataRun org units, fetched on 2026-11-21.

- 56 kept rows carry 2 fourteen-digit codes that are not DataRun org units.
- Each of the two starts with a 13-digit DataRun locality code (level 5), and both are planned localities.
- Every other kept row's code is a DataRun org unit.

**Duplicates.**

- **No review flag:** Dec 2023 has no duplicate flag from the review.
- **Card numbers:** every kept row has one. Most have six digits (56,165 rows) or five (53,646).

The tiers are defined as in [itn005](itn005_dec2024_validation_2026-11-21.md).

| Kept rows | Dec 2023 |
| --- | --- |
| Tier 1: same card number and name in one locality (strongest) | 0 |
| Tier 2: same card number in one locality, different names | 72 |
| Tier 3: same name in one locality, different card numbers | 875 |
| Tier 4: same card number, name and team in another locality | 28 |

## Open items, with the default carried until stage 7

- **Codes that are not DataRun org units** (2 codes, 56 kept rows). Keep them as recorded. Each sits under a DataRun locality, which migration can use.
- **Supply gaps, reported differences, nets-rule differences and internal-count failures.** Record them as found.
- **Duplicate candidates.** Carry them as flags only. Nothing is removed.
