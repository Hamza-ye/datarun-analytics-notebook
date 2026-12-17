# ITN campaign operations and their DataRun representation

How an ITN (bednet) mass campaign is planned and run in the field, and how
DataRun represents it. This is context for analytics design, not an analytics
specification. The 2026 evidence behind it is in
[itn002](provenance/itn002_planning_documents_vs_datarun_2026-11-19.md).

Sources are marked: **owner** (stated by the activity owner), **documents**
(2026 planning documents), **DataRun** (checked in DataRun data or code).
Points marked "to confirm" are readings of the documents that the owner has
not confirmed.

## People and places

| Field role | What they do | In DataRun |
| --- | --- | --- |
| Team leader (قائد فريق توزيع, FDTL) | Leads one team along a route of villages, records households and hands out coupons. The only role that submits distribution forms. | A team assigned the villages on its route (owner, DataRun) |
| Distribution workers (عمال توزيع) | Two per team; hand nets to households from the team's vehicle (owner, documents) | Not represented; no submissions (owner) |
| District team supervisor (مشرف فرق توزيع, DTS) | Supervises the teams of a field warehouse, usually 3–6 teams. Some supervisors also lead a team ("DTS & FDTL"). (documents) | A team that manages teams (`team_managed_teams`), is assigned the warehouse org unit and carries supervisor forms (owner; Dec 2024 precedent in DataRun) |
| Field warehouse (المخزن الميداني) | A health facility or school that stores nets for its teams; run by a storekeeper (documents). Some small warehouses are groupings of two or three teams with no supervisor of their own: one team acts as supervisor and issues nets to itself and the others on the first day in one report, or each team supervises itself (owner, 2026-11-25) | An org unit assigned to its supervisor team, which manages the warehouse's teams (owner) |
| Operation room (غرفة العمليات) | Follows teams during the campaign and acts on problems (owner) | Not represented |
| Health offices, porters, guards, drivers | Support roles in the budget (documents) | Not represented |

## Planning documents and what each is for

1. **Approved technical plan** (الخطة الفنية وموازنة التوزيع), one per
   phase: totals per governorate and per field warehouse — villages, houses,
   people, nets, staff, vehicles, budget, printing and supplies. Submitted for
   approval and not updated afterwards. (owner, documents)
2. **Route** (خط السير): one row per locality with phase, district,
   subdistrict, field warehouse, supervisor number, team number, planned day,
   people and nets, and planning notes. Several editions exist; staff clean
   one and print it for supervisors and teams. (owner, documents)
3. **Household lists** (ملفات التخطيط): one row per household carried from
   earlier campaigns — head name, house code, people, nets, exclusion flags,
   and the earlier campaign's coupon number — printed for team leaders. In
   DataRun they become the household reference list. (owner, documents,
   DataRun)
4. **Coupons** (قسائم التوزيع): like a bank cheque for nets. The team leader
   gives each visited household a coupon; the household redeems it for its
   nets at the team's vehicle. Coupon numbers are serials, new each campaign.
   On paper a serial is unique across the campaign, but the team types it by
   hand, with many entry errors, so a repeated number is a lead to check, never
   a confirmed duplicate (owner, documents; owner, 2026-11-25).

All four are planning snapshots. Once the campaign starts they are usually
not updated, while DataRun keeps changing: quantities, team assignments and
team–warehouse links. (owner)

## How a campaign is structured

- **Phases.** A campaign runs in phases; each phase covers whole districts, so
  a village's phase follows from its district. (documents)
- **Days.** Each phase has 6 distribution days, plus 1 training day, 1 field
  coordination day and 2 travel days. The planned day (1–6) counts within
  the phase. (documents) Calendar dates come from DataRun
  (`activity.start_date`) once set; until then analytics works in planned
  days. (owner)
- **Hierarchy.** Governorate → district → field warehouse → supervisor → team
  → planned day → locality → household. Each team belongs to one warehouse;
  a warehouse has 1–3 supervisors. (documents)
