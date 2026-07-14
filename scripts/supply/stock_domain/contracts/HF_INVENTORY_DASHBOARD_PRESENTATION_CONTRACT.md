# HF Stock Management Dashboard Presentation Contract

Date: 2026-07-14

Status: Sequence 10 review contract. The dashboard is built and technically
validated as an unpublished draft; publication requires user review.

## Management Questions

The dashboard must answer, in this order:

1. How much stock apparently left HF balances each month for RDT, ACT,
   primaquine, and artesunate injection?
2. How many HFs and usable comparisons support that signal, and where is the
   previous position missing or the closing balance unexpectedly higher?
3. Is each latest HF/product position based on a routine month closing or still
   on the January campaign opening?
4. Which governorate, district, HF, product, month, and trace row explains a
   selected visual result?

The dashboard prepares the stock side of later RDT-to-malaria-test and
ACT/primaquine-to-positive-case comparisons. It does not perform the
surveillance join in this Sequence 10 surface.

## Inputs

Only the two accepted Sequence 9 products are Superset datasets:

```text
supply_work.supply_hf_inventory_latest_position_semantic
supply_work.supply_hf_inventory_monthly_change_semantic
```

Dashboard 190, Task36, Task37, Task39, raw source tables, and ad hoc campaign
manifests are not inputs.

## Apparent Stock Use

For each supported HF/product period:

```text
prior supported stock
+ eligible recorded exceptional routine top-ups
- routine month-end stock
= bounded apparent stock use, when the result is nonnegative
```

The value is a stock-depletion signal, not source-reported patient
consumption. It is valid for product-specific management analysis and later
service-volume correlation when the same HFs and effective dates are used.

Quantity charts are separated by accepted comparable unit:

- mRDT/dRDT cassettes;
- ACT treatment courses;
- primaquine tablets, with product strength retained;
- artesunate injection ampoules.

No chart sums quantities across those unit families.

January campaign-opening comparisons begin on each HF's campaign visit date
and end at January month-end; they are not full January periods. A consecutive
routine comparison runs from the previous month closing to the current month
closing. Both exact dates remain in the HF drill table.

## Evidence Beside The Signal

The landing view must show:

- distinct HFs contributing supported apparent-use rows by month;
- mutually exclusive monthly evidence results: bounded stock change, prior
  position unavailable/month gap, or closing above prior stock plus recorded
  top-ups;
- the latest position source by product; and
- factual zero-quantity latest positions by governorate.

A missing previous position is unavailable, not zero use. A closing above
supported availability is an unexplained stock increase, not negative
consumption. A zero position is displayed as zero and is not relabelled as a
policy-defined stockout.

The dashboard carries a concise Arabic glossary in its landing flow. The full
Arabic user guide is
`scripts/supply/dashboards/HF_STOCK_DASHBOARD_GLOSSARY_AR.md` and is the
controlled explanation of dashboard terms, examples, units, and limitations.

## Why Superset Rather Than An Emailed Workbook

The dashboard must provide behavior a static export cannot preserve:

- one governed, rebuildable source rather than diverging emailed copies;
- click-driven cross-filtering from month/product/geography visuals to the
  exact HF evidence rows;
- shared governorate, district, product, HF, month, source, and comparison-
  result filters;
- stable trace keys and source/build standing on every contributing row; and
- a durable place to add the later surveillance measures without copying or
  remodelling the stock logic.

Exports may support offline review, but they are not the authoritative
interactive surface.

## Dashboard And Review Boundary

Draft:

```text
HF Stock Use & Position Evidence
https://analytics.nmcpye.org/superset/dashboard/191/
```

The draft remains unpublished. Technical validation covers dataset
reconciliation, exact metrics, unit-scoped consumption charts, chart cleanup,
cross-filter configuration, native filters, geography coverage, and the
management explainer. User review owns visual clarity, terminology, and
representative row interpretation before publication.
