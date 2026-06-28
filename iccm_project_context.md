# ICCM Project Context: `H3aZm36ZGMF`

Date: 2026-06-25

Status note, 2026-06-29: this file is historical bootstrap context. The active
ICCM/CHV working context is now under
[scripts/iccm](/home/hamza/datarun_analytics/scripts/iccm/README.md). Use
[CHV_CONTEXT.md](/home/hamza/datarun_analytics/scripts/iccm/CHV_CONTEXT.md) for
the current modeling stance: CHV-submitted awareness, case register, and stock
consumption work are the canonical source lane; supervision and district/monthly
reports are supporting lanes.

Goal: establish the pivot model lineage for CHV/ICCM work starting from project
`مدخلات متطوعات صحة المجتمع` (`H3aZm36ZGMF`) and document the reliable
relationships before modeling.

## 1) Scope and trust level

- Airbyte synced source has rich metadata columns, but in this DB snapshot
  enforced constraints are largely absent in `public`:
  - No enforced FK metadata found for:
    `project`, `activity`, `assignment`, `org_unit`, `data_template`, `team`,
    `team_user`, `app_user`.
  - Only a unique index detected in this pass: `chv_malaria_data` unique
    on `(chv_code, year, month)`.
- `public` therefore needs relational integrity checks (coverage, uniqueness,
  orphans) before being used as hard FKs in models.

## 2) Anchor: project + activities

- Project:
  - `public.project.uid = H3aZm36ZGMF`
  - `public.project.id = 01JYF3WWHDJTBZSN9X0M4T37ZN`
- Project relation observed in SQL:
  - `public.activity.project_id = public.project.id` (use this, not `project_uid`).
- Activities in this project:
  - `oBne891mA9n` — `مدخلات النشاط الروتيني لمتطوعات صحة المجتمع`
  - `ukOZze4TzAU` — `تقارير المتطوعات`
  - `RXcOzWO4HhD` — `iccm_supervision_nov_2025`
  - `XOfojOXGhhn` — `التقارير الشهرية للمتطوعات (مشرفي المتطوعات)`

## 3) `public` traversal pattern (logical, not enforced)

Observed logical joins:

1. `project.id` -> `activity.project_id`
2. `activity.id` -> `team.activity_id`
3. `activity.id` -> `assignment.activity_id`
4. `assignment.team_id` -> `team.id`
5. `assignment.org_unit_id` -> `org_unit.id`
6. `team.id` + `team_user.team_id` -> `team_user` bridge
7. `team_user.user_id` -> `app_user.id`

## 4) ICCM pivot surface chart

Split this first:

1) Operational CHV reporting (for case/monthly continuity):

- `pivot.fact_iccm_cases_register`
- `pivot.fact_iccm_stock_consumption`
- `pivot.fact_chv_monthly_data_tfc`
- `pivot.fact_iccm_awarness_sessions` (awareness metadata, separate from core continuity unless requested)

2) Supervision reporting (separate lane; not merged into case/monthly trend by default):

- `pivot.fact_iccm_supervision_502`
- `pivot.fact_iccm_supporting_supervision_501`

Common keys to inspect in all lanes:

- `activity_uid`
- `template_uid`
- `assigned_team_uid`
- `assigned_team_code`
- `assigned_org_unit_uid`
- `assigned_org_unit_code`
- `assigned_org_unit_district`
- `assigned_assignment_uid`
- `submission_uid`

Ordered traversal (for agents):

1) `project.uid = H3aZm36ZGMF`
2) `activity.project_id = project.id`
3) `activity.template_uid -> data_template.uid`
4) `team.activity_id = activity.id`
5) `assignment.activity_id = activity.id`
6) `team` and `org_unit` role split: worker lane uses `assignment.team_id` to identify `team.code`; supervision lane uses `assignment.org_unit_id` to identify `org_unit.code`.
7) optional name enrichment through `team -> team_user -> app_user` for display fields.
8) append only to operational surface: `fact_iccm_cases_register`, `fact_iccm_stock_consumption`, `fact_chv_monthly_data_tfc`.

Why this split:

