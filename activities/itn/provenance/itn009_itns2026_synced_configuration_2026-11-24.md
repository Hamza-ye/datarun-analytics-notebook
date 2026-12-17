# ITNS2026 synced configuration (2026-11-24)

This checkpoint records the production configuration of ITNS2026 (`xuWrotiHywD`)
as synced to `datarun_meta` on `postgresql.lab`. It is roadmap item A1 for
configuration. Measured read-only by
[00_profile_itns2026_topology.sql](../scripts/00_profile_itns2026_topology.sql).
Each count reflects its table's last Airbyte sync, so a missing row is not proof
of absence.

## Activity and teams

- **Start date:** 2026-11-08 19:49, the activity's creation time, so day 1 is
  not set yet.
- **Teams:** 754 in all.
  - 604 are field teams.
  - 148 are supervisor teams, which between them manage all 604 field teams.
  - 2 are other teams.
  - No team–user links are visible.
- **Submissions:** none for the activity yet.
- **Edit permission:** no team holds `EDIT_SUBMISSIONS` on any form, so a later
  visit to a locality arrives as a new submission.

## Assignments

| Org-unit level | Forms | Assignments | Teams | Org units | With `properties_map` | Planned day |
| --- | --- | --- | --- | --- | --- | --- |
| 5 (localities) | `Tcf3Ks9ZRpB` | 13,862 | 604 | 13,861 | 13,860 | 1–6 |
| 4 (warehouses) | `oHpNiSgUOT4` | 604 | 604 | 107 | 0 | 1 |
| 4 (warehouses) | `A3Ao5Dsxyac`, `pBLU5LcKCVF` | 153 | 148 | 107 | 0 | 1 |

No assignment carries `allocated_resources`.

**Plan fields.** The locality assignments' `properties_map` holds `phase`,
`itns`, `population`, `latitude` and `longitude` on 13,860 assignments. It holds
no planned houses.

| Phase | Assignments | Localities | Teams | Planned nets | Planned people |
| --- | --- | --- | --- | --- | --- |
| 1 | 2,804 | 2,803 | 235 | 642,069 | 1,244,220 |
| 2 | 6,254 | 6,254 | 215 | 540,010 | 1,025,782 |
| 3 | 4,802 | 4,802 | 154 | 382,437 | 726,357 |
| No phase | 2 | 2 | 2 | — | — |

These totals sit close to the technical plans' totals in
[itn002](itn002_planning_documents_vs_datarun_2026-11-19.md):

| Phase | Planned nets: assignments / technical plans | Planned people: assignments / technical plans |
| --- | --- | --- |
| 1 | 642,069 / 645,300 | 1,244,220 / 1,250,510 |
| 2 | 540,010 / 539,950 | 1,025,782 / 1,025,911 |
| 3 | 382,437 / 382,650 | 726,357 / 727,078 |

## Forms

| Template | Name | Latest version | Assignment rows | Teams permitted |
| --- | --- | --- | --- | --- |
| `Tcf3Ks9ZRpB` | Nets distribution, households, field team (استمارة توزيع الناموسيات) | 32 | 13,862 | 604 |
| `oHpNiSgUOT4` | Warehouse receipt, team leader (ITNs WH Receipt - Team Leader) | 3 | 604 | 604 |
| `pBLU5LcKCVF` | Review and matching of issued quantities (مراجعة ومطابقة الكميات المصروفة من الناموسيات) | 2 | 153 | 150 |
| `A3Ao5Dsxyac` | Nets movement, warehouse supervisor (استمارة حركة الناموسيات-مشرف المخزن) | 3 | 153 | 2 |
| `Y1JQCmqCz33` | Daily stock balance, warehouse supervisor (الرصيد المخزني اليومي - مشرف المخزن) | 1 | 0 | 148 |
| `Tfc3K9sZRpB` | Technical follow-up of field teams' progress, team supervisor (المتابعة الفنية لانجاز الفرق الميدانية) | 2 | 0 | 148 |
| `RtnmK39VXTY` | Field supervision, team supervisor (استمارة الاشراف الميداني - مشرف الفرق) | 2 | 0 | 148 |
| `X1xjDJwNDx4` | Nets movement, warehouse supervisor (حركة الناموسيات-مشرف المخزن) | 1 | 0 | 148 |

