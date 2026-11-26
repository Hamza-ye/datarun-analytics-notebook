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

Past campaigns' codes come from DataRun's code system. A household in a place outside the campaign's list was submitted
against its subdistrict or district code, with a typed place name (owner, 2026-11-26; operational context). DataRun's
`org_unit.code` is unique across all levels, so each code relates to one org unit.

| Rule | Jan 2022 | Oct 2022 | Dec 2023 | Mar 2024 |
| --- | --- | --- | --- | --- |
| Same code as a route locality | 49,106 | 58,197 | 112,520 | 112,145 |
| Documented decision (locality or household level) | 24 | – | – | 388 |
| Not targeted: a DataRun locality the route does not hold | 34,824 | 3,250 | 345 | 9,604 |
| Not targeted: a sub-locality code extending a DataRun locality off the route | 3,033 | – | 56 | – |
| To match by typed name | 1,891 | 421 | 44 | 671 |

Outside the route's districts, kept households are only counted. That covers all of Dec 2024.

## Every targeted route locality has a status

| Phase | Past record (latest campaign) | No past record, plans nets | No past record, plans none |
| --- | --- | --- | --- |
| 1 | Jan 2022: 908; Mar 2024: 1,782 | 95 | 19 |
| 2 | Oct 2022: 3,016; Dec 2023: 1,608; Mar 2024: 1,371 | 161 | 98 |
| 3 | Oct 2022: 292; Dec 2023: 4,379 | 68 | 57 |

No route locality is reached by two campaigns under the same code.

## To match by typed name

37 codes holding 3,027 kept households remain:

| Kind of code | Kept households |
| --- | --- |
| Under a subdistrict or district code only | 2,883 |
| Village code with several route localities beneath it | 100 |
| A subdistrict code | 44 |

By district: Bayt Al Faqiah 11 codes, As Sukhnah 7, and the rest 1 to 3 each.

Each is matched by the place name the team typed, against the route localities in that subdistrict:

- a match becomes a row in `inputs/itn_code_decisions.csv`;
- no match means the place is not targeted;
- only cases the evidence cannot settle go to the owner.

The 498 route localities without a past record plan 25,070 nets.

**Bayt Al Faqiah, settled by code.** Its 30,668 unresolved Jan 2022 households are DataRun localities the route does not
hold, so they are not targeted in 2026. Its gap between plan and list (12,588 listed households against 76,960 planned
nets) is a question of plan against list for L3 and L4, not of codes.
