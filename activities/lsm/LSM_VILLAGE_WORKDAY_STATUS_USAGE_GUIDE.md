# LSM Assignment And Workday Dataset Guide

This guide explains how to use Superset dataset 201,
`lsm_village_workday_status`. The durable rules are owned by the
[LSM operational analytics contract](contracts/LSM_2026_OPERATIONAL_ANALYTICS_CONTRACT.md).

## What One Row Means

One row is:

```text
one field assignment
x one configured campaign Workday
```

Each current assignment therefore has six rows, one for each campaign
Workday. The assignment already identifies its Team and target location.

The six rows make unreported work visible. Before a report arrives, the
assignment/Workday row exists with zero submissions and `Not Reported`. When a
field form is submitted, only the row matching the Workday selected in that
form receives its submissions, inspections, interventions, quantities, and
reporting status.

## Planned And Actual Workday

- **Planned Workday** comes from `assignment.start_day`. It is the day
  allocated to that assignment.
- **Workday** is selected by the Team in the submitted field form. It is the
  operational day credited with the report.

They are intentionally separate. A report made on a different Workday does
not rewrite the plan and is not automatically treated as an error.

Future Workdays also have zero-state rows. Use `Observed Workday = true` when
an all-days summary should exclude days on which no field Team has reported
yet. This dataset does not define behind/on-track performance.

## Assignment Versus Target Location

An assignment is responsibility: which Team is assigned to which target.
A target location is the physical organization unit.

The same target can validly have more than one active assignment under
different Teams. Therefore:

- count `assignment_uid` for assignment responsibility;
- count distinct `target_org_unit_uid` for unique locations;
- do not add location counts across Teams or Supervisors, because a shared
  location may correctly appear in more than one responsibility group.

Use these Superset metrics:

| Question | Metric |
| --- | --- |
| How many current responsibilities? | `Current Assignments` |
| How many assignments reported in the selected Workday scope? | `Assignments Reporting` |
| How many assignment/Workday rows reported? | `Assignment Workdays Reported` |
| How many unique campaign locations exist? | `Campaign Start Locations` |
| How many unique locations were reached? | `Campaign Locations Reached` |
| How many unique locations remain? | `Campaign Locations Remaining` |
| What share of unique locations was reached? | `Campaign Locations Reached (%)` |

`Campaign Locations Reached` uses distinct target UID and can be grouped by
Team or Supervisor for investigation. Those grouped results describe each
responsibility scope but are not additive across scopes.

## Measures And Safe Calculations

The following are additive across assignment/Workday rows:

- Field Team Reports;
- Reported Breeding Sources;
- Breeding-Source Inspections;
- Inspections With Larval Result;
- Larval-Positive Inspections;
- Inspections With Intervention;
- Positive Inspections With Intervention;
- Temphos Applied in millilitres; and
- growth regulator applied in grams.

Use saved ratio metrics rather than averaging row percentages:

- `Larval Positivity (%)` =
  larval-positive inspections / inspections with a larval result;
- `Inspection Intervention Coverage (%)` =
  inspections with intervention / breeding-source inspections; and
- `Positive Sources With Intervention (%)` =
  positive inspections with intervention / positive inspections.

A ratio is null when its denominator is not applicable. A report stating that
no breeding sources exist must not be shown as zero-percent positivity.

Never combine Temphos millilitres with growth-regulator grams. They are
different products and units.

The multi-select intervention categories are not expanded in this dataset.
Use dataset 202, `lsm_field_intervention_selection`, for charts by intervention
type. One inspection can select more than one type, so intervention-type
selection totals are not a count of distinct inspections unless the saved
distinct-inspection metric is used.

## Daily, Cumulative, And Status Use

- `assignment_daily_reported_flag` belongs to one assignment and one Workday.
  Summing it counts reported assignment/Workday rows.
- `assignment_cumulative_reported_flag` repeats cumulative assignment state
  across later Workdays. Do not sum it; count distinct assignment UID where
  the flag is one.
- `target_cumulative_reached_flag` repeats cumulative target state across
  assignments and later Workdays. Never sum it; count distinct target UID
  where the flag is one.
- `reporting_status` is exclusive within one assignment/Workday row. Across
  several Workdays, the same assignment or target can legitimately appear in
  several status categories. A status pie therefore needs one selected
  Workday or another explicit as-of rule.

With one Workday selected, cumulative metrics mean “reached through this
Workday.” With all observed Workdays selected, they mean campaign-to-date.

## Reassignment And Soft Deletion

Current eligible assignments create the zero-report population. When an
assignment is soft-deleted, its unreported future zero state leaves the
current target list. Valid field reports already recorded against that
assignment remain available for historical operational reporting.

Assignment membership status belongs to the assignment, not the physical
target. Do not group a one-row-per-target report by assignment membership
status.

## Worked Example

Assignment A links Team 1 to Village X and is planned for Workday 3. The
dataset contains six rows for Assignment A. If Team 1 reports on Workday 2:

- only the Workday 2 row receives the submitted field measures;
- Planned Workday remains Workday 3;
- the Workday 2 daily assignment flag becomes one; and
- cumulative assignment and target reach become one from Workday 2 onward.

If Assignment B later links Team 2 to the same Village X:

- current assignment count is two;
- each Team keeps its own reporting credit; and
- unique target-location count remains one.

## Prepared Superset Summaries

- Chart 720, `TL01 · Target Location Summary`, returns one row per target UID.
- Chart 721, `AR01 · Assignment Responsibility Summary`, returns one row per
  assignment UID.

Both are unattached saved charts for manual placement. They use observed
Workdays by default, accept compatible dashboard filters, support
cross-filtering, and export their grouped results.
