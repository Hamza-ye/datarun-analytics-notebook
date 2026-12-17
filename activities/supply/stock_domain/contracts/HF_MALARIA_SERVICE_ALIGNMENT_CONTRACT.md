# HF Malaria Service And Stock Alignment Contract

Date: 2026-07-14

Status: implemented and technically validated on the isolated mirror and
`postgresql.lab`.

## Purpose

Answer one downstream management question without changing routine supply or
surveillance facts:

```text
Does apparent HF stock use move with the malaria services reported by the same
health facilities over the same days?
```

The physical surface is:

```text
supply_work.supply_hf_malaria_service_alignment_semantic
```

Its declared grain is:

```text
canonical HF + stock business month + comparison family + alignment rule version
```

Each row carries the exact stock interval `(basis date, closing date]`. The
business month is a navigation dimension; it does not replace the exact dates.

## Governed Inputs

Only two accepted consumer/fact surfaces are joined:

```text
supply_work.supply_hf_inventory_monthly_change_semantic
surveillance.malaria_hf_period_fact
```

The build does not update, reinterpret, or replace either input. It does not
consume Dashboard 190, Dashboard 191, Task36/Task37/Task39, raw submissions,
Airbyte transformation time, or an ad hoc campaign manifest.

## Identity And Population

The join uses exact equality only:

```text
supply target_hf_code = surveillance hf_code
```

The surveillance row must be nonsynthetic. Alternative EIDEWS/mapped-code
fallbacks are not used because current profiling found collisions in which a
supply code is already another canonical facility code. Unmatched HFs remain
visible with `no_exact_canonical_surveillance_hf`; they are not silently
dropped or reassigned.

The comparison population is the intersection supported by both sources. It
does not require either source to cover the national facility list.

## Exact Time Alignment

Surveillance is weekly in the current supply interval years. For every stock
interval, the build finds each ISO week intersecting `(basis date, closing
date]` and exposes:

- the full observed totals of all overlapping surveillance weeks;
- the number of days each week overlaps the stock interval; and
- an `interval_allocated_activity_estimate`, equal to the weekly value
  multiplied by overlap days divided by seven.

The allocation is the most precise supported comparison with weekly facts. It
is an analytical estimate, not an observed daily count. A period is strictly
eligible only when every expected intersecting week exists and those weeks
cover every day in the stock interval.

Raw exact-interval totals remain available. Both sides also have 30-day
equivalents so correlations across intervals of different lengths do not
confound service volume with interval duration.

No month is hard-coded. Each rebuild derives the latest month having eligible
rows in all three primary comparisons. Future complete periods become current
automatically; incomplete periods remain visible as partial.

## Comparison Families

| family | stock side | surveillance side | role |
| --- | --- | --- | --- |
| mRDT to examinations | mRDT cassettes | RDT examinations | primary testing |
| total ACT to confirmed cases | ACT20 + ACT40 + ACT60 + ACT80 treatment courses on one common interval | confirmed RDT + microscopy cases | primary treatment |
| total primaquine to confirmed cases | tablets across the observed 15 mg / 7.5 mg strengths on one common interval | confirmed RDT + microscopy cases | primary treatment |
| ACT20 to under-five confirmed cases | ACT20 treatment courses | male + female under-five RDT and microscopy positives | pediatric supporting view |
| primaquine 7.5 mg to under-five confirmed cases | 7.5 mg tablets | male + female under-five RDT and microscopy positives | secondary pediatric view |
| artesunate injection to inpatient admissions | ampoules | malaria inpatient admissions | selective severe-case view |

dRDT is excluded because it is a dengue diagnostic product. ACT products must
all be calculable on one interval before total ACT is published. Primaquine
total means the sum of recognized strengths actually present and calculable;
an absent strength is not manufactured as zero.

Products and service measures remain in their own units. ACT and primaquine
are never summed together.

## Strict Metrics And Diagnostic Exclusion Effect

`correlation_eligible_flag` is true only when:

- stock apparent use is calculable;
- the HF code is an exact canonical match;
- every expected surveillance week is present; and
- surveillance weeks cover every stock-interval day.

Accepted dashboard ratios use ratio-of-sums over those rows:

```text
sum(apparent stock use) / sum(interval-aligned service activity)
```

They are comparison ratios, not dose, regimen, dispensing, or adequacy
standards.

The projection also exposes a deliberately separate diagnostic pair whenever
both stock use and any overlapping service activity are available. This lets a
reviewer click an exclusion reason and see the counterfactual effect of partial data.
It never changes strict eligibility or promotes the diagnostic ratio into the
accepted KPI.

Rows with no surveillance period, no exact HF match, or no calculable stock
quantity correctly have no diagnostic pair. Their absence from the ratio is a
visible consequence of missing one comparison side, not a hidden exclusion.

## Dashboard Experience

The first version of the dashboard is:

```text
Malaria Service and HF Stock Alignment
https://analytics.nmcpye.org/superset/dashboard/192/
```

It uses the same row-grain dataset and metric definitions at every level:

```text
national -> governorate -> district -> HF -> issue/source detail
```

The landing view leads with the latest automatically ready mRDT/test,
ACT/case, and primaquine/case ratios, then their trends. Governorate, district,
and HF tables are cross-filter controls, not disconnected exports. Pediatric
and severe-case views are secondary.

Rows excluded from the indicator appear after the management story. Their
plain-language reason summary is itself a cross-filter surface. Clicking a
reason filters the hierarchy and the counterfactual diagnostic trend, so users
can see the measurable effect without allowing those rows into the strict KPI.
These presentation reasons explain the result; they do not define the
algorithm or block calculation over eligible rows.

## Refresh And Validation

Refresh in this order after accepted supply and surveillance inputs are ready:

1. build/rebuild the HF inventory layers and semantic products;
2. refresh `surveillance.malaria_hf_period_fact`;
3. run [`74_build_supply_hf_malaria_service_alignment.sql`](../../scripts/74_build_supply_hf_malaria_service_alignment.sql);
4. run [`75_check_supply_hf_malaria_service_alignment.sql`](../../scripts/75_check_supply_hf_malaria_service_alignment.sql); and
5. refresh Superset metadata only when the projection schema or metrics change.

The build is idempotent and the check script raises an exception on invariant
failure. Every row exposes supply, surveillance, and alignment watermarks.

The current validation standing is recorded in
[the implementation note](../provenance/sequence10_hf_malaria_service_alignment_2026-07-14.md).
