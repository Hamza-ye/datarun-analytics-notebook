# Surveillance Alerts Dashboard V2 Management Note

Date: 2026-07-07
Status: user guide, not a contract.

This note explains why `Surveillance Alerts Dashboard V2` separates reported
burden, incidence, and alert signals. It is meant for management and specialist
review, not for SQL implementation.

## The Main Rule

Reported case and testing totals should answer:

```text
How many reports did the system receive for the selected period and area?
```

Incidence and alert signals should answer:

```text
Is the reported burden high compared with the population and historical pattern
of the reporting health facilities?
```

Those are different questions. The dashboard must keep them separate.

## Why Counts And Rates Use Different Eligibility

Confirmed cases, probable cases, deaths, admissions, and tests are additive.
If a health facility reports valid cases, those cases should remain in the
reported total even when the facility has a coding or population issue.
Removing them would undercount the malaria burden.

Incidence and alert thresholds need a defensible denominator and baseline. A
row without usable catchment population or historical baseline can still count
as reported burden, but it should not be used to calculate a rate or signal.

This is why the dashboard uses two scopes:

| scope | used for | why |
| --- | --- | --- |
| reported burden scope | cases, tests, deaths, admissions, positivity | keeps reported totals complete |
| denominator metric scope | incidence, baseline, alert, action signals | avoids rates and signals with weak denominator context |

## Why Unresolved Rows Stay Visible

Unresolved health-facility or district codes are not hidden. They remain in
reported totals where the count is still valid, and they appear in QA/status
views so staff can fix mappings later.

This avoids two bad outcomes:

- excluding real reported cases from national or governorate totals.
- silently treating unresolved rows as if their facility, district, population,
  and baseline were already correct.

## How To Read Threshold Trend Lines

At one health facility, a baseline, alert line, or action line is that facility's
own historical comparison.

Across multiple facilities, the line is a population-weighted summary of
facility-specific thresholds for the selected governorate, district, or national
view. It is useful for management triage, but it is not an official
governorate, district, or national epidemic threshold.

The dashboard should say this clearly near threshold charts.

## How To Prioritize Review

Action signals should be more visible than combined alert/action totals. A
useful triage order is:

1. places with action rows.
2. places with more HFs above action.
3. places with more confirmed cases inside action rows.
4. places with alert rows but no action rows.
5. places with high incidence or high max z-score.

`Max incidence z-score` means the largest standardized distance above one HF's
own baseline in the selected area. Because one small HF can drive the maximum,
use it to decide where to drill down, not as a burden total.

## Evidence Behind The Migration

Live inspection on 2026-07-07 found the draft dashboard still using one global
filter that mixed current reporting scope with denominator eligibility. That can
make case and testing charts show denominator-qualified burden instead of
reported burden.

The same inspection found a draft threshold query that summed per-facility
threshold rates. That is not interpretable. In the then-profiled post-2023
weekly NMCP subset, the median summed action threshold was `600.84`, while the
median population-weighted action threshold was `0.7274` per 1,000. The median
ratio between them was `825.2x`. That subset was profile evidence, not a rule
that current weekly operations start in 2023.

## What Would Remove The Caveats

The current caveats are acceptable for management triage if they are visible.
They would be reduced by source-data and modeling work:

- complete HF and district code mappings for new or changed source codes.
- maintain HF catchments in the accepted catchment source.
- fill missing catchment/PPC population mappings using the accepted population
  method.
- validate effective program scope for facilities that kept reporting after the
  Sana'a/Aden management split.
- define an accepted aggregate district/governorate/national threshold method
  if official administrative-unit thresholds are required.

Until that work is accepted, reported burden totals and denominator-qualified
incidence/signals should remain separate in the dashboard.
