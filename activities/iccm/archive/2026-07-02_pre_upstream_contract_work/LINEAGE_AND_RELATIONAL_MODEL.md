# ICCM / CHV Lineage And Relational Model

Date: 2026-07-01
Status: current manual for active `iccm_work` surfaces

## 1. Purpose

This document explains how the current ICCM/CHV analytics tables are built,
where their data comes from upstream of `iccm_work`, how the final tables relate
to each other, and how each output column should be understood.

The active dashboard contract is the Wave 6 contract from
[dashboard_work_sequence_2026-06-29.md](./provenance/dashboard_work_sequence_2026-06-29.md)
and [SURFACE_GUIDE.md](./SURFACE_GUIDE.md):

- `chv_submitted_work_fact` is the atomic CHV-submitted source.
- `chv_service_volume_month_fact` is the monthly case/awareness service source.
- `chv_stock_pressure_month_fact` is the monthly stock-pressure source.
- `chv_reporting_readiness_month_fact` is the one-row-per-active-CHV/month
  denominator, current-user-linkage, direct-submission, and TFC-support
  evidence surface.
- `chv_assignment_roster` is the current CHV assignment/catchment context.
- `chv_admin_context` is the one-row-per-active-CHV administration context for
  inferred administering HF and TFC/coordinator filtering.
- `chv_supervision_visit_fact`, `chv_monthly_tfc_support_fact`, and
  `chv_hf_catchment_support_slice` are support surfaces.

Historical surfaces such as `chv_completeness_fact` and `chv_period_fact` are
not part of the current active dashboard model. Their historical notes remain in
older strategy files, but active dashboard work should not start from them.

## 2. Active Final Tables

| final table | build SQL | grain | primary use |
| --- | --- | --- | --- |
| `iccm_work.chv_assignment_roster` | [03_build_chv_assignment_roster.sql](./03_build_chv_assignment_roster.sql) | one current CHV team assignment scope, plus explicit team-without-assignment rows | roster, catchment, hierarchy, current CHV context |
| `iccm_work.chv_admin_context` | [22_build_chv_admin_context.sql](./22_build_chv_admin_context.sql) | one active current CHV team | one-row-per-CHV inferred admin HF and TFC/coordinator context |
| `iccm_work.chv_submitted_work_fact` | [05_build_chv_submitted_work_fact.sql](./05_build_chv_submitted_work_fact.sql) | one `public.events` event row from CHV-submitted awareness, case, or stock work | atomic source, source drilldown, reconciliation |
| `iccm_work.chv_service_volume_month_fact` | [20_build_chv_service_volume_month_fact.sql](./20_build_chv_service_volume_month_fact.sql) | one CHV team + assignment + catchment + month with observed case or awareness activity | service delivery trends and executive service metrics |
| `iccm_work.chv_stock_pressure_month_fact` | [18_build_chv_stock_pressure_month_fact.sql](./18_build_chv_stock_pressure_month_fact.sql) | one CHV team + assignment + catchment + month with observed case or stock activity | stock pressure, latest known stock position, stock-versus-case risk |
| `iccm_work.chv_reporting_readiness_month_fact` | [24_build_chv_reporting_readiness_month_fact.sql](./24_build_chv_reporting_readiness_month_fact.sql) | one active current CHV team + month | reporting denominator, current user linkage, direct submission, no-reporting-evidence CHVs, and TFC support evidence |
| `iccm_work.chv_supervision_visit_fact` | [11_build_chv_supervision_visit_fact.sql](./11_build_chv_supervision_visit_fact.sql) | one supervision source table + submission + target CHV org unit | supervision/support lane |
| `iccm_work.chv_monthly_tfc_support_fact` | [13_build_chv_monthly_tfc_support_fact.sql](./13_build_chv_monthly_tfc_support_fact.sql) | one monthly TFC support submission + target CHV org unit | district/coordinator support and reconciliation lane |
| `iccm_work.chv_hf_catchment_support_slice` | [16_build_chv_hf_catchment_support_slice.sql](./16_build_chv_hf_catchment_support_slice.sql) | one CHV roster assignment/catchment + resolved HF facility, or unmatched catchment row | HF-facing support grouping after metrics are aggregated |

## 3. Upstream Source Systems

These are the upstream sources outside `iccm_work`.

| source | role in lineage | used by |
| --- | --- | --- |
| `public.activity` | activity/workflow identity and activity scoping | roster, submitted work through events/submissions |
| `public.team` | CHV team identity; team code is the current CHV code for CHV-submitted work | roster, submitted work fallback labels |
| `junction_relations.junction_team_user` | team-user assignment rows | roster user rollups, CHV/TFC display-name rollups |
| `public.app_user` | user labels, login, mobile, activation, first-name display text | roster user rollups, CHV/TFC display-name rollups |
| `public.assignment` | team-to-org-unit assignment | roster |
| `public.org_unit` | catchment, district, governorate hierarchy | roster, submitted work fallback labels |
| `public.events` | authoritative event grain for current CHV-submitted work | submitted work |
| `public.data_submission` | submission header and `form_data` JSON payload | submitted work |
| `public.data_template` | template code/name for event templates | submitted work |
| `dims.dim_calendar` | Gregorian and ISO calendar fields | submitted work, monthly facts, support facts |
| `pivot.fact_iccm_supervision_502` | supervision source rows | supervision visit support fact |
| `pivot.fact_iccm_supporting_supervision_501` | supporting supervision source rows | supervision visit support fact |
| `pivot.fact_chv_monthly_data_tfc` | monthly TFC support source rows | TFC support fact |
| `surveillance_audit.hf_catchment_bridge` | PPC/catchment to resolved HF bridge | HF catchment support slice |

The `pivot.fact_iccm_awarness_sessions`, `pivot.fact_iccm_cases_register`, and
`pivot.fact_iccm_stock_consumption` tables appear as `pivot_reference_table` in
`chv_submitted_work_fact`, but the active submitted-work build uses
`public.events` plus `public.data_submission.form_data` as the source of truth.

## 4. Quick Lineage Picture

```mermaid
flowchart TB
  subgraph Public["public / dims sources"]
    ACT[public.activity]
    TEAM[public.team]
    TU[junction_relations.junction_team_user]
    USER[public.app_user]
    ASG[public.assignment]
    OU[public.org_unit]
    EV[public.events]
    DS[public.data_submission]
    DT[public.data_template]
    CAL[dims.dim_calendar]
  end

  subgraph Pivot["pivot support sources"]
    SUP502[pivot.fact_iccm_supervision_502]
    SUP501[pivot.fact_iccm_supporting_supervision_501]
    TFC[pivot.fact_chv_monthly_data_tfc]
  end

  subgraph Surveillance["surveillance support source"]
    HFBR[surveillance_audit.hf_catchment_bridge]
  end

  subgraph Work["iccm_work final surfaces"]
    ROSTER[chv_assignment_roster]
    ADMIN[chv_admin_context]
    SUB[chv_submitted_work_fact]
    SERVICE[chv_service_volume_month_fact]
    STOCK[chv_stock_pressure_month_fact]
    READY[chv_reporting_readiness_month_fact]
    SUP[chv_supervision_visit_fact]
    TFCF[chv_monthly_tfc_support_fact]
    HFS[chv_hf_catchment_support_slice]
  end

  ACT --> ROSTER
  TEAM --> ROSTER
  TU --> ROSTER
  USER --> ROSTER
  ASG --> ROSTER
  OU --> ROSTER
  ACT --> ADMIN
  TEAM --> ADMIN
  TU --> ADMIN
  USER --> ADMIN
  ASG --> ADMIN
  OU --> ADMIN

  EV --> SUB
  DS --> SUB
  DT --> SUB
  TEAM --> SUB
  OU --> SUB
  CAL --> SUB
  ROSTER --> SUB
  ROSTER --> ADMIN

  SUB --> SERVICE
  CAL --> SERVICE

  SUB --> STOCK
  CAL --> STOCK

  ADMIN --> READY
  ROSTER --> READY
  SUB --> READY
  TFCF --> READY
  CAL --> READY

  SUP502 --> SUP
  SUP501 --> SUP
  ROSTER --> SUP
  CAL --> SUP

  TFC --> TFCF
  ROSTER --> TFCF
  CAL --> TFCF

  ROSTER --> HFS
  HFBR --> HFS
  HFS --> ADMIN
```

## 5. Table-Level Lineage And Cardinality

### 5.1 `chv_assignment_roster`

| item | detail |
| --- | --- |
| grain | one CHV assignment row, plus one synthetic `team_without_assignment` row for configured CHV teams with no assignment |
| upstream outside `iccm_work` | `public.activity`, `public.team`, `public.assignment`, `public.org_unit`, `junction_relations.junction_team_user`, `public.app_user` |
| source filter | `public.activity.uid = 'ukOZze4TzAU'` |
| key | `assignment_scope_key` |
| source cardinality | one CHV activity -> many teams; one team -> zero/many assignments; one assignment -> one catchment org unit; one catchment -> parent district/governorate through `public.org_unit`; one team -> zero/many users |
| output cardinality | one output row per assignment; one synthetic row per team with no assignment |
| relationship assumption | a CHV team can validly have many active assignment/catchment rows; this is the intended way to preserve many catchments per CHV |
| documented current scale | 2,048 configured CHV teams; 2,666 active assignment links; 2,019 active CHV teams; 622 active CHV teams with more than one active catchment; 29 configured teams without active assignment from the 2026-06-30 validation |

### 5.2 `chv_submitted_work_fact`

