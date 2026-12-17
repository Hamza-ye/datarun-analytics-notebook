# itn019: the route and the locality crosswalk (2026-11-26)

Roadmap A8, step L2. Route edition 7 is now a versioned input, and a crosswalk maps each past campaign's locality codes
onto its localities. All counts were measured on 2026-11-26.

- **A later route exists.** Operations' final route of 2026-11-21 (`itns_target.xlsx` in `.review/legacy/2026/`) came
  after edition 7, and DataRun production follows it: 13,862 live villages (data-run-api `.review/itn-2026/README.md`,
  "Final route from operations").
  - Against edition 7 it restores team 604's six villages and adds two.
  - A8 follows it as edition 8 (`extracted/xlsx/itns_target/Sheet1.tsv`). Edition 8 is edition 7 plus those 8
    villages, with nothing removed.
  - The rule table below is on edition 7. Edition 8 moves the 8 villages' past households from not targeted to same
    code; the status table is on edition 8.
- **Route:** [route_input.py](../scripts/legacy/route_input.py) writes [`inputs/itn_route.csv`](../inputs/itn_route.csv).
  - 13,870 rows; 13,864 are targeted, on 13,854 localities (10 localities are split between teams), and 6 are
    excluded.
  - It holds no names or coordinates.
  - Another edition adds its own rows beside these.
- **Crosswalk:** [locality_crosswalk.py](../scripts/legacy/locality_crosswalk.py) writes
  [`inputs/itn_locality_crosswalk.csv`](../inputs/itn_locality_crosswalk.csv) from three inputs:
  - the five conformed histories (Jan 2022, Oct 2022, Dec 2023, Mar 2024, Dec 2024);
  - the route;
  - [`inputs/itn_code_decisions.csv`](../inputs/itn_code_decisions.csv): seven documented re-codes covering 437 households. Three are locality-level. Four
    are household-level, applied in L3: a Mar 2024 code split by sub-village, and the owner's two re-codes.

## Kept households in the route's districts, by rule

Past campaigns' codes come from DataRun's code system (owner, 2026-11-26; operational context).

- **A code of 11 digits or more** is a locality code: it is on the route, or a place the route does not target, whether
  or not DataRun holds the code.
- **A shorter code** is a subdistrict or district code. Households in a place outside the team's list were submitted
  against it, and only the typed place name identifies the place.

| Rule | Jan 2022 | Oct 2022 | Dec 2023 | Mar 2024 |
| --- | --- | --- | --- | --- |
| Same code as a route locality | 49,106 | 58,197 | 112,520 | 112,145 |
| Documented decision (locality or household level) | 24 | – | – | 388 |
| Not targeted: a locality code the route does not hold | 39,063 | 3,250 | 401 | 9,604 |
| To match by typed name: a code under 11 digits | 685 | 421 | 44 | 671 |

Outside the route's districts, kept households are only counted. That covers all of Dec 2024.

## Every targeted route locality has a status

| Phase | Past record (latest campaign) | No past record, plans nets | No past record, plans none |
| --- | --- | --- | --- |
| 1 | Jan 2022: 909; Mar 2024: 1,783 | 95 | 19 |
| 2 | Oct 2022: 3,016; Dec 2023: 1,608; Mar 2024: 1,371 | 161 | 98 |
| 3 | Oct 2022: 292; Dec 2023: 4,385 | 68 | 57 |

No route locality is reached by two campaigns under the same code.

## Matched by name in DataRun's org units

A past code not on the route may name a place that DataRun holds under another code (owner, 2026-11-26).
[name_match.py](../scripts/legacy/name_match.py) works in two steps.

1. **Find the place's DataRun code by name.** It searches the same subdistrict, or the whole district for a district
   code, across the full `org_unit` list, whose codes are unique across levels. The name it searches by:
   - for a DataRun code: DataRun's own name for that code;
   - for a short code: the name the team typed (`opvn`, else `region_caption`);
   - for a long code DataRun does not hold: the name on its report.
2. **Check that code against the route.**

DataRun's locality names are written `village-locality` (105,814 of 105,875), as old campaigns wrote their labels; the
route alone splits the two. A match is graded by how strongly the names say the same place:

- **exact:** the whole name;
- **settlement:** a village's own settlement named like the other's village or locality, as when DataRun files a place
  under another village;
- **sub-village only:** common names repeat across villages, so this is not enough alone.

| Outcome | Places | Kept households |
| --- | --- | --- |
| On the route under another code (exact name) | 3 | 109 |
| For the owner: possible match, a village filed under another | 11 | 949 |
| For the owner: several same-name route localities | 1 | 5 |
| Not targeted: only a shared sub-village name on the route | 6 | 350 |
| Not targeted: the same name only off the route | 33 | 1,907 |
| Not targeted: no same-name locality in the subdistrict or district | 651 | 50,718 |
| No name to match: place unknown, not listed | 6 | 101 |

- **No same-name locality.** 537 of those places are DataRun codes holding 45,026 households: places DataRun holds only
  under their own, off-route code. Most of the rest are numbered town blocks (`مربع` 1, 3, 6, 11) in Bayt Al Faqiah and
  Al Garrahi, under codes that extend the towns' off-route localities.
- **The three exact matches** are المقابيل, المحابيب and الغوانم: the same village and locality under two DataRun
  codes. They go to the route's code (rule `name match` in the crosswalk).
- **Where the outputs go.** The row-by-row output, with names, stays on the drive (`lists_2026/name_matches.tsv`).
  [`inputs/itn_name_matches.csv`](../inputs/itn_name_matches.csv) keeps codes and keys only.
- **Run order:** the crosswalk, then [`name_match.py`](../scripts/legacy/name_match.py), then the crosswalk again with the matches.
- **The twelve owner places await GIS staff (owner, 2026-11-26).** The village and the locality look swapped: a
  village's own settlement in one record and a locality of that name under another village in the other, both in
  DataRun. The owner has not met this before. Usually, when a subdistrict is targeted in 2026, all its villages are,
  and a village is in the system whatever its localities.
  - The list for GIS staff, with codes, DataRun names, households and the question, is
    `lists_2026/gis_confirmation_village_locality.csv` on the drive: 12 places, 954 households.
  - Until GIS staff answer, these places stay off the lists. Each answer becomes a row in
    `inputs/itn_code_decisions.csv`.

**Bayt Al Faqiah, settled by code.** Its 30,668 unresolved Jan 2022 households are DataRun localities the route does not
hold, so they are not targeted in 2026. Its gap between plan and list (12,588 listed households against 76,960 planned
nets) is a question of plan against list for L3 and L4, not of codes.
