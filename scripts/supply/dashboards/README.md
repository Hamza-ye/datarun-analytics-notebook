# Supply Superset Dashboards

Date: 2026-07-14

This folder contains Superset automation and user-facing notes for supply BI
assets. These scripts use Superset app-context Python in the deployment; they
do not use MCP-generated dashboard layouts.

## HF Stock Use & Position Evidence

Unpublished management review draft:

```text
HF Stock Use & Position Evidence
https://analytics.nmcpye.org/superset/dashboard/191/
```

The dashboard consumes only:

```text
supply_work.supply_hf_inventory_latest_position_semantic
supply_work.supply_hf_inventory_monthly_change_semantic
```

It leads with unit-safe RDT, ACT, primaquine, and artesunate apparent-stock-use
trends; shows contributing HFs and evidence limits; cross-filters by geography,
product, HF, and month; and drills to exact HF position/change trace keys.

Repository assets:

- `apply_supply_hf_inventory_superset_dashboard.py`
- `validate_supply_hf_inventory_superset_dashboard.py`
- `HF_INVENTORY_DASHBOARD_GUIDE.md`
- `HF_STOCK_DASHBOARD_GLOSSARY_AR.md`
- `HF_STOCK_MANAGEMENT_REVIEW_BRIEF.md`
- `SUPPLY_BI_ASSET_REGISTRY.md`
- `../stock_domain/contracts/HF_INVENTORY_DASHBOARD_PRESENTATION_CONTRACT.md`
- `../stock_domain/provenance/sequence10_hf_stock_management_dashboard_2026-07-14.md`

Apply and validate:

```bash
ssh -o BatchMode=yes -o ConnectTimeout=20 nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < scripts/supply/dashboards/apply_supply_hf_inventory_superset_dashboard.py

ssh -o BatchMode=yes -o ConnectTimeout=20 nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < scripts/supply/dashboards/validate_supply_hf_inventory_superset_dashboard.py
```

The draft remains unpublished until user review. Dashboard 190 and
Task36/Task37/Task39 are not inputs.

## AMDD/Routine Boundary Investigation (Investigative)

Live dashboard:

```text
AMDD/Routine Boundary Investigation
https://analytics.nmcpye.org/superset/dashboard/190/
```

Source surfaces:

```text
supply_work.supply_amdd_boundary_stock_position_dashboard
supply_work.supply_amdd_boundary_mu_stock_summary_dashboard
supply_work.supply_amdd_routine_boundary_reporting_projection
supply_work.supply_amdd_routine_boundary_issue_queue
supply_work.supply_amdd_routine_boundary_source_trace
```

Automation:

- `apply_supply_amdd_boundary_superset_dashboard.py` creates or updates the
  five Superset datasets, eleven saved charts, dashboard layout, native
  filters, column labels/descriptions, and metric labels/descriptions.
- `validate_supply_amdd_boundary_superset_dashboard.py` checks the live
  dashboard attachment, dataset metadata, chart attachment, and source row
  counts.

User guide:

- `SUPPLY_AMDD_BOUNDARY_DASHBOARD_GLOSSARY_EN.md`

Provenance:

- `../provenance/task38_supply_amdd_boundary_superset_dashboard_2026-07-12.md`
- `../provenance/task39_supply_amdd_boundary_dashboard_presentation_2026-07-12.md`

Run from this repository when the Superset k8s SSH path is available:

```bash
ssh -o BatchMode=yes -o ConnectTimeout=20 nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < scripts/supply/dashboards/apply_supply_amdd_boundary_superset_dashboard.py

ssh -o BatchMode=yes -o ConnectTimeout=20 nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < scripts/supply/dashboards/validate_supply_amdd_boundary_superset_dashboard.py
```

The dashboard first reads Task39 stock-position and MU-summary presentation
surfaces, then retains Task37 issue queue and source trace for drilldown. It
must not consume raw `public`, pivot facts, observed detail rows, parked
middle-chain templates, or old supply BI artifacts.
