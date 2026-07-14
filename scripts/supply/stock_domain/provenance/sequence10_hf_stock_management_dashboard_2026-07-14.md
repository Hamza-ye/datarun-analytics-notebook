# Sequence 10 HF Stock Management Dashboard

Date: 2026-07-14

Status: `unpublished_management_draft_technically_validated`

## Outcome

Sequence 10 produced a new management-facing Superset surface:

```text
HF Stock Use & Position Evidence
dashboard 191
https://analytics.nmcpye.org/superset/dashboard/191/
```

It consumes only the accepted Sequence 9 latest-position and monthly-change
semantic products. Dashboard 190 and Task36/Task37/Task39 objects are not
inputs and remain unchanged investigative evidence.

## Questions And Presentation

The dashboard answers:

- how much product-specific stock apparently left HF balances by month;
- how many HFs and usable prior positions support that signal;
- where a previous position is missing or closing exceeds supported
  availability;
- whether latest positions come from routine closings or the campaign opening;
  and
- which geography, HF, product, month, quantities, dates, status, and trace key
  explain a selected result.

Four line charts keep quantities in separate comparable-unit families: RDT
cassettes, ACT treatment courses, primaquine tablets with strength retained,
and artesunate injection ampoules. Two evidence visuals, two latest-position
visuals, four headline counts, and two final HF drill tables complete the
surface. Click-driven and native filters connect the visuals to drill rows. A
concise Arabic glossary is embedded in the dashboard, with the full controlled
Arabic guide in `HF_STOCK_DASHBOARD_GLOSSARY_AR.md`.

## Validated Standing

| measure | value |
| --- | ---: |
| latest-position rows | 9,892 |
| HFs represented | 1,501 |
| HFs with routine evidence | 1,245 |
| positions still from campaign opening | 1,757 |
| latest positions reporting zero | 2,293 |
| January–June HF/product/month rows | 25,326 |
| quantity-supported rows | 20,124 |
| prior-position gap rows | 5,202 |
| closing-above-supported-availability rows | 1,273 |

All represented HF rows carry current governorate and district context. The
supported January campaign openings range from `2026-01-10` through
`2026-01-17`; the January close is `2026-01-31`, producing 1,982 supported
campaign-to-close comparisons spanning 14–21 days.

## Technical Validation

The repository validator proved:

- dashboard 191 is unpublished, has the expected slug, English and Arabic
  management explainers, and exactly fourteen expected charts;
- the two dataset populations reconcile to their accepted lower-layer grains;
- dataset columns have labels/descriptions and metric sets are exact;
- every apparent-use line chart is hard-scoped to one comparable-unit family
  and retains product as a series;
- all non-table visual charts emit cross-filters;
- seven native filters have no hidden default scope;
- the only chart datasource IDs are the two new semantic datasets;
- current governorate/district management geography is complete; and
- the repository-owned chart set is exact and has no unattached alternatives.

Superset MCP direct SQL independently verified the management counts, product-
month stock-use values, January effective-date window, and source watermarks.
App-context chart automation does not persist `query_context`; therefore MCP
saved-chart replay may ignore form-data filters. The validator checks saved
form-data unit/date scopes and direct SQL checks the intended results.

## Source Standing And Gate

The dashboard represents source standing
`a391fee40a87ad574dadd71d953f7577`. The routine adapter ends at
`2026-07-03 19:07:40.210323`; the AMDD adapter ends at
`2026-02-12 13:31:35.117932`.

The only remaining Sequence 10 gate is user review of terminology, visual
flow, filters, and representative HF rows. Approval permits publication and
entry to Sequence 11 refresh/ownership operationalization; it does not reopen
the accepted stock model.
