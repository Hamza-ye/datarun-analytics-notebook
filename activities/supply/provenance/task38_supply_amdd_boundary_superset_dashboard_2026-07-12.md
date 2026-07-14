# Task 38: Supply AMDD Boundary Superset Dashboard

Date: 2026-07-12

Status: live dashboard installed. Post-install validation script is present;
rerun validation when the Superset k8s SSH path is stable.

## Goal

Create the first Superset investigative dashboard above Task37:

```text
Task37 reporting projection
-> Superset datasets with labels/descriptions
-> saved charts
-> AMDD/Routine Boundary Investigation dashboard
-> user glossary and provenance
```

The dashboard is meant for tracking/monitoring, investigation, management
review, and future corrective-action handoff. It is not a mutation of routine
or AMDD source surfaces and is not a DataRun corrective-action template.

## Accepted Inputs

The dashboard reads only checked Task37 surfaces:

| dataset role | source table | rows at install |
| --- | --- | ---: |
| reporting projection | `supply_work.supply_amdd_routine_boundary_reporting_projection` | 19,308 |
| issue/action queue | `supply_work.supply_amdd_routine_boundary_issue_queue` | 22,843 |
| source trace | `supply_work.supply_amdd_routine_boundary_source_trace` | 65,549 |

No raw `public`, pivot facts, observed detail rows, parked middle-chain
templates, old supply dashboard assets, or old supply BI marts were used as
dashboard inputs.

## Live Superset Assets

Dashboard:

| item | value |
| --- | --- |
| title | `AMDD/Routine Boundary Investigation` |
| ID | `190` |
| slug | `amdd-routine-boundary-investigation` |
| URL | `https://analytics.nmcpye.org/superset/dashboard/190/` |

Datasets:

| role | Superset ID | table |
| --- | ---: | --- |
| projection | `171` | `supply_amdd_routine_boundary_reporting_projection` |
| issue queue | `172` | `supply_amdd_routine_boundary_issue_queue` |
| source trace | `173` | `supply_amdd_routine_boundary_source_trace` |

Charts:

| Superset ID | chart |
| ---: | --- |
| `531` | `AMDD Boundary - Open Analytics Issues` |
| `532` | `AMDD Boundary - Stockout Candidates` |
| `533` | `AMDD Boundary - Near Stockout Candidates` |
| `534` | `AMDD Boundary - Routine Negative Gaps` |
| `535` | `AMDD Boundary - Issue Class Summary` |
| `536` | `AMDD Boundary - Monthly Risk And Review` |
| `537` | `AMDD Boundary - HF Product Investigation Queue` |
| `538` | `AMDD Boundary - Source Trace Coverage` |

Native filters:

| filter | target |
| --- | --- |
| Business Month | projection, issue queue, and source trace datasets |
| Product | projection, issue queue, and source trace datasets |
| Issue Severity | issue-queue charts only |

## Implementation

Installer:

```text
activities/supply/dashboards/apply_supply_amdd_boundary_superset_dashboard.py
```

The installer creates or updates:

- three physical Superset datasets;
- dataset descriptions;
- column labels and descriptions;
- metric labels and descriptions;
- eight saved charts;
- dashboard layout, CSS, and native filters.

Validation script:

```text
activities/supply/dashboards/validate_supply_amdd_boundary_superset_dashboard.py
```

The validation script checks:

- dashboard title/slug and published status;
- dashboard chart attachment;
- dataset existence;
- source table row counts;
- missing column labels/descriptions;
- chart existence and attachment.

## Execution Result

The installer was executed through the Superset deployment:

```text
ssh -o BatchMode=yes -o ConnectTimeout=15 nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < activities/supply/dashboards/apply_supply_amdd_boundary_superset_dashboard.py
```

Superset completed the install and printed the live IDs listed above.

Post-install validation could not be rerun in the same pass because the k8s SSH
path became unavailable after install:

```text
Connection timed out during banner exchange
ssh: Could not resolve hostname k8s-api.lab
```

This is an execution-connectivity issue, not a Task37 model issue. Rerun the
validation command when SSH is stable:

```text
ssh -o BatchMode=yes -o ConnectTimeout=20 nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < activities/supply/dashboards/validate_supply_amdd_boundary_superset_dashboard.py
```

## User Guide

The user/glossary guide is:

```text
activities/supply/dashboards/SUPPLY_AMDD_BOUNDARY_DASHBOARD_GLOSSARY_EN.md
```

It explains:

- how to read the dashboard;
- main metrics;
- issue classes;
- severity and workflow values;
- investigation lanes;
- source-trace roles;
- the future corrective-action door.

## Follow-Up

Before calling this dashboard fully validated, rerun the validation script
against Superset and record the output here or in a follow-up provenance note.

Future dashboard work should stay above Task37 unless a new accepted contract
adds a corrective-action overlay, surveillance/case correlation surface, or a
settled management mart.
