# ICCM Dashboard Database Surface Contract

Date: 2026-07-06
Status: active boundary for the next ICCM database and dashboard work.

This contract defines the minimal database surface that may feed the resumed
ICCM dashboard path. It is written before rebuilding or splitting the current
observed overlay so implementation does not inherit the old `chv_*`, pivot, or
legacy Superset shape by accident.

## Purpose

The first accepted ICCM dashboard surface must support management-facing
service and source/scope review without mixing layer roles:

- observed submissions and submitted values come from the platform canonical
  source path.
- CHV scope, TFC responsibility, and admin district are reference/context
  relationships, not observed facts.
- BI datasets consume accepted current-path database surfaces only.
- old `iccm_work.chv_*`, pivot-derived marts, and legacy Superset assets are
  not inputs to the resumed path.

## Authority And Evidence

Authoritative contracts:

- [../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md](../../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
- [../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md](../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md)
- [README.md](README.md)

Current readiness evidence:

- [provenance/iccm_dashboard_readiness_review_2026-07-06.md](provenance/iccm_dashboard_readiness_review_2026-07-06.md)

The readiness review is evidence, not a contract. This file is the boundary for
the next implementation pass.

## Accepted Source Inputs

| role | source | allowed use |
| --- | --- | --- |
| observed participation and submitted values | active `public.data_submission`, `public.events`, and `public.tall_canonical` under the platform canonical source contract | source-faithful rows, period, template/activity, actor/team lineage, and submitted metric values |
| CHV scope/reference candidate | `iccm_work.iccm_chv_scope_input` after rebuild/check | CHV team-position identity, active assignment/catchment scope, and assignment warning context |
| TFC target responsibility candidate | `iccm_work.iccm_tfc_chv_authority_input` after rebuild/check | TFC-to-target-CHV responsibility context and unresolved target review |
| CHV admin district candidate | `iccm_work.iccm_chv_admin_district_input` after rebuild/check | CHV admin district context and warning status |

The reference candidates may be used to build dashboard context projections only
after their current checks pass. They do not become observed-work authority.

## Excluded Inputs

These are not valid inputs for the resumed ICCM dashboard path:

- removed `iccm_work.chv_*` surfaces.
- archived pre-upstream-contract SQL and dashboard notes.
- `pivot` outputs, unless a future contract explicitly reselects one as a
  current candidate input.
- legacy Superset datasets, charts, and dashboards.
- any surface that hides its observed source, source keys, template/activity
  filters, or reference/context join source.

If new work appears to need an excluded input, stop and fix the current source
path or contract instead of reviving the old surface.

## First Database Surfaces

Build the first current-path ICCM dashboard surface in this order. Use these
work-schema names unless source profiling proves the stated grain is wrong.

| surface role | work-schema name | grain | rule |
| --- | --- | --- | --- |
| observed participation | `iccm_observed_participation` | one active root event or submitted work item, preserving submission/event/tall lineage | Carries source-faithful observed work only. It must not own CHV scope, TFC responsibility, admin district, denominator, or completeness meaning. |
| observed context projection | `iccm_observed_participation_context` | same observed grain as participation, with checked reference/context columns joined | May carry CHV scope, TFC target, and admin-district context with quality statuses. Context columns must name their source candidate. |
| service metric period candidate | `iccm_service_metric_period` | CHV/team and period, with template/work-type dimensions as needed | Aggregates submitted service values from the observed source path. The first accepted build exposes direct awareness and case-register metrics only; stock-consumption requires a separate accepted extension. |
| TFC monthly support metric period candidate | `iccm_tfc_monthly_support_metric_period` | TFC target CHV and report month | Aggregates TFC-submitted monthly support values for reconciliation/QA. It must label values as TFC-reported and must not replace direct CHV service metrics. |
| CHV/TFC monthly comparison candidate | `iccm_chv_tfc_monthly_service_comparison` | CHV and month where either direct CHV service or TFC monthly support exists | Places direct CHV monthly rollups beside TFC-reported monthly support values. It is source comparison/QA only, not a single source of truth or completeness/readiness surface. |
| source/scope QA surface | `iccm_scope_quality_summary` | CHV and reporting month from the accepted visibility month set | Supports no-source row visibility, missing TFC responsibility review, unresolved/warning context, freshness, current app activity, and mismatch review. It is QA/supporting context, not a service metric fact or final completeness/readiness surface. |

Names are intentionally descriptive, not authoritative. Do not use `canonical`,
`official`, `final`, or broad `fact` names until the surface role and grain are
accepted by contract and checks.

## Direct CHV Service Metric Period Decision

The first `iccm_service_metric_period` build is accepted for direct CHV
awareness and case-register service values only.

Accepted rules:

- Source rows are direct CHV observed context rows from
  `iccm_observed_participation_context`.
- Metric period comes from submitted activity-date fields:
  - awareness: `sessiondate`.
  - case register: `visitdate`.
- Entry/submission timestamps are retained as freshness/QA context. A submitted
  service date before entry time is not a warning by itself because delayed
  CHV entry is a normal operational condition. Missing, unparseable, or future
  activity dates must be exposed through status or diagnostic columns.
- TFC responsibility may be carried as filterable context from
  `iccm_tfc_chv_authority_input` when a current target relationship exists.
  It must remain responsibility context, not a TFC-submitted service value.
- Unresolved and warning states must be exposed through status columns.
  Missing TFC responsibility is a management/QA signal; it does not invalidate
  the direct CHV service value.
- The service metric surface may aggregate valid and warning direct CHV rows
  to CHV/context/day. Weekly, monthly, district, TFC, and national dashboard
  rollups must be additive sums from that lowest service grain.

Excluded from this first service metric period build:

- direct stock-consumption metrics.
- TFC monthly report values.
- reporting completeness/readiness.
- stock ledger/custody status.
- population, incidence, or denominator-based metrics.

TFC monthly reports stay available as support/reconciliation evidence. A later
surface may compare direct CHV service rows to TFC monthly aggregates, but it
must keep the two source roles labelled separately.

## First Dashboard Scope

The first management-facing ICCM dashboard may use:

- direct CHV service submissions from accepted current-path service metric
  surfaces after source/value profiling confirms the metric fields.
- awareness and case-register measures from `iccm_service_metric_period`.
  Stock-consumption measures are excluded until their direct source fields are
  rebuilt through a separate accepted stock/service boundary.
- CHV/team, period, work type, template, admin district, assignment/catchment,
  and TFC target context from accepted current-path projections.
- warning and unresolved counts as dashboard filters or QA tables.

The first dashboard must not claim:

- reporting completeness/readiness.
- stock ledger/custody status.
- CHV-HF catchment support grouping.
- supervision-visit performance.
- population, incidence, or denominator-based metrics.

Those concerns need separate contracts or explicit extensions after this
surface is rebuilt and checked.

## TFC Monthly Reports

TFC monthly reports are supporting/reconciliation submissions. They can be
included in observed participation and QA counts, but they do not replace direct
CHV submitted service rows for CHV-level service metrics.

If a metric uses TFC monthly report values, the metric must label that source
clearly and keep it separate from direct CHV-submitted values.

The first accepted TFC monthly support metric surface is
`iccm_tfc_monthly_support_metric_period`.

Accepted rules:

- Source rows are TFC monthly support rows from
  `iccm_observed_participation_context`.
- Metric period comes from the submitted `month` field and is normalized to
  month start/end dates.
- Output values must be named as TFC-reported support values.
- Target CHV, TFC team, target district, and target admin context must remain
  filterable.
- Warnings and unresolved target/context states must stay visible as status
  columns.

Excluded from this TFC support metric surface:

- direct CHV-submitted service values.
- claims of reporting completeness/readiness.
- stock ledger/custody interpretation.
- denominator, population, or incidence metrics.

The current comparison surface joins direct CHV monthly rollups to TFC monthly
support values by target CHV and month. It labels the result as source
comparison/reconciliation rather than a single source of truth.

## CHV/TFC Monthly Source Comparison

`iccm_chv_tfc_monthly_service_comparison` may compare:

- direct CHV monthly rollups from `iccm_service_metric_period`.
- TFC-reported monthly support values from
  `iccm_tfc_monthly_support_metric_period`.

Accepted rules:

- Grain is one CHV/month row when either source has an observed/reporting row.
- Join key is checked CHV code/team context and report month.
- Output must preserve source presence:
  - both sources present.
  - direct CHV only.
  - TFC monthly only.
- Comparable deltas may be exposed for case rows/probable cases, tested,
  positives, treated, referred, and awareness/education volume.
- TFC-reported RDT/ACT support values may be carried as TFC-only context
  because direct stock-consumption is not accepted in the direct service
  surface.
- Missing one side is a comparison/QA signal, not proof of non-reporting by
  the full target list.

Excluded from this comparison surface:

- target-list reporting completeness/readiness.
- generated rows for CHVs with neither direct CHV nor TFC monthly source.
- stock ledger/custody interpretation.
- denominator, population, or incidence metrics.

Management questions about all targeted CHVs not reporting, TFC responsibility
missing, or CHVs with no observed source rows belong in the separate
`iccm_scope_quality_summary` / reporting visibility surface.

Current implementation:

- build SQL:
  [49_build_iccm_chv_tfc_monthly_service_comparison.sql](scripts/49_build_iccm_chv_tfc_monthly_service_comparison.sql)
- check SQL:
  [50_check_iccm_chv_tfc_monthly_service_comparison.sql](scripts/50_check_iccm_chv_tfc_monthly_service_comparison.sql)
- checked row count: 1,830 CHV/month comparison rows.
- source preservation checks: direct CHV and TFC monthly totals both preserve
  their accepted source totals with zero deltas.
- two direct-service rows have no service period and are therefore reported by
  checks as not month-comparable, not assigned to a synthetic month.

## Scope Quality / Reporting Visibility

`iccm_scope_quality_summary` may answer management visibility questions such as:

- which CHVs have no observed source row for a reporting month.
- which CHVs have direct CHV service rows, TFC monthly rows, both, or neither.
- which current CHV scope rows have no checked TFC responsibility.
- how these states group by TFC, district, and CHV.

Accepted rules:

- Target universe is the union of current CHV scope, current TFC target
  responsibility, and CHV keys already observed in the accepted comparison
  surface.
- Reporting months come from observed months present in
  `iccm_chv_tfc_monthly_service_comparison`. This is a visibility month set,
  not a final due-calendar contract.
- Grain is one CHV/reporting-month visibility row.
- Source presence values must come from the accepted comparison surface where a
  source row exists; generated no-source rows must be labelled explicitly.
- TFC responsibility status must come from
  `iccm_tfc_chv_authority_input`, not from old `chv_*` tables or dashboard
  assets.
- CHV scope and assignment context must come from `iccm_chv_scope_input`.
- CHV admin district context may come from `iccm_chv_admin_district_input` and
  must remain admin/context evidence, not service-area truth.

Excluded from this visibility surface:

- final reporting completeness/readiness.
- an official reporting calendar or deadline policy.
- stock ledger/custody interpretation.
- denominators, population, or incidence metrics.
- old `chv_*`, pivot, or legacy Superset surfaces.

This surface may be used for urgent management monitoring because it exposes
scope gaps and no-source rows honestly. A future completeness/readiness
contract can replace or refine its month policy, but it must not silently
reinterpret these rows as final completeness facts.

Current implementation:

- build SQL:
  [51_build_iccm_scope_quality_summary.sql](scripts/51_build_iccm_scope_quality_summary.sql)
- check SQL:
  [52_check_iccm_scope_quality_summary.sql](scripts/52_check_iccm_scope_quality_summary.sql)
- checked row count: 20,670 CHV/month visibility rows.
- checked CHV keys: 2,067 across 10 observed months, 2,048 current CHV teams,
  71 TFC teams, and 74 districts.
- source preservation checks: all rows and totals from
  `iccm_chv_tfc_monthly_service_comparison` preserve with zero deltas.
- shape, flag, and app-activity invariants: zero issues.

Accepted app activity extension:

- `public.user_last_seen` is accepted as current app interaction/adoption
  evidence inside `iccm_scope_quality_summary`.
- Join path:
  `junction_relations.junction_team_user.user_id -> public.team.id -> public.team.uid`, with
  `public.user_last_seen.user_id` used to determine whether assigned users have
  ever interacted with the app and when they were last seen.
- `iccm_scope_quality_summary.visibility_chv_team_uid` matched
  `public.team.uid` for all 2,048 current-scope CHV teams checked.
- Current-scope check result:
  - 1,718 CHVs had assigned users that had never appeared in
    `public.user_last_seen`.
  - 255 CHVs had users seen before the last 30 days.
  - 74 CHVs had users seen in the last 30 days.
  - 1 CHV had no assigned user.
- App activity columns use the snapshot policy
  `current_user_last_seen_snapshot`. They are current app-adoption context
  repeated on CHV/month visibility rows; they are not historical service
  reporting truth, final completeness/readiness, or proof of clinical
  non-reporting.
- Assigned app-user counts are setup context only. They must not be treated as
  proof that a CHV is operationally active or reporting.

## BI Consumption Rule

Superset datasets must be created only from accepted current-path database
surfaces. A BI dataset may be built after:

1. the source SQL build exists.
2. the matching check SQL passes.
3. row counts reconcile to active platform source rows for the named
   activity/template scope.
4. warnings/unresolved rows are exposed as filterable status columns, not hidden
   by joins.
5. the dataset description states the grain, source role, and excluded uses.

Old ICCM Superset assets are not migration targets. They may be left untouched
while new current-path datasets are created.

## Definition Of Done Before Dashboarding

Before creating dashboard datasets, the database pass must show:

- active platform source filters are stated in SQL and documentation.
- observed rows preserve submission, event/root-event, template/activity, team,
  and source value lineage.
- reference/context joins preserve source quality statuses and do not drop
  unresolved rows silently.
- duplicate-grain checks pass for each accepted surface.
- freshness gaps are either resolved by rebuild or reported by a check query.
- metric mappings identify the exact canonical field names or item names used.
- excluded concerns remain excluded rather than partially rebuilt under new
  names.

If profiling contradicts this boundary, stop and report the contradiction
before continuing SQL implementation.