| item | detail |
| --- | --- |
| grain | one event row from `public.events`; stock repeat rows are preserved as commodity movement rows |
| upstream outside `iccm_work` | `public.events`, `public.data_submission`, `public.data_template`, `public.team`, `public.org_unit`, `dims.dim_calendar` |
| `iccm_work` dependency | left joins `chv_assignment_roster` by `assignment_uid` |
| source filter | `activity_uid = 'ukOZze4TzAU'`; template in awareness `RQlMiMcukid`, case register `KcsA3KETRbY`, stock consumption `zglED4TsbTh`; deleted events/submissions excluded |
| key | `event_id`; also unique `source_row_id = 'public.events:' || event_id` |
| source cardinality | one data submission -> one/many events; one event -> one output row; stock submission `form_data.movements[]` is joined back to repeat events by movement `_id = event_id` |
| roster cardinality | many submitted events can map to one roster assignment through `assigned_assignment_uid = assignment_uid` |
| documented current scale | 7,388 rows, 237 CHV teams, date range 2025-02-09 to 2026-06-29 from the 2026-06-30 rebuild |

### 5.3 `chv_service_volume_month_fact`

| item | detail |
| --- | --- |
| grain | one CHV team + assignment + catchment + Gregorian month with observed case or awareness activity |
| upstream outside `iccm_work` | indirectly `public.events`, `public.data_submission`, `public.data_template`, `public.team`, `public.org_unit`; directly `dims.dim_calendar` |
| `iccm_work` dependency | aggregates `chv_submitted_work_fact` where `work_type in ('case_register', 'awareness')` |
| key | `service_volume_month_fact_key`; unique grain is `period_start_date`, `chv_team_uid`, `assigned_assignment_uid`, `catchment_org_unit_uid` |
| source cardinality | many submitted case/awareness event rows -> one monthly service row |
| relation to stock pressure | zero/one matching stock-pressure row at the same CHV assignment/catchment/month, depending on whether case or stock activity exists |
| documented current scale | 493 rows, 232 CHV teams, 246 assignments, 242 catchments, 2025-02-01 to 2026-06-01 from the 2026-06-30 rebuild |

### 5.4 `chv_stock_pressure_month_fact`

| item | detail |
| --- | --- |
| grain | one CHV team + assignment + catchment + Gregorian month with observed case or stock activity |
| upstream outside `iccm_work` | indirectly `public.events`, `public.data_submission`, `public.data_template`, `public.team`, `public.org_unit`; directly `dims.dim_calendar` |
| `iccm_work` dependency | aggregates `chv_submitted_work_fact` where `work_type in ('case_register', 'stock_consumption')`; also uses stock observations from `chv_submitted_work_fact` to carry latest stock position forward |
| key | `stock_pressure_month_fact_key`; unique grain is `period_start_date`, `chv_team_uid`, `assigned_assignment_uid`, `catchment_org_unit_uid` |
| source cardinality | many submitted case/stock rows -> one monthly stock-pressure row |
| carry-forward cardinality | one latest stock observation per CHV team + commodity can support many later month rows until a newer stock observation replaces it |
| documented current scale | 490 rows, 232 CHV teams, 245 assignments, 241 catchments, 2025-02-01 to 2026-06-01 from the 2026-06-30 rebuild |

### 5.5 `chv_reporting_readiness_month_fact`

| item | detail |
| --- | --- |
| grain | one active current CHV team + Gregorian month |
| upstream outside `iccm_work` | indirectly `public.events`, `public.data_submission`, `public.data_template`, `public.team`, `public.org_unit`, `junction_relations.junction_team_user`, `public.app_user`, `pivot.fact_chv_monthly_data_tfc`; directly `dims.dim_calendar` |
| `iccm_work` dependency | starts from `chv_admin_context`; uses active roster geography from `chv_assignment_roster`; aggregates direct CHV submissions from `chv_submitted_work_fact`; aggregates TFC support from `chv_monthly_tfc_support_fact` |
| key | `reporting_readiness_month_fact_key`; unique grain is `period_start_date`, `chv_team_uid` |
| direct evidence cardinality | many direct CHV-submitted event rows -> one CHV/month direct evidence row by `chv_team_uid`, `business_month` |
| TFC evidence cardinality | one/many TFC support rows -> one CHV/month support evidence row by `target_chv_code_norm`, `business_month`; current duplicate TFC CHV/month rows are aggregated before joining |
| relationship to service truth | direct CHV metrics use the same column names and source expressions as service volume when the meaning is the same; TFC values are kept in `tfc_*` columns and are not merged into direct CHV service truth |
| current-context rule | CHV identity, current user linkage, HF, TFC, district, and governorate are current admin/roster context repeated across the month spine; reporting evidence is month-specific |
| geography rule | CHV-level district/governorate columns are populated only when active roster evidence resolves the CHV to one district/governorate; multi-district CHVs keep `district_org_unit_*` null with `admin_geo_relation_status = 'MULTIPLE_DISTRICT_INFERRED'` |
| documented current scale | 34,323 rows, 2,019 active CHV teams, 2025-02-01 to 2026-06-01 from the 2026-07-01 rebuild |

### 5.6 `chv_supervision_visit_fact`

| item | detail |
| --- | --- |
| grain | source supervision table + `submission_uid` + target CHV org unit |
| upstream outside `iccm_work` | `pivot.fact_iccm_supervision_502`, `pivot.fact_iccm_supporting_supervision_501`, `dims.dim_calendar` |
| `iccm_work` dependency | enriches target CHV by normalized code from `chv_assignment_roster` |
| key | `source_row_id = source_table || ':' || submission_uid || ':' || target_chv_org_unit_uid` |
| source cardinality | many detailed pivot rows within a supervision submission -> one visit row for the target CHV org unit |
| roster cardinality | support target code -> zero/many current roster assignments summarized into counts and pipe-delimited code lists |
| documented current scale | 473 rows, date range 2025-11-02 to 2025-12-30 from [SURFACE_GUIDE.md](./SURFACE_GUIDE.md) |

### 5.7 `chv_monthly_tfc_support_fact`

| item | detail |
| --- | --- |
| grain | one monthly TFC support submission + target CHV org unit |
| upstream outside `iccm_work` | `pivot.fact_chv_monthly_data_tfc`, `dims.dim_calendar` |
| `iccm_work` dependency | enriches target CHV by normalized code from `chv_assignment_roster` |
| key | `source_row_id = 'pivot.fact_chv_monthly_data_tfc:' || submission_uid || ':' || assigned_org_unit_uid` |
| source cardinality | one pivot TFC row/submission -> one support fact row |
| roster cardinality | target CHV code after stripping one leading `9` -> zero/many current roster assignments summarized into counts and pipe-delimited code lists |
| documented current scale | 1,240 rows, date range 2026-01-01 to 2026-05-01 from [SURFACE_GUIDE.md](./SURFACE_GUIDE.md) |

### 5.8 `chv_hf_catchment_support_slice`

| item | detail |
| --- | --- |
| grain | one CHV roster assignment/catchment + resolved HF facility; unmatched catchments retain one row |
| upstream outside `iccm_work` | `surveillance_audit.hf_catchment_bridge` |
| `iccm_work` dependency | starts from `chv_assignment_roster` assignment rows with a catchment |
| key | `assignment_scope_key + COALESCE(hf_code, 'UNMATCHED_HF')` |
| join | `chv_assignment_roster.catchment_org_unit_code::text = hf_catchment_bridge.ppc_code::text` |
| bridge cardinality | one PPC/catchment can map to zero/one/many resolved HF codes after deduplication |
| output cardinality | one roster assignment/catchment -> one or more HF slice rows; if no bridge row exists, one unmatched row is retained |
| relationship assumption | multiple HFs for one catchment and many catchments per HF are valid relationship shapes; they are preserved as rows/counts and are not source errors by themselves |
| documented current scale | 2,670 rows, 2,019 CHV teams, 2,406 catchments, 598 HFs; current roster-linked bridge has 0 catchments with multiple HFs, while 427 HFs serve multiple catchments, from the 2026-06-30 validation |

### 5.9 `chv_admin_context`

| item | detail |
| --- | --- |
| grain | one active current CHV team |
| upstream outside `iccm_work` | `public.assignment`, `public.activity`, `public.team`, `public.org_unit` for TFC assignment context; `junction_relations.junction_team_user`, `public.app_user` for TFC first-name display text |
| `iccm_work` dependency | starts from active CHVs in `chv_assignment_roster`; uses `chv_hf_catchment_support_slice` as HF evidence |
| key | `chv_team_uid` |
| HF cardinality rule | admin filtering expects one administering HF per CHV; when catchment evidence points to multiple HFs, `admin_hf_code` stays null and status becomes `MULTIPLE_HF_INFERRED` for review/filtering, not because the support-slice relationship is invalid |
| TFC cardinality rule | one CHV can resolve to zero or one active TFC/coordinator team by normalized target CHV code; TFC team code and target CHV code both encode the district prefix, so TFC is treated as the district/coordinator boundary |
| HF/TFC interpretation | TFC is the district/coordinator boundary; administering HF is a separate CHV context inferred through CHV catchment -> HF evidence, not the same relationship as TFC |
| current validation | 2,019 active CHVs; 1,906 clean one-HF rows; 112 multiple-HF rows; 1 no-HF row; 1,680 clean one-TFC rows; 1,677 clean TFC CHVs match the encoded TFC/CHV district prefix; 3 clean TFC CHVs are prefix exceptions under TFC `9230900`; 68 of 71 TFC teams with clean HF CHVs span multiple HFs; 1 CHV without first-name text; 31 CHVs with multiple CHV first-name entries; 0 clean TFC rows without first-name text |
| current TFC prefix exceptions | `9230900` has target CHVs `231022`, `231023`, and `231024`; `231023` and `231024` otherwise align to district `2310` through current roster/HF evidence and legacy monthly history, while `231022` has mixed evidence: code/legacy indicate `2310`, but current roster catchment/HF and target-org-unit parent indicate `2309` |

### 5.10 Contract Summary

