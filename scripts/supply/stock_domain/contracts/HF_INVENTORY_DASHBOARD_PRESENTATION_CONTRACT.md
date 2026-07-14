# HF Stock Management Dashboard Presentation Contract

Date: 2026-07-14

Status: Sequence 10 review contract. The dashboard remains an unpublished
draft until user review.

## Management Questions

The landing view must answer, in this order:

1. For the latest completed business month, how many of the 1,512 expected HFs
   submitted, how many reports are usable, and what percentage is usable?
2. Across completed months, are reports usable, received but needing review,
   or not received as of the displayed data refresh?
3. For the universal reporting items, what share of expected HF reports
   contains usable mRDT, ACT20/40/60/80, or primaquine-family evidence?
4. How much stock apparently left HF balances each month for RDT, ACT,
   primaquine, and artesunate injection?
5. Which HF, product, month, position, and trace row explains a selected result?

The dashboard prepares the stock side of later RDT-to-malaria-test and
ACT/primaquine-to-positive-case comparisons. It does not perform that
surveillance join in this surface.

## Governed Inputs

Only these accepted Sequence 9 products are Superset datasets:

```text
supply_work.supply_hf_reporting_coverage_semantic
supply_work.supply_hf_inventory_monthly_change_semantic
supply_work.supply_hf_inventory_latest_position_semantic
```

Dashboard 190, Task36, Task37, Task39, raw source tables, and ad hoc campaign
manifests are not inputs.

## Exact Reporting Denominators

HF-month reporting uses the accepted 1,512-HF roster for every completed
business month from January 2026. The management trend has exactly three
states:

- usable report;
- report received but needs review; and
- no report received as of the displayed data refresh.

These are participation and usability results, not timely/late/final states.
The data refresh timestamp must remain visible in follow-up detail.

Exact HF-product coverage is published only where an accepted applicability
rule exists:

- mRDT;
- ACT20, ACT40, ACT60, and ACT80; and
- primaquine at family grain, because universal primaquine is accepted while
  15 mg versus 7.5 mg applicability is not.

dRDT, artesunate injection, and primaquine-strength-specific denominators are
not manufactured. Their observed stock and apparent-use results remain
available elsewhere in the dashboard.

## Apparent Stock Use

For each supported HF/product period:

```text
prior supported stock
+ eligible recorded exceptional routine top-ups
- routine month-end stock
= bounded apparent stock use, when the result is nonnegative
```

The value is a stock-depletion signal, not source-reported patient
consumption. A missing previous position stays unavailable. A closing above
supported availability is an unexplained increase, not negative consumption.

Quantity charts remain separated by accepted comparable unit: RDT cassettes,
ACT treatment courses, primaquine tablets by strength, and artesunate injection
ampoules. No chart sums across those unit families.

January starts at each HF's campaign visit and ends at January month-end; it is
a partial-month comparison. Later consecutive comparisons run from one routine
month closing to the next. Exact dates remain in drill rows.

## Action And Drill Flow

The landing view contains:

- four latest-month coverage cards: expected HFs, HFs reporting, usable HF
  reports, and usable-report percentage;
- four unit-safe apparent-use trends;
- the three-state HF reporting trend and universal-product coverage trend;
- concise latest-position context; and
- one latest-month reporting follow-up list.

Technical stock comparison and latest-position tables remain below the
management visuals for explanation, not as the primary experience.
Governorate, district, HF, business month, reporting item/result, product,
position source, and stock-comparison result filters must cross-filter only
compatible datasets.

## Dashboard And Review Boundary

Draft:

```text
HF Stock, Use & Reporting Coverage
https://analytics.nmcpye.org/superset/dashboard/191/
```

The draft remains unpublished. Automated validation owns exact dataset and
metric definitions, denominator scope, chart filters, cross-filtering,
drill-through fields, chart cleanup, and unpublished state. User review owns
visual clarity and final terminology before publication.
