# Initial info

DB_NAME=datarun_meta
LINUX_AGENT_USER=dbverify
PG_ROLE=dbverify
dbverify schemas read access: analytics, public, gis, pivot, dims, external # those are all schemas names.
dbverify schemas write access: agent_work

db on vm: postgresql.lab, ip: 192.168.1.210
ssh: ssh <nmcp@postgresql.lab>.

tables we will work with:
dims.dim_calendar
dims.dim_chv_list
dims.dim_health_facilities
dims.district_codes_mapping
dims.hfs_catchments
dims.m_villages_locations

--

"external".m_data_classes
"external".malaria_data_post_2023
"external".malaria_data_pre_2023

---

pivot.fact_chv_monthly_data_tfc
pivot.fact_iccm_awarness_sessions
pivot.fact_iccm_cases_register
pivot.fact_iccm_stock_consumption
pivot.fact_iccm_supervision_502
pivot.fact_iccm_supporting_supervision_501
---

public.activity
public."assignment"
public.data_template
public.org_unit
public.team
public.team_managed_teams
public.team_user

---

iccm.chv_malaria_data
iccm.dim_chv_list

## Quick context for CHV/system tables (deferred for later work)

Scope (for quick context; not part of current malaria catchment analytics work):

- `pivot.fact_chv_monthly_data_tfc`
- `pivot.fact_iccm_awarness_sessions`
- `pivot.fact_iccm_cases_register`
- `pivot.fact_iccm_stock_consumption`
- `pivot.fact_iccm_supervision_502`
- `pivot.fact_iccm_supporting_supervision_501`
- `public.activity`
- `public.assignment`
- `public.data_template`
- `public.org_unit`
- `public.team`
- `public.team_managed_teams`
- `public.team_user`
- `iccm.chv_malaria_data`
- `iccm.dim_chv_list`

Observed shape snapshot (quick):

- `pivot.fact_*` tables are event/fact-like (no heavy PK/FK enforcement visible), each containing:
  - `event_id`, `submission_uid`-style identifiers,
  - `activity_uid`, `template_uid`, `activity_name`,
  - `assigned_team_uid`, `assigned_team_code`,
  - `assigned_org_unit_uid`, `assigned_org_unit_code`, and `assigned_assignment_uid`,
  - standard Airbyte metadata columns.
- `public.activity` is a very small shared reference set (59 rows estimated).
- `public.assignment` is a large bridge (209,031 rows) and likely links team + org_unit + activity.
- `public.org_unit` is large (`~117,374` rows), `public.team` is medium (`~6,615`), `public.data_template` is small (`~49` rows).
- `iccm.chv_malaria_data` is large (`~105,056` rows), likely CHV historical grain by `chv_code + year + month`.
- `iccm.dim_chv_list` is the CHV dimension; `chv_code` is intended as the main key.

Key join clues to avoid re-discovery in next sessions:

- `pivot.fact_*` -> `public.activity` via `activity_uid` (and/or template workflow equivalents).
- `pivot.fact_*` -> `public.data_template` via `template_uid`.
- `pivot.fact_*` -> `public.team` via `assigned_team_uid`.
- `pivot.fact_*` -> `public.assignment` via `assigned_assignment_uid`.
- `public.assignment` -> `public.team` via `team_id`, -> `public.org_unit` via `org_unit_id`, -> `public.activity` via `activity_id`.
- `team`/`org_unit` are mostly `uid`/`code` plus numeric `id`; future joins must be explicit on chosen key.

Caveats:

- Most tables in this CHV/public set show limited enforced FK metadata, so relationship integrity needs to be validated by matching stats (coverage ratios/duplicates) before modeling.
- There is naming collision risk in prior scans around `public.chv_malaria_data` references; verify target table object before building future CHV joins.

---
