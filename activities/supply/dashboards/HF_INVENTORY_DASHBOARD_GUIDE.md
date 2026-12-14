# HF Stock, Use & Reporting Coverage

Date: 2026-07-14

Status: guide to the first version, a management review draft.

Dashboard:

```text
https://analytics.nmcpye.org/superset/dashboard/191/
```

## Read The First Row As One Answer

For the latest completed business month, the first four cards show:

- `Expected HFs`: all 1,512 HFs in the accepted routine roster;
- `HFs Reporting`: expected HFs from which a stocktake submission arrived as
  of the displayed refresh;
- `Usable HF Reports`: expected HFs whose report can be used under the accepted
  selection and timing rules; and
- `Usable Reporting Coverage %`: usable reports divided by 1,512.

At the currently validated standing for June 2026, the values are 1,512
expected, 440 reporting, 329 usable, and 21.8% usable coverage. Of the 1,183
HFs requiring follow-up, 1,072 have no submission as of the July 3 refresh and
111 submitted a report that needs review. These are not late/finality claims.

## Read Coverage Beside Apparent Use

`Monthly Reporting Status` accounts for every expected HF in each completed
month using three plain results: usable, received-needs-review, or no report as
of refresh.

`Universal Product Reporting Coverage %` shows usable evidence divided by the
same 1,512 HFs for mRDT, ACT20/40/60/80, and primaquine as a family. dRDT,
artesunate injection, and primaquine-strength denominators are excluded because
their HF applicability is not accepted. Their observed stock-use trends are
still shown.

The four apparent-use panels show how much stock apparently left HF balances,
keeping unlike units separate:

- RDT cassettes;
- ACT treatment courses;
- primaquine tablets, separated by strength; and
- artesunate injection ampoules.

For one supported HF/product period:

```text
prior supported stock + recorded routine top-ups - month-end stock
= apparent stock use
```

This is a stock-depletion signal, not proof that every unit was dispensed to a
patient. It is the stock measure intended for later comparison with malaria
tests and positive cases.

## Act On The Follow-up List

`Reporting Follow-up HF Detail` is limited to the latest completed month and
shows every HF/reporting item without usable evidence. It includes the refresh
timestamp, governorate, district, HF, reporting item, precise reason, source
counts, and semantic trace key.

Use the management result to prioritize; use the precise reason to investigate:

- no submission as of refresh;
- report received but item absent;
- report received but evidence needs review; or
- another detailed warning retained by the semantic product.

## Explain A Stock Result Only When Needed

`Apparent Use HF Detail` carries the prior quantity, exceptional routine top-up,
month-end quantity, apparent use or unexplained increase, exact dates, and
trace key. `Latest Position HF Detail` carries the latest quantity, source,
date, age, zero flag, and lower position key.

January starts at each HF's campaign visit and ends at January month-end, so it
is a partial-month comparison. Later consecutive rows normally compare one
month-end with the next.

Clicking compatible month, product, reporting-result, or geography visuals
cross-filters the corresponding details. The draft remains unpublished until
the presentation is reviewed.
