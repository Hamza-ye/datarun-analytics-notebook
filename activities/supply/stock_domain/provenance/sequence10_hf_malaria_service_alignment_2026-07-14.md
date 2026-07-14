# HF Malaria Service And Stock Alignment Implementation

Date: 2026-07-14

Status: built and validated; Superset dashboard unpublished pending user review.

## Result

The periodic downstream projection and dashboard were implemented without
changing routine supply or surveillance facts.

| asset | standing |
| --- | --- |
| `supply_work.supply_hf_malaria_service_alignment_semantic` | 16,735 rows; 16,735 unique keys |
| strict comparison families | six; dRDT rows zero |
| strict eligible rows | 7,549 at the recorded standing |
| latest automatically ready primary month | 2026-05-01 |
| local/remote business fingerprint | `463d1059a51622dcedbb29b12bd30ee9` |
| Superset dataset | 179 |
| Superset dashboard | 192, unpublished |
| saved charts | 586–602, excluding already occupied IDs |

All blocking SQL checks returned zero violations on the isolated mirror and
`postgresql.lab`. The same 16,735 business rows and fingerprint were reproduced
in both environments; build timestamps and retained lower adapter timestamps
remain intentionally environment-specific.

## Current Latest-Month Primary Results

For eligible consecutive routine intervals in the latest automatically ready
month:

| comparison | HFs | ratio of sums |
| --- | ---: | ---: |
| apparent mRDT use / RDT examinations | 370 | 1.6062 |
| apparent ACT-course use / confirmed cases | 375 | 1.6815 |
| apparent primaquine-tablet use / confirmed cases | 361 | 1.2575 |

These are stock/service comparison ratios, not treatment-adequacy standards.

Across eligible consecutive routine intervals from February through May, the
30-day-normalized log-scale correlation was approximately `0.60` for mRDT,
`0.72` for total ACT, and `0.50` for total primaquine. Rank correlation was
approximately `0.62`, `0.69`, and `0.48`, respectively. These results support
the selected comparisons while also showing that raw linear correlation alone
would be too sensitive to extreme stock changes.

## Exclusion-Impact Interaction

The latest-ready primary scope contains strict comparison rows and visibly
separate excluded rows. Fifteen partial-surveillance-coverage rows still have both
sides available for a diagnostic counterfactual; their combined diagnostic
ratio is approximately `1.41`. Missing-surveillance, unmatched-code, and
uncalculable-stock rows have no diagnostic pair because one side is genuinely
unavailable.

Dashboard 192 puts a plain-language exclusion summary after national,
governorate, district, and HF views. Selecting a reason cross-filters the
hierarchy and the diagnostic trend. Strict cards and strict correlation remain
protected; the reason labels explain exclusions but do not define the metric.

## Verification

- SQL build and blocking invariant checks passed remotely and locally.
- dataset row/key equality, family allow-list, direct identity equality,
  interval-day arithmetic, ISO-week coverage, ACT/PMQ composition, strict
  eligibility, diagnostic-pair semantics, ratios, trace cardinality, English
  dashboard labels, Arabic guide mappings, and data-driven latest-period flags
  passed.
- Superset dataset metadata, ten metrics, seventeen charts, six native
  filters, hierarchy order, cross-filtering, exclusion-only section order,
  unpublished dashboard state, and latest primary results passed the automated
  validator.

Implementation files:

- [build](../../scripts/74_build_supply_hf_malaria_service_alignment.sql)
- [checks](../../scripts/75_check_supply_hf_malaria_service_alignment.sql)
- [dashboard apply](../../dashboards/apply_supply_hf_malaria_service_alignment_dashboard.py)
- [dashboard validator](../../dashboards/validate_supply_hf_malaria_service_alignment_dashboard.py)
- [contract](../contracts/HF_MALARIA_SERVICE_ALIGNMENT_CONTRACT.md)
