# Malaria Period Source Build

Date: 2026-06-28

Current status: this note is historical build context. Its parity checks prove
the June build was internally consistent with inherited behavior; they do not
prove the pre-2023 source metric extraction rule. Use
[`malaria_source_semantics_profile_2026-07-05.md`](malaria_source_semantics_profile_2026-07-05.md) for current source-semantics
evidence.
The population allocation range noted here was also historical; the accepted
denominator range was expanded to `2018-2026` on 2026-07-07.

## Purpose

Move the active malaria source-normalization logic from the old analytics MV
into the canonical `surveillance` schema.

Case source tables remain:

- `external.malaria_data_pre_2023`
- `external.malaria_data_post_2023`

Canonical normalized table:

- `surveillance_audit.malaria_period_source`

Post-2023 QA/support tables:

- `surveillance_audit.malaria_post_facility_bridge`
- `surveillance_audit.malaria_post_unmatched_rows`
- `surveillance_audit.malaria_post_unmatched_district_summary`
- `surveillance_audit.malaria_post_synthetic_facility_surface`

## Build Result

| object | rows |
| --- | ---: |
| `surveillance_audit.malaria_post_facility_bridge` | 207,524 |
| `surveillance_audit.malaria_period_source` | 479,751 |
| `surveillance_audit.malaria_post_unmatched_rows` | 7,863 |
| `surveillance_audit.malaria_post_unmatched_district_summary` | 81 |
| `surveillance_audit.malaria_post_synthetic_facility_surface` | 219 |

The downstream `surveillance.malaria_hf_period_fact` was rebuilt from
`surveillance_audit.malaria_period_source` and now also has `479,751` rows.

## Historical Validation

[`08_check_malaria_period_source.sql`](../scripts/08_check_malaria_period_source.sql):

- duplicate source grain: PASS, `0`.
- post external parity for 2024, 2025, and 2026: PASS.
- post facility bridge profile:
  - `207,524` bridge rows.
  - `199,661` matched rows.
  - `7,863` synthetic rows.
- current 2026 imported coverage: weeks `1..24`, `40,209` rows.

[`03_check_surveillance_canonical.sql`](../scripts/03_check_surveillance_canonical.sql):

- `surveillance_audit.malaria_period_source`: `479,751` rows.
- `surveillance.malaria_hf_period_fact`: `479,751` rows.
- fact/source yearly metric parity: PASS for all years. This is internal parity
  with the then-current source build, not proof that the pre-2023 source metric
  extraction was correct.
- population allocation reconciliation: PASS for `2020..2026`.

## Important Interpretation

The old `analytics.mv_malaria_post_pre_2023_wide` had `468,789` rows and stops
earlier in 2026. It is now treated as historical/parity context, not an active
source.

The 2026 post data is not assumed complete. The canonical source reflects the
current imported snapshot in `external.malaria_data_post_2023`; future imports
will be picked up by rerunning:

```bash
activities/surveillance/refresh_surveillance_canonical.sh
```
