# HF Stock Management Review Brief

Date: 2026-07-14

Status: technically validated unpublished draft; user review required before
publication.

Dashboard:

```text
HF Stock, Use & Reporting Coverage
https://analytics.nmcpye.org/superset/dashboard/191/
```

## Management Outcome

The delivery combines an exact routine-reporting denominator with the existing
traceable HF stock-use signal. Management can now see how much reporting
supports a monthly stock-use trend and move from the headline directly to the
HFs requiring follow-up.

At the current source standing, June 2026 shows:

| actionable reporting signal | value |
| --- | ---: |
| expected HFs | 1,512 |
| HFs with a submission as of refresh | 440 |
| HFs with a usable report | 329 |
| usable reporting coverage | 21.8% |
| HFs with no submission as of refresh | 1,072 |
| HFs whose received report needs review | 111 |

The source boundary displayed by the data is July 3, 2026. These are explicit
as-of participation/usability results, not late or finality claims.

The complete reporting product has 63,504 rows: 1,512 HFs × six completed
months × seven accepted reporting items. Product coverage uses exact universal
mRDT and ACT20/40/60/80 obligations plus a primaquine-family obligation. It
does not invent denominators for dRDT, artesunate injection, or a particular
primaquine strength.

## What The Dashboard Answers

- expected, submitted, usable, and follow-up HF counts for the latest completed
  month;
- the three-state reporting trend for every expected HF since January 2026;
- usable reporting coverage for accepted universal products;
- product/unit-specific apparent stock-use trends;
- latest routine-versus-campaign stock positions; and
- exact HF/reporting-item or HF/product trace rows behind each result.

The stock-use interface remains ready for later mRDT/dRDT-to-malaria-test and
ACT/primaquine-to-positive-case comparisons. January comparisons begin at each
HF's campaign visit; later consecutive comparisons normally span one month-end
to the next.

## Delivery Assurance

The three semantic products reconcile to their accepted lower layers and have
identical business fingerprints on the local mirror and `postgresql.lab`.
Automated Superset validation checks the three datasets, exact metrics,
denominator exclusions, chart filters, drill fields, native filters,
cross-filtering, rejected-chart cleanup, and unpublished state.

The draft is intentionally unpublished so its visual language can be reviewed
before it is presented as a certified management surface.