| contract | table | rule | impact |
| --- | --- | --- | --- |
| CHV assignment/catchment contract | `chv_assignment_roster` | one row per assignment/catchment scope; a CHV can have many catchments | downstream CHV facts keep `assignment_scope_key` and catchment grain, so CHV/catchment metrics do not collapse to one row per CHV |
| HF relationship contract | `chv_hf_catchment_support_slice` | one row per assignment/catchment/HF; a catchment with multiple HFs expands to multiple rows | use only after aggregating to CHV/catchment grain; repeated rows are attribution expansion, not duplicate source facts |
| Admin filter contract | `chv_admin_context` | one row per active CHV; `admin_hf_code` is populated only when evidence resolves to one HF | safe to join to monthly CHV facts by `chv_team_uid` for filters without changing fact cardinality |
| Unresolved admin-HF contract | `chv_admin_context` | multiple-HF evidence leaves `admin_hf_code` null and sets `MULTIPLE_HF_INFERRED` | dashboards can exclude/review unresolved CHVs without forcing a misleading administering HF |
| TFC district-boundary contract | `chv_admin_context`, `chv_monthly_tfc_support_fact` | TFC team code and target CHV code encode the same district prefix in normal rows | TFC filters represent district/coordinator responsibility; do not conflate with HF service-area attribution |
| Reporting denominator contract | `chv_reporting_readiness_month_fact` | one active-current CHV/month; no catchment or assignment dimensions | valid denominator for active-current CHVs, current user linkage, no-reporting-evidence CHVs, and direct-submission rates |
| TFC support evidence contract | `chv_reporting_readiness_month_fact`, `chv_monthly_tfc_support_fact` | TFC support rows aggregate to CHV/month by `target_chv_code_norm = chv_code_current` and month | support evidence is visible beside direct reporting without redefining direct CHV-submitted service truth |

## 6. Final `iccm_work` Relational Model

The model below shows safe analytical relationships. These are not declared
database foreign keys; they are the join paths implied by the build SQL and
indexes.

```mermaid
erDiagram
  chv_assignment_roster {
    text assignment_scope_key PK
    text assignment_uid UK
    text chv_team_uid
    text team_user_first_names
    text catchment_org_unit_uid
    text catchment_org_unit_code
  }

  chv_admin_context {
    text chv_team_uid PK
    text chv_app_user_first_names
    text admin_hf_code
    text tfc_team_uid
    text tfc_app_user_first_names
    text admin_hf_relation_status
    text tfc_relation_status
  }

  chv_submitted_work_fact {
    text source_row_id UK
    text event_id UK
    text assigned_assignment_uid
    text assignment_scope_key
    text chv_team_uid
    text chv_app_user_first_names
    date business_date
    date business_month
    text work_type
  }

  chv_service_volume_month_fact {
    text service_volume_month_fact_key PK
    date period_start_date
    text chv_team_uid
    text chv_app_user_first_names
    text assigned_assignment_uid
    text catchment_org_unit_uid
  }

  chv_stock_pressure_month_fact {
    text stock_pressure_month_fact_key PK
    date period_start_date
    text chv_team_uid
    text chv_app_user_first_names
    text assigned_assignment_uid
    text catchment_org_unit_uid
    text latest_rdt_source_row_id
  }

  chv_reporting_readiness_month_fact {
    text reporting_readiness_month_fact_key PK
    date period_start_date
    text chv_team_uid
    text chv_app_user_first_names
    text reporting_evidence_status
    text current_user_linkage_status
    text tfc_team_uid
  }

  chv_supervision_visit_fact {
    text source_row_id PK
    text target_chv_code_norm
    date business_date
  }

  chv_monthly_tfc_support_fact {
    text source_row_id PK
    text target_chv_code_norm
    date business_month
  }

  chv_hf_catchment_support_slice {
    text slice_row_id PK
    text assignment_scope_key
    text hf_code
    text bridge_ppc_code
  }

  chv_assignment_roster ||--o{ chv_submitted_work_fact : "assignment_uid = assigned_assignment_uid"
  chv_admin_context ||--o{ chv_assignment_roster : "chv_team_uid"
  chv_admin_context ||--o{ chv_service_volume_month_fact : "chv_team_uid"
  chv_admin_context ||--o{ chv_stock_pressure_month_fact : "chv_team_uid"
  chv_admin_context ||--o{ chv_reporting_readiness_month_fact : "chv_team_uid"
  chv_submitted_work_fact }o--|| chv_service_volume_month_fact : "many service events aggregate to one month grain"
  chv_submitted_work_fact }o--|| chv_stock_pressure_month_fact : "many case/stock events aggregate to one month grain"
  chv_submitted_work_fact }o--|| chv_reporting_readiness_month_fact : "many direct events aggregate to one CHV month"
  chv_monthly_tfc_support_fact }o--|| chv_reporting_readiness_month_fact : "many TFC rows aggregate to one target CHV month"
  chv_submitted_work_fact ||--o{ chv_stock_pressure_month_fact : "latest stock source_row_id can be carried to many months"
  chv_assignment_roster ||--o{ chv_hf_catchment_support_slice : "assignment_scope_key"
  chv_hf_catchment_support_slice }o--o| chv_admin_context : "HF evidence rolls to CHV"
```

### Join Reference

| relationship | join columns | cardinality | use |
| --- | --- | --- | --- |
| roster -> submitted work | `chv_assignment_roster.assignment_uid = chv_submitted_work_fact.assigned_assignment_uid` | one roster assignment to zero/many submitted events | source drilldown with current assignment context |
| submitted work -> service month | aggregate submitted rows by `date_trunc('month', business_date)`, `chv_team_uid`, `assigned_assignment_uid`, `catchment_org_unit_uid` | many submitted case/awareness events to one service month row | reconciliation and metric validation |
| submitted work -> stock pressure month | aggregate submitted rows by `date_trunc('month', business_date)`, `chv_team_uid`, `assigned_assignment_uid`, `catchment_org_unit_uid` | many submitted case/stock events to one stock pressure month row | reconciliation and metric validation |
| service month <-> stock pressure month | `period_start_date`, `chv_team_uid`, `assigned_assignment_uid`, `catchment_org_unit_uid` | zero/one to zero/one at common month grain | compare service and stock pressure after both are already monthly |
| service/stock month -> admin context | `chv_team_uid` | many CHV/month rows to one CHV admin-context row | filter monthly metrics by clean inferred HF or TFC without duplicating facts |
| admin context -> reporting readiness month | `chv_admin_context.chv_team_uid = chv_reporting_readiness_month_fact.chv_team_uid` | one active CHV to many CHV/month rows | active-current CHV denominator, current user linkage, and admin filters |
| submitted work -> reporting readiness month | aggregate submitted rows by `business_month`, `chv_team_uid` | many direct CHV-submitted events to one CHV/month row | direct reporting evidence and direct CHV service counts at denominator grain |
| TFC support -> reporting readiness month | aggregate TFC rows by `business_month`, `target_chv_code_norm`, then join to `chv_reporting_readiness_month_fact.chv_code_current` | one/many TFC support rows to one CHV/month support evidence row | admin/support evidence without merging into direct service truth |
| stock pressure -> submitted stock source | `latest_rdt_source_row_id = chv_submitted_work_fact.source_row_id` for RDT lineage; ACT latest source is summarized by commodity/date, not kept as one source row id | one stock observation can be carried to many month rows | inspect latest known stock position |
| roster -> HF slice | `assignment_scope_key` | one roster assignment/catchment to one/many HF rows, depending bridge; unmatched retained | HF grouping after metrics are aggregated; multiple rows are relationship expansion, not duplicate facts |
| roster by code -> supervision | `chv_assignment_roster.chv_code_current = chv_supervision_visit_fact.target_chv_code_norm` after roster is grouped by code | zero/many current roster assignments summarized to one support row | support context, not activity totals |
| roster by code -> TFC | `chv_assignment_roster.chv_code_current = chv_monthly_tfc_support_fact.target_chv_code_norm` after stripping one leading `9` in TFC target code | zero/many current roster assignments summarized to one support row | support/reconciliation context |

## 7. Read This Before Joining

Use the table whose grain already matches the question:

| question | start table |
| --- | --- |
| monthly cases, positives, treatment, referrals, awareness | `chv_service_volume_month_fact` |
| active-current CHVs, direct-submission rates, current user linkage, no-reporting-evidence CHVs, TFC evidence without direct submission | `chv_reporting_readiness_month_fact` |
| stock pressure, weak/latest RDT or ACT position, direct treatment stockout context | `chv_stock_pressure_month_fact` |
| source form/event detail | `chv_submitted_work_fact` |
| current CHV/catchment hierarchy | `chv_assignment_roster` |
| one-row-per-CHV HF/TFC filtering | `chv_admin_context` |
| supervision activity | `chv_supervision_visit_fact` |
| monthly TFC support reports | `chv_monthly_tfc_support_fact` |
| HF grouping | aggregate service/stock metrics first, then join to `chv_hf_catchment_support_slice` |

Absence of an observed monthly row is not zero activity. Current calendar-month
views are month-to-date until the month closes.

If a catchment maps to multiple HFs, joining the HF slice intentionally repeats
that already-aggregated CHV/catchment metric once per HF. Dashboard measures
must handle that as allocation or attribution logic, not accidental
duplication.

## 8. Column Lineage Dictionary

The tables below group columns when they share the same lineage rule. Every
active output column name from the build SQL is listed. For calculated columns,
the input columns and expression rule are included.

### 8.1 `chv_assignment_roster`

