# Supply Superset Dashboards

This directory contains supply dashboard automation and user-facing guides.
Superset asset IDs are in the [BI asset registry](SUPPLY_BI_ASSET_REGISTRY.md).
Business meaning and allowed
inputs remain in the linked presentation contracts.

The documents here describe first versions, on the dates they carry. Which dashboards exist today, and how they look,
is known [only in Superset](../../../superset-lab/START_HERE.md#dashboards-superset-owns-them).

| dashboard | contract | automation | guide |
| --- | --- | --- | --- |
| Malaria Service and HF Stock Alignment | [contract](../stock_domain/contracts/HF_MALARIA_SERVICE_ALIGNMENT_CONTRACT.md) | [apply](apply_supply_hf_malaria_service_alignment_dashboard.py) / [validate](validate_supply_hf_malaria_service_alignment_dashboard.py) | [Arabic guide](HF_MALARIA_SERVICE_ALIGNMENT_GUIDE_AR.md) |
| HF Stock, Use & Reporting Coverage | [contract](../stock_domain/contracts/HF_INVENTORY_DASHBOARD_PRESENTATION_CONTRACT.md) | [apply](apply_supply_hf_inventory_superset_dashboard.py) / [validate](validate_supply_hf_inventory_superset_dashboard.py) | [guide](HF_INVENTORY_DASHBOARD_GUIDE.md) / [Arabic glossary](HF_STOCK_DASHBOARD_GLOSSARY_AR.md) |
| AMDD/Routine Boundary Investigation | [contract](../contracts/SUPPLY_AMDD_BOUNDARY_DASHBOARD_PRESENTATION_CONTRACT.md) | [apply](apply_supply_amdd_boundary_superset_dashboard.py) / [validate](validate_supply_amdd_boundary_superset_dashboard.py) | [English glossary](SUPPLY_AMDD_BOUNDARY_DASHBOARD_GLOSSARY_EN.md) |

Before applying or validating Superset assets, follow the repository
[Superset entry point](../../../superset-lab/START_HERE.md). Dated build and
validation results belong in [supply provenance](../provenance/).
