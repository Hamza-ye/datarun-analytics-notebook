# ITN 2026 orientation checkpoint (2026-11-18)

Evidence and open questions gathered on 2026-11-17 and 2026-11-18, before any
ITN 2026 design or build. Each fact was checked by a read-only query, by
reading code, or by reading a file. The activity owner has not confirmed them
yet.

Database facts hold as of the sync noted. Tables reach `datarun_meta` on
different Airbyte schedules, so missing rows are not proof of absence.

This checkpoint is not a plan, contract or scope. A newer dated checkpoint
replaces it; it is not edited into one.

## Sources

| Source | What was used |
| --- | --- |
| `datarun_meta` on `postgresql.lab` | Read-only queries on 2026-11-17; ITNS2026 assignments arrived 01:18–01:20 UTC that day |
| DataRun server (`data-run-api`) | `develop` at `0deb9780`: reference-entry code, Liquibase, analytics transform, `docs/agent-context/` |
| DataRun mobile (`data_run_mobile_`) | v6.0.3+54: reference download, picker, upload, repeat ids, `docs/agent-context/10-bounded-reference-field-plan.md` |
| Legacy workbooks and DataRun v1 exports | Owner-held copies under `.review/legacy/` (git-ignored) |
| 2026 planning files | Owner-held, outside the repository; sheet structure only, no names read |

## 1. ITNS2026 configuration (as of the 2026-11-17 sync)

- Project `bFHvBJEWmeH` (`planned_itns_mass_campaigns`) holds every ITN
  activity. The 2026 campaign is `xuWrotiHywD` (`ITNS2026`), created
  2026-11-08. Its `start_date` equals its creation date, so the real campaign
  day 1 is not known yet.
- 604 teams (created 2026-11-10 22:21–22:22) and 13,861 assignments (created
  2026-11-10 23:02 to 2026-11-11 00:15). 13,859 sit on level-5 villages; 2 sit
  on villages with no level (codes `17062211933`, `17062211739`). Later
  modifications come from a nightly `system` job around 03:00, not people.

| Governorate | Districts | Villages | Teams |
| --- | --- | --- | --- |
| Hajjah | 21 | 9,072 | 294 |
| Amran | 11 | 1,984 | 76 |
| Al Hudaydah | 10 | 1,859 | 190 |
| Taizz | 1 | 945 | 45 |

- Planned day (`start_day`) 1–6 on every assignment: 2,583, 2,445, 2,290,
  2,294, 2,309 and 1,940 villages for days 1–6. On average 4.3 villages per
  team per planned day (maximum 32). Four teams span more than one district.
- No planned quantities: `allocated_resources` is empty on every 2026
  assignment. The 2024 assignments carried ITNs, Population, Households,
  Latitude and Longitude there.
- Forms: every assignment carries only the distribution form `Tcf3Ks9ZRpB`.
  Every team may also submit `Jzlm1xHlzO6` (old team-leader barcode movement
  form, never used), not the newer `oHpNiSgUOT4`. No supervision, evaluation,
  warehouse or reconciliation form is configured. No ITN template has changed
  since 2026-07-02.
- No team–user or supervisor–team links are visible. `junction_team_user` also
  shows none for September 2026 activities, so it probably lags: unknown, not
  absent.
- 13,856 of 13,860 villages have a point in `ref_core.platform_org_unit_point`.
- `ref_core.activity_template_scope` was last built 2026-08-13 and does not
  include ITNS2026.
- Other ITN activities: `itns_supplementary_raymah_2026` (`C0yRMtG1588`, 71
  villages, disabled); the Dec 2024 phases `lNfYSY0wNFA`, `RHl5bdmYXVr`,
  `fKKNnWExj5l` and their supervisor and team-leader movement activities, all
  metadata only.

## 2. 2026 villages against earlier campaigns

- No overlap with the Dec 2024 DataRun v1 campaign: 0 of 13,860 villages (by
  id, code, or parent and name) and 0 of 43 districts (2024 used 55).