| column(s) | upstream source | lineage / expression |
| --- | --- | --- |
| `activity_id`, `activity_uid`, `activity_code`, `activity_name`, `activity_disabled`, `activity_start_date`, `activity_end_date` | `public.activity` | direct from activity where `uid = 'ukOZze4TzAU'` |
| `assignment_scope_type` | `public.assignment` | `team_without_assignment` when `assignment_uid is null`, else `assignment` |
| `assignment_scope_key` | `public.assignment`, `public.team` | `COALESCE(assignment_uid, 'team_without_assignment:' || chv_team_uid)` |
| `assignment_id`, `assignment_uid`, `assignment_code`, `assignment_name`, `assignment_path`, `assignment_forms`, `assignment_level`, `assignment_status`, `assignment_deleted`, `assignment_deleted_at`, `assignment_parent_id`, `assignment_start_day`, `assignment_created_date`, `assignment_last_modified_date`, `assignment_last_submitted_by` | `public.assignment` | direct assignment fields, with `assignment_deleted = COALESCE(deleted, false)` |
| `chv_team_id`, `chv_team_uid`, `chv_team_code`, `chv_team_name`, `chv_team_disabled`, `chv_team_description`, `chv_team_created_date`, `chv_team_last_modified_date` | `public.team` | direct team fields, with `chv_team_disabled = COALESCE(disabled, false)` |
| `chv_code_current` | `public.team.code` | `NULLIF(trim(team.code), '')` |
| `chv_code_digits` | `public.team.code` | `NULLIF(regexp_replace(team.code, '[^0-9]', '', 'g'), '')` |
| `chv_team_code_norm` | `public.team.code` | `NULLIF(regexp_replace(lower(trim(team.code)), '\s+', '', 'g'), '')` |
| `catchment_org_unit_id`, `catchment_org_unit_uid`, `catchment_org_unit_code`, `catchment_org_unit_name`, `catchment_org_unit_level`, `catchment_org_unit_path`, `catchment_parent_org_unit_id` | `public.org_unit` joined from `assignment.org_unit_id` | direct catchment org-unit fields |
| `catchment_parent_org_unit_uid`, `catchment_parent_org_unit_code`, `catchment_parent_org_unit_name`, `catchment_parent_org_unit_level` | parent `public.org_unit` | direct parent org-unit fields |
| `catchment_grandparent_org_unit_uid`, `catchment_grandparent_org_unit_code`, `catchment_grandparent_org_unit_name`, `catchment_grandparent_org_unit_level` | grandparent `public.org_unit` | direct grandparent org-unit fields |
| `catchment_great_grandparent_org_unit_uid`, `catchment_great_grandparent_org_unit_code`, `catchment_great_grandparent_org_unit_name`, `catchment_great_grandparent_org_unit_level` | great-grandparent `public.org_unit` | direct great-grandparent org-unit fields |
| `catchment_root_org_unit_uid`, `catchment_root_org_unit_code`, `catchment_root_org_unit_name`, `catchment_root_org_unit_level` | fourth ancestor `public.org_unit` | direct ancestor org-unit fields |
| `district_org_unit_uid`, `district_org_unit_code`, `district_org_unit_name` | catchment/ancestor `public.org_unit` | first org-unit in the catchment ancestor chain where `level = 3` |
| `governorate_org_unit_uid`, `governorate_org_unit_code`, `governorate_org_unit_name` | catchment/ancestor `public.org_unit` | first org-unit in the catchment ancestor chain where `level = 2` |
| `team_user_count`, `team_activated_user_count` | `junction_relations.junction_team_user`, `public.app_user` | counts of team users and activated app users by team |
| `team_user_ids`, `team_user_uids`, `team_user_logins`, `team_user_labels`, `team_user_mobiles` | `junction_relations.junction_team_user`, `public.app_user` | `string_agg` rollups by team |
| `team_user_first_names` | `junction_relations.junction_team_user`, `public.app_user.first_name` | `string_agg(NULLIF(trim(app_user.first_name), ''), ' \| ' ORDER BY first_name)` by team; multiple linked users remain visible in one text field |
| `team_assignment_count`, `team_active_assignment_count`, `team_deleted_assignment_count` | `public.assignment` | assignment counts by team; active means `deleted = false` |
| `catchment_active_chv_assignment_count` | roster CTE from `public.assignment` and `public.org_unit` | active assignment count by catchment org unit |
| `assignment_present_flag` | `assignment_uid` | `assignment_uid is not null` |
| `assignment_active_flag` | `assignment_uid`, `assignment_deleted` | `assignment_uid is not null and assignment_deleted = false` |
| `roster_active_flag` | assignment and team status | assignment present, not deleted, and team not disabled |
| `team_without_assignment_flag` | `assignment_uid` | `assignment_uid is null` |
| `team_has_user_flag`, `team_many_users_flag`, `team_many_activated_users_flag` | user rollup counts | count comparisons: `> 0`, `> 1`, `activated > 1` |
| `team_code_duplicate_flag` | normalized team code counts | true when another team has same normalized team code |
| `catchment_missing_flag`, `district_missing_flag`, `governorate_missing_flag` | org-unit and rollup fields | null checks on catchment, district, governorate |
| `team_many_active_assignments_flag` | team assignment counts | relationship indicator: `team_active_assignment_count > 1`; a CHV team can validly have many active catchment assignments |
| `catchment_many_active_chv_assignments_flag` | catchment assignment counts | relationship indicator: `catchment_active_chv_assignment_count > 1`; descriptive only unless a specific business rule says otherwise |
| `built_at` | build runtime | `now()` |

### 8.2 `chv_submitted_work_fact`

| column(s) | upstream source | lineage / expression |
| --- | --- | --- |
| `source_system` | constant | `'datarun_public'` |
| `source_table` | constant | `'public.events'` |
| `source_row_id` | `public.events.event_id` | `'public.events:' || event_id` |
| `pivot_reference_table` | `public.events.template_uid` | mapped template reference: awareness -> `pivot.fact_iccm_awarness_sessions`, case -> `pivot.fact_iccm_cases_register`, stock -> `pivot.fact_iccm_stock_consumption` |
| `work_type` | `public.events.template_uid` | `RQlMiMcukid -> awareness`; `KcsA3KETRbY -> case_register`; `zglED4TsbTh -> stock_consumption` |
| `source_event_type`, `event_id`, `parent_event_id`, `event_ce_id`, `submission_id`, `submission_uid`, `submission_serial`, `activity_uid`, `template_uid`, `assigned_assignment_uid`, `chv_team_uid`, `start_time`, `created_at`, `updated_at`, `submission_creation_time` | `public.events` | direct event fields; `assigned_assignment_uid = events.assignment_uid`, `chv_team_uid = events.team_uid` |
| `data_submission_id`, `submission_status`, `submission_deleted`, `submission_created_date`, `submission_start_entry_time`, `submission_finished_entry_time`, `submission_last_modified_date`, `submission_template_version_no`, `submission_template_version_uid` | `public.data_submission` | direct submission fields after joining `data_submission.uid = events.submission_uid`; deleted submissions excluded |
| `template_code`, `template_name` | `public.data_template` | direct fields joined on `data_template.uid = template_uid` |
| `assignment_scope_key`, `chv_team_name`, `chv_team_disabled`, `team_user_count`, `team_activated_user_count`, `chv_app_user_first_names`, `team_many_users_flag`, `catchment_org_unit_level`, `catchment_parent_org_unit_uid`, `catchment_parent_org_unit_code`, `catchment_parent_org_unit_name`, `catchment_parent_org_unit_level`, `district_org_unit_uid`, `district_org_unit_code`, `district_org_unit_name`, `governorate_org_unit_uid`, `governorate_org_unit_code`, `governorate_org_unit_name` | `iccm_work.chv_assignment_roster` | roster enrichment joined by `assignment_uid = events.assignment_uid` and `assignment_scope_type = 'assignment'`; `chv_app_user_first_names = roster.team_user_first_names` |
| `chv_team_code`, `chv_code_current` | roster, `public.data_submission`, `public.team` | `COALESCE(roster value, submission team_code, public.team.code)` |
| `catchment_org_unit_uid` | `public.events.org_unit_uid` | direct event org-unit UID |
| `catchment_org_unit_code`, `catchment_org_unit_name` | roster, `public.data_submission`, `public.org_unit` | `COALESCE(roster value, submission org-unit value, public.org_unit value)` |
| `business_date` | `public.data_submission.form_data` | parse selected form date: awareness `sessionInfo.sessiondate`; case `mcase.visitDate`; stock `month`; only `YYYY-MM-DD` accepted |
| `business_date_source` | work type | constant field-path label for the selected date field |
| `business_date_quality_flag` | `business_date_raw`, `business_date`, `start_time` | `BLANK`, `UNPARSEABLE`, `DATE_DIFF_GT_31D`, `BEFORE_START_DATE`, `AFTER_START_DATE`, or `OK` |
| `business_date_start_day_diff` | `business_date`, `start_time` | `business_date - start_time::date` |
| `business_month`, `stock_report_month` | `business_date` | `date_trunc('month', business_date)::date` |
| `greg_year`, `greg_month`, `iso_year`, `iso_week_no`, `iso_week_start_date`, `iso_week_end_date` | `dims.dim_calendar` | joined by `date_actual = business_date` |
| `submitted_event_count` | constant | `1` per output event row |
| `root_event_count` | `source_event_type` | `1` when event type is `root`, else `0` |
| `awareness_row_flag`, `awareness_session_count` | `work_type` | true/count one when `work_type = 'awareness'` |
| `awareness_topic_code` | `form_data.sessionInfo.chv_session_type` | direct JSON text |
| `awareness_beneficiaries_lsm`, `awareness_beneficiaries_itns_usage`, `awareness_beneficiaries_malaria_transmission` | awareness JSON fields | numeric parse of `lsms.lsm_awareds`, `itnusage.itns_usage_awareds`, `malariaprevention.malaria_transmission_awareds` |
| `awareness_beneficiaries_total` | awareness numeric fields | `COALESCE(lsm,0) + COALESCE(itns_usage,0) + COALESCE(malaria_transmission,0)` for awareness rows |
| `case_row_flag`, `case_row_count` | `work_type` | true/count one when `work_type = 'case_register'` |
| `case_gender_code` | `form_data.mcase.gender` | direct JSON text |
| `case_pregnant_flag` | `form_data.mcase.pregnant` | raw value equals `true` |
| `case_test_performed_code`, `case_tested_flag`, `case_not_tested_flag` | `form_data.mcase.is_test_preformed` | direct code plus flags for `yes` and `no` |
| `case_test_result_code`, `case_test_negative_flag`, `case_positive_flag`, `case_positive_pf_flag`, `case_positive_pv_flag`, `case_positive_mixed_flag` | `form_data.testDetails.testResult` | negative flag for `negative`; positive flag for `pf`, `pv`, `mixed`; species flags by exact code |
| `case_severity_code`, `case_simple_flag`, `case_severe_flag` | `form_data.testDetails.severity` | flags for `SIMPLE` and `SEVERE` |
| `case_detection_type_code`, `case_detection_active_flag`, `case_detection_reactive_flag` | `form_data.testDetails.detectionType` | flags for `ACTIVE` and `REACTIVE` |
| `case_treatment_code`, `case_management_type_code`, `case_managed_treatment_flag`, `case_referral_flag`, `case_referral_with_first_dose_flag`, `case_medicine_given_flag`, `case_treatment_stockout_flag` | `form_data.cm.*` | treatment flag when management type is `treatment`; referral flag for `referral` or `referral_with_first_dose`; medicine flag for ACT codes; stockout flag when treatment code is `stockout` |
| `case_prescribed_quantity` | `form_data.cm.prescribed_quantity` | numeric parse |
| `case_age_quality_flag`, `case_age_years_at_visit`, `case_age_band`, `case_under_5_flag` | `form_data.mcase.age`, `business_date` | date-of-birth parse, quality checks, age at visit via `date_part('year', age(...))`, age-band case expression, under-5 flag |
| `stock_row_flag`, `stock_root_row_flag`, `stock_repeat_row_flag`, `stock_is_root_row`, `stock_is_commodity_row` | `work_type`, `source_event_type`, movement payload | flags for stock root/repeat/commodity rows |
| `stock_report_count`, `stock_root_row_count`, `stock_commodity_row_count` | stock row flags | root stock row counts as report/root; repeat row with commodity code counts as commodity row |
| `stock_movement_event_id`, `stock_movement_parent_event_id`, `stock_movement_index` | `form_data.movements[]` | movement JSON fields `_id`, `_parentId`, `_index` joined to repeat event by `_id = event_id` |
| `stock_payload_quality_flag` | stock event type and movement join | `ROOT_ROW`, `MISSING_MOVEMENT_PAYLOAD`, `OK`, or `UNEXPECTED_STOCK_EVENT_TYPE` |
| `stock_quantity_quality_flag` | stock event type, movement join, stocktake quantity | `ROOT_ROW`, `MISSING_MOVEMENT_PAYLOAD`, `EXTREME_STOCKTAKE_GT_10000`, or `OK` |
| `stock_stocktake_extreme_flag` | `stock_stocktake_quantity` | true when stock row and stocktake quantity > 10000 |
| `stock_commodity_code` | `form_data.movements[].amd_iccm` | direct movement JSON code |
| `stock_is_rdt`, `stock_is_act` | `stock_commodity_code` | RDT is `mrdt_cassette`; ACT is one of `act20_tape`, `act40_tape`, `act60_tape`, `act80_tape` |
| `stock_previous_balance`, `stock_received`, `stock_consumed`, `stock_redistributed`, `stock_lost_corrupt`, `stock_stocktake_quantity`, `stock_ending_balance` | stock movement JSON fields | numeric parse of `quantity_from_previous_month`, `newsupply`, `qunatity_consumed`, `redistributed_quantity`, `lostcorrupt`, `stocktake_quantity`, `quantity_endOfMonth` |
| `roster_match_flag` | roster join | `assignment_scope_key is not null` |
| `data_submission_payload_present_flag` | `public.data_submission.form_data` | `form_data_json is not null` |
| `stock_event_payload_match_flag` | work type, event type, movement join | true for non-stock, stock root, or stock repeat with matched movement event |
| `built_at` | build runtime | `now()` |

