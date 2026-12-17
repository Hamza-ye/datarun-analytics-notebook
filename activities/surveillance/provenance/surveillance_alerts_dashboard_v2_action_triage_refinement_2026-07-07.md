# Surveillance Alerts Dashboard V2 Action Triage Refinement

Date: 2026-07-07

Scope: HF alert signal SQL, Dashboard V2 cache, Superset dataset `164`, and
dashboard `186`.

## Finding

While adding action-focused triage metrics, latest-week profiling found:

| metric before fix | value |
| --- | ---: |
| action rows | `721` |
| HFs above action | `721` |
| confirmed cases in action rows | `239` |
| zero-case action rows | `665` |

The cause was the alert-signal SQL using `>=` for threshold comparison. When an
HF had a zero historical action threshold and zero current incidence, the row
was classified as action. That made action-row counts misleading.

## Fix

[`17_build_malaria_hf_period_alert_signal.sql`](../scripts/17_build_malaria_hf_period_alert_signal.sql) now classifies alert/action rows
only when current incidence is strictly above the accepted threshold:

```text
current incidence > threshold
```

[`18_check_malaria_hf_period_alert_signal.sql`](../scripts/18_check_malaria_hf_period_alert_signal.sql) now validates that zero-case rows
cannot be classified as alert/action.

After rebuilding `surveillance.malaria_hf_period_alert_signal` and
`surveillance.malaria_hf_period_dashboard_v2_cache`, latest-week values were:

| metric after fix | value |
| --- | ---: |
| action rows | `56` |
| HFs above action | `56` |
| confirmed cases in action rows | `239` |
| alert rows | `45` |
| confirmed cases in alert/action rows | `492` |

## Superset Changes

Dataset `164` received these saved metrics:

- `hfs_above_action_threshold`
- `confirmed_cases_in_action_rows`
- `confirmed_cases_in_alert_action_rows`

Chart updates:

- chart `497`: `Malaria V2 - Above action rows`
- chart `499`: `Malaria V2 - HFs above action`
- charts `503`, `504`, and `505`: action-focused triage fields added.

Table sorting was left for manual Explore/dashboard polish. The saved chart
configs keep `order_by_cols` empty to avoid the previous invalid-orderby issue.

## User Guidance

Action rows should be reviewed before alert-only rows. `Max incidence z-score`
is useful as a drilldown clue because it shows the most statistically unusual HF
row in the selected group, but it is not a burden total and can be dominated by
one small HF.
