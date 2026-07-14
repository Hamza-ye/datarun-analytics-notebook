# HF Stock Use & Position Evidence

Date: 2026-07-14

Status: unpublished management review draft.

Dashboard:

```text
https://analytics.nmcpye.org/superset/dashboard/191/
```

## Start With The Stock-Use Charts

The four product panels answer how much stock apparently left HF balances by
month. They keep unlike units apart:

- RDT in cassettes;
- ACT in treatment courses;
- primaquine in tablets, separated by strength; and
- artesunate injection in ampoules.

For one HF/product period:

```text
prior supported stock + recorded routine top-ups - month-end stock
= apparent stock use
```

This is a stock-depletion signal. It is not a claim that every unit was
dispensed to a patient. It is the stock measure intended for later comparison
with RDT tests and positive malaria cases.

January is special: the starting position comes from the HF's campaign visit.
The supported opening dates currently range from January 10–17, so comparison
to January 31 covers 14–21 days rather than a full month. Later consecutive
comparisons normally run month-end to month-end. The drill rows show both exact
dates.

## Check The Evidence Before Interpreting A Trend

`HFs Contributing To Apparent Use` shows how many distinct HFs support the
monthly signal. A larger total can reflect more contributing HFs, not only
greater stock use.

`Monthly Evidence Result` separates every HF/product/month row into:

- `Bounded stock change available`: prior position and closing support the
  calculation;
- `Prior position unavailable or month gap`: use cannot be calculated safely;
- `Closing exceeds basis plus recorded top-ups`: the evidence contains an
  unrepresented inflow, correction, entry issue, or another unresolved cause.

The final state remains visible; gaps do not become zero and increases do not
become negative consumption.

## Follow A Result To The HF

Click a month, product, source, or governorate bar/line to cross-filter the
other charts and the two HF drill tables. Native filters also support
governorate, district, product, HF, business month, latest position source, and
monthly comparison result.

`Apparent Use HF Detail` shows the exact prior stock, recorded top-up,
month-end stock, apparent use or unexplained increase, effective dates, status,
and semantic trace key.

`Latest Position HF Detail` shows the current supported quantity, whether it
came from routine reporting or the January campaign opening, its age, factual
zero flag, evidence status, and lower position key.

## What The Headline Counts Mean

- `HFs Represented`: HFs with at least one supported product position.
- `HFs With Routine Evidence`: HFs with at least one accepted routine closing.
- `Positions Still From Campaign Opening`: HF/product positions with no later
  supported routine closing.
- `Latest Positions Reporting Zero`: factual HF/product zero quantities; this
  dashboard does not define stockout policy.

All values retain the source/build standing. The routine adapter shown by the
current draft ends at `2026-07-03 19:07:40.210323`; the dashboard must be
rebuilt through the operational refresh path before it is called current.
