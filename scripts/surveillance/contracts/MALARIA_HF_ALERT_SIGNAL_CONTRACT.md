# Malaria HF Alert Signal Contract

Status: accepted for program triage and dashboard review.

This contract defines the first health-facility alert signal surface for routine
malaria control monitoring. It provides an interpretable signal for management
review and staff follow-up. It is the accepted HF-period threshold signal. It
does not settle district EPI/status labels or external declaration workflows;
those must consume or extend accepted signal/fact surfaces rather than duplicate
their logic.

## Scope

The HF alert signal covers:

- current-scope health facilities in the routine malaria surveillance facts.
- observed period case counts.
- allocated HF population incidence where denominator quality allows it.
- same-facility, same-period historical baselines.
- transparent reasons when a row is not evaluated.

It does not cover:

- external declaration workflows.
- elimination-stage case or foci workflows.
- district-level scoped incidence. District scoped incidence needs a separate
  district scoped metric surface because its numerator and denominator must be
  scoped together.

## Source Guidance

The method is grounded in the accepted local surveillance facts and common
malaria surveillance practice: use routine surveillance data to support
decision-making, targeting, outbreak detection, and resource allocation across
transmission settings.

External reference points:

- WHO, `Malaria surveillance, monitoring and evaluation: a reference manual`,
  second edition, 2025.
- WHO, `Core indicators for malaria surveillance, monitoring and evaluation`,
  2025.

## Accepted Inputs

Use:

- `surveillance.malaria_hf_period_fact`
- `surveillance.malaria_hf_year_fact`
- `surveillance_audit.reporting_hf_scope_status`
- `dims.dim_health_facilities.managing_program` as dimension evidence

Do not use:

- district EPI status tables as HF-grain inputs.
- old bootstrap or `analytics` materialized views.
- period rows with missing or non-defensible allocated HF denominators for
  incidence-based signal evaluation.

## Operating Scope

Operating scope is based on reviewed/effective reporting continuity evidence.
`dims.dim_health_facilities.managing_program` remains dimension evidence, but it
is not the only authority when reporting continuity after 2021 contradicts or
outdates the dimension.

Program scope values:

| value | rule | dashboard handling |
| --- | --- | --- |
| `current_nmcp_scope` | HF reported after 2021, or dimension evidence indicates Sana'a scope | default included scope |
| `outside_current_scope` | dimension evidence indicates ADEN/outside scope and the HF did not keep reporting after 2021 | retained, not default evaluated |
| `unresolved_scope` | no matching dimension HF or synthetic facility | retained for QA, not default evaluated |
| `other_scope` | any other managing program value, including blank values with a dimension match | retained, not default evaluated |

The fact surfaces also expose `dimension_program_scope`,
`effective_program_scope_basis`, and `scope_review_status` so staff can see
where effective scope differs from dimension evidence.

This scope label is separate from denominator eligibility. Do not overload
`case_population_metric_status` with operating-scope meaning. Denominator
status values used by the signal include `eligible` and
`eligible_with_warning`.

## Source Era

Source-era values:

| value | rule |
| --- | --- |
| `legacy_monthly_2011_2016` | `year between 2011 and 2016` |
| `transition_total_only_2017` | `year = 2017` |
| `legacy_weekly_2018_2022` | `year between 2018 and 2022` |
| `current_post_2023_weekly` | `year >= 2023` |

Imported 2023 rows exist in the current accepted source facts. If 2023 or any
other source year/week is absent in another refresh state, that absence is a
source-availability gap, not zero disease activity. Baseline surfaces must
expose missing baseline years instead of treating absent rows as zero.

## Signal Surface

Accepted table:

```text
surveillance.malaria_hf_period_alert_signal
```

Grain:

```text
period_type + year + period_number + hf_code
```

The table preserves all observed HF-period rows and exposes whether each row is
evaluated.

Required fields:

- observed period identity and facility context.
- `program_scope`.
- `source_era`.
- `period_confirmed_cases`.
- `hf_population_year`.
- `period_incidence_per_1k_allocated_hf_population`.
- `baseline_window_year_start` and `baseline_window_year_end`.
- `baseline_years_expected`.
- `baseline_years_used`.
- `missing_baseline_years`.
- `unusable_baseline_years`.
- `baseline_n`.
- `baseline_median_per_1k_allocated_hf_population`.
- `alert_threshold_p75_per_1k_allocated_hf_population`.
- `baseline_mean_per_1k_allocated_hf_population`.
- `baseline_stddev_per_1k_allocated_hf_population`.
- `action_threshold_mean_plus_2sd_per_1k_allocated_hf_population`.
- `signal_code`.
- `signal_rank`.
- `signal_method`.

## Signal Method

Default accepted method:

```text
same_hf_same_period_prior_5_year_min3_p75_mean_plus_2sd
```

For each target HF-period row:

1. Use only the same `hf_code`, same `period_type`, and same `period_number`.
2. Use the prior 5 calendar years.
3. Count only baseline rows with denominator-qualified incidence.
4. Require at least 3 usable baseline observations before producing an alert or
   action signal.
5. Use the 75th percentile as the alert threshold.
6. Use mean plus 2 standard deviations as the action threshold when standard
   deviation exists.
7. Compare current incidence to thresholds with strict `>` logic; equality with
   a zero threshold is not an alert or action signal.

## Signal Codes

| code | meaning |
| --- | --- |
| `within_expected_range` | evaluated incidence is not above alert or action thresholds |
| `above_alert_threshold` | evaluated incidence is above the 75th percentile threshold and not above the action threshold |
| `above_action_threshold` | evaluated incidence is above mean plus 2 standard deviations |
| `insufficient_baseline` | fewer than 3 usable baseline observations |
| `insufficient_denominator` | target period lacks denominator-qualified incidence |
| `not_evaluated_outside_scope` | row is outside current NMCP scope |

`above_action_threshold` is a management review signal. If a public
classification or declaration workflow is later accepted, it must consume or
extend this signal surface rather than rebuild a parallel HF threshold path.

## Dashboard Rules

Default dashboard filters:

- `program_scope = 'current_nmcp_scope'`.
- `period_type = 'W'` and `year >= 2018` for current NMCP weekly reporting
  continuity.
- show `insufficient_baseline` and `insufficient_denominator` in QA/context
  views, not as zero-risk rows.

`source_era` is import/source-table provenance. It must not be used as proof
that 2023+ is the start of the current source system or current operations.
Alert/action readiness depends on whether the same HF and same reporting period
has at least 3 prior denominator-qualified observations inside the accepted
denominator history.

Allowed public wording:

- "HF alert signal"
- "above alert threshold"
- "above action threshold"
- "insufficient baseline"

Do not use this HF signal as a substitute for:

- "elimination case/foci status"
- public declaration workflow
- district EPI/status classification

## District Boundary

This contract does not make district scoped incidence. District scoped incidence
requires a district scoped metric surface, not another HF alert signal surface.
It must aggregate current-scope HF cases and current-scope allocated HF
denominators at year grain. Do not calculate scoped district incidence by
filtering the existing full-district population fact after aggregation.