### 8.3 `chv_service_volume_month_fact`

| column(s) | upstream source | lineage / expression |
| --- | --- | --- |
| `service_volume_month_fact_key` | submitted work grain fields | `md5(concat_ws('|','service_volume_month', period_start_date, chv_team_uid, assigned_assignment_uid, catchment_org_unit_uid))` with null sentinels |
| `period_start_date`, `period_end_date` | `chv_submitted_work_fact.business_date` | month start and month end for submitted rows where work type is case or awareness |
| `chv_team_uid`, `assigned_assignment_uid`, `catchment_org_unit_uid` | `chv_submitted_work_fact` | group-by dimensions |
| `chv_team_code`, `chv_code_current`, `chv_team_name`, `assignment_scope_key`, `catchment_org_unit_code`, `catchment_org_unit_name`, `catchment_parent_org_unit_uid`, `catchment_parent_org_unit_code`, `catchment_parent_org_unit_name`, `district_org_unit_uid`, `district_org_unit_code`, `district_org_unit_name`, `governorate_org_unit_uid`, `governorate_org_unit_code`, `governorate_org_unit_name` | `chv_submitted_work_fact` | `min(...)` within monthly grain |
| `chv_team_disabled`, `team_many_users_flag` | `chv_submitted_work_fact` | `bool_or(COALESCE(..., false))` |
| `team_user_count`, `team_activated_user_count`, `catchment_org_unit_level`, `catchment_parent_org_unit_level` | `chv_submitted_work_fact` | `max(...)` within monthly grain |
| `chv_app_user_first_names` | `chv_assignment_roster.team_user_first_names` | lookup by `chv_team_uid` after monthly aggregation; text is one first name or multiple names separated by ` \| ` |
| `greg_year`, `greg_month`, `iso_year`, `iso_week_no`, `iso_week_start_date`, `iso_week_end_date` | `dims.dim_calendar` | joined by `period_start_date` and aggregated with `min(...)` |
| `submitted_event_count` | submitted rows | `count(*)` |
| `submission_count` | submitted rows | `count(DISTINCT submission_uid)` |
| `active_service_day_count` | submitted rows | `count(DISTINCT business_date)` |
| `case_event_count`, `case_submission_count` | submitted rows | counts where `work_type = 'case_register'`; submissions are distinct `submission_uid` |
| `case_row_count`, `case_prescribed_quantity` | submitted case fields | `sum(case_row_count)` and `sum(case_prescribed_quantity)` |
| `case_tested_count`, `case_not_tested_count`, `case_test_negative_count`, `case_positive_count`, `case_positive_pf_count`, `case_positive_pv_count`, `case_positive_mixed_count`, `case_simple_count`, `case_severe_count`, `case_detection_active_count`, `case_detection_reactive_count`, `case_managed_treatment_count`, `case_referral_count`, `case_referral_with_first_dose_count`, `case_medicine_given_count`, `case_treatment_stockout_count`, `case_pregnant_count`, `case_under_5_count` | submitted case flags | `sum(CASE WHEN submitted flag THEN 1 ELSE 0 END)` |
| `case_age_lt_1_count`, `case_age_1_4_count`, `case_age_5_14_count`, `case_age_15_49_count`, `case_age_50_plus_count` | `chv_submitted_work_fact.case_age_band` | `sum(CASE WHEN case_age_band = '<band>' THEN 1 ELSE 0 END)` |
| `awareness_event_count`, `awareness_submission_count` | submitted awareness rows | count rows and distinct submissions where `work_type = 'awareness'` |
| `awareness_session_count` | submitted awareness field | `sum(awareness_session_count)` |
| `awareness_lsm_session_count`, `awareness_itns_usage_session_count`, `awareness_malaria_transmission_session_count` | `awareness_topic_code`, `awareness_session_count` | sum sessions filtered by topic code |
| `awareness_beneficiaries_total`, `awareness_beneficiaries_lsm`, `awareness_beneficiaries_itns_usage`, `awareness_beneficiaries_malaria_transmission` | submitted awareness beneficiary fields | sum submitted beneficiary metrics |
| `business_date_quality_issue_count`, `business_date_quality_issue_flag` | `business_date_quality_flag` | count/flag rows where flag is not `OK` |
| `case_age_ok_count`, `case_age_quality_issue_count`, `case_age_quality_issue_flag` | `case_age_quality_flag` | count `OK`; count/flag not `OK` |
| `roster_unmatched_count`, `roster_unmatched_flag` | `roster_match_flag` | count/flag submitted rows where roster did not match |
| `min_business_date`, `max_business_date`, `min_created_at`, `max_created_at`, `min_submission_creation_time`, `max_submission_creation_time` | submitted timestamps | min/max within monthly grain |
| `observed_case_activity_flag`, `observed_awareness_activity_flag`, `observed_service_activity_flag` | aggregated counts | case count > 0, awareness count > 0, or either |
| `built_at` | build runtime | `now()` |

### 8.4 `chv_stock_pressure_month_fact`

