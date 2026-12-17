# ITN 2026 planning documents vs DataRun (2026-11-19)

Side-by-side comparison of the 2026 planning documents with the ITNS2026
configuration in DataRun (`xuWrotiHywD`). Database facts are as of the
2026-11-19 sync; assignments were last refreshed at 03:00 UTC that day. The
documents are owner-held copies under `.review/legacy/2026/` (git-ignored).
Counts only; no personal data.

This supersedes two items in
[itn001](itn001_orientation_checkpoint_2026-11-18.md): its statement that
`reference_entry` is empty, and its open-question list (section 9).

## Documents read

| Document | Used |
| --- | --- |
| Route `خط السير للثلاث المراحل 2026 اخير4.xlsx`, saved 2026-11-19 | Sheet `خط السير المعتمد` (13,876 locality rows, all three phases); sheet of 9 localities excluded in Maqbanah |
| Technical plans for phases 1–3 | Field distribution table per warehouse; warehouse quantities; printing and supplies |
| Household lists in `itns-2026-names/` | Sheet structure; people and nets per household in `منازل مستهدف حملة 2026` (107,003 households) |

## Phases, teams and localities

| Phase | Governorate | Districts | Warehouses | Route rows | Team leaders (plan) | Teams (route) | DataRun teams |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Al Hudaydah | 10 | 21 | 1,865 | 190 | 190 | 190 |
| 1 | Taizz | 1 | 5 | 945 | 45 | 45 | 45 |
| 2 | Hajjah | 11 | 26 | 4,275 | 140 | 140 | 294 (both phases) |
| 2 | Amran | 11 | 28 | 1,984 | 75 | 76 | 76 |
| 3 | Hajjah | 10 | 28 | 4,807 | 154 | 154 | (above) |

- No district spans two phases. One team works in two governorates, so the
  per-governorate team counts add up to 605 while there are 604 distinct
  teams in both the route and DataRun.
- Team leaders in the plans are field team leaders plus supervisors who also
  lead a team: Taizz 43 + 2, Al Hudaydah 187 + 3, Hajjah phase 2 132 + 8,
  Amran 66 + 9, Hajjah phase 3 148 + 6.
- Plan totals: Taizz 954 localities, 215,747 people, 107,800 nets; Al
  Hudaydah 1,864, 1,034,763, 537,500; Hajjah phase 2 4,271, 713,186, 375,350;
  Amran 1,979, 312,725, 164,600; Hajjah phase 3 4,805, 727,078, 382,650.
- The route's `عدد_السكان22` / `ناموسيات22` columns are the plan's figures (Al
  Hudaydah people match to the person; Hajjah phase 3 houses match exactly).
- Per warehouse, the route has moved on from the plans: several phase 2
  Hajjah warehouses were renumbered or re-split, two Amran warehouses swapped
  numbers, and 9 Taizz localities were excluded.

## Route vs DataRun assignments

- 13,858 localities match by code. 7 route codes are not in DataRun (10 rows,
  2,086 people; mostly marked deserted, merged or exclude). 2 DataRun
  localities carry the route's `PPC` code instead of its locality code.
- Planned day matches except for 9 localities, including the route's day "33".
- Team numbers differ: 601 of 604 DataRun teams correspond one-to-one to a
  route team under a different number; 3 differ in membership.
- A locality's level-4 parent in DataRun is its subdistrict (13,859 of 13,859),
  not its warehouse.
- 21 of the 107 route warehouses exist as DataRun org units under the same
  name (facility-type units with no localities under them); the rest were not
  found by name.
- No assignment carries plan quantities (`properties_map` empty); no
  supervisor teams, warehouse assignments or supervisor–team links exist for
  ITNS2026; no submissions yet.

## Household names in DataRun

- 162,610 `reference_entry` rows, created 2026-11-18 23:55:49–23:56:14 by
  `reference-import`, all on ITNS2026 localities (level 5), none with a first
  activity.
- Hajjah: 7,423 of 9,072 localities have names (131,838 entries). Amran: 1,864
  of 1,984 (30,772 entries). Al Hudaydah and Taizz: none as of this sync.
- Against route houses per locality: within 10% for 8,022 localities, fewer
  names for 1,126, more for 6; 133 localities have no route houses.
- 456 entries repeat a name already in the same locality (468 after evening
  out Arabic letter forms).
- Owner clarification: coupon numbers are serials, new each campaign, like
  bank cheques, and households are selected mainly by name. A coupon serial
  identifies a coupon within one campaign, not a household across campaigns;
  [itn001](itn001_orientation_checkpoint_2026-11-18.md)'s listing of `couponid` under household identity is superseded.

## Nets per household

In the 2026 target list, nets per household follow one net per two people,
rounded down, minimum one: 1 person → 1 net (100%), 2 → 1 (97%), 4 → 2
(99%), 5 → 2 (95%), 6 → 3 (99%), 7 → 3 (97%), 8 → 4 (98%). Households of
three mostly get 2 (78%; 22% get 1).

## Open questions after this comparison

Settled, including the owner's answers on 2026-11-19:

- ITNS2026 is the 2026 activity and holds all three phases.
- The 2026 names come from the household lists, imported on 2026-11-18 for
  Hajjah and Amran on the right locality units. Al Hudaydah and Taizz names
  are being cleaned and will be loaded and synced.
- Dates are not a blocker: they come from DataRun (`activity.start_date`) when
  the campaign starts. Analytics works in planned days until then.
- DataRun is the operational authority. Operations decide which route edition
  holds and update assignments or `assignment.properties_map` (including plan
  numbers) as needed; analytics follows DataRun.
- Supervisors and warehouses are modelled as in other activities: supervisor
  teams manage teams (`team_managed_teams`), are assigned the warehouse org
  unit and carry supervisor forms. They appear when configured; the Dec 2024
  phase 3 pattern is profiled in supply task 19.
- Team numbers: usually the route number is the last digits of `team.code`,
  sometimes district code + number. In 2026 neither holds: codes run 1–604,
  only 60 equal the route's latest team serial, and the differences come in
  blocks. A route number in `properties_map`, or the locality-based mapping
  (601 of 604 one-to-one), covers it.
- The structure of who follows what in the field (supervisor → teams →
  warehouse) is in the route; only the operation room's own split is
  campaign-specific.

Open:

1. Whether the observed nets-per-household rule is the 2026 rule.
2. Whether coupon serials are unique across the campaign or only within a
   team's booklet; this sets the scope of a reused-coupon check.
3. Carried from [itn001](itn001_orientation_checkpoint_2026-11-18.md): the intended team movement form (`Jzlm1xHlzO6` or
   `oHpNiSgUOT4`) and other forms; reuse of template `Tcf3Ks9ZRpB`; whether
   "children" means under-5; how strict name matching should be.
