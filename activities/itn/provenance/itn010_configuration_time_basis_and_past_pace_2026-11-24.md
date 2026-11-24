# ITNS2026 configuration against the final route, time basis and past pace (2026-11-24)

Measured on 2026-11-24 for the [analytics contract](../ITN_OPERATIONAL_ANALYTICS_CONTRACT.md).
Everything here was read-only.

- **Configuration:** the production database at about 03:00 UTC, compared with operations' final
  route of 2026-11-21 and route edition 7. Both route files were extracted without personal data in
  the campaign setup notes (`data-run-api/.review/itn-2026/`).
- **Time basis:** a staging test submission and the DataRun API code.
- **Past pace:** the legacy household histories, measured by
  [scripts/legacy/district_pace.py](../scripts/legacy/district_pace.py).

## 1. Configuration against the final route

**What matches.**

- **Distribution teams:** 604 teams, codes `1`–`604`. Every team's name contains its code. On every
  assigned village, the final route's team number equals the DataRun team code.
- **Supervisor teams:** 150 teams. Each code is `S`, the phase digit and the route's supervisor number
  (`S1001`–`S3218`), and each name is `مشرف <number>`.
  - The 148 active teams agree with route edition 7's numbers.
  - The other two, `S1036` and `S3116`, are disabled leftovers with no links or assignments.
- **Links:** each distribution team has exactly one enabled supervisor, the one in the final route.
- **Warehouses:**
  - Each distribution team has one warehouse assignment, with the team receipt form, on the final
    route's warehouse.
  - The supervisors' 153 warehouse assignments, with the movement and reconciliation forms, are on
    their teams' warehouses.
- **Villages:** 13,861 of the final route's 13,862 villages are assigned. Team, start day and phase
  agree on every one.
- **Distribution team forms:** each team may add the distribution form (version 32) and the team
  receipt form (version 3). The grants are add-only.
- **Members:** no team has members yet.

**For the owner to settle** (state at 03:00 UTC):

| Item | State | Effect |
| --- | --- | --- |
| Movement form grant | The 148 active supervisor teams were last saved on 2026-11-22 at about 16:00 UTC. They may add `pBLU5LcKCVF`, `Tfc3K9sZRpB`, `RtnmK39VXTY` and the 2025 forms `X1xjDJwNDx4` and `Y1JQCmqCz33`, but not the movement form `A3Ao5Dsxyac`. Only the two disabled teams hold it. | Their warehouse assignments carry `A3Ao5Dsxyac` and `pBLU5LcKCVF`, so phones offer only the reconciliation form. Nobody can record the warehouse ledger. |
| Forms on no assignment | `Tfc3K9sZRpB`, `RtnmK39VXTY`, `X1xjDJwNDx4` and `Y1JQCmqCz33` are granted, but no assignment carries them. | Phones offer them nowhere. |
| `18152210905` | The route gives it to team 124, day 2. Its only assignment (team 123, day 2) is soft-deleted, and it has no household list. | It is not assigned. |
| `18152210904`, `18262610109` | Assigned as in the route (team 123 day 6; team 1 day 4), but without plan values. Neither is in route edition 7. | They have no plan, and the plan-coverage check lists them. |
| Go-live | One rule for the whole activity holds every upload until 2026-12-31 21:00 UTC. | Field uploads stay held until operations set the real start. |

`180121030100` appears in the route twice: team 60 on day 1 (4,553 nets) and team 64 on day 2
(4,055 nets). DataRun holds both. It is the route's one split locality, and the contract sums the two
shares.

## 2. Time basis and held uploads

- **UTC.** The owner sent a distribution-form test (version 32) at 05:48 Yemen time from staging
  login `9000000001`. The go-live guard held it as `held_submission` `CVEuGNiSKGP`:
  - phone start `2026-11-24T02:47:36Z` and finish `02:48:28Z`;
  - server receipt at 02:48:35 UTC.

  The phone sends UTC and the server stores UTC. The staging database runs in UTC.
- **Release.** Releasing a held upload saves it again with the current time
  (`SubmissionUploadService.release`, `receivedAt = Instant.now()`), so its `created_date` is the
  release time. `held_submission.received_at` keeps the arrival time. Both `held_submission` and
  `go_live_rule` are synced to `datarun_meta`.

## 3. Staging fixture

The [2026-11-19 fixture](../fixtures/staging_2026-11-19/README.md) uses distribution-form version 30.
Its 21 fields are the same as version 32's: paths, types, option sets and required flags. It covers
every status and every not-targeted reason.

## 4. Past pace per district

**Method.** The script counts the rows the review kept in the four household histories, grouped by
campaign, phase, team and reported day. The district is the first four digits of the locality code;
every 2026 village code maps this way.

**Campaign medians per team-day.**

| Campaign | Team-days | Households (25% / median / 75%) | Nets, median |
| --- | --- | --- | --- |
| 2021–22 | 2,355 | 76 / 106 / 142 | 427 |
| Dec 2023 | 1,207 | 71 / 93 / 120 | 437 |
| Mar 2024 | 2,093 | 77 / 105 / 136 | 441 |
| Dec 2024 | 4,000 | 68 / 96 / 125 | 393 |

Counted by calendar date in Yemen time instead, the medians are about 10% lower: 84–97 households
and 350–405 nets. This is because 41% to 77% of reported days span two or more dates.

**Coverage of the 43 districts of 2026.**

- **Phase 1:** 11 of 11 (Mar 2024 and 2021–22).
- **Phase 2:** 7 of 22 (Dec 2023 and Mar 2024). There is no past household data for Amran's 11
  districts or for four Hajjah districts.
- **Phase 3:** 10 of 10 (Dec 2023).

Dec 2024 covered none of them.

**Pace per district.**

- **Own pace:** 23 districts have 20 or more past team-days, at 369–519 nets per team-day.
- **Governorate's pace:** 9 districts, at 421–478 nets per team-day.
- **Pace of all past team-days:** 11 districts, at 414 nets per team-day.

Spread over 6 days, the 2026 plan gives 178–523 nets per team-day, depending on the district.

**Days the 2026 teams' planned nets need at their district's pace.**

| Phase | Teams | Under 4 | 4–5 | 5–6 | 6–7 | Over 7 | Median | Max |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 235 | 8 | 47 | 67 | 61 | 52 | 6.0 | 10.0 |
| 2 | 215 | 19 | 42 | 53 | 57 | 44 | 5.8 | 9.3 |
| 3 | 154 | 8 | 25 | 53 | 43 | 25 | 5.7 | 9.0 |
| All | 604 | 35 | 114 | 173 | 161 | 121 | 5.9 | 10.0 |

**Limits.**

- These are medians of past teams, not capacities.
- Reported days are not calendar days.
- The rule for nets per household differs between campaigns.
- Amran has no past household data.
