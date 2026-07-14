# HF Stock Management Review Brief

Date: 2026-07-14

Status: technically validated unpublished draft; user review required before
publication.

Dashboard:

```text
HF Stock Use & Position Evidence
https://analytics.nmcpye.org/superset/dashboard/191/
```

## Management Outcome

The delivery provides a traceable HF stock-use signal suitable for routine
management now and for later comparison with malaria service activity. The
dashboard makes product-specific apparent stock use the primary view, shows
the evidence supporting each monthly signal, and cross-filters directly to the
contributing HF rows.

At the validated source standing:

| management signal | value |
| --- | ---: |
| HFs represented by supported stock positions | 1,501 |
| HFs with at least one accepted routine closing | 1,245 |
| HF/product positions still based on the January campaign opening | 1,757 |
| latest HF/product positions reporting quantity zero | 2,293 |
| evidenced HF/product/month rows from January 2026 | 25,326 |
| rows supporting bounded apparent stock use | 20,124 |
| rows with a missing prior position or month gap | 5,202 |
| rows whose closing exceeds supported availability | 1,273 |

Zero quantities are factual stock positions, not a newly invented stockout
policy. Missing prior positions and unexplained increases remain visible and
do not silently become zero or negative consumption.

## What The Delivery Work Established

The implemented path now has:

- explicit routine month-end and AMDD campaign-opening meanings;
- accepted product units for RDT, ACT, primaquine, and artesunate injection;
- exact source, observation, movement, projection, and trace separation;
- deterministic selection for competing evidence;
- bounded apparent stock use with gaps and increases kept visible;
- identical semantic business fingerprints on the local mirror and
  `postgresql.lab`;
- current governorate/district filtering for all represented HFs; and
- idempotent Superset automation and validation for datasets, metrics, visual
  unit scopes, cross-filtering, chart attachment, and cleanup.

This is the technical substance delivered during the extended deadline, not
documentation alone.

## Surveillance-Correlation Readiness

Every stock-use row carries HF UID, product, comparison unit, exact prior and
closing dates, apparent-use quantity or evidence limitation, and a stable
trace key. That is the stock-side interface needed for later:

- mRDT/dRDT cassette use versus malaria tests; and
- ACT/primaquine use versus positive cases under an accepted regimen mapping.

The later correlation must use the same HF population and effective date
window. January campaign-to-closing rows currently cover 14–21 days, while
later consecutive rows normally cover full month-end-to-month-end periods.

## Current Readiness

The dashboard is unpublished so management/user wording and visual flow can be
reviewed without presenting the draft as certified. The current routine source
adapter ends at `2026-07-03 19:07:40.210323`; refresh orchestration remains the
next operationalization task after presentation approval.