- By village code, 9,365 villages (68%) appear in the Kobo-era lists (Dec 2023
  Hajjah village reports; March 2024 target list): Hajjah 7,568 of 9,072;
  Taizz 945 of 945; Al Hudaydah 852 of 1,859; Amran 0 of 1,984. This shows the
  village was targeted before, not that household names exist for it.

## 3. Household names in DataRun (server v6.4.x, mobile v6.0.3)

What exists:

- One household is one `reference_entry` row: `uid`, `org_unit_id` (village),
  `display_name`, `first_registered_activity_id`. The uid is unique; village
  and first activity cannot change. There are no status, merge, alias or
  deactivation fields and no name uniqueness. `public.reference_entry` is
  synced to `datarun_meta` and empty as of 2026-11-17.
- `householdreference` (`type: Reference`) stores one entry uid.
  `resourceType: OrgUnit` and `resourceMetadataSchema: yHRk5tsCEK4` are carried
  but unused. `inputmethod` (`fromList`/`addNew`) shows either
  `householdreference` or the free-text `householdname`; hidden fields are not
  saved.
- A phone downloads every entry of each village it is assigned to, for forms
  with a Reference field. There is no activity, team or user filter, no delta
  sync, and phones never delete old entries.
- The picker searches with plain `LIKE` (no Arabic letter normalisation) and
  shows only the assignment's exact village. It has its own "Add new" button
  whenever text is typed, which cannot be switched off. A picker-created entry
  gets a client uid and a name that passes the name policy (letters, at least
  4 parts). The server creates it when the submission uploads, with the
  assignment's village and activity as first activity. Other phones receive it
  on their next sync.
- The form's `addNew` path saves free text in `householdname`; it never becomes
  an entry.
- Duplicates are blocked only when the same entry appears twice in one
  submission (phone and server).
- Each repeat row keeps a stable `_id` (ULID); `_index` is renumbered on save.

What is missing: name import tooling (the submission upload is the only
writer), delta sync, any control over recipients beyond village assignment,
deactivation, duplicate or similar-name checks across submissions, teams or
days, and card-number uniqueness.

Platform notes (not analytics decisions):

- Server docs: "DEPLOYED; PRODUCTION ACTIVATION PENDING"; the production
  catalog is empty; catalog import and controlled activation are separate work.
- The mobile plan says the first Reference campaign should use a new template
  uid (plan lines 515–518). ITNS2026 reuses `Tcf3Ks9ZRpB`.
- The server's analytics transform upserts rows and marks events deleted only
  when a whole submission is deleted. An edit that removes a household row
  leaves that row's `events` and `tall_canonical` rows in place.

Analytics implications:

- The entry uid arrives in `tall_canonical.value_text`. `value_ref_uid` and
  `value_ref_type` stay null for Reference fields; in a 200,000-row sample they
  carry only Option and Team references.
- One `repeat` event per household row, keyed by the row `_id`.
- Names live only in `reference_entry`; picker-created households can be told
  apart by `first_registered_activity_id`.

## 4. Dec 2024 DataRun v1 exports

