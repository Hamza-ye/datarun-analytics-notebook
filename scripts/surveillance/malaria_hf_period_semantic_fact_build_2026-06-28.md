# Malaria HF-Period Semantic Fact Build

Date: 2026-06-28

## Purpose

`surveillance.malaria_hf_period_semantic_fact` is the readable, durable
HF-period analytical base.

It keeps the lowest useful malaria analytical grain:

```text
period_type + year + week + hf_code
```

It is catchment-aware through the HF population denominator fields and remains
the source for district aggregate marts.

## Source

- `surveillance.malaria_hf_period_fact`

The source table remains useful for lineage and parity because it still mirrors
source-era abbreviations. The semantic fact is the preferred analytical input
for new marts and BI views.

## Naming Policy

Raw/source abbreviations stay in source-normalized and lineage tables:

- `surveillance.malaria_period_source`
- `surveillance.malaria_hf_period_fact`

Semantic analytical tables expose readable names, for example:

- `male_under_5_rdt_examined`
- `male_over_5_microscopy_positive`
- `female_under_5_rdt_positive`
- `female_over_5_microscopy_examined`
- `female_total_rdt_positive`
- `pregnant_microscopy_positive`

## Rate Policy

The semantic HF-period fact keeps additive numerators and denominators. It does
not expose hardcoded scaled incidence/rate columns such as `per_1k`,
`per_10k`, `per_100k`, or `per_capita`.

Reason:

- Scales are metric-definition choices and can vary by program, audience, and
  dashboard.
- Facts should provide stable numerators and denominators.
- Superset metrics or thin BI views should define display rates using
  ratio-of-sums, not sums or averages of row-level rates.

Existing hardcoded rate columns in earlier facts are marked for review in:

- `scripts/surveillance/canonical_surface_review_register_2026-06-28.md`

## Validation

Validation is included in:

- `scripts/surveillance/03_check_surveillance_canonical.sql`

Checks:

- row count equals `surveillance.malaria_hf_period_fact`.
- no duplicate `period_type + year + week + hf_code`.
- no source-abbreviation metric columns leak into the semantic table.
- additive yearly metrics reconcile to the lineage HF-period fact.

## Build Result

Validated through the full refresh wrapper on 2026-06-28:

- row count: `479,751`
- full canonical refresh: passed

