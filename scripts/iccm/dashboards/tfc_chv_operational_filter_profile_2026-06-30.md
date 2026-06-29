# TFC To CHV Operational Filter Profile

Date: 2026-06-30

Purpose: validate whether monthly TFC target CHVs can be used later as an
operational scope filter for CHV-canonical monthly coverage, without using TFC
values as CHV metrics.

## Rule

TFC must not be joined to CHV coverage as a metric lane in the first dashboard.
Governorate, district, catchment, CHV code, and CHV team filters are already
available from the CHV coverage and roster surfaces. TFC is only relevant here
if a later dashboard needs coordinator/target-CHV scope filtering.

If used later as an operational filter, use a distinct target scope map such as:

```text
business_month x target_current_chv_team_uid x coordinator_team_uid
```

Then filter CHV monthly coverage by `reporting_month` and `chv_team_uid`.
Do not join TFC report rows directly to CHV coverage rows, because a CHV team can
have multiple assignment/catchment rows in CHV completeness.

## Current Validation Snapshot

Read-only profile against:

- `iccm_work.chv_monthly_tfc_support_fact`
- `iccm_work.chv_completeness_fact`

Findings:

| check | result |
| --- | ---: |
| TFC target CHV-month rows | 1,237 |
| distinct TFC target CHV codes | 332 |
| target CHV-months with current roster match flag | 1,237 |
| target CHV-months with current target CHV team UID | 1,237 |
| target CHV-months matched to case coverage by team UID/month | 1,204 |
| target CHV-months matched to case coverage by CHV code/month | 1,204 |
| target CHV-months unmatched to in-scope case coverage | 33 |
| target CHV-months with multiple current CHV teams by code | 0 |
| target CHV-months with multiple coordinators | 0 |
| target CHV-months with multiple TFC reports | 3 |
| target CHV-months with multiple current assignments/catchments | 478 |
| matched target CHV-months whose CHV team has multiple coverage assignment scopes | 366 |

The 33 unmatched target CHV-month rows were all in January 2026:

| month | TFC target CHV-months | matched to in-scope coverage | unmatched |
| --- | ---: | ---: | ---: |
| 2026-01-01 | 290 | 257 | 33 |
| 2026-02-01 | 246 | 246 | 0 |
| 2026-03-01 | 228 | 228 | 0 |
| 2026-04-01 | 254 | 254 | 0 |
| 2026-05-01 | 219 | 219 | 0 |

Interpretation:

- The TFC target CHV to current CHV team mapping is usable as a filter-only
  scope for months where the target CHV has in-scope CHV coverage rows.
- A filter based on TFC target CHV team will not provide assignment/catchment
  specificity by itself. CHV coverage must supply the assignment and catchment
  rows after the filter is applied.
- January has startup/scope gaps. A TFC scope filter should retain a visible
  unmatched count if used for that month.
- The filter must use distinct target CHV-month/team rows to avoid duplication
  from repeated TFC submissions.

## Suggested Later Filter Shape

Use TFC only to build filter dimensions such as:

- `has_tfc_scope_for_month`
- `tfc_coordinator_team_uid`
- `tfc_coordinator_team_code`
- `tfc_target_chv_code_norm`

Apply those fields to a CHV monthly coverage dataset through a semi-join or
pre-aggregated scope map. Do not add TFC case, stock, treatment, referral, or
education metrics to the first CHV completeness dashboard.
