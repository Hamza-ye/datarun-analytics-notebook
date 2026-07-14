# Canonical Surface Review Register

Date: 2026-06-28

Current status: this register is historical review context. It supports the
structural decision to keep district aggregate marts, but it does not establish
current dashboard readiness. Source metric extraction is now accepted, rebuilt,
and validated; EPI status remains provisional and is not a decision-facing
dashboard input.

Purpose: list current surfaces or columns that should be reviewed before final
dashboard lock. This is not a removal list by default. Each item states whether
it conflicts with the current modeling policy and what action is recommended.

## Modeling Policy

Historical correction: this register originally used loose wording that tied
the HF-period fact too closely to catchments. The current contract is HF-period
cases with catchment/PPC-aware denominator allocation only; cases are not
assigned directly to catchments.

- The durable analytical base is HF-period.
- District-period and district-year facts are aggregate marts for reporting,
  performance, and EPI/status logic.
- Aggregate marts must reconcile back to the HF-period base and must not replace
  the low-grain case base.
- Analytical facts should preserve additive numerators and denominators.
- Public-facing rates should usually be defined in Superset metrics or thin BI
  views using ratio-of-sums.
- Do not keep permanent same-grain analytical duplicates where the only real
  difference is old source labels versus readable labels. Collapse that into
  one clean canonical fact.

## Items

| item | status | conflict | recommendation |
| --- | --- | --- | --- |
| `surveillance.malaria_district_period_fact` | keep | no | Valid aggregate mart. It adds stable district-period grain, denominator quality rollups, validation checkpoints, and faster district maps/trends. It does not replace the HF-period base. |
| `surveillance.malaria_district_year_fact` | keep | no | Valid annual district aggregate mart. It adds annual reporting grain, period coverage fields, and one annual denominator per district-year. It does not replace the HF-period base. Current EPI use remains provisional. |
| Previous `surveillance.malaria_hf_period_semantic_fact` | remove | yes | Same grain and row set as `surveillance.malaria_hf_period_fact`; it only existed because naming evolved. Removed from the active model. `surveillance.malaria_hf_period_fact` is now the readable canonical HF-period fact. |
| Hardcoded scaled incidence columns in `surveillance.malaria_district_period_fact` | review | partial | Columns such as `confirmed_cases_per_capita`, `confirmed_cases_per_1k_population`, and `confirmed_cases_per_100k_population` are useful for parity/testing but should move to Superset metrics or thin BI views before final dashboard lock. |
| Hardcoded scaled incidence columns in `surveillance.malaria_district_year_fact` | review | partial | Same issue as district-period. Keep additive `confirmed_cases` and `district_population_year`; define display scales in BI metrics/views. |
| Row-level positivity/CFR ratios in existing facts | review | partial | Ratios can be useful for QA, but final dashboards should prefer ratio-of-sums metrics from additive numerator and denominator columns. |

## Current Decision

Keep the district aggregate lane.

Reason:

- It does not replace the low-grain case base.
- It provides tested, reusable, performant reporting contracts.
- It provides natural inputs for district maps, annual summaries, and EPI/status
  classification.
- It keeps quality and denominator coverage fields visible at the reporting
  grain.

Do not add new hardcoded scaled rate columns to analytical facts. Keep numerators
and denominators in analytical facts and define display rates later in Superset
or BI views.

## Duplicate Fact Assessment

Current `surveillance` objects do not contain another permanent same-grain
analytical duplicate like the removed HF semantic table.

- `surveillance_audit.malaria_period_source` is allowed: it is the source-normalized
  substrate built from `external` cases, not a dashboard fact.
- `surveillance.malaria_hf_period_fact` is the single low-grain analytical
  fact.
- `surveillance.malaria_district_period_fact` is allowed: it changes grain to
  district-period and is an aggregate mart.
- `surveillance.malaria_district_year_fact` is allowed: it changes grain to
  district-year and is an aggregate mart.
- QA/unmatched/synthetic tables are allowed because they are audit helpers, not
  analytical duplicates.
