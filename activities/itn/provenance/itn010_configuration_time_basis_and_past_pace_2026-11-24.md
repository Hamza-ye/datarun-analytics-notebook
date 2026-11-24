# ITNS2026 configuration against the final route, time basis and past pace (2026-11-24)

Measured on 2026-11-24 for the [analytics contract](../ITN_OPERATIONAL_ANALYTICS_CONTRACT.md).
Everything was read-only. The owner's clarifications from the same day are marked (owner).

- **Configuration:** the production database at about 03:00 UTC, compared with operations' final
  route of 2026-11-21 and route edition 7. Both are extracted without personal data in the campaign
  setup notes (`data-run-api/.review/itn-2026/`).
- **Time basis:** a staging test submission and the DataRun API code.
- **Past pace:** legacy household records and village reports, by
  [scripts/legacy/district_pace.py](../scripts/legacy/district_pace.py).

## 1. Configuration against the final route

**What matches.**

- **Distribution teams:** 604 teams, codes `1`–`604`. Every team's name contains its code. On every
  assigned village, the final route's team number is the DataRun team code.
- **Supervisor teams:** 150 teams. Each code is `S`, the phase digit and the route's supervisor number
  (`S1001`–`S3218`), and each name is `مشرف <number>`.
  - The 148 active teams agree with route edition 7's numbers.
  - The other two, `S1036` and `S3116`, are disabled leftovers with no links or assignments.
- **Links:** each distribution team has exactly one enabled supervisor: the one in the final route.
- **Warehouses:**
  - Each distribution team has one warehouse assignment (team receipt form) on the final route's
    warehouse.
  - The supervisors' 153 warehouse assignments (movement and reconciliation forms) are on their teams'
    warehouses.
- **Villages:** 13,861 of the final route's 13,862 villages are assigned. Team, start day and phase
  agree on every one.
- **Distribution team forms:** the distribution form (version 32) and the team receipt form
  (version 3), add-only.
- **Members:** no team has members yet.

**Left for the owner and operations** (state at 03:00 UTC):

| Item | State | Effect |
| --- | --- | --- |
| Movement form grant | The 148 active supervisor teams were last saved on 2026-11-22 at about 16:00 UTC. They may add every 2025-06-24 supervisor form except the approved movement form `A3Ao5Dsxyac`: `pBLU5LcKCVF`, `Tfc3K9sZRpB`, `RtnmK39VXTY`, `X1xjDJwNDx4` and `Y1JQCmqCz33`. No other team in any activity holds `X1xjDJwNDx4` or `Y1JQCmqCz33`. | The warehouse assignments carry `A3Ao5Dsxyac` and `pBLU5LcKCVF`, so phones offer only the reconciliation form, and nobody can record warehouse movements. |
| Forms on no assignment | `Tfc3K9sZRpB`, `RtnmK39VXTY`, `X1xjDJwNDx4` and `Y1JQCmqCz33` are granted, but no assignment carries them. | Phones offer them nowhere. |
| `18152210905` | The final route gives it to team 124, day 2. It was held when the final route was loaded: a village named حميس (`18152210908`, team 123) is 0.5 km away. Its earlier assignment to team 123 was soft-deleted. | It waits for operations' decision. Soft-delete is how an assignment moves before the start (owner). |
| `18152210904`, `18262610109` | Assigned as in the final route (team 123 day 6; team 1 day 4), without plan values. Neither is in route edition 7. | They have no plan, and the plan-coverage check lists them. |
| Go-live | One rule for the whole activity holds every upload until 2026-12-31 21:00 UTC. | The owner will move it to Saturday next week. |

The owner suspects the grant change is a configuration error that operations may not know about. The
evidence fits that reading:

- The 148 teams hold every supervisor form created on 2025-06-24 except one.
- The approved movement form is named «استمارة حركة الناموسيات-مشرف المخزن», and the 2025 draft is
  «حركة الناموسيات-مشرف المخزن». The two names differ only by «استمارة».

Two more points need no action:

- `180121030100` appears in the route twice: team 60 on day 1 (4,553 nets) and team 64 on day 2
  (4,055 nets). DataRun holds both. Each team's DONE covers its own share (owner).
- Villages without a household list are expected. They are probably new to campaigns that recorded
  names (owner).

**The three warehouse forms.** All three were created on 2025-06-24, and none has ever held a
production submission.

