# itn019: the route and the locality crosswalk (2026-11-26)

Roadmap A8, step L2. Route edition 7 is now a versioned input, and a crosswalk maps each past campaign's locality codes
onto its localities. All counts were measured on 2026-11-26.

- **Route:** [route_input.py](../scripts/legacy/route_input.py) writes `inputs/itn_route.csv`.
  - 13,870 rows; 13,864 are targeted, on 13,854 localities (10 localities are split between teams), and 6 are
    excluded.
  - It holds no names or coordinates.
  - Another edition adds its own rows beside these.
- **Crosswalk:** [locality_crosswalk.py](../scripts/legacy/locality_crosswalk.py) writes
  `inputs/itn_locality_crosswalk.csv` from three inputs:
  - the five conformed histories (Jan 2022, Oct 2022, Dec 2023, Mar 2024, Dec 2024);
  - the route;
  - `inputs/itn_code_decisions.csv`: seven documented re-codes covering 437 households. Three are locality-level. Four
    are household-level, applied in L3: a Mar 2024 code split by sub-village, and the owner's two re-codes.

## Kept households in the route's districts, by rule

| Rule | Jan 2022 | Oct 2022 | Dec 2023 | Mar 2024 |
| --- | --- | --- | --- | --- |
| Same code as a route locality | 49,106 | 58,197 | 112,520 | 112,145 |
| Documented decision | 24 | – | – | 221 |
| Unresolved: DataRun village off the route, in a route subdistrict | 22,607 | 161 | 345 | 9,604 |
| Unresolved: DataRun village in a subdistrict off the route | 12,217 | 3,089 | – | – |
| Unresolved: code DataRun does not hold, in a route district | 4,924 | 421 | 100 | 838 |

Outside the route's districts, kept households are only counted. That covers all of Dec 2024.

## Every targeted route locality has a status

| Phase | Past record (latest campaign) | No past record, plans nets | No past record, plans none |
| --- | --- | --- | --- |
| 1 | Jan 2022: 908; Mar 2024: 1,782 | 95 | 19 |
| 2 | Oct 2022: 3,016; Dec 2023: 1,608; Mar 2024: 1,371 | 161 | 98 |
| 3 | Oct 2022: 292; Dec 2023: 4,379 | 68 | 57 |

No route locality is reached by two campaigns under the same code.

## Unresolved codes: matched by evidence

54,306 kept households sit under codes that no rule maps to a route locality. The route itself stays as operations set
it. Each such code is one of two things:

- **A coding mismatch.** The place is on the route under another code, so its households belong on that route locality's
  list.
- **Not targeted.** The place is not on the route, so nothing is listed.

The codes are matched by subdistrict, place name and coordinates, and only the cases the evidence cannot settle go to
the owner. The 498 route localities without a past record plan 25,070 nets. 21 districts have both.

| District | Unresolved kept households | Route localities with no past record (planned nets) |
| --- | --- | --- |
| Bayt Al Faqiah | 30,668 (Jan 2022) | 5 (962) |
| Al Garrahi | 5,054 (Jan 2022) | 32 (5,071) |
| Maqbanah | 4,407 (Mar 2024) | 15 (none) |
| Al Mansuriyah | 3,126 (Jan 2022) | 5 (667) |
| Al Qaflah | 2,562 (Oct 2022) | 7 (585) |
| Ad Dahi | 2,347 (Mar 2024) | 1 (none) |
| As Sukhnah | 1,258 (Mar 2024) | 0 |
| Najrah | 1,126 (Mar 2024) | 2 (35) |
| At Tuhayat | 900 (Jan 2022) | 21 (3,499) |
| Ku'aydinah | 238 (Dec 2023) | 49 (2,043) |
| Washhah | 151 (Dec 2023) | 47 (1,320) |

- **Bayt Al Faqiah.** Its unresolved households are not localities missing a source: only 5 of its route localities
  lack a past record.
  - Its 2026 lists hold 12,588 households against 76,960 planned nets ([itn016](itn016_locality_lineage_2026-11-26.md)).
  - The data-run-api agent found that the unmatched Jan 2022 codes are town blocks and villages not on the route
    (2026-11-23, decision 6).
  - The question is whether the route's localities hold those blocks under other codes.
- **Name candidates.** Al Garrahi, At Tuhayat, Ku'aydinah and Washhah pair unresolved households with route localities
  that have no past record.
- **Ku'aydinah.** It includes the town that the data-run-api agent found missing from the route (192 households, codes
  1722270010101 to 106; scan of 2026-11-24).

Each match found becomes a row in `inputs/itn_code_decisions.csv`, and the crosswalk is regenerated. L2's status for
every route locality stands. The matching runs before L3, because it decides which households the baseline lists.
