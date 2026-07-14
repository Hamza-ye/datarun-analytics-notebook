# Task 13 CHV Admin District Candidate Profile

Date: 2026-07-02

Profile script:

- [../32_profile_iccm_chv_admin_district_candidate.sql](/home/hamza/datarun_analytics/activities/iccm/scripts/32_profile_iccm_chv_admin_district_candidate.sql)

## Purpose

Validate whether legacy monthly CHV district evidence is stable enough to be the
candidate durable CHV admin-district authority for the ICCM/TFC/CHV MVP.

This profile keeps separate:

- CHV durable admin district.
- CHV current actor/team-position identity.
- CHV catchment/work-area assignment district.
- TFC target responsibility district.

## Legacy Monthly Stability

`iccm.chv_malaria_data` is internally stable for CHV district:

| measure | result |
| --- | ---: |
| legacy rows | 105,056 |
| legacy CHV codes | 2,450 |
| first period | 2018-05-01 |
| last period | 2025-10-01 |
| codes with exactly one legacy district | 2,450 |
| codes with multiple legacy districts | 0 |
| codes with missing legacy district | 0 |
| codes where district equals CHV-code prefix | 2,450 |
| codes where district differs from CHV-code prefix | 0 |
| codes with multiple name spellings | 50 |

The 50 anomalies are name spelling/name text variations. They are not district
instability.

The copied `public.chv_malaria_data` matches `iccm.chv_malaria_data` at this
profile grain:

| comparison | result |
| --- | ---: |
| `iccm` rows | 105,056 |
| `public` rows | 105,056 |
| `iccm` CHV codes | 2,450 |
| `public` CHV codes | 2,450 |
| keys only in `iccm` | 0 |
| keys only in `public` | 0 |
| key row-count mismatches | 0 |

## Current Platform Comparison

Current CHV teams against legacy:

| status | CHV teams |
| --- | ---: |
| legacy district matches CHV-team code prefix | 1,827 |
| current team not in legacy | 221 |

Current CHV catchment assignment rows against legacy:

| status | scope rows | CHV teams |
| --- | ---: | ---: |
| assignment district matches legacy | 2,402 | 1,804 |
| no legacy admin district | 237 | 198 |
| assignment district differs from legacy | 27 | 26 |

Interpretation:

- Legacy district plus CHV-code prefix is stable for historical/current overlap.
- Assignment district is useful work-area/catchment evidence.
- Assignment district should remain warning/evidence when it conflicts with
  legacy/code-prefix admin district.
- Platform-only CHVs are expected new/post-legacy identities. Their code prefix
  should be treated as admin-district candidate evidence until a curated CHV
  registry exists.

## TFC Target Comparison

TFC target rows against legacy admin district:

| status | authority status | target rows |
| --- | --- | ---: |
| target district matches legacy | `valid` | 1,471 |
| target not in legacy | `valid` | 193 |
| target not in legacy | `unresolved` | 18 |
| target district matches legacy | `valid_with_warning` | 14 |
| target not in legacy | `valid_with_warning` | 1 |
| target district matches legacy | `unresolved` | 1 |
| target district differs from legacy | `valid` | 1 |

The single target-vs-legacy district mismatch is:

| CHV code | target OU code | target district | legacy district | TFC team | bridge status |
| --- | --- | --- | --- | --- | --- |
| `231022` | `9231022` | `2309` Al Haymah Al Kharijiyah | `2310` Manakhah | `9230900` | `valid` |

This confirms the need to keep TFC target responsibility separate from CHV
admin district. The TFC relationship may still be valid operationally while the
CHV admin district remains the legacy/code-prefix value.

## MVP Policy Implication

Candidate durable admin-district rule for the next MVP build:

1. If a CHV code exists in legacy monthly data, use the legacy district as the
   candidate durable admin district.
2. If a CHV is current-platform-only, use the CHV-code prefix as candidate admin
   district, provided it resolves to a district org unit.
3. Keep assignment district as catchment/work-area scope evidence.
4. Keep assignment-vs-admin mismatches as `valid_with_warning`, not blockers.
5. Keep TFC target district as TFC target-scope evidence, not CHV admin truth.

## Questions for Hamza

None for this pass. The remaining work is implementation order, not a blocked
domain decision.
