# Task 15 Observed Work Overlay

Date: 2026-07-02

Created object:

- `iccm_work.iccm_observed_work_overlay`

Scripts:

- [../35_build_iccm_observed_work_overlay.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/35_build_iccm_observed_work_overlay.sql)
- [../36_check_iccm_observed_work_overlay.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/36_check_iccm_observed_work_overlay.sql)

## Purpose

Build the ICCM second-slice observed-work overlay under
[PLATFORM_CANONICAL_SOURCE_CONTRACT.md](/home/hamza/datarun_analytics/upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md).

The overlay uses:

- `public.events` for active root/detail event lineage.
- `public.tall_canonical` for canonical projection presence/counts.
- `public.data_submission` only for active state and submission header context.
- `public.data_template` / `public.activity` for template/activity labels.

It does not use pivots and does not parse `data_submission.form_data`.

Current reconciliation note: the overlay also joins CHV scope, TFC authority,
and CHV admin-district candidates. Those joins are checked MVP context, but
they are not part of a durable observed-extraction contract.

## Grain

One active root event per active submission for:

| lane | activity | templates |
| --- | --- | --- |
| direct CHV observed work | `chvsreports` | `iccm_awarness_sessions`, `iccm_cases_register`, `iccm_stock_consumption` |
| TFC monthly support observation | `chvs_monthly_reports_tfc` | `chv_monthly_data_tfc` |

Repeat/detail events and tall rows are counted as projection evidence. This is
not a business-metric fact.

## Result

| measure | count |
| --- | ---: |
| overlay rows / root events / submissions | 7,204 |
| direct CHV observed rows | 5,902 |
| TFC monthly support rows | 1,302 |
| direct CHV actor teams observed | 237 |
| bridged TFC target CHV teams observed | 334 |

Counts by lane:

| lane | work type | rows | status |
| --- | --- | ---: | --- |
| direct CHV | awareness | 1,248 | `valid` |
| direct CHV | awareness | 4 | `valid_with_warning_assignment_district_mismatch` |
| direct CHV | case register | 4,154 | `valid` |
| direct CHV | case register | 51 | `valid_with_warning_assignment_district_mismatch` |
| direct CHV | stock consumption | 441 | `valid` |
| direct CHV | stock consumption | 4 | `valid_with_warning_assignment_district_mismatch` |
| TFC monthly support | monthly report | 1,297 | `valid` |
| TFC monthly support | monthly report | 5 | `valid_with_warning_chv_multiple_assignment_districts` |

Projection gaps:

| lane | work type | active submissions | with active root event | without active root event |
| --- | --- | ---: | ---: | ---: |
| direct CHV | awareness | 1,255 | 1,252 | 3 |
| direct CHV | case register | 4,212 | 4,205 | 7 |
| direct CHV | stock consumption | 446 | 445 | 1 |
| TFC monthly support | monthly report | 1,302 | 1,302 | 0 |

The overlay includes only active root events. The 11 active CHV submissions
without active root events remain projection gaps, not observed facts.

## Identity Join Policy

Direct CHV observed work joins only through current CHV actor identity:

```text
data_submission.team_uid
-> iccm_chv_scope_input.chv_team_uid
-> iccm_chv_admin_district_input where current_chv_team_count is present
```

TFC target context stays separate:

```text
TFC submission assignment_uid
-> iccm_tfc_chv_authority_input
-> target_chv_* context columns
```

The overlay does not create observed CHV work from TFC target-only org units.

Invariant checks:

| check | issues |
| --- | ---: |
| duplicate overlay key | 0 |
| duplicate root event | 0 |
| rows without active tall values | 0 |
| direct rows without current CHV actor | 0 |
| direct rows joined to target-only identity | 0 |
| direct rows with TFC target columns populated | 0 |
| TFC rows with observed CHV actor columns populated | 0 |
| TFC rows without authority input | 0 |

## Interpretation

The observed overlay passes the current MVP separation test:

- observed work comes from active canonical projections;
- direct CHV observed work uses current CHV actor identity only;
- planned CHV catchment scope is context, not denominator truth;
- TFC target responsibility is context, not direct CHV observed work;
- assignment/admin mismatches stay visible as warnings.

Layer reconciliation still needs to settle whether these reference/context
columns remain in an overlay, move behind projection boundaries, or are
demoted from the observed-work contract before downstream ICCM analytics or
stock/product work.

## Questions for Hamza

None for this pass.
