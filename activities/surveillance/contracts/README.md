# Surveillance Contract Index

This directory holds the durable surveillance contracts. Root guides should
summarize and link to these files; they should not restate full contract rules.

Use these contracts before changing SQL, creating Superset datasets, or adding
new surveillance dashboard surfaces.

| contract | status | purpose |
| --- | --- | --- |
| [MALARIA_SOURCE_METRIC_CONTRACT.md](MALARIA_SOURCE_METRIC_CONTRACT.md) | accepted | Source joins, period semantics, and accepted case metric extraction. |
| [MALARIA_FACT_GRAIN_CONTRACT.md](MALARIA_FACT_GRAIN_CONTRACT.md) | accepted | BI-facing facts, audit surfaces, grains, and allowed joins. |
| [POPULATION_DENOMINATOR_CONTRACT.md](POPULATION_DENOMINATOR_CONTRACT.md) | accepted | Catchment/PPC population denominator construction and allocation. |
| [MALARIA_SYNTHETIC_FACILITY_CONTRACT.md](MALARIA_SYNTHETIC_FACILITY_CONTRACT.md) | accepted | Handling of unresolved post-2023 facilities and consumer exposure. |
| [MALARIA_BI_PRESENTATION_CONTRACT.md](MALARIA_BI_PRESENTATION_CONTRACT.md) | accepted | First decision-facing BI/dashboard boundary and metric definitions. |
| [MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md) | accepted | District and HF case/population metric grains, denominator eligibility, and BI-safe rate surfaces. |
| [MALARIA_HF_ALERT_SIGNAL_CONTRACT.md](MALARIA_HF_ALERT_SIGNAL_CONTRACT.md) | accepted | HF-period alert signal, operating scope, source era, and baseline method for program triage. |
| [MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md](MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md) | paused candidate under review | Current EPI/status builders are parked evidence to promote, refactor, rename, or retire; do not create parallel status surfaces to avoid them. |
| [SURVEILLANCE_NAMING_CONVENTION.md](SURVEILLANCE_NAMING_CONVENTION.md) | accepted | Reserved terms, surface naming, and compatible dimension column names across BI and analytics tables. |

## Contract Organization Rule

If a rule affects only one concern, put it in that concern's contract. If a rule
affects multiple contracts, put the detailed rule in the owning contract and
link to it from the others.

Keep dated profiles, validation counts, investigations, and historical notes in
[`../provenance/`](../provenance/), not in these contract files.

## Metric Boundary Note

The case/population metric boundary was accepted after review because annual
population denominators are repeated on period-grain facts. Use
[MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md)
before creating BI rate datasets or changing rate SQL.