- **Places.** The route's unit is the locality (محلة); its 11-digit code
  (`الكود`) is the DataRun village org-unit code. DataRun's tree is governorate
  → district → subdistrict (العزلة) → locality. (documents, DataRun)
  - A village can hold several localities: its original settlement and those
    built later. Planning documents may list them apart, the village's own
    with an empty locality name; DataRun keeps them under the village's org
    unit, so a locality is not a second level (owner, 2026-11-25).
  - A fixed rule (owner, 2026-11-26): in DataRun, a village's main
    settlement is the locality whose code ends in 00, written
    `village-village`; old campaigns left its locality name empty. Its later
    localities end in 01, 02 and so on and are written `village-locality`.
    The first 9 digits are the village code. A name or code that breaks the
    rule is an error to check. On 2026-11-26 there were 57 `village-village`
    names on codes not ending in 00 (one of them 18172313602) and 19 codes
    ending in 00 written otherwise.
  - The link between DataRun and the planning and GIS files is the org unit's
    code, which routes, plans and target files carry as `ppc` or `ppc_code`.
    Older campaigns joined the names into one label, `{village}-{locality or
    ppd}`. Check the convention against the file wherever it could change a
    result (owner, 2026-11-25).
  - Past campaigns' codes come from the same code system. A household in a
    place outside the campaign's list was submitted against its subdistrict
    or district code, with the team typing the place name. So a past code that
    is a DataRun locality but not on the route is a place the route does not
    target. A code of 11 digits or more is a locality code; a shorter one is a
    subdistrict or district code standing for a place that was not on the
    team's list, which only the typed name identifies (owner, 2026-11-26).
- **Households.** Known across campaigns by the head's name within a
  locality; teams mostly select households by name. Coupon serials change
  every campaign, so they identify a coupon, not a household. The house code,
  the coupon number and `house_uuid` are all created within one campaign; none
  comes from a national list. They identify a row of that campaign and are
  evidence only within it, never a key across campaigns. (owner)
- **Workload.** A team covers about 1–12 localities a day; most teams have all
  6 days planned, some fewer. (documents)
- **Multi-day localities.** The route keeps one row per locality, and its day is
  the day the locality starts. Some localities are expected to take several
  days, depending on their size and the team's capacity. (owner) In the route
  this shows as days on which the team starts nothing new: on 2026-11-24, 134
  of 604 teams had such gaps, 146 in all, 118 of them after a single locality.
  (DataRun)

- **Stock flows.** A team draws on one issue of nets until it runs out, then is
  issued another; a team far from its warehouse may take its whole target on
  day 1. Nets come back to the warehouse on the team's last day, an earlier
  return being an exception (owner, 2026-11-25).
  - Supervisors and their teams report from different places and
    connectivity, so either side's report can reach the server first.
  - Warehouses are chosen in planning; routes, warehouses and their org units
    can change from one campaign to the next.
  - Transfers between the campaign's warehouses are usually recorded by both
    (an OUT and an IN), the counterparty sometimes typed by hand.
    Replenishment from a main or regional warehouse outside the campaign's
    configuration comes in as "other" and can raise stock above the plan.
    (owner, 2026-11-26)

## Quantities

- **People and nets per locality** appear to come from the household lists
  where they exist and from population estimates (projections, census data)
  elsewhere. The route carries several editions of both; the technical plans
  used the `عدد_السكان22` / `ناموسيات22` pair. (documents, to confirm)
- **Houses per locality** in the route match the household-list counts for
  most localities. (documents, DataRun)
- **Nets per household:** one net per two people, rounded down, minimum one;
  households of three mostly get two. (documents, to confirm)
- **Warehouse nets:** in the phase 2 and 3 plans, people ÷ 1.9, rounded up to
  whole bales. A bale holds 50 nets. (documents)
- **Team capacity.** The 2026 technical plans state no daily capacity per team.
  Their staffing implies an average per team per day (households ÷ team leaders
  ÷ 6):

  | Phase | Households per team per day | Nets per team per day |
  | --- | --- | --- |
  | 1 | about 100 | about 458 |
  | 2 | about 87 | about 419 |
  | 3 | about 93 | about 414 |

  It varies by warehouse from about 40 to 150 households. The plans' own note
  says house counts are estimates from earlier campaigns. In Dec 2023, each
  team had a daily nets target in fixed steps (300–550, mostly 350–450). Each
  team's planned nets divided by its target gave 2.9 to 9.4 days, so plans are
  uneven by design. (documents, measured 2026-11-24)
  Earlier campaigns give every 2026 district a past pace:
  - 32 districts from their own records: household records (2021–2024) or
    village reports (2018–2019);
  - 11 districts from their governorate's.

  Counted in people served per team per reported day, the pace is 589–1,333
  by district. At that pace, 2026 teams need 1.8 to 9.8 days for their
  planned people, with a median of 5.5. ([itn010](provenance/itn010_configuration_time_basis_and_past_pace_2026-11-24.md))
  Terrain shows in the pace. Qarah and Al Jamimah, with high-altitude villages
  scattered over mountains, are among the hardest routes (owner). They have
  the lowest past pace in Hajjah: 589 and 677 people per team-day, against
  748–1,175 elsewhere. At that pace their 2026 teams need a median of 5.2–5.3
  days, close to Hajjah's 5.6, so the plan already allows for the terrain.
  (measured 2026-11-24)