`A3Ao5Dsxyac` is on the 148 supervisor teams' warehouse assignments, but only 2
teams hold permission to submit it.

**Fields** (canonical elements, which accumulate across versions):

- **Distribution form (`Tcf3Ks9ZRpB`).**
  - The visit is at the root: `status` (Progress), `workday`, `completionstatus`, `completionpercentage`, `notargetingreasons`, `otherreasonfornotargeting`, `rescheduledto`, `mergedwithothervillage`, `targetedbyotherteamnum`, `targetedbyotherteamname` and `settlement`.
  - The household is the `householdnames` repeat: `population`, `malepopulation`, `femalepopulation`, `childrenmalecount`, `childrenfemalecount`, `pregnantwomen`, `displacedresidentscount`, `itns`, `householdheadserialnumber` (card number) and `householdreference` (the list entry).
  - `householdname` and `inputmethod` remain from versions before 30.
- **Team warehouse receipt (`oHpNiSgUOT4`).** It holds `workday` and a `transactions` repeat of `barcode`, `transactiontype` and `uom`. Nets received depend on those option values.
- **Nets movement (`A3Ao5Dsxyac`).** Version 3, in use since 2026-11-20, is a ledger from the warehouse's side.
  - It holds `workday` and a `dtsitnsledger` repeat: `transaction` (opening count, IN, OUT, closing count), `from_to` (team or other side), `team`, `othersideinfo` and `itns_wh_quantity`, in single nets.
  - `transactiondate`, `itns` and the receive/return codes belong to versions 1–2.
- **Quantity matching (`pBLU5LcKCVF`).** It holds `workday` and a `dataReview` repeat per team: issued, distributed, remaining by records and remaining actual, differences, and two compliance items.
- **Technical follow-up (`Tfc3K9sZRpB`).** The supervisor's view of each locality: status, completion, households, people, nets, workdays, arrival and approval.
- **Field supervision (`RtnmK39VXTY`).** A spot check of three houses, with compliance items.
- **No canonical fields synced:** `Y1JQCmqCz33` and `X1xjDJwNDx4` have none in `datarun_meta`. Their version 1, from 2025, defines older team-side fields.
  - The daily-balance form `Y1JQCmqCz33` has opening, received, delivered, returned and closing quantities.
  - The movement form `X1xjDJwNDx4` has a transaction date and receive/return quantities.

`canonical_element` keeps the fields of every version, so the version in use (`data_template_version.fields`) is the field authority.

## Household names

| Governorate | Localities | With names | Entries |
| --- | --- | --- | --- |
| Hajjah | 9,072 | 8,799 | 157,656 |
| Amran | 1,984 | 1,864 | 30,772 |
| Al Hudaydah | 1,860 | 1,759 | 107,590 |
| Taizz | 945 | 930 | 28,306 |

## Changes since [itn002](itn002_planning_documents_vs_datarun_2026-11-19.md) (2026-11-19)

- **Plan quantities.** Phase, nets and people are now in `properties_map` on
  the locality assignments; on 2026-11-19 there were none.
- **Supervisors and warehouses.** Supervisor teams and their links to field
  teams now exist, as do warehouse assignments on 107 units.
- **Forms.** The stock and supervision forms are now configured, and the
  distribution form is at version 32.
- **Household names.**
  - Al Hudaydah and Taizz now have names.
  - Hajjah grew from 131,838 to 157,656 entries, and from 7,423 to 8,799
    localities.
- **Assignments.** There are 13,862 locality assignments on 13,861 localities;
  on 2026-11-19 there were 13,861 on 13,860.
- **Unchanged:** no start date, no visible team–user links, and no
  submissions.
