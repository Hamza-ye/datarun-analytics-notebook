# Stock Domain Modeling Program

This program defines the durable supply/stock model between DataRun source
evidence and consumer analytics. It keeps routine and campaign provenance,
stock facts, derived state, consumer semantics, and BI presentation as separate
layers.

```text
source evidence -> reference and identity -> domain facts -> derived state
-> consumer semantics -> BI presentation
```

## Authority

1. [Platform source contract](../../../upstream/PLATFORM_CANONICAL_SOURCE_CONTRACT.md)
2. [Reference layering contract](../../../upstream/REFERENCE_LIST_LAYERING_CONTRACT.md)
3. Accepted supply [contracts](../contracts/)
4. Dated supply [provenance](../provenance/) and profile evidence
5. Accepted stock-domain [decisions](decisions/) and [models](models/)
6. Consumer semantic and presentation [contracts](contracts/)

Use the [decision-gate register](decisions/STOCK_DOMAIN_DECISION_GATE_REGISTER.md)
for current standing and unresolved triggers.

## Active HF Delivery

- [Logical contract](contracts/HF_INVENTORY_LOGICAL_CONTRACT.md)
- [Semantic contract](contracts/HF_INVENTORY_SEMANTIC_CONTRACT.md)
- [HF stock dashboard contract](contracts/HF_INVENTORY_DASHBOARD_PRESENTATION_CONTRACT.md)
- [Malaria service alignment contract](contracts/HF_MALARIA_SERVICE_ALIGNMENT_CONTRACT.md)
- Replayable SQL: lower layers
  [build](../scripts/70_build_supply_hf_inventory_lower_layers.sql) /
  [check](../scripts/71_check_supply_hf_inventory_lower_layers.sql), semantic
  products [build](../scripts/72_build_supply_hf_inventory_semantic_products.sql) /
  [check](../scripts/73_check_supply_hf_inventory_semantic_products.sql), and
  service alignment
  [build](../scripts/74_build_supply_hf_malaria_service_alignment.sql) /
  [check](../scripts/75_check_supply_hf_malaria_service_alignment.sql).

## Directory Map

- [charter](charter/): scope and consumer boundary.
- [decisions](decisions/): accepted decisions and the active gate register.
- [models](models/): technology-neutral domain and handoff models.
- [contracts](contracts/): logical, semantic, and presentation contracts.
- [discovery](discovery/): reproducible assessment inputs and SQL.
- [provenance](provenance/): dated findings and validation results.
- [runbooks](runbooks/): operational procedures.
- [glossary](glossary/): domain vocabulary and assertion register.