- supervision rows are a different workflow and should not be part of the core case/monthly continuity surface.
- CHV codes are usually `9<chv_code>` in both team/org_unit codes, so strip leading `9` once for historical joins.

## 5) Project linkage to pivot facts (query-verified)

Coverage of pivot rows by project activity uids:

- `fact_iccm_awarness_sessions`: 1,207 / 1,207 (100.00%)
- `fact_iccm_cases_register`: 4,041 / 4,042 (99.98%)
- `fact_iccm_stock_consumption`: 1,406 / 1,406 (100.00%)
- `fact_iccm_supervision_502`: 6,729 / 6,729 (100.00%)
- `fact_iccm_supporting_supervision_501`: 811 / 811 (100.00%)
- `fact_chv_monthly_data_tfc`: 1,209 / 1,211 (99.83%)

Top project `activity_uid` rows by usage:

- `RXcOzWO4HhD` (iccm_supervision_nov_2025): 7,540
- `ukOZze4TzAU` (تقارير المتطوعات): 6,654
- `XOfojOXGhhn` (تقارير شهرية المشرفات): 1,209

`activity_uid` values not in this project:
- No unmatched activity_uids were returned in sampled audit for pivot tables.

## 6) Template usage on ICCM project rows

Resolved via `public.data_template.uid`:

- `RQlMiMcukid` → `جلسات التثقيف المجتمعي` — 1,207
- `KcsA3KETRbY` → `Malaria Case Registration and Management (تسجيل وتدبير حالة ملاريا)` — 4,041
- `zglED4TsbTh` → `تسجيل بيانات استخدام أدوية وشرائط الفحص` — 1,406
- `mpmjpJcMuas` → `iccm_supervision_502` — 6,729
- `LaGeMmmCEtH` → `iccm_chv_supporting_supervision_501` — 811
- `uTociSCWOiK` → `chv_monthly_data_tfc` — 1,209

Operational merge lane templates:

- `KcsA3KETRbY`, `zglED4TsbTh`, `uTociSCWOiK`

## 7) Recommended model contract (start point)

Define one canonical join direction for CHV/ICCM surface queries:

1. Start with project -> activities by `activity.project_id = project.id`.
2. Resolve actor/team/area context from activity via `team.activity_id`, `assignment.activity_id`, and `assignment.org_unit_id` while keeping role semantics explicit.
3. Use worker lane when `assignment.team_id` points to the reporting CHV team; use supervision lane when `assignment.org_unit_id` points to the CHV under supervision; practical join rule: worker assignments describe work-team and village, supervision assignments describe supervised CHV context.
4. Resolve submitter side from pivot:
   - `pivot.activity_uid = activity.uid` (primary)
   - `pivot.template_uid = data_template.uid`
   - `pivot.assigned_team_uid = team.uid`
   - `pivot.assigned_assignment_uid = assignment.uid`
    - `pivot.assigned_org_unit_uid = org_unit.uid` where available
5. Resolve CHV code from codes, lane-specific:
   - operational lane: `pivot.assigned_team_code`, fallback `pivot.assigned_org_unit_code`
   - supervision lane: `pivot.assigned_org_unit_code` is the expected CHV anchor
   - normalize by trimming and removing one leading `9` when present (`9<actual_chv_code>`) before matching to historical `chv_code`
   - keep unmatched code values as non-blocking exceptions for audit.
6. Add a run-time quality layer:
   - small unresolved surface table for:
     - `assigned_team_code`/`assigned_org_unit_code` null or non-numeric
     - code that can’t be normalized
     - unmatched normalized codes against chosen CHV master.

## 8) Next SQL to run next session

1. Validate key coverage with strict filters:
    - `public.team.id` / `team.uid` uniqueness in project scope
    - `public.assignment.uid` / `team_id` / `org_unit_id` null/missing rates
   - `pivot.assigned_*_uid` match rates against public.
2. Build the first reusable docs-first model for:
   - `fact_iccm_*` normalized fact surface
   - optional `iccm_chv_malaria_data` daily/monthly migration notes.

## 9) Merge contract with 2018-2025 CHV monthly data (`iccm.chv_malaria_data`)

