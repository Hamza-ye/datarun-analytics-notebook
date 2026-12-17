# Sequence 10 HF Stock Management Dashboard

Date: 2026-07-14

Status: `unpublished_management_draft_technically_validated`

## Outcome

Sequence 10 provides one management-facing Superset surface:

```text
HF Stock, Use & Reporting Coverage
dashboard 191
https://analytics.nmcpye.org/superset/dashboard/191/
```

It consumes only the three accepted Sequence 9 semantic products. Dashboard
190 and Task36/Task37/Task39 objects are not inputs and remain unchanged.

## Questions And Presentation

The landing flow answers:

- how many of the accepted 1,512 HFs were expected, submitted, produced a
  usable report, or require follow-up for the latest completed month;
- how the three plain reporting states change across completed months;
- what share of expected HFs has usable mRDT, ACT20/40/60/80, or primaquine-
  family evidence;
- how much product-specific stock apparently left HF balances by month;
- whether latest positions come from routine closings or the campaign opening;
  and
- which HF, reporting item, product, dates, quantities, status, and trace key
  explain a selected result.

The product-coverage denominator excludes dRDT, artesunate injection, and
primaquine strength-specific obligations. Their observed stock results remain
available. Four apparent-use charts keep RDT cassettes, ACT treatment courses,
primaquine tablets, and artesunate injection ampoules separate.

The latest-month follow-up list carries the data refresh timestamp and precise
technical reason. Detailed stock tables sit below the management visuals and
are used only when a result needs explanation. A concise Arabic explanation is
embedded in the dashboard; the full controlled Arabic guide is
[`HF_STOCK_DASHBOARD_GLOSSARY_AR.md`](../../dashboards/HF_STOCK_DASHBOARD_GLOSSARY_AR.md).

## Validated Reporting Standing

The coverage product contains exactly 63,504 rows: 1,512 HFs × six completed
months × seven accepted reporting items. For June 2026 at the July 3 source
watermark:

| management result | HFs |
| --- | ---: |
| expected | 1,512 |
| submission received | 440 |
| usable report | 329 |
| report received; needs review | 111 |
| no report received as of refresh | 1,072 |

Usable HF-month coverage is 21.8%. June universal-product usable coverage is
16.8% for primaquine family, 17.9% for mRDT, and 18.4%–18.7% across the four
ACT products. These are as-of participation/usability results, not late or
finality claims.

## Technical Validation

The repository validator proved:

- dashboard 191 is unpublished, has the expected slug and exactly 17 intended
  charts;
- datasets 176, 177, and 178 reconcile to 9,892 latest-position, 25,407
  monthly-change, and 63,504 reporting-coverage rows;
- coverage has exactly 1,512 HFs, six completed months, seven accepted items,
  complete management geography, and zero selective-product denominator rows;
- the four headline charts use the latest-month HF grain and exact metrics;
- the reporting trend uses exactly three management states and the product
  trend retains the accepted reporting item;
- every apparent-use chart is scoped to one comparable-unit family and retains
  product as a series;
- the follow-up table carries refresh, action, and trace fields;
- all non-table visuals emit cross-filters, nine native filters target only
  compatible datasets, and rejected draft charts are absent.

Superset MCP independently confirmed dashboard title, 17-chart attachment,
three datasets, unpublished state, and cross-filter configuration. Read-only
SQL through Superset independently returned 1,512 expected, 440 submitted, and
329 usable HFs, together with the three reporting states and product coverage
values above.

## Source Standing And Gate

The semantic products share business fingerprints between the local mirror and
`postgresql.lab`. The coverage source watermark is
`2026-07-03 16:57:36.895012+00`.

The remaining Sequence 10 gate is user review of visual flow, terminology,
filters, and representative HF rows. Approval permits publication and entry to
Sequence 11 refresh/ownership operationalization; it does not reopen the
accepted stock model.