| Form | Version | What it records |
| --- | --- | --- |
| `A3Ao5Dsxyac` | 3, published 2026-11-20 | The approved 2026 ledger: the day; lines of opening count, `IN`, `OUT` or closing count; the other side as a team, picked from the supervisor's teams, or other; single nets, 0 allowed |
| `X1xjDJwNDx4` | 1, never revised | The same ledger in its 2025 shape: a date and the day; lines of `receive` or `return`, a typed team number, a name, bales or single nets. It has no opening or closing count. |
| `Y1JQCmqCz33` | 1, never revised | A daily balance: a date, the day and a team number; lines of opening, received, delivered, returned and closing quantities, in bales or single nets. The opening balance refuses 0. |

## 2. Time basis and held uploads

- **UTC.** The owner sent a distribution-form test (version 32) at 05:48 Yemen time from staging
  login `9000000001`. The go-live guard held it as `held_submission` `CVEuGNiSKGP`:
  - phone start at `2026-11-24T02:47:36Z` and finish at `02:48:28Z`;
  - server receipt at 02:48:35 UTC.

  The phone sends UTC, and the server stores UTC. The staging database runs in UTC.
- **Release.** Releasing a held upload saves it again with the current time
  (`SubmissionUploadService.release`, `receivedAt = Instant.now()`). So its `created_date` is the
  release time, and `held_submission.received_at` keeps the arrival time. Both `held_submission` and
  `go_live_rule` are synced to `datarun_meta`.

## 3. Staging fixture

The [2026-11-19 fixture](../fixtures/staging_2026-11-19/README.md) uses distribution-form version 30.
Its 21 fields are the same as version 32's: paths, types, option sets and required flags. It still
covers every status and not-targeted reason.

## 4. Past pace per district

**Sources.**

- **Household records:** the rows the review kept in the four household histories (2021–22, Dec 2023,
  Mar 2024, Dec 2024). A team-day is one campaign, phase, team and reported day.
- **Village reports:** the 2018–2021 village reports (`c_itns_data_old`, campaigns 201801–202102). A
  team-day is the sum of one campaign, district, team and day. The 2021–22 reports are left out,
  because the household records hold that campaign.

The district is the first four digits of the locality code.

**Measured in people per team-day.** The nets-per-person rule changed:

- 0.42–0.48 nets per person in the 2018–2020 village reports;
- 0.49–0.52 in the 2021–2024 household records;
- 0.52 in the 2026 plan.

A pace in nets would understate 2026 teams by up to a quarter in districts measured in 2018.

**Per reported day, not per calendar date.** In the household records:

- 82–89% of a reported day's households fall on its main date.
- In three campaigns, most of the rest were entered on an adjacent date (73–87%). They were entered at
  night: 42–50% between 00:00 and 05:59, and 28–41% between 19:00 and 23:59 Yemen time. Only 9–30%
  were entered in daytime.
- On 39–67% of dates, a team entered more than one reported day.

So a calendar date cuts a field day at midnight, which lowers the pace: by date, households per
team-day are about 10% lower (83–95 against 93–105). The reported day is the team's own label, and it
is the unit of the 2026 plan and of 2026 team pace.

**Campaign medians per team-day.**

| Source | Campaigns | People | Nets |
| --- | --- | --- | --- |
| Household records | 2021–22, Dec 2023, Mar 2024, Dec 2024 | 750–904 | 393–441 |
| Village reports | 201801–202001 | 897–1,186 | 391–527 |
| Village reports | 202101, 202102 | 574, 677 | 274, 316 |

**Pace per 2026 district.** It comes from the first source with at least 20 team-days:

| Source | Districts | People per team-day |
| --- | --- | --- |
| The district's household records | 23 | 748–1,071 |
| The district's village reports (2018, and 2019 for Qarah) | 9 | 589–1,333 |
| The governorate's household records (Hajjah, Al Hudaydah) | 4 | 845–946 |
| The governorate's village reports (Amran, 2018) | 7 | 1,131 |

Where a district has both sources, its village-report pace in nets is close to its household pace: a
median ratio of 0.96 (0.70–1.27) over 69 districts.

**Days the 2026 teams' planned people need at their district's pace.**

| Phase | Teams | Under 4 | 4–5 | 5–6 | 6–7 | Over 7 | Median | Range |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 235 | 14 | 55 | 72 | 59 | 35 | 5.7 | 3.0–9.8 |
| 2 | 215 | 58 | 50 | 53 | 40 | 14 | 5.0 | 1.8–7.8 |
| 3 | 154 | 6 | 36 | 51 | 50 | 11 | 5.6 | 3.6–8.7 |
| All | 604 | 78 | 141 | 176 | 149 | 60 | 5.5 | 1.8–9.8 |

**Limits.**

- These are medians of past teams, not capacities.
- Amran's pace comes from one 2018 campaign.
- Reported days can still join or split field days.