| column(s) | upstream source | lineage / expression |
| --- | --- | --- |
| `stock_pressure_month_fact_key` | submitted work grain fields | `md5(concat_ws('|','stock_pressure_month', period_start_date, chv_team_uid, assigned_assignment_uid, catchment_org_unit_uid))` with null sentinels |
| `period_start_date`, `period_end_date` | `chv_submitted_work_fact.business_date` | month start and month end for submitted rows where work type is case or stock |
| `chv_team_uid`, `assigned_assignment_uid`, `catchment_org_unit_uid` | `chv_submitted_work_fact` | group-by dimensions |
| `chv_team_code`, `chv_code_current`, `chv_team_name`, `assignment_scope_key`, `catchment_org_unit_code`, `catchment_org_unit_name`, `catchment_parent_org_unit_uid`, `catchment_parent_org_unit_code`, `catchment_parent_org_unit_name`, `district_org_unit_uid`, `district_org_unit_code`, `district_org_unit_name`, `governorate_org_unit_uid`, `governorate_org_unit_code`, `governorate_org_unit_name` | `chv_submitted_work_fact` | `min(...)` within monthly grain |
| `chv_team_disabled`, `team_many_users_flag` | `chv_submitted_work_fact` | `bool_or(COALESCE(..., false))` |
| `team_user_count`, `team_activated_user_count`, `catchment_org_unit_level`, `catchment_parent_org_unit_level` | `chv_submitted_work_fact` | `max(...)` within monthly grain |
| `chv_app_user_first_names` | `chv_assignment_roster.team_user_first_names` | lookup by `chv_team_uid` after monthly aggregation; text is one first name or multiple names separated by ` \| ` |
| `greg_year`, `greg_month`, `iso_year`, `iso_week_no`, `iso_week_start_date`, `iso_week_end_date` | `dims.dim_calendar` | joined by `period_start_date` |
| `submitted_event_count`, `submission_count` | submitted rows | `count(*)`, `count(DISTINCT submission_uid)` |
| `case_event_count`, `case_submission_count`, `case_row_count`, `case_tested_count`, `case_not_tested_count`, `case_test_negative_count`, `case_positive_count`, `case_positive_pf_count`, `case_positive_pv_count`, `case_positive_mixed_count`, `case_simple_count`, `case_severe_count`, `case_detection_active_count`, `case_detection_reactive_count`, `case_managed_treatment_count`, `case_referral_count`, `case_referral_with_first_dose_count`, `case_medicine_given_count`, `case_treatment_stockout_count`, `case_prescribed_quantity`, `case_pregnant_count`, `case_under_5_count` | `chv_submitted_work_fact` | same submitted case aggregations as service month, but only over case/stock monthly rows |
| `stock_event_count`, `stock_submission_count`, `stock_report_count`, `stock_root_row_count`, `stock_commodity_row_count` | submitted stock rows | counts/sums from submitted stock rows |
| `stock_movement_payload_absent_count` | `stock_payload_quality_flag` | count stock rows where payload flag is `MISSING_MOVEMENT_PAYLOAD` |
| `stock_quantity_quality_issue_count`, `stock_quantity_quality_issue_flag` | `stock_quantity_quality_flag` | count/flag values not `OK` and not `ROOT_ROW` |
| `stock_stocktake_extreme_count`, `stock_stocktake_extreme_flag` | `stock_stocktake_extreme_flag` | count/flag extreme stocktake rows |
| `stock_stocktake_quantity`, `stock_stocktake_quantity_without_extreme` | submitted stock quantity | total stocktake; without extreme sets extreme rows to 0 |
| `stock_rdt_stocktake_quantity` | stock rows | sum stocktake where `stock_is_rdt` |
| `stock_act_stocktake_quantity`, `stock_act_stocktake_quantity_without_extreme` | stock rows | sum ACT stocktake, optionally excluding extreme rows |
| `stock_act20_stocktake_quantity`, `stock_act40_stocktake_quantity`, `stock_act60_stocktake_quantity`, `stock_act80_stocktake_quantity`, `stock_act80_stocktake_quantity_without_extreme` | stock rows | commodity-specific stocktake sums, with ACT80 extreme-excluded variant |
| `stock_rdt_received`, `stock_rdt_consumed`, `stock_rdt_ending_balance` | stock rows | sum received/consumed/ending balance for `mrdt_cassette` |
| `stock_act_received`, `stock_act_consumed`, `stock_act_ending_balance` | stock rows | sum received/consumed/ending balance for ACT commodity rows |
| `stock_multiple_reports_flag` | `stock_report_count` | true when same grain has more than one stock report |
| `business_date_quality_issue_count`, `business_date_quality_issue_flag`, `case_age_quality_issue_count`, `case_age_quality_issue_flag` | submitted quality flags | count/flag submitted rows where source quality flag is not `OK` |
| `min_business_date`, `max_business_date`, `min_created_at`, `max_created_at` | submitted rows | min/max within monthly grain |
| `observed_case_activity_flag`, `observed_stock_activity_flag` | aggregated case/stock counts | true when case rows exist; true when stock report or commodity rows exist |
| `latest_stock_commodity_count`, `latest_act_commodity_count`, `latest_act_same_assignment_scope_count`, `latest_stocktake_numeric_commodity_count`, `latest_act_stocktake_numeric_commodity_count`, `latest_stocktake_extreme_commodity_count`, `latest_act_stocktake_extreme_commodity_count` | latest stock observation CTE | counts from latest stock row per CHV team + commodity where `stock business_date <= period_end_date` |
| `latest_rdt_source_row_id`, `latest_rdt_submission_uid`, `latest_rdt_submission_serial`, `latest_rdt_assigned_assignment_uid`, `latest_rdt_assignment_scope_key`, `latest_rdt_catchment_org_unit_uid`, `latest_rdt_catchment_org_unit_code`, `latest_rdt_catchment_org_unit_name`, `latest_rdt_stock_date`, `latest_rdt_submission_time`, `latest_rdt_business_date_quality_flag`, `latest_rdt_quantity_quality_flag`, `latest_rdt_previous_balance`, `latest_rdt_received`, `latest_rdt_consumed`, `latest_rdt_stocktake_quantity`, `latest_rdt_ending_balance` | latest submitted RDT stock row | latest `mrdt_cassette` stock observation by CHV team as of month end, ordered by business date, submission time, created time, event id |
| `latest_rdt_stock_age_days` | latest RDT date and period end | `period_end_date - latest_rdt_stock_date` |
| `latest_rdt_stocktake_extreme_flag`, `latest_rdt_observed_flag`, `latest_rdt_stocktake_numeric_flag`, `latest_rdt_same_assignment_scope_flag`, `latest_rdt_stale_31d_flag`, `latest_rdt_stale_62d_flag`, `latest_rdt_zero_stocktake_flag` | latest RDT fields | derived boolean flags for observed/numeric/same assignment/stale/zero stocktake |
| `latest_act_oldest_stock_date`, `latest_act_newest_stock_date`, `latest_act_oldest_submission_time`, `latest_act_newest_submission_time`, `latest_act20_stock_date`, `latest_act40_stock_date`, `latest_act60_stock_date`, `latest_act80_stock_date` | latest submitted ACT rows | latest ACT commodity observation dates/times as of period end |
| `latest_act_oldest_stock_age_days`, `latest_act_newest_stock_age_days` | latest ACT dates and period end | `period_end_date - latest_act_*_stock_date` |
| `latest_act20_stocktake_quantity`, `latest_act40_stocktake_quantity`, `latest_act60_stocktake_quantity`, `latest_act80_stocktake_quantity`, `latest_act80_stocktake_quantity_without_extreme`, `latest_act_stocktake_quantity`, `latest_act_stocktake_quantity_without_extreme` | latest ACT rows | latest commodity stocktake values; aggregate ACT sums and extreme-excluded variants |
| `latest_act_observed_flag`, `latest_act_all_commodities_observed_flag`, `latest_act_all_same_assignment_scope_flag`, `latest_act_any_cross_assignment_scope_flag`, `latest_act_any_observed_stale_31d_flag`, `latest_act_all_observed_stale_31d_flag`, `latest_act_any_observed_stale_62d_flag`, `latest_act_all_observed_stale_62d_flag`, `latest_act_zero_stocktake_without_extreme_flag` | latest ACT counts/dates/stocktake | boolean tests against ACT observation count, assignment-scope match, age thresholds, and zero stocktake excluding extreme values |
| `direct_treatment_stockout_flag` | `case_treatment_stockout_count` | true when direct case-register stockout count > 0 |
| `tested_with_no_prior_rdt_position_flag`, `tested_with_stale_rdt_position_31d_flag`, `tested_with_stale_rdt_position_62d_flag`, `tested_with_zero_latest_rdt_flag`, `tested_with_weak_rdt_position_flag` | tested count and latest RDT flags | true when tested cases exist and corresponding RDT position condition applies |
| `tested_cases_no_prior_rdt_position`, `tested_cases_stale_rdt_position_31d`, `tested_cases_zero_latest_rdt` | tested count and latest RDT flags | returns `case_tested_count` when condition applies, else `0` |
| `tested_per_latest_rdt_stocktake` | tested count and latest RDT stocktake | `case_tested_count / latest_rdt_stocktake_quantity` when stocktake > 0 |
| `positive_with_no_prior_act_position_flag`, `positive_with_partial_act_position_flag`, `positive_with_stale_act_position_31d_flag`, `positive_with_stale_act_position_62d_flag`, `positive_with_zero_latest_act_flag`, `positive_with_weak_or_partial_act_position_flag` | positive count and latest ACT flags | true when positive cases exist and corresponding ACT position condition applies |
| `positive_cases_no_prior_act_position`, `positive_cases_partial_act_position`, `positive_cases_stale_act_position_31d`, `positive_cases_zero_latest_act` | positive count and latest ACT flags | returns `case_positive_count` when condition applies, else `0` |
| `positive_per_latest_act_stocktake_without_extreme` | positive count and latest ACT stocktake | `case_positive_count / latest_act_stocktake_quantity_without_extreme` when denominator > 0 |
| `treated_with_no_prior_act_position_flag`, `treated_with_partial_act_position_flag`, `treated_with_stale_act_position_31d_flag`, `treated_with_zero_latest_act_flag`, `treated_with_weak_or_partial_act_position_flag` | medicine-given count and latest ACT flags | true when treated/medicine-given cases exist and corresponding ACT condition applies |
| `treated_cases_no_prior_act_position`, `treated_cases_partial_act_position`, `treated_cases_stale_act_position_31d`, `treated_cases_zero_latest_act` | medicine-given count and latest ACT flags | returns `case_medicine_given_count` when condition applies, else `0` |
| `treated_per_latest_act_stocktake_without_extreme` | medicine-given count and latest ACT stocktake | `case_medicine_given_count / latest_act_stocktake_quantity_without_extreme` when denominator > 0 |
| `built_at` | build runtime | `now()` |

### 8.5 `chv_reporting_readiness_month_fact`