- **Uneven routes and cover between teams.** Some teams get large targets and
  others finish early. How a team covers another's localities is not settled
  and is shaped by DataRun's design: a team sees a locality only when it holds an
  assignment for it. (owner) Cover can arrive in several ways:
  - operations add an assignment for the helper team;
  - the helper hands its records to the planned team to submit;
  - a planned team finds its locality already covered by a nearby team and
    reports REASSIGNED, naming that team.

  In Dec 2024 (DataRun v1):
  - 59, 52 and 18 localities in phases 1–3 had assignments for two or more
    teams, most of them added during the campaign;
  - REASSIGNED marked 95 of about 21,700 visits;
  - only 13 of those 95 localities also held a visit from the named team.

  (DataRun v1, measured 2026-11-24)

## In DataRun

- In 2026 one activity holds all phases (in Dec 2024 each phase was its own
  activity). The phase is not stored on the assignment. (DataRun)
- Team leaders' routes are assignments: team × locality × planned day
  (`assignment.start_day`), loaded from an edition of the route. (DataRun)
- The route's team number is usually the last digits of `team.code`, or
  district code + number (owner). In 2026, from route edition 7 on, it is the
  team code itself. Supervisor teams are coded `S`, the phase digit and the
  route's supervisor number, and their names carry the number (`مشرف 125`).
  Earlier editions numbered teams differently ([itn002](provenance/itn002_planning_documents_vs_datarun_2026-11-19.md)). (owner; DataRun,
  measured 2026-11-24)
- DataRun is the operational authority. Route editions are snapshots; when
  operations change the plan they update assignments or
  `assignment.properties_map`, and analytics follows DataRun. (owner)
- **MERGED** means the locality was covered, and its quantities were reported
  together with another village. The team types that village's code and name
  by hand. Teams are sometimes asked to split such a report and report each
  village alone; the merged report may then be deleted, but not always.
  Merging is becoming rare: rules now tell teams not to merge, and it happens
  mostly for small villages. (owner, 2026-11-24)
- Household names live in `reference_entry`, one row per household on its
  locality. The form records a household by picking it from that list by
  name or adding it as new; the card number field holds the serial of the
  coupon issued in this campaign. (DataRun, owner)
- The handover at the vehicle has no record of its own, because workers don't
  submit; recorded nets are what the team leader enters for each household.
  (owner, to confirm)
- The card number is typed by hand from the coupon serial, so the same number
  entered for several houses is often an entry error. Two people can share a
  name. To mark likely duplicates before investigating, reviewers use, in
  order of certainty:
  1. the same card number and name in one locality;
  2. the same card number in one locality;
  3. the same name in one locality;
  4. the same card number and name for one team in another locality;
  5. the same day, team and locality.

  These criteria still miss cases. (owner)

## Noise in the documents

- Repeated totals, pivot copies, helper columns, and several editions of the
  same value (population and nets).
- Per-locality history and planning notes: previous campaign result, and
  decisions such as exclude, keep, or needs confirmation.
- Staff names and phone numbers: not needed for analytics; not to be copied.
- Budget, printing and supply quantities: operational, not analytics inputs.
- Typos and leftovers, such as a planned day "33" or a repeated locality code.

## Glossary

| Arabic | English | DataRun |
| --- | --- | --- |
| خط السير | route | team assignments |
| خط السير اليومي | planned day (1–6 within the phase) | `assignment.start_day` |
| المرحلة | phase | follows from the district |
| المخزن الميداني | field warehouse | org unit |
| مشرف فرق توزيع | district team supervisor (DTS) | team managing teams |
| قائد فريق توزيع | team leader (FDTL) | team with locality assignments |
| عمال توزيع | distribution workers | not represented |
| المحلة | locality | level-5 org unit |
| العزلة | subdistrict | level-4 org unit, parent of localities |
| بيانات رب المنزل | household list | `reference_entry` |
| قسيمة توزيع | coupon (distribution voucher); serial, new each campaign | card number `householdheadserialnumber` |
| بالة | bale (50 nets) | unit in the barcode receipt form |
| مستبعد | excluded (household or locality) | planning decision |
