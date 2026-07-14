# Case-Population Metric Boundary Workplan

Date: 2026-07-05

Status: completed through SQL alignment. This is not an accepted contract.

## Goal

Settle the malaria case/population metric boundary so dashboard rate metrics are
hard to misuse and the SQL shape matches the documented contract.

The immediate issue is that annual population denominators are repeated on
period-grain case rows. That finding is evidence that the current
case/population metric boundary contract needs review before BI rate datasets
are created.

## Non-Drift Rules

- Source data issues must surface as QA/status evidence. They must not silently
  redefine the metric algorithm unless they make the accepted metric impossible.
- Period facts are accepted for observed cases, trends, coverage, and quality
  context. They are not rate-authoritative annual or multi-period surfaces.
- Annual population denominators are owned by denominator-grain population
  surfaces and by year-grain case/population metric surfaces.
- District and HF case/population metrics should not be parked only because
  some source rows need cleanup. Rows with defensible denominators can remain
  metric-eligible; rows without defensible denominators remain counts-only and
  visible for QA.
- EPI status remains a separate provisional slice. Do not use EPI labels or
  thresholds to define the urgent BI case/population boundary.
- Do not start Superset rate datasets until the metric contract and SQL objects
  agree on rate-safe grains.

## Current Evidence To Verify

- `surveillance.malaria_hf_period_fact` carries annual
  `hf_population_year` on HF-period rows and does not carry case/population rate
  columns.
- `surveillance.malaria_district_period_fact` carries annual
  `district_population_year` on district-period rows and currently materializes
  district rate columns at period grain.
- `surveillance.malaria_district_year_fact` is a year-grain district aggregate
  and currently attaches the district annual denominator once.
- There is no accepted HF-year case/population metric surface yet.
- `surveillance.malaria_epi_district_year` and
  `surveillance.malaria_epi_district_period` are provisional evidence objects,
  not accepted dashboard authority.
- Existing QA/status evidence includes synthetic facilities, denominator
  quality flags, missing population, shared PPC allocation, and source
  availability gaps.

## Work Sequence

1. Produce a read-only boundary map of current SQL and docs. Include object
   grain, denominator exposure, rate exposure, consumers, unsafe uses, and
   contradictions.
2. Draft the replacement case/population metric boundary. It should define
   accepted grains, additive/non-additive fields, metric eligibility, and where
   QA/status evidence belongs.
3. Pause for review before SQL edits. If the map shows a material contradiction,
   report it before continuing.
4. Align SQL to the accepted boundary with the smallest necessary change:
   settle or create an HF-year metric surface, review district-year rate
   semantics, and remove or clearly demote period-grain rate authority.
5. Settle QA exposure separately from metric calculation so unresolved
   facilities, missing catchments, missing PPC population, shared allocation,
   and source gaps remain visible for staff cleanup.
6. Only after the SQL and contract agree, define BI/Superset datasets.

## Expected Pause Points

- After the read-only boundary map.
- After the replacement contract draft.
- Before changing SQL object shapes.
- Before creating Superset datasets.

## Open Decisions Later

- Whether shared-PPC allocated denominators are public metric-eligible by
  default or only with an explicit dashboard filter/label.
- Whether district-period rate columns should be removed, renamed as
  period-only context, or kept only as compatibility fields after a safer
  district-year surface is confirmed.
- Whether the first BI dashboard needs annual HF rates only, or also current
  year-to-date HF metrics with explicit labels.