| column(s) | upstream source | lineage / expression |
| --- | --- | --- |
| `reporting_readiness_month_fact_key` | active CHV/month grain fields | `md5(concat_ws('|','reporting_readiness_month', period_start_date, chv_team_uid))` |
| `period_start_date`, `period_end_date` | source month bounds from submitted, service, stock, and TFC support surfaces | monthly spine from minimum to maximum observed source month; `period_end_date = period_start_date + interval '1 month - 1 day'` |
| `chv_team_uid`, `chv_team_code`, `chv_code_current`, `chv_team_name`, `chv_app_user_first_names`, `assignment_scope_count`, `catchment_count`, `admin_hf_relation_status`, `admin_hf_code`, `admin_hf_name`, `admin_hf_type`, `admin_hf_owner`, `tfc_relation_status`, `tfc_team_uid`, `tfc_team_code`, `tfc_team_name`, `tfc_app_user_first_names` | `chv_admin_context` | direct from one-row-per-active-CHV admin context |
| `team_user_count`, `team_activated_user_count` | active rows in `chv_assignment_roster` | `max(...)` by active CHV team |
| `district_org_unit_uid`, `district_org_unit_code`, `district_org_unit_name`, `governorate_org_unit_uid`, `governorate_org_unit_code`, `governorate_org_unit_name` | active rows in `chv_assignment_roster` | populated only when active roster evidence resolves to one district/governorate for the CHV; otherwise null to avoid forcing one geography |
| `admin_geo_relation_status` | active roster geography counts | `CLEAN_ONE_DISTRICT`, `MULTIPLE_DISTRICT_INFERRED`, `MULTIPLE_GOVERNORATE_INFERRED`, or `MISSING_ADMIN_GEO` |
| `greg_year`, `greg_month`, `iso_year`, `iso_week_no`, `iso_week_start_date`, `iso_week_end_date` | `dims.dim_calendar` | joined by `period_start_date` |
| `current_user_linkage_status` | current `team_user_count`, `team_activated_user_count` | current roster status repeated across month spine: `has_activated_user` when activated users > 0; `linked_user_not_activated` when users exist but activated users = 0; else `no_linked_user` |
| `submitted_event_count`, `submission_count`, `active_submission_day_count` | `chv_submitted_work_fact` | count rows, distinct submissions, and distinct business dates by `chv_team_uid`, `business_month` |
| `active_service_day_count` | `chv_submitted_work_fact` | distinct business dates by CHV/month where `work_type in ('case_register','awareness')` |
| `case_event_count`, `case_submission_count`, `case_row_count`, `case_tested_count`, `case_not_tested_count`, `case_test_negative_count`, `case_positive_count`, `case_positive_pf_count`, `case_positive_pv_count`, `case_positive_mixed_count`, `case_simple_count`, `case_severe_count`, `case_detection_active_count`, `case_detection_reactive_count`, `case_managed_treatment_count`, `case_referral_count`, `case_referral_with_first_dose_count`, `case_medicine_given_count`, `case_treatment_stockout_count`, `case_prescribed_quantity`, `case_pregnant_count`, `case_under_5_count` | `chv_submitted_work_fact` | same direct CHV-submitted case aggregations and column names as service volume, but rolled to CHV/month instead of CHV/assignment/catchment/month |
| `awareness_event_count`, `awareness_submission_count`, `awareness_session_count`, `awareness_lsm_session_count`, `awareness_itns_usage_session_count`, `awareness_malaria_transmission_session_count`, `awareness_beneficiaries_total`, `awareness_beneficiaries_lsm`, `awareness_beneficiaries_itns_usage`, `awareness_beneficiaries_malaria_transmission` | `chv_submitted_work_fact` | same direct CHV-submitted awareness aggregations and column names as service volume, but rolled to CHV/month |
| `stock_event_count`, `stock_submission_count`, `stock_report_count`, `stock_root_row_count`, `stock_commodity_row_count` | `chv_submitted_work_fact` | direct CHV-submitted stock-report counts by CHV/month |
| `tfc_support_row_count`, `tfc_support_report_count` | `chv_monthly_tfc_support_fact` | count TFC rows and sum support-report count by `target_chv_code_norm`, `business_month` before joining to active CHV code/month |
| `tfc_probable_case_count`, `tfc_mrdt_tested_count`, `tfc_pf_case_count`, `tfc_pv_case_count`, `tfc_mixed_case_count`, `tfc_confirmed_positive_count`, `tfc_simple_malaria_case_count`, `tfc_severe_malaria_case_count`, `tfc_treated_case_count`, `tfc_referred_case_count` | `chv_monthly_tfc_support_fact` | sums of TFC-reported support values by target CHV/month; support evidence only, not direct CHV service truth |
| `tfc_mrdt_stockout_report_count`, `tfc_act_stockout_report_count` | `chv_monthly_tfc_support_fact` boolean stockout fields | counts of TFC support rows where the relevant boolean is true |
| `tfc_education_session_count`, `tfc_education_beneficiary_count` | `chv_monthly_tfc_support_fact.education_sessions_total`, `education_beneficiaries_total` | sums of TFC-reported education support values by target CHV/month |
| `direct_submission_flag` | direct submitted counts | `submitted_event_count > 0` |
| `direct_case_activity_flag`, `direct_awareness_activity_flag`, `direct_service_activity_flag`, `direct_stock_activity_flag` | direct CHV-submitted monthly counts | case > 0, awareness > 0, case or awareness > 0, stock report > 0 |
| `tfc_support_evidence_flag`, `direct_or_tfc_reporting_evidence_flag`, `tfc_evidence_without_direct_submission_flag` | direct and TFC evidence counts | TFC support > 0; direct or TFC evidence; TFC support with no direct submission |
| `reporting_evidence_status` | direct and TFC evidence counts | `direct_submission_and_tfc_evidence`, `direct_submission_only`, `tfc_evidence_without_direct_submission`, or `no_reporting_evidence` |
| `first_direct_submission_month`, `last_direct_submission_month`, `direct_submission_month_count`, `last_direct_submission_month_to_date` | direct submission flag over CHV/month spine | window functions partitioned by `chv_team_uid` |
| `direct_submission_never_observed_flag`, `direct_submission_previously_observed_not_current_flag`, `months_since_last_direct_submission` | direct-submission history fields | no direct submission ever observed; previous direct submission exists but current month has no direct submission; month difference from latest direct submission to date |
| `built_at` | build runtime | `now()` |

### 8.6 `chv_supervision_visit_fact`

| column(s) | upstream source | lineage / expression |
| --- | --- | --- |
| `source_system` | constant | `'pivot'` |
| `source_table`, `visit_type` | pivot source branch | `pivot.fact_iccm_supervision_502` -> `supervision_502`; `pivot.fact_iccm_supporting_supervision_501` -> `supporting_supervision_501` |
| `source_row_id` | source table, submission, target CHV org unit | `source_table || ':' || submission_uid || ':' || target_chv_org_unit_uid` |
| `submission_uid`, `submission_serial`, `event_name`, `event_type`, `activity_uid`, `template_uid`, `activity_name`, `supervisor_team_uid`, `supervisor_team_code`, `supervisor_users`, `supervisor_assignment_uid`, `target_chv_org_unit_uid`, `target_chv_org_unit_code`, `target_chv_name`, `target_source_district_name`, `target_source_governorate_name`, `start_time`, `created_at`, `updated_at`, `submission_creation_time`, `created_by_user` | pivot supervision tables | direct fields after union; visit rollup uses min/max where multiple detail rows exist |
| `target_chv_code_norm` | pivot `assigned_org_unit_code` | `NULLIF(regexp_replace(assigned_org_unit_code, '[^0-9]', '', 'g'), '')` |
| `target_current_chv_team_uid`, `target_current_chv_team_code`, `target_current_chv_team_name`, `target_current_roster_team_count`, `target_current_roster_assignment_count`, `target_current_roster_catchment_count`, `target_current_catchment_org_unit_codes`, `target_current_district_org_unit_codes`, `target_current_district_org_unit_names`, `target_current_roster_match_flag` | `chv_assignment_roster` grouped by `chv_code_current` | roster-by-code enrichment and match flag |
| `business_date` | pivot `dateandtime` | first 10 characters parsed as date when `YYYY-MM-DD` |
| `business_date_source` | constant | `'form:dateandtime'` |
| `business_date_quality_flag` | raw business date and `start_time` | same blank/unparseable/date-difference logic as submitted work |
| `business_month` | `business_date` | `date_trunc('month', business_date)::date` |
| `greg_year`, `greg_month`, `iso_year`, `iso_week_no`, `iso_week_start_date` | `dims.dim_calendar` | joined by `business_date` |
| `visit_count` | constant | `1` per rolled-up visit row |
| `detail_event_count`, `distinct_event_count`, `detail_event_ids` | pivot detail rows | count rows, count distinct `event_id`, `string_agg(event_id)` |
| `chv_interviewed_flag`, `chv_village_reached_flag`, `family_know_chv_flag`, `chv_allowed_to_enter_house_flag` | pivot boolean fields | `bool_or` across detail rows, with supporting-supervision equivalents where present |
| `malaria_tested_cases_sum`, `malaria_positive_cases_sum`, `suspected_malaria_cases_sum`, `awareness_sessions_sum`, `received_quantity_sum`, `consumed_quantity_sum`, `available_quantity_sum`, `expired_quantity_sum`, `redistributed_quantity_sum`, `stockout_days_sum`, `visited_house_members_sum`, `itns_available_visited_house_sum`, `itns_hanged_visited_house_sum`, `gloves_delivered_packet_sum`, `malaria_posters_delivered_sum`, `daily_case_register_delivered_sum`, `chv_guide_delivered_sum` | pivot numeric fields | `COALESCE(sum(field), 0)` across detail rows |
| `rdt_training_response_count`, `treatment_training_response_count`, `correct_recording_response_count`, `past_records_response_count` | supporting supervision response fields | count non-null responses |
| `knowledge_response_count` | supporting supervision knowledge fields | sum of non-null response counts for RDT result, sample collection, antimalaria giving, active surveillance knowledge |
| `practice_response_count` | supporting supervision practice fields | sum of non-null response counts for RDT result, first dose, sample collection, antimalaria giving practice |
| `built_at` | build runtime | `now()` |

### 8.7 `chv_monthly_tfc_support_fact`

