# Malaria HF Alert Signal Build

Date: 2026-07-05

Status: built and validated in live `datarun_meta`.

Contract authority:

- [../contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md](../contracts/MALARIA_HF_ALERT_SIGNAL_CONTRACT.md)

## Built Surface

Table:

```text
surveillance.malaria_hf_period_alert_signal
```

Grain:

```text
period_type + year + period_number + hf_code
```

Build SQL:

- [../17_build_malaria_hf_period_alert_signal.sql](../scripts/17_build_malaria_hf_period_alert_signal.sql)

Validation SQL:

- [../18_check_malaria_hf_period_alert_signal.sql](../scripts/18_check_malaria_hf_period_alert_signal.sql)

## Live Validation Result

The build produced `479751` rows, matching
`surveillance.malaria_hf_period_fact`.

Dedicated checks passed:

- one alert-signal row per observed HF-period row.
- no duplicate signal grain rows.
- signal codes are within accepted values.
- program scope and source era values are within accepted values.
- outside-current-scope rows are not evaluated as alert/action signals.
- current-scope rows without denominator-qualified incidence are marked
  `insufficient_denominator`.
- current-scope denominator-qualified rows with fewer than 3 usable baseline
  observations are marked `insufficient_baseline`.
- evaluated signals have at least 3 usable baseline observations.
- missing 2023 is not treated as a usable baseline year.

## Current Profile

All rows by `signal_code`:

| signal_code | rows |
| --- | ---: |
| `above_action_threshold` | 7281 |
| `above_alert_threshold` | 1651 |
| `insufficient_baseline` | 110866 |
| `insufficient_denominator` | 270824 |
| `not_evaluated_outside_scope` | 71867 |
| `within_expected_range` | 17262 |

Current-scope, current-era rows by `signal_code`:

| signal_code | rows |
| --- | ---: |
| `above_action_threshold` | 7281 |
| `above_alert_threshold` | 1651 |
| `insufficient_baseline` | 65395 |
| `insufficient_denominator` | 99411 |
| `within_expected_range` | 17262 |

Rows where 2023 appears as a missing baseline year:

```text
207524
```

This is expected until 2023 source files are imported. Missing baseline years
are surfaced as evidence and are not treated as zero disease activity.
