# Task 3 Regular Assignment Roster

Date: 2026-06-29

Created object:

- `supply_work.supply_regular_assignment_roster`

Scripts:

- [05_build_supply_regular_assignment_roster.sql](/home/hamza/datarun_analytics/scripts/supply/05_build_supply_regular_assignment_roster.sql)
- [06_check_supply_regular_assignment_roster.sql](/home/hamza/datarun_analytics/scripts/supply/06_check_supply_regular_assignment_roster.sql)

## Result

The roster is built at one row per regular-lane assignment.

| activity | rows | active assignments | deleted assignments | teams | stock org units | districts | governorates |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `hf_msr` | 1,515 | 1,512 | 3 | 1,505 | 1,513 | 139 | 11 |
| `malariaunits_hfs` | 2,476 | 2,476 | 0 | 22 | 1,105 | 66 | 8 |

## Checks

| check | issue count |
| --- | ---: |
| duplicate assignment scope key | 0 |
| duplicate activity + assignment UID | 0 |
| rows missing actor team | 0 |
| rows missing stock org unit | 0 |
| rows missing district | 0 |
| rows missing governorate | 0 |
| rows missing stock org-unit level | 29 |

The 29 rows with null stock org-unit level still resolve district and
governorate through parent traversal.

## Use

Use this table as the regular-lane assignment/org-unit context for:

- regular HF receipt.
- regular HF stocktake.
- district/governorate rollups from the assigned stock org unit.

Do not use it to model campaign temporary stores, old forms, invoice forms, or
manual `team.properties` / `assignment.properties` paths.