| column(s) | upstream source | lineage / expression |
| --- | --- | --- |
| `source_system` | constant | `'pivot'` |
| `source_table` | constant | `'pivot.fact_chv_monthly_data_tfc'` |
| `source_row_id` | TFC submission and target org unit | `'pivot.fact_chv_monthly_data_tfc:' || submission_uid || ':' || assigned_org_unit_uid` |
| `event_id`, `submission_uid`, `submission_serial`, `event_name`, `event_type`, `activity_uid`, `template_uid`, `activity_name`, `coordinator_team_uid`, `coordinator_team_code`, `coordinator_users`, `coordinator_assignment_uid`, `target_chv_org_unit_uid`, `target_chv_org_unit_code`, `target_chv_org_unit_name`, `target_source_district_name`, `target_source_governorate_name`, `start_time`, `created_at`, `updated_at`, `submission_creation_time`, `created_by_user` | `pivot.fact_chv_monthly_data_tfc` | direct fields, with coordinator aliases from assigned team/assignment columns |
| `target_chv_code_norm` | `assigned_org_unit_code` | strip non-digits; if digits start with `9`, remove one leading `9` |
| `target_current_chv_team_uid`, `target_current_chv_team_code`, `target_current_chv_team_name`, `target_current_roster_team_count`, `target_current_roster_assignment_count`, `target_current_roster_catchment_count`, `target_current_catchment_org_unit_codes`, `target_current_district_org_unit_codes`, `target_current_district_org_unit_names`, `target_current_roster_match_flag` | `chv_assignment_roster` grouped by `chv_code_current` | roster-by-code enrichment and match flag |
| `business_date` | `pivot.fact_chv_monthly_data_tfc.month` | parse when `YYYY-MM-DD` |
| `business_month` | `business_date` | `date_trunc('month', business_date)::date` |
| `business_date_source` | constant | `'form:month'` |
| `business_date_quality_flag` | source `month`, parsed date | `BLANK`, `UNPARSEABLE`, or `OK` |
| `business_date_start_day_diff` | `business_date`, `start_time` | `business_date - start_time::date` |
| `greg_year`, `greg_month`, `iso_year`, `iso_week_no`, `iso_week_start_date` | `dims.dim_calendar` | joined by `business_date` |
| `support_report_count` | constant | `1` per support fact row |
| `probable_cases`, `mrdt_tested_cases`, `pf_cases`, `pv_cases`, `mixed_cases`, `simple_malaria_cases_tfc`, `severe_malaria_cases_tfc`, `treated_cases_tfc`, `referred_cases_tfc`, `mrdt_opening_tfc`, `mrdt_received_tfc`, `mrdt_consumed_tfc`, `mrdt_discarded_tfc`, `mrdt_redistributed_tfc`, `mrdt_closing_tfc`, `mrdt_stockout_tfc`, `act_opening_tfc`, `act_received_tfc`, `act_consumed_tfc`, `act_discarded_tfc`, `act_redistributed_tfc`, `act_closing_tfc`, `act_stockout_tfc`, `lsm_educ_sessions`, `lsm_educ_beneficiaries`, `itns_usage_educ_sessions`, `itns_usage_educ_beneficiaries`, `malaria_transmission_educ_sessions`, `malaria_transmission_educ_beneficiaries` | `pivot.fact_chv_monthly_data_tfc` | direct metric fields |
| `confirmed_positive_cases` | `pf_cases`, `pv_cases`, `mixed_cases` | `COALESCE(pf_cases,0) + COALESCE(pv_cases,0) + COALESCE(mixed_cases,0)` |
| `education_sessions_total` | education session fields | `COALESCE(lsm_educ_sessions,0) + COALESCE(itns_usage_educ_sessions,0) + COALESCE(malaria_transmission_educ_sessions,0)` |
| `education_beneficiaries_total` | education beneficiary fields | `COALESCE(lsm_educ_beneficiaries,0) + COALESCE(itns_usage_educ_beneficiaries,0) + COALESCE(malaria_transmission_educ_beneficiaries,0)` |
| `built_at` | build runtime | `now()` |

### 8.8 `chv_hf_catchment_support_slice`

| column(s) | upstream source | lineage / expression |
| --- | --- | --- |
| `roster_source_table`, `hf_bridge_source_table`, `join_method` | constants | labels: roster table, HF bridge table, and `catchment_org_unit_code_to_ppc_code` |
| `slice_row_id` | roster assignment and bridge HF code | `assignment_scope_key || ':' || COALESCE(facility_code_resolved, 'UNMATCHED_HF')` |
| `activity_uid`, `assignment_scope_key`, `assignment_uid`, `assignment_code`, `assignment_status`, `assignment_deleted`, `assignment_active_flag`, `roster_active_flag`, `chv_team_uid`, `chv_team_code`, `chv_code_current`, `chv_team_disabled`, `catchment_org_unit_uid`, `catchment_org_unit_code`, `catchment_org_unit_name`, `catchment_org_unit_level`, `district_org_unit_uid`, `district_org_unit_code`, `district_org_unit_name`, `governorate_org_unit_uid`, `governorate_org_unit_code`, `governorate_org_unit_name`, `catchment_active_chv_assignment_count`, `catchment_many_active_chv_assignments_flag` | `chv_assignment_roster` | direct roster fields from assignment rows with non-null catchment |
| `bridge_ppc_code`, `hf_code`, `hf_code_source`, `hf_facility_match_ok`, `hf_name`, `hf_type`, `hf_owner`, `bridge_district_code`, `bridge_district_name`, `bridge_governorate_name`, `min_bridge_catchment_id`, `max_bridge_catchment_id`, `source_hf_codes`, `source_hf_code_links` | `surveillance_audit.hf_catchment_bridge` | deduplicated by `ppc_code`, `facility_code_resolved`; names/types/codes use min/string_agg rollups |
| `bridge_rows_collapsed_count`, `bridge_catchment_count` | HF bridge dedup CTE | count raw bridge rows and distinct catchment ids collapsed into the slice row |
| `ppc_facility_count`, `ppc_unresolved_facility_count`, `ppc_bridge_rows_collapsed_count` | HF bridge PPC summary | counts per `ppc_code` after bridge deduplication |
| `ppc_has_multiple_facilities_flag` | `ppc_facility_count` | relationship indicator: `ppc_facility_count > 1`; one catchment can validly have multiple serving HFs |
| `unmatched_chv_catchment_flag` | bridge join | `bridge_ppc_code is null`; bridge coverage observation for the CHV catchment |
| `district_code_mismatch_flag` | roster district and bridge district | true when both district codes exist and differ |
| `hf_match_status` | bridge and PPC flags | descriptive bridge status: `UNMATCHED_CHV_CATCHMENT`, `MATCHED_PPC_MULTIPLE_FACILITIES`, `MATCHED_UNRESOLVED_HF`, or `MATCHED_RESOLVED_HF`; the multiple-facility status is a relationship shape, not an error by itself |
| `built_at` | build runtime | `now()` |

### 8.9 `chv_admin_context`

| column(s) | upstream source | lineage / expression |
| --- | --- | --- |
| `chv_team_uid` | `chv_assignment_roster` | active roster CHV team key; one output row per `chv_team_uid` where `roster_active_flag` is true |
| `chv_team_code`, `chv_code_current`, `chv_team_name` | `chv_assignment_roster` | `min(...)` by CHV team |
| `chv_app_user_first_names` | `chv_assignment_roster.team_user_first_names` | first-name display text for the CHV team from `public.app_user.first_name`; multiple linked users remain visible with ` \| ` delimiter |
| `assignment_scope_count`, `catchment_count` | `chv_assignment_roster` | distinct active assignment scopes and catchment org units by CHV team |
| `admin_hf_relation_status` | HF evidence from `chv_hf_catchment_support_slice` | `CLEAN_ONE_HF`, `PARTIAL_HF_MATCH`, `MULTIPLE_HF_INFERRED`, `NO_HF_MATCH`, or `UNRESOLVED_HF` |
| `admin_hf_code`, `admin_hf_name`, `admin_hf_type`, `admin_hf_owner` | `chv_hf_catchment_support_slice` | populated only when active CHV evidence resolves to exactly one HF and no unmatched catchment rows |
| `inferred_hf_count`, `hf_evidence_catchment_count`, `unmatched_catchment_count` | `chv_hf_catchment_support_slice` | compact evidence counts by CHV team |
| `admin_hf_relation_source` | constant | `inferred_chv_catchment_hf` |
| `tfc_relation_status` | active TFC assignments | `CLEAN_ONE_TFC`, `MULTIPLE_TFC_INFERRED`, `NO_TFC_MATCH`, or `UNRESOLVED_TFC` |
| `tfc_team_uid`, `tfc_team_code`, `tfc_team_name`, `tfc_assignment_uid`, `tfc_target_org_unit_uid` | active TFC assignments in `public.assignment`, `public.team`, `public.org_unit` | populated only when the normalized TFC target CHV code resolves to one TFC team |
| `tfc_app_user_first_names` | `junction_relations.junction_team_user`, `public.app_user.first_name` for the inferred TFC team | first-name display text for the clean one-TFC team; multiple linked users remain visible with ` \| ` delimiter |
| `tfc_assignment_count`, `inferred_tfc_team_count` | active TFC assignment grouping | counts by normalized target CHV code |
| `tfc_relation_source` | constant | `inferred_tfc_assignment_target_chv_code` |
| `built_at` | build runtime | `now()` |

## 9. Maintenance Checklist

When any active build SQL changes:

1. Update this manual if a source, grain, key, join, or output column changes.
2. Re-run the matching check script.
3. Update [SURFACE_GUIDE.md](./SURFACE_GUIDE.md) if dashboard-facing table
   choice changes.
4. Update [dashboard_work_sequence_2026-06-29.md](./provenance/dashboard_work_sequence_2026-06-29.md)
   if Superset build order or saved datasets change.
5. Keep retired `chv_completeness_fact` and retired `chv_period_fact` out of
   current dashboard guidance unless a new approved wave reintroduces them.
