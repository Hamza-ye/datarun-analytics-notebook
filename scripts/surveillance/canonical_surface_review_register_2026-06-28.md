# Canonical Surface Review Register

Date: 2026-06-28

Purpose: list current surfaces or columns that should be reviewed before final
dashboard lock. This is not a removal list by default. Each item states whether
it conflicts with the current modeling policy and what action is recommended.

## Modeling Policy

- The durable analytical base is HF-period/catchment-aware.
- District-period and district-year facts are aggregate marts for reporting,
  performance, and EPI/status logic.
- Aggregate marts must reconcile back to the HF-period base and must not become
  the source of truth.
- Canonical facts should preserve additive numerators and denominators.
- Public-facing rates should usually be defined in Superset metrics or thin BI
  views using ratio-of-sums.

## Items

| item | status | conflict | recommendation |
| --- | --- | --- | --- |
| `surveillance.malaria_district_period_fact` | keep | no | Valid aggregate mart. It adds stable district-period grain, denominator quality rollups, validation checkpoints, and faster district maps/trends. It does not replace the HF-period base. |
| `surveillance.malaria_district_year_fact` | keep | no | Valid annual district aggregate mart. It adds annual dashboard and EPI/status input grain, period coverage fields, and one annual denominator per district-year. It does not replace the HF-period base. |
| Hardcoded scaled incidence columns in `surveillance.malaria_district_period_fact` | review | partial | Columns such as `confirmed_cases_per_capita`, `confirmed_cases_per_1k_population`, and `confirmed_cases_per_100k_population` are useful for parity/testing but should move to Superset metrics or thin BI views before final dashboard lock. |
| Hardcoded scaled incidence columns in `surveillance.malaria_district_year_fact` | review | partial | Same issue as district-period. Keep additive `confirmed_cases` and `district_population_year`; define display scales in BI metrics/views. |
| Hardcoded scaled HF rate columns in `surveillance.malaria_hf_period_fact` | review | partial | This lineage table still has `confirmed_per_capita_hf_pop_year`, `confirmed_per_100k_hf_pop_year`, `admissions_per_100k_hf_pop_year`, and `deaths_per_100k_hf_pop_year`. Do not expand these into new semantic facts. Review before final BI exposure. |
| Row-level positivity/CFR ratios in existing facts | review | partial | Ratios can be useful for QA, but final dashboards should prefer ratio-of-sums metrics from additive numerator and denominator columns. |

## Current Decision

Keep the district aggregate lane.

Reason:

- It does not create a new source of truth.
- It provides tested, reusable, performant reporting contracts.
- It provides natural inputs for district maps, annual summaries, and EPI/status
  classification.
- It keeps quality and denominator coverage fields visible at the reporting
  grain.

Do not add new hardcoded scaled rate columns to new semantic facts. Keep
numerators and denominators in canonical facts and define display rates later in
Superset or BI views.