This is the critical bridge to carry forward CHV history.

Observed baseline:

- `iccm.chv_malaria_data`:
  - grain: one row per `chv_code`,`year`,`month` (monthly).
  - temporal range: `2018` through `2025`
    (`2018-05-01` to `2025-10-01`).
  - rows: `105,056`
  - distinct CHVs: `2,450`
  - source-specific CHV name fields are present (`chv_full_name`, `chv_no`) and mostly filled.
- `iccm.dim_chv_list` is not a full history list:
  - only `200` rows, `196` named rows.
  - overlap test (`chv_code` match) to legacy table is low:
    - `7,182` matched rows out of `105,056` (`6.84%`).
  - so `dim_chv_list` should not be treated as the sole CHV anchor for 2018-2025.
- Project-linked pivot tables are post-`2025` daily/submission surfaces:
  - `fact_chv_monthly_data_tfc`: `2026` only (`2026-02-21` to `2026-06-20`)
  - `fact_iccm_cases_register`: late `2025` + `2026` (`2025-09-28` to `2026-06-21`)
  - `fact_iccm_stock_consumption`: late `2025` + `2026` (`2025-11-28` to `2026-03-30`)
  - `fact_iccm_awarness_sessions`: late `2025` + `2026`
  - `fact_iccm_supporting_supervision_501`: late `2025`
  - `fact_iccm_supervision_502`: `2025` only.
- Coverage by project activity remains very high after linking with
  `public.activity.uid`.

Recommended merged model (no assumptions, explicit source tags):

- Base CTE 1 (legacy):
  - `SELECT chv_code, year, month, (make_date(year,month,1) as event_month), ... , 'chv_malaria_data'::text AS source_system` from `iccm.chv_malaria_data`.
  - attach CHV label fields directly from this table.
- Base CTE 2 (pivot operational lane):
  - map each ICCM fact row to `event_month` (or `event_date`) from `start_time`.
  - `source_system='pivot_iccm'`.
  - derive `chv_code` from normalized (operational lane):
    1) `assigned_team_code`
    2) `assigned_org_unit_code` (fallback)
    3) optional fallback to matching on other denorm columns if needed.
- Add a small normalized alias in the merged grain:
  - `chv_code_norm` (trimmed + optional leading `9` stripped),
  - `chv_code_norm_confidence` (`TEAM_CODE`, `ORG_UNIT_CODE`, `UNRESOLVED`).
- Merge:
  - `UNION ALL` legacy + pivot with a common grain.
  - canonical output should include:
    - `source_system`
    - `event_month` (or `event_date`)
    - `activity_uid`
    - `template_uid`
    - `assigned_team_uid`
    - `assigned_org_unit_uid`
    - `chv_code_norm`
    - `source_row_id`
    - all harmonized metric columns.
- CHV master for historical reporting:
  - use legacy identity in `iccm.chv_malaria_data` as the primary reporting grain source for 2018-2025.
  - enrich with `iccm.dim_chv_list` where it matches, and keep an `unmatched_legacy_chv` bucket for audit.
- Data continuity:
  - where monthly/pivot periods overlap (if any), keep both sources but expose `source_priority` so analytical queries choose precedence explicitly.
  - if a single reporting grain is required, dedupe by `(source_priority, chv_code_norm, event_month, activity_uid, template_uid, assigned_org_unit_uid)`.

If you want, next step is to create the actual SQL model file now (staged as a
reusable CTE + QA query set) and then connect it to a single merge artifact.

Implementation prepared:

- [scripts/bootstrap/build_iccm_chv_monthly_surface.sql](/home/hamza/datarun_analytics/scripts/bootstrap/build_iccm_chv_monthly_surface.sql)
  - builds `analytics.mv_iccm_chv_name_by_team_code`
  - builds `analytics.mv_iccm_chv_monthly_surface`
  - normalizes CHV code from `assigned_team_code` then `assigned_org_unit_code`
  - strips leading `9` where present and tags source with `chv_code_source`
  - resolves CHV names through `team -> team_user -> app_user` when the resolution source is team-based
