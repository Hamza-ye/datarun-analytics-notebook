# Dec 2024 household history: validation (2026-11-21)

This is stage 6 for Dec 2024 (method in
[itn004](itn004_household_history_plan_and_dec2024_lineage_2026-11-21.md)). It
measures only and corrects nothing.

- **Built by:** [validate_dec2024.py](../scripts/legacy/validate_dec2024.py).
- **Outputs**, in `<drive>/itns-campaign-legacy-dbs/history/dec2024/`:
  - `validation_team_totals.tsv`: one row per phase, warehouse and team.
  - `validation_households.tsv`: row checks with lineage.

"Kept" means rows the review did not remove (any removal mark).

## References used

The sources hold several kinds of reference total. Each is compared separately.

| Type | Source | Phases |
| --- | --- | --- |
| Reproduction | The reviewers' pivot sheets, summed from the review data | 1, 2, 3 |
| Paper or ledger distribution | Values typed beside the pivot as reviewer notes: `توزيع فعلي` (phase 1), `وزع بالدفتر` (phase 2) | 1, 2 |
| Supply | Typed warehouse issues and returns: `مصروف من المخزن`, `مرتجع` (phase 1); `استلم من المخزن` (phase 2) | 1, 2 |
| Plan | Access `teamtarget` (team) and `target_ppd_level` (locality) | 1, 2, 3 |

## Results

**Reproduction.** For every team in all three phases, the nets under each pivot's own filter equal the reviewers' pivot sum. The filter is `deleted` = 0, plus, in phase 3, the reviewer delete flag being blank.

| | Phase 1 | Phase 2 | Phase 3 |
| --- | --- | --- | --- |
| Nets under the pivot's filter (= pivot sum) | 399,530 | 482,870 | 721,247 |
| Nets with every removal mark applied | 399,530 | 480,995 | 721,247 |

Phase 2's pivot excluded only `deleted` rows. The other marks (the per-reviewer subset delete and `suggested_removal`) remove 1,875 more nets.

**Paper or ledger distribution.**

| | Teams | Equal | Within 1% | Beyond 1% | Kept nets | Typed total |
| --- | --- | --- | --- | --- | --- | --- |
| Phase 1 | 193 | 170 | 18 | 5 | 387,516 | 387,877 |
| Phase 2 | 130 | 115 | 13 | 2 | 320,046 | 319,941 |

**Supply.**

| | Teams | Distributed more than issued | Kept nets | Issued | Returned |
| --- | --- | --- | --- | --- | --- |
| Phase 1 | 193 | 4 | 389,700 | 395,294 | 497 |
| Phase 2 | 121 | 2 | 293,127 | 293,157 | — |

**Plan.**

| | Phase 1 | Phase 2 | Phase 3 |
| --- | --- | --- | --- |
| Kept nets / planned nets (`teamtarget` `itnscalc`) | 399,530 / 409,850 | 478,508 / 488,500 (202 teams with a plan) | 721,247 / 724,150 |
| Kept people / planned people | 772,483 / 737,081 | 915,681 / 876,580 | 1,387,154 / 1,321,421 |
| Target localities with kept households (`target_ppd_level`) | 7,143 of 7,346 | 7,098 of 7,345 | 4,917 of 5,413 |
| Household localities that are not targets | 42 | 115 | 158 |

The "distributed" field in the Access snapshot reads 403,309 for phase 1 and 14,263 for phase 2, as of the snapshot date.

**Nets per household.** For odd household sizes, Dec 2024 mostly rounded up. The 2026 lists round down with a minimum of one ([itn002](itn002_planning_documents_vs_datarun_2026-11-19.md)), so the rule changed between campaigns.

| Kept rows | Phase 1 | Phase 2 | Phase 3 |
| --- | --- | --- | --- |
| `ceil(people/2)` | 31,138 | 43,853 | 62,020 |
| `floor(people/2)`, minimum 1 | 8,221 | 6,593 | 11,142 |
| Neither rule | 1,758 | 2,730 | 3,030 |
| Nets above people | 0 | 1 | 3 |

**Internal counts.** Males plus females fail to equal the population on 2 / 18 / 10 kept rows. The children and pregnant checks fail on 1 / 2 / 1, and the displaced check on 0 / 0 / 1.

**Locality codes.**

- Phase 3 rows take their code from the assignment, so every code is a DataRun code.
- In phases 1–2, 920 and 2,499 rows carry five codes that are not DataRun org units: `2007210000000`, `3106250000000`, `1111230000000`, `270429000000` and `1101210000000`.
  - Each is the assignment's subdistrict code followed by zeros. The review re-coded these households from their locality to the subdistrict.
  - Where Access holds these rows, the original submission was against the assignment's locality.
  - Only 14 phase 1 rows were re-coded to another real locality.

**Duplicates.** The card number is the coupon serial, typed by hand, so the same number entered for several houses is often an entry error. Two people can share a name. Reviewers marked candidates by these criteria before investigating (owner). Re-run on kept rows:

| Kept rows | Phase 1 | Phase 2 | Phase 3 |
| --- | --- | --- | --- |
| Tier 1: same card number and name in one locality (strongest) | 28 (10 flagged) | 132 (132 flagged) | 36 (36 flagged) |
| Tier 2: same card number in one locality, different names | 1,142 (1,095 flagged) | 1,845 (350 flagged) | 4,799 (2,973 flagged) |
| Tier 3: same name in one locality, different card numbers | 407 (0 flagged) | 334 (4 flagged) | 515 (0 flagged) |
| Tier 4: same card number, name and team in another locality | 6 (0 flagged) | 48 (0 flagged) | 46 (0 flagged) |
| Rows the review flagged | 1,243 | 1,838 | 3,896 |
| Flagged rows in none of these tiers | 138 | 1,352 | 887 |

The review's Power BI flag followed the card number (tiers 1–2), rarely the name, never the other-locality case. It never removed rows. Most tier 2 rows look like typed-card errors rather than repeated households.

## Open items, with the default carried until stage 7

- **Households re-coded to a subdistrict.** Keep the review's code and the assignment's locality side by side. For migration, attach the household to the assignment's locality and flag it.
- **Duplicate candidates.** Carry them as flags only. Nothing is removed.
- **Nets-rule differences and internal-count failures.** Record them as found.
