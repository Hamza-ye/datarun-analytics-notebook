# Task 14 CHV Admin District Input

Date: 2026-07-02

Created object:

- `iccm_work.iccm_chv_admin_district_input`

Scripts:

- [../33_build_iccm_chv_admin_district_input.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/33_build_iccm_chv_admin_district_input.sql)
- [../34_check_iccm_chv_admin_district_input.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/34_check_iccm_chv_admin_district_input.sql)

## Purpose

Create the MVP candidate CHV admin-district input without mixing admin identity,
catchment scope, TFC target responsibility, or observed work.

Grain:

- one CHV code known from at least one of:
  - legacy monthly `iccm.chv_malaria_data`;
  - current CHV team-position scope input;
  - current TFC target org-unit authority input.

## Policy

Candidate durable admin district:

1. Use legacy monthly district when the CHV code exists in legacy.
2. Otherwise use the CHV-code prefix for current platform-only and TFC
   target-only planned/new CHVs.
3. Resolve the candidate district to a level-3 `public.org_unit`.
4. Keep CHV catchment assignment district as work-area evidence.
5. Keep TFC target district as responsibility/target evidence.
6. Do not create a current CHV actor identity from a target-only org unit.

## Check Results

Source coverage:

| measure | count |
| --- | ---: |
| rows / CHV codes | 2,689 |
| legacy codes | 2,450 |
| current CHV team-position codes | 2,048 |
| TFC target codes | 1,699 |
| TFC target-only codes | 19 |

Status:

| admin status | quality | CHV codes |
| --- | --- | ---: |
| `valid` | `valid` | 2,643 |
| `valid_with_warning` | `valid_with_warning_assignment_district_mismatch` | 26 |
| `valid_with_warning` | `valid_with_warning_target_only_identity` | 19 |
| `valid_with_warning` | `valid_with_warning_assignment_and_tfc_target_district_mismatch` | 1 |

No rows are currently `unresolved` or `ambiguous`.

Invariant checks:

| check | issues |
| --- | ---: |
| duplicate admin input key | 0 |
| duplicate CHV code | 0 |
| unstable legacy district | 0 |
| legacy district/code-prefix mismatch | 0 |
| missing candidate admin district code | 0 |
| candidate district not found as level-3 platform org unit | 0 |
| target-only row without warning status | 0 |

Mismatch evidence:

| measure | count |
| --- | ---: |
| CHV codes with assignment-district mismatch | 27 |
| assignment-district mismatch rows | 28 |
| CHV codes with TFC target-district mismatch | 1 |
| TFC target-district mismatch rows | 1 |
| CHV codes with multiple assignment districts | 9 |
| CHV codes with multiple TFC target districts | 0 |

## Target-Only Behavior

The 19 target-only rows remain visible but not current CHV actor identities:

- `171927` uses legacy monthly district `1719` and remains target-only.
- The other 18 use CHV-code prefix as planned/new durable identity evidence and
  remain target-only until a current CHV team or registry bridge exists.

These rows may support TFC target responsibility review. They should not join
to CHV observed-work facts through guessed name/district/code inference.

## Questions for Hamza

None for this pass.
