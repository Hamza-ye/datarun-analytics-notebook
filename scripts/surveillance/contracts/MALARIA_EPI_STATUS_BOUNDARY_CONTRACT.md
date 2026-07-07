# Malaria EPI Status Boundary Contract

Status: paused candidate implementation under review.

This contract defines the current standing of malaria EPI status objects so they
do not drift into decision-facing dashboard authority before review and so later
work does not create parallel status surfaces to avoid the current tables.

## Current Standing

The first decision-facing surveillance dashboard is routine malaria control and
burden monitoring, not an elimination-stage case/foci workflow. Current
district EPI hard tables are paused/demoted; they are not built by the default
refresh and are not public classification surfaces.

This is a dashboard modeling boundary, not a permanent national policy
declaration. If subnational pre-elimination or elimination workflows are later
accepted, model them through an explicit EPI/status contract. Do not let that
future slice reshape the accepted case facts, district aggregate marts, or first
BI presentation boundary.

## Current EPI Evidence Objects

Current parked EPI status builders:

| table | source | grain |
| --- | --- | --- |
| `surveillance.malaria_epi_district_year` | `surveillance.malaria_district_year_fact` | `year + district_code` |
| `surveillance.malaria_epi_district_period` | `surveillance.malaria_district_period_fact` | `period_type + year + period_number + district_code` |

These objects are evidence from the current implementation and are the objects
to evaluate for promotion, refactor, rename, or retirement. Do not add a second
district EPI/status table family to avoid reviewing them. If reaccepted, they
must be rebuilt against the corrected denominator eligibility model.

## Current Candidate Method

The current SQL implementation uses:

- rolling prior 5-year same-district baselines.
- minimum 3 usable historical observations.
- annual and period status tables.
- `period_number` as month number for monthly rows and week number for weekly
  rows.
- annual status does not classify incomplete annual coverage as normal, alert,
  or epidemic.

Current labels such as `ALERT` and `EPIDEMIC` are implementation outputs of the
candidate rolling-baseline method. Acceptance work must decide whether to keep
those labels, rename them to signal-style labels, or retire them, then update
the current EPI tables and docs in place.

The accepted HF alert signal contract is the accepted HF-period threshold
implementation. District EPI/status acceptance must align threshold method
names, status semantics, and presentation wording with that contract where the
same threshold family is used.

## Accepted For Current Dashboard

Accepted for the first BI boundary:

- observed counts and trends.
- testing and positivity metrics.
- inpatient deaths and case fatality metrics.
- denominator-qualified district incidence.
- data quality and source coverage context.

Deferred from the first BI boundary until the EPI/status acceptance pass:

- public EPI status labels from the current EPI tables.
- elimination-stage case/foci workflow metrics.
- public outbreak/epidemic classification.

## Remaining EPI Decisions

The following are deliberately not settled here:

- accepted threshold method.
- public labels.
- naming of accepted EPI outputs.
- whether current EPI tables should be renamed, parked outside `surveillance`,
  or rebuilt after method acceptance.
- whether EPI status should remain a hard SQL table or be implemented as a
  reviewed BI/query layer after HF-level eligibility is fixed.

Acceptance rule: the next EPI/status work must promote, refactor, rename, or
retire `surveillance.malaria_epi_district_year` and
`surveillance.malaria_epi_district_period`. It must not create a parallel
district status surface unless this contract is updated to retire or replace
the current tables and explain why.
