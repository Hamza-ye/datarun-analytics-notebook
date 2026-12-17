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
junction_relations.junction_team_user

---

iccm.chv_malaria_data
iccm.dim_chv_list

## Ordered surface chart for CHV work (use this first)

1. project anchor: pick `public.project.uid = H3aZm36ZGMF` (`مدخلات متطوعات صحة المجتمع`), then collect activities with `activity.project_id = project.id`.
2. activity/template coupling: link `public.activity` to `public.data_template` by `activity.template_uid = data_template.uid`, and split lane logic by template family.
3. operational lane templates are `uTociSCWOiK` (`chv_monthly_data_tfc`), `KcsA3KETRbY` (`Malaria Case Registration and Management`), and `zglED4TsbTh` (`تسجيل بيانات استخدام أدوية وشرائط الفحص`); supervision lane templates are `LaGeMmmCEtH` (`iccm_chv_supporting_supervision_501`) and `mpmjpJcMuas` (`iccm_supervision_502`).
4. actor/assignment lane split: use `public.team`, `public.assignment`, `public.org_unit`; worker rows carry CHV in `team.code`, supervision rows carry CHV in `org_unit.code`; CHV-like codes are often `9<chv_code>`.
5. fact table routing: operational continuity tables are `pivot.fact_chv_monthly_data_tfc`, `pivot.fact_iccm_cases_register`, `pivot.fact_iccm_stock_consumption`; supervision tables are `pivot.fact_iccm_supervision_502`, `pivot.fact_iccm_supporting_supervision_501` and must stay separate from trend merge.
6. historical merge seam: combine `iccm.chv_malaria_data` (`2018-2025` monthly) with operational pivot rows at a common `(chv_code_norm, event period, activity, template, assignment/org)` grain and keep `source_system`, `source_priority`, and unresolved-code QA.
7. user mapping for reporting names: use `team -> team_user -> app_user` when the actor is team-based; keep `iccm.dim_chv_list` as optional enrichment only.

## Quick context for CHV/system tables (deferred details kept)

Scope (for quick context; not part of current malaria catchment analytics work):

  - `pivot.fact_chv_monthly_data_tfc` (operational continuity surface)
  - `pivot.fact_iccm_awarness_sessions` (awareness/engagement activity, not in case/stock trend merge)
  - `pivot.fact_iccm_cases_register` (operational continuity surface)
  - `pivot.fact_iccm_stock_consumption` (operational continuity surface)
  - `pivot.fact_iccm_supervision_502` (supervision surface)
  - `pivot.fact_iccm_supporting_supervision_501` (supervision surface)
- `public.activity`
- `public.assignment`
- `public.data_template`
- `public.org_unit`
- `public.team`
- `public.team_managed_teams`
- `junction_relations.junction_team_user`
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
  - `iccm.dim_chv_list` is a legacy CHV directory; it is not a complete operational CHV list in the ICCM work context.

Key join clues to avoid re-discovery in next sessions:

- `pivot.fact_*` -> `public.activity` via `activity_uid` (and/or template workflow equivalents).
- `pivot.fact_*` -> `public.data_template` via `template_uid`.
- `pivot.fact_*` -> `public.team` via `assigned_team_uid`.
- `pivot.fact_*` -> `public.assignment` via `assigned_assignment_uid`.
- `public.assignment` -> `public.team` via `team_id`, -> `public.org_unit` via `org_unit_id`, -> `public.activity` via `activity_id`.
- `team`/`org_unit` are mostly `uid`/`code` plus numeric `id`; future joins must be explicit on chosen key.
- CHV identity in ICCM operational lane should be resolved from `team.code` (and occasionally `assigned_org_unit_code` fallback), usually numeric and often prefixed with `9` (e.g. `9<chv_code>`), not from a hard FK to a dedicated CHV table in this model.
- Supervision tables are modeled separately and should not be merged into the operational monthly/case trend output unless explicitly requested.

Caveats:

- Most tables in this CHV/public set show limited enforced FK metadata, so relationship integrity needs to be validated by matching stats (coverage ratios/duplicates) before modeling.
- There is naming collision risk in prior scans around `public.chv_malaria_data` references; verify target table object before building future CHV joins.

- Script scaffold for this CHV model:
  - [`provenance/build_iccm_chv_monthly_surface.sql`](../build_iccm_chv_monthly_surface.sql)

---