- Phase 1: 103,221 household rows, 7,928 submissions (Dhamar, Raymah, Sana'a).
  Phase 3: 179,348 rows, 5,947 submissions (Taizz, Al Hudaydah, Al Jawf). No
  phase 2 export. Household grain, distribution form `Tcf3Ks9ZRpB`.
- Every assignment uid resolves to a live 2024 assignment (phase 1: 7,368 of
  7,368; phase 3: 5,098 of 5,098).
- Phase 3 review columns: `duplicate_criteria` is `<assignment uid>_<card
  number>` (87,678 of 87,701 values). 4,879 rows sit in such groups and 983 of
  them were deleted. 2,994 rows have `deleted = 1`; 436 have
  a reviewer-named delete flag. The meaning of `source` (0–4) is unknown.
- In v1, `householdReference` held the name text (61,320 distinct values), not
  an entry id.
- Against the plan on the 2024 assignments (deleted rows excluded): phase 1
  nets about 96.5% and population about 103.8%; phase 3 nets about 98.1% and
  population about 103.2%.

## 5. Legacy monitoring workbooks (Kobo era)

The sheet split in `.review/legacy/legacy-workbooks-sheet-catalog.md` matches
the files: 14 of 36 sheets are noise. Useful sheets:

| What it answers | Dec 2023 | March 2024 |
| --- | --- | --- |
| Location follow-up (plan vs result, highlights) | #7, #13 | #8, #16 `Facts` |
| Locations with no report on their planned day | — | #5 |
| Team nets day by day | #8 | #10 |
| Warehouse balances | #10 | #13 |
| Who follows which team or warehouse | #14 | #17 |
| Raw inputs and lookups | #4, #5, #6 | #6, #7, #11, #18–#22 |

Many highlight rules in the 2024 team sheet are broken (`#REF!`); read intent,
not results.

Questions the workbooks answered (intent only; their limits are evidence, not
decisions):

- Locations: not reached or partly done; covered later than planned; reports
  entered or sent more than a day after the work; no report on the planned
  day, with owner; covered by another team, merged, displaced or nonexistent;
  nets and people against plan (one sheet flagged below 90% or above 105%,
  another below 80% or above 120%); remaining need.
- Plausibility per location: people per net (1.8–2.3; stronger flag below 1.5
  or above 3); people per house (flagged at 1 or above 10); nets per house;
  under-5, pregnant and female shares (flagged when too high or zero); zero
  people and zero nets.
- Teams by day: received vs distributed, carried over, returned on the last
  day, still with the team; villages done vs remaining; nets remaining vs
  need; pace (planned nets ÷ 6, days still needed vs 6).
- Warehouses: opening count, transfers and adjustments, daily issues, returns,
  book balance vs physical count ("missing"), nets with teams that sent no
  report, need, shortage or surplus.
- Ownership: each team and warehouse mapped to an operations officer and a
  reviewer.
- Dec 2023 only: nets from house-level records compared with village reports
  and warehouse issues.

## 6. 2026 planning files (structure only)

Three owner-held workbooks: March 2024 Hajjah, Hodeidah and Taiz (sheets
`teamhouses` and `منازل مستهدف حملة 2026`), Hajjah 2026 built from 2023 data,
and Amran–Hajjah 2026 (household-level sheets `على مستوى المنزل`).

- Household-level exclusion: `excluded = 1` or `exclude`, with helper flags
  (possible code problem; report totals don't match; coverage status;
  comments).
- Location-level fields: exclusion, proposed exclusion, other reason, merged
  location, targeting by the epidemiological map, growth rate, target
  population, displaced people.
- Legacy household identity: head name (`hname`), coupon or card number
  (`couponid`), house code (`hsc`), house uuid.

## 7. Operation room (as stated by the owner on 2026-11-18)

- The operation room asked for the per-household metrics and is their main
  user.
- How it splits the monitoring changes every campaign (by group of teams,
  supervisor, or warehouse and its teams; last time by type of question).
- Some issues need quick action; others wait for a review pass after the
  campaign (legacy: Excel).
- Legacy actions were manual: copy-paste, WhatsApp, calls; deleting a
  submission and asking the team to re-enter it. Team leaders could be
  replaced on the evidence of their patterns.
- Concerns: nonsense names (found only after the last campaign); one family
  split into several households (for example a father and his sons);
  exclusions in the planning lists that cut planned quantities and need
  checking.
- Expected: daily plans and estimated households, nets and population per
  assignment, most likely in `assignment.properties_map`; questions answerable
  at every applicable level.

## 8. Candidate questions and measures

Questions are kept apart from methods. Each measure is a candidate, not a
decision.

### Village progress (village, rolled up by team, supervisor, district, governorate, campaign)

| Question | Candidate measure | Needs |
| --- | --- | --- |
| Status of each village now | Latest report: done in full, in part (%), in progress, not targeted (displaced, deserted, doesn't exist, other), merged, covered by another team, rescheduled; no report means not started | Ready; a rule for which report counts when there are several |
| Behind plan | Planned date = day-1 date + planned day − 1; behind when the date has passed and the village isn't done; "reported, not done" kept apart from "no report" | Real day-1 date |
| Late reports | Hours from finishing entry on the phone to arrival at the server | Ready; phone clocks can be wrong |
| Done on a different day | Form workday vs planned day vs phone date | Ready |
| Taking longer than expected | Workdays reported on a village vs days its workload should take | Workload per village (planned households or names on the list) and a daily capacity |

### Quantities against plan

| Question | Candidate measure | Needs |
| --- | --- | --- |
| Nets and people vs plan | Nets ÷ planned nets; people ÷ planned population; total ÷ total at every level | Plan quantities |
| Households vs list | Households served from the list ÷ names on the list, plus new households added | Loaded list |
| Far above target | The high side of the same ratios | Plan quantities and a chosen limit |
| Remaining need | Planned nets − nets given for villages not done; % left for part-done villages | Plan quantities |

### Plausibility (household, village, team, over days)

| Question | Candidate measure | Needs |
| --- | --- | --- |
| People per net | Total people ÷ total nets; per household, nets vs the allocation rule | Ready; the 2026 allocation rule |
| Household size | Spread, share of one-person households, very large households | Ready |
| Demographic shares | Under-5, pregnant and female shares, flagged when too high or zero | Ready; whether "children" means under-5 |
| Empty or copied reports | Villages done with zeros; many households with identical numbers | Ready |

### Household checks

| Question | Candidate measure | Needs |
| --- | --- | --- |
| Same household served twice | One entry in two or more household rows across submissions, teams or days | Loaded list; a filter for rows left by edits |
| Same card number twice | One card number on two or more households in a village (the 2024 reviewers' rule) | Ready |
| New name already listed | A new household whose normalised name matches a listed name in the village | List; how strict the match is |
| Too many new households | Share of households added as new, per village and team | List |
| One family split | Father–son name pattern (son's 2nd and 3rd names match the father's 1st and 2nd, same family name), small sizes, extra nets | An agreed rule; finds candidates, not proof |
| Nonsense names | Repeated letters, digits, odd words, one name reused by a team | Partly automatic; the rest needs review |

### Before the campaign: the list itself

| Question | Candidate measure | Needs |
| --- | --- | --- |
| Were the exclusions justified? | Per village: households and people before and after exclusion, by reason; villages with the biggest cuts | Planning files (available) |
| Is the list healthy? | Duplicate names; villages without names; names on units that aren't assigned villages; list size vs plan | The cleaned list |

### Team pace and forecast

| Question | Candidate measure | Needs |
| --- | --- | --- |
| Will each team finish in 6 days? | Villages left ÷ villages done per day so far, against days left | Ready |
| The same, in nets | Nets left ÷ nets given per day | Plan quantities |
| Shortage or surplus | Remaining need vs nets still held | Plan quantities and stock data |

### Stock

| Question | Candidate measure | Needs |
| --- | --- | --- |
| Team balance by day | Received − given − returned | Movement forms; only the old barcode form is enabled |
| Warehouse balance | Opening, issues, returns, physical count, "missing" | Forms not set up; no warehouse physical-count field |

Across all of these: lists can be filtered by the person who follows them if
the operation room keeps a small "who follows what" list (supervisor links can
come from DataRun once configured); "now" means "as of the last sync"; and
household counts need a filter for rows left behind by edits.

## 9. Open questions for the owner

1. The real campaign day-1 date.
2. Where daily plans and quantities will live (`properties_map`,
   `allocated_resources`, or a separate dataset), and when.
3. Which earlier campaigns or files the 2026 names come from, and whether they
   will sit on the exact village units of the 2026 assignments.
4. Whether `Jzlm1xHlzO6` is the intended team form, and which supervision,
   warehouse and reconciliation forms ITNS2026 will use.
5. Whether reusing `Tcf3Ks9ZRpB` for the first Reference campaign is intended
   (platform owner).
6. Whether the "children" fields mean under-5.
7. The 2026 rule for nets per household.
8. How strict name matching should be.
9. Who follows what in the operation room this campaign.
10. The meaning of the v1 review `source` codes, if the v1 data is used
    directly.
