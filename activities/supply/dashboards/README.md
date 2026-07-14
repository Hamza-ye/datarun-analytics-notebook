# Supply Superset Dashboards

Date: 2026-07-14

This folder contains Superset automation and user-facing notes for supply BI
assets. These scripts use Superset app-context Python in the deployment; they
do not use MCP-generated dashboard layouts.

## Malaria Service and HF Stock Alignment

Unpublished management review draft:

```text
Malaria Service and HF Stock Alignment
https://analytics.nmcpye.org/superset/dashboard/192/
```

It consumes only:

```text
supply_work.supply_hf_malaria_service_alignment_semantic
```

The landing view compares mRDT with RDT examinations and ACT/primaquine with
confirmed cases over the same exact HF intervals. Supporting views cover
under-five treatment and severe inpatient care. The hierarchy is national →
governorate → district → HF. Rows excluded from the indicator appear last;
their plain-language reason rows cross-filter the hierarchy and a separate
counterfactual trend so users can see their measurable effect without admitting
them into strict metrics.

All Superset titles, filters, column labels, and status values are English to
avoid mixed-direction rendering. The separate Arabic guide translates and
explains the exact terms shown in the dashboard.

Repository assets:

- `apply_supply_hf_malaria_service_alignment_dashboard.py`
- `validate_supply_hf_malaria_service_alignment_dashboard.py`
- `HF_MALARIA_SERVICE_ALIGNMENT_GUIDE_AR.md`
- `../stock_domain/contracts/HF_MALARIA_SERVICE_ALIGNMENT_CONTRACT.md`
- `../stock_domain/provenance/sequence10_hf_malaria_service_alignment_2026-07-14.md`

The dashboard is intentionally separate from dashboard 191. It reuses the
accepted HF inventory semantic output but does not change routine supply.

## HF Stock, Use & Reporting Coverage

Unpublished management review draft:

```text
HF Stock, Use & Reporting Coverage
https://analytics.nmcpye.org/superset/dashboard/191/
```

The dashboard consumes only:

```text
supply_work.supply_hf_inventory_latest_position_semantic
supply_work.supply_hf_inventory_monthly_change_semantic
supply_work.supply_hf_reporting_coverage_semantic
```

It leads with exact expected, submitted, usable, and follow-up HF reporting
counts; places universal-product coverage beside unit-safe RDT, ACT,
primaquine, and artesunate apparent-stock-use trends; and drills to exact HF
reporting, position, and change trace keys. Selective-product denominators are
not inferred.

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
  < activities/supply/dashboards/apply_supply_hf_inventory_superset_dashboard.py

ssh -o BatchMode=yes -o ConnectTimeout=20 nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < activities/supply/dashboards/validate_supply_hf_inventory_superset_dashboard.py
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
  < activities/supply/dashboards/apply_supply_amdd_boundary_superset_dashboard.py

ssh -o BatchMode=yes -o ConnectTimeout=20 nmcp@k8s-api.lab \
  "kubectl -n superset exec -i deploy/superset -- python -" \
  < activities/supply/dashboards/validate_supply_amdd_boundary_superset_dashboard.py
```

The dashboard first reads Task39 stock-position and MU-summary presentation
surfaces, then retains Task37 issue queue and source trace for drilldown. It
must not consume raw `public`, pivot facts, observed detail rows, parked
middle-chain templates, or old supply BI artifacts.
