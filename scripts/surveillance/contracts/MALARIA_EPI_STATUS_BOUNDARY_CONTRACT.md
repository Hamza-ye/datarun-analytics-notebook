# Malaria EPI Status Boundary Contract

Status: provisional boundary. The EPI method is not accepted.

This contract defines the current standing of malaria EPI status objects so they
do not drift into decision-facing dashboard authority before review.

## Current Standing

The first decision-facing surveillance dashboard is routine malaria control and
burden monitoring, not an elimination-stage case/foci workflow.

This is a dashboard modeling boundary, not a permanent national policy
declaration. If subnational pre-elimination or elimination workflows are later
accepted, model them as a separate EPI slice. Do not let that future slice
reshape the accepted case facts, district aggregate marts, or first BI
presentation boundary.

## Current EPI Evidence Objects

Current EPI status tables:

| table | source | grain |
| --- | --- | --- |
| `surveillance.malaria_epi_district_year` | `surveillance.malaria_district_year_fact` | `year + district_code` |
| `surveillance.malaria_epi_district_period` | `surveillance.malaria_district_period_fact` | `period_type + year + period_number + district_code` |

These objects are evidence from the current implementation. They are not an
accepted EPI presentation contract and are not decision-facing dashboard inputs.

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
candidate rolling-baseline method. They are not official public dashboard labels
until a separate EPI contract accepts the method, naming, and presentation
authority.

The accepted HF alert signal contract is separate. It may expose
`above_alert_threshold` and `above_action_threshold` as program triage signals,
but those labels do not make the provisional district EPI status tables
decision-facing and do not create an official outbreak declaration.

## Accepted For Current Dashboard

Accepted for the first BI boundary:

- observed counts and trends.
- testing and positivity metrics.
- inpatient deaths and case fatality metrics.
- denominator-qualified district incidence.
- data quality and source coverage context.

Not accepted for the first BI boundary:

- public EPI status labels from the current EPI tables.
- elimination-stage case/foci workflow metrics.
- official outbreak/epidemic classification.

## Remaining EPI Decisions

The following are deliberately not settled here:

- accepted threshold method.
- public labels.
- naming of accepted EPI outputs.
- whether current EPI tables should be renamed, parked outside `surveillance`,
  or rebuilt after method acceptance.
