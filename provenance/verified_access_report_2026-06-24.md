# Verified DB Access Report (2026-06-24)

Executed from this runner through:
`ssh -o StrictHostKeyChecking=no nmcp@192.168.1.210`

Command style used:
`sudo -u postgres psql -d datarun_meta ...`

## Session / Role checks

- Database: `datarun_meta`
- Superuser check session: `postgres`
- `dbverify` role exists and is non-superuser (`rolsuper=false`).
- Table-level privilege checks performed for all listed tables.

## Schema privileges (USAGE, CREATE) for `dbverify`

- `agent_work`: `true, true`
- `analytics`: `true, false`
- `dims`: `true, false`
- `external`: `true, false`
- `gis`: `true, false`
- `iccm`: `false, false`
- `pivot`: `true, false`
- `public`: `true, true`

## Listed tables verification (exists / select / insert / approx rows)

`dims`
- `dim_calendar` (yes/true/false, 14975)
- `dim_chv_list` (yes/true/false, 200)
- `dim_health_facilities` (yes/true/false, 6809)
- `district_codes_mapping` (yes/true/false, 333)
- `hfs_catchments` (yes/true/false, 120982)
- `m_villages_locations` (yes/true/false, 107991)

`external`
- `m_data_classes` (yes/true/false, 9)
- `malaria_data_post_2023` (yes/true/false, 192207)
- `malaria_data_pre_2023` (yes/true/false, 760000)

`pivot`
- `fact_chv_monthly_data_tfc` (yes/true/false, 1154)
- `fact_iccm_awarness_sessions` (yes/true/false, 584)
- `fact_iccm_cases_register` (yes/true/false, 3110)
- `fact_iccm_stock_consumption` (yes/true/false, 1271)
- `fact_iccm_supervision_502` (yes/true/false, 6729)
- `fact_iccm_supporting_supervision_501` (yes/true/false, 811)

`public`
- `activity` (yes/true/false, 59)
- `assignment` (yes/true/false, 209031)
- `data_template` (yes/true/false, 49)
- `org_unit` (yes/true/false, 117374)
- `team` (yes/true/false, 6615)
- `team_managed_teams` (yes/true/false, 1807)
- `team_user` (yes/true/false, 6709)

`iccm`
- `chv_malaria_data` (yes/false/false, 105056)
- `dim_chv_list` (yes/false/false, 200)

## FK edges found

- No FK constraints were confirmed among the tables listed in [`provenance/repository-bootstrap/initial-info.md`](repository-bootstrap/initial-info.md) during this run.

## Note

- This run used superuser access for metadata discovery due `dbverify` TCP auth prompting for password in this environment.
- This report is scoped to tables in [`provenance/repository-bootstrap/initial-info.md`](repository-bootstrap/initial-info.md); other schema objects are intentionally excluded from docs output.
