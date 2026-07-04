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
| [MALARIA_BI_PRESENTATION_CONTRACT.md](MALARIA_BI_PRESENTATION_CONTRACT.md) | accepted except rate datasets under review | First decision-facing BI/dashboard boundary and metric definitions. |
| [MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md) | proposed replacement boundary | District and HF case/population metric grains, denominator eligibility, and BI-safe rate surfaces. Pending review before SQL shape changes. |
| [MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md](MALARIA_EPI_STATUS_BOUNDARY_CONTRACT.md) | provisional boundary | Current EPI status tables as evidence only; method not accepted. |

## Contract Organization Rule

If a rule affects only one concern, put it in that concern's contract. If a rule
affects multiple contracts, put the detailed rule in the owning contract and
link to it from the others.

Keep dated profiles, validation counts, investigations, and historical notes in
`../provenance/`, not in these contract files.

## Active Review

The case/population metric boundary is under review because annual population
denominators are repeated on period-grain facts. Review
[MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md](MALARIA_CASE_POPULATION_METRIC_BOUNDARY_CONTRACT.md)
and `../provenance/case_population_metric_boundary_workplan_2026-07-05.md`
before creating BI rate datasets or changing rate SQL.
