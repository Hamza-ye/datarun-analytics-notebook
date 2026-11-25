# itn015: past campaigns' stock and supervision records, for testing phase C (2026-11-25)

The 2026 stock forms hold no submissions yet (DataRun's only receipt belongs to a test activity). Following the
test-data guardrail, phase C is built and tested on past campaigns' records. This checkpoint inventories those
records, measured read-only from the extracts on the external drive on 2026-11-25. The rules they test live in the
[contract](../ITN_OPERATIONAL_ANALYTICS_CONTRACT.md) (Templates and fields; Stock lines).

Paths: `<x>` is `.../itns-campaign-legacy-dbs/extracted/`, `<h>` the `history/` folder beside it. Several sources
carry phone numbers and names (logins, storekeepers, supervisors); replays copy codes and quantities only.

## What each campaign holds

| Campaign | Source | Grain | 2026 concept it can stand for |
| --- | --- | --- | --- |
| Dec 2024 (DataRun v1) | `<x>datarun_v1_mongo/oHpNiSgUOT4__*.tsv`: 3,860 submissions, 24,636 lines | team, workday, one line per bale or net | Team receipt, same form |
| | `A3Ao5Dsxyac__*.tsv`: 943 submissions, 2,987 lines; phase 1 used `X1xjDJwNDx4` | supervisor's pile, workday | Warehouse ledger; phase 3 (version 27) has the 2026 shape: IN/OUT, `from_to`, team uid, single nets |
| | `pBLU5LcKCVF__*.tsv`: 814 submissions, 3,251 lines | supervisor, workday, team | Supervisor matching, same form; phase 3 uses the 2026 field names |
| Mar 2024 (Kobo) | `<x>nmcpsysdb_2024-07-30/review.r_itns_kobo_region_wh_movement_staging_review_all.tsv`: 2,771 rows, 210 deleted | supervisor's pile, workday, movement type, team | Warehouse ledger: initial balance, delivered to teams, returned from teams, transfers in and out, closing balance |
| Dec 2023 (Kobo) | `<x>ITNSHajjaDec2023/warehouse.tsv`: 1,291 rows, 61 excluded | storekeeper, warehouse, day, team | Warehouse OUT to teams and last-day returns; opening and end counts only as undated warehouse totals |
| 2021–22 (Kobo) | storekeeper reports in `<x>xlsx/ملف المتابعة_حملة 2021…` | as Dec 2023 | as Dec 2023 |

Team-side receipts and supervisor matching exist only for Dec 2024.

## How they link

- **Dec 2024:**
  - Phase 3 links by team uid for every receipt, ledger and matching team.
  - Phases 1 and 2 link by typed team number for the ledger and matching. Phase 1 receipts link through the team code.
  - Phase 2 receipts belong to an activity missing from the synced configuration and link only through logins.
  - No Dec 2024 locality is a 2026 locality ([itn012](itn012_past_campaign_replay_2026-11-25.md)), so its stock can be
    replayed only on its own configuration, beside its households ([itn013](itn013_dec2024_replay_validation_2026-11-25.md)).
- **Mar 2024, Dec 2023, 2021–22:** by team number, warehouse and workday, as their household histories.
  - Each past team's replayed localities fall on one 2026 team for 95%, 93% and 86% of localities.
  - Each past warehouse's localities fall on one 2026 warehouse for 98%, 100% and 91%.
  - No 2026 team or warehouse draws on two campaigns.

## Quality

- **Dec 2024:**
  - Barcodes are not unique: one code sits on 1,032 phase-1 lines across 171 teams, and some scans are URLs.
  - Some phase 1–2 bale lines record 100 or more bales, which look like nets typed as bales.
  - Nets received minus returned cover 91%, 66% and 68% of the kept household nets by phase.
  - Phase 3 piles balance (opening + IN − OUT within 1% of closing) for 8 of 37. Its "IN from team" lines (112,343 nets)
    far exceed the team-side returns (3,305), the likely reason.
  - The two sides of a handover agree on 557 of 893 team-days.
  - The supervisor's "issued" equals the ledger's OUT on 876 of 991 team-days; "distributed" equals household nets on
    664 of 1,315; "remaining by records" equals the previous remaining + issued − distributed on about 90% of lines.
- **Mar 2024:** piles balance within 1% for 22 of 25 in phase 3 and 13 of 19 in phase 2; 26 phase-2 piles lack an
  opening or closing count. Kept nets equal delivered − returned for 157 of 212 and 130 of 149 teams
  ([itn006](itn006_mar2024_validation_2026-11-21.md)).

## Plan

- **Team receipts, the two sides of a handover, and supervisor matching:** replay Dec 2024 on its own configuration,
  beside its replayed households, starting with phase 3, which has the 2026 shape. Building receipts or matching rows
  from warehouse lines on the 2026 configuration would make the checks agree by construction.
- **Warehouse ledger on the 2026 route:** replay the kept Mar 2024 movements onto the 2026 warehouses and teams that its
  households already replay onto (phases 1 and 2): initial balance → opening; delivered to teams → OUT to team;
  returned from teams → IN from team; transfers in → IN from other; transfers out → OUT to other; closing balance →
  closing.

## What the analytics measure on Dec 2024 phase 3

Phase 3's 2,141 stock submissions (1,260 receipts, 551 ledger, 330 matching reports) were replayed on Dec 2024's own
configuration beside its households (`itn.py validate-dec2024 --stock`) and built into `itn_dec2024`.

- **Volumes:** teams received 491,898 nets and returned 3,305 by their receipts; the ledger issued 591,723 to teams and
  took back 112,343; teams gave 734,916 to households (their counted rows, the review's removals included).
- **Handover:** both sides recorded 893 team days; they agree exactly on 571.
- **Supervisor reports (1,330 team days):** issued equals the ledger's issue on 969, distributed equals the household
  nets on 699, remaining by records equals the stock by issue on 341, and the counted remaining equals the remaining by
  records on 1,262.
- **Team stock:** 229 of the 273 teams with stock records gave more nets than a side recorded them holding, on 876
  team days.
- **Warehouse piles:** 8 of 38 closing counts are within 1% of the book balance.
- **Bales:** 9,682 of 9,835 bale scans carry an SSCC (GS1 AI 00), which names one bale. 518 bales were received more
  than once. 129 scans carry product and batch only and name no bale.

Two readings, against the owner's answer that teams return nets only on their last day (2026-11-25):

- **Returns:** the phase 3 ledger records nets coming back from teams on every workday (24,500 on day 1, falling to
  10,132 on day 6; 112,343 in all), while the teams' own returns are 3,305, 1,855 of them on day 6. The build lists
  263 return lines before the team's last day.
- **Remaining by records:** it equals issued − given so far on 344 of the 1,330 reported team days, and with the
  ledger's returns subtracted on 341: the supervisors carried their own reported figures forward.

## The Mar 2024 ledger on the 2026 route

`itn.py review-data` replays the kept Mar 2024 movements into the review copy, beside the households it replays. A Mar
2024 team maps to the 2026 team its replayed localities fall on most; a warehouse and a supervisor map to those of the
2026 teams their past teams became.

- **Piles:** a pile is one supervisor's stock in a warehouse; two or three supervisors can share a warehouse, each with
  a pile of their own (owner, 2026-11-25).
  - Mar 2024 phase 2: 27 warehouses held 45 supervisors' piles (12 warehouses with two supervisors, 3 with three);
    phase 3: 15 warehouses held 29.
  - 2026 configuration: 107 warehouses hold the 153 ledger assignments of 148 supervisor teams (26 warehouses with two
    supervisors, 10 with three; none spans two phases; 3 supervisors keep two warehouses).
  - Each replayed pile is the mapped 2026 supervisor's own ledger assignment.
- **Mapped:** 197 of the 361 Mar 2024 teams in the movements, and 45 of its 74 supervisors, find a 2026 counterpart.
  The other 1,186 of 2,561 movements belong to teams whose localities are not on the 2026 route.
- **In the review copy** (phase 1 on its fourth day): 107 ledger submissions on 29 piles in 16 warehouses, with 568
  issues to teams and 29 opening counts; 778 later movements wait for their date (`--complete` keeps them). Mar 2024 has no team-side receipts and no
  supervisor matching, so its handovers show the warehouse side only.

## Reporting order and stock beyond the plan (measured 2026-11-26)

- **Which side arrives first:** on the 777 Dec 2024 phase 3 team days with both a team receipt and a warehouse issue,
  the warehouse's record reached the server first on 473 and the team's on 304. Their first records came a median 13
  hours apart, more than 24 hours apart on 255. The supervisor's matching report came after both on 401 of 681, before
  both on 32.
- **Other parties and openings:** the phase 3 ledger took in 22,666 nets from other parties (13,950 more with none
  named) and sent out 15,332 (1,200 more with none named). Its opening counts, 871,950 nets, exceeded the phase plan of
  707,745. In Mar 2024, phase 2 took in 10,960 nets from other regions and sent out 15,012; phase 3, 3,067 and 1,950.
- **Transfers between warehouses (paired by numbers):** of Dec 2024 phase 3's 86 ledger lines with other parties, 28
  pair into 14 transfers between the campaign's piles (equal nets, same phase, at most a day apart); 58 stay unpaired,
  28,550 nets in and 8,466 out: outside flows or unrecorded counterparts.

