# Supply Superset Dashboards

Date: 2026-07-12

This folder contains Superset automation and user-facing notes for supply BI
assets. These scripts use Superset app-context Python in the deployment; they
do not use MCP-generated dashboard layouts.

## AMDD/Routine Boundary Investigation

Live dashboard:

```text
AMDD/Routine Boundary Investigation
https://analytics.nmcpye.org/superset/dashboard/190/
```

Source surfaces:

```text
supply_work.supply_amdd_routine_boundary_reporting_projection
supply_work.supply_amdd_routine_boundary_issue_queue
supply_work.supply_amdd_routine_boundary_source_trace
```

Automation:

- `apply_supply_amdd_boundary_superset_dashboard.py` creates or updates the
  three Superset datasets, eight saved charts, dashboard layout, native
  filters, column labels/descriptions, and metric labels/descriptions.
- `validate_supply_amdd_boundary_superset_dashboard.py` checks the live
  dashboard attachment, dataset metadata, chart attachment, and source row
  counts.

User guide:

- `SUPPLY_AMDD_BOUNDARY_DASHBOARD_GLOSSARY_EN.md`

Provenance:

- `../provenance/task38_supply_amdd_boundary_superset_dashboard_2026-07-12.md`

Run from this repository when the Superset k8s SSH path is available:

```bash
ssh -o BatchMode=yes -o ConnectTimeout=20 nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < scripts/supply/dashboards/apply_supply_amdd_boundary_superset_dashboard.py

ssh -o BatchMode=yes -o ConnectTimeout=20 nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < scripts/supply/dashboards/validate_supply_amdd_boundary_superset_dashboard.py
```

The dashboard reads only the accepted Task37 reporting surfaces. It must not
consume raw `public`, pivot facts, observed detail rows, parked middle-chain
templates, or old supply BI artifacts.
