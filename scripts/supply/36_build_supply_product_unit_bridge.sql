-- Build the supply product/unit bridge for profiled supply categories.
--
-- Current scope: all routine and AMDD categories profiled in
-- task21_supply_product_unit_conventions_2026-07-03.md.
--
-- valid_with_warning rows let downstream work move forward without pretending
-- every product/unit decision is settled.
--
-- This table does not define observed event extraction, authority scope,
-- inventory consumption, completeness, campaign closeout, or BI metrics.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_product_unit_bridge;

CREATE TABLE supply_work.supply_product_unit_bridge (
    source_system text NOT NULL,
    source_category_value text NOT NULL,
    source_quantity_context text NOT NULL,
    product_key text NOT NULL,
    product_family text NOT NULL,
    submitted_unit_key text NOT NULL,
    base_unit_key text NOT NULL,
    base_unit_multiplier numeric NOT NULL,
    rule_status text NOT NULL,
    rule_status_reason text NOT NULL,
    decision_gate_id text,
    contract_reference text NOT NULL,
    evidence_reference text NOT NULL,
    loaded_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT supply_product_unit_bridge_pk PRIMARY KEY (
        source_system,
        source_category_value,
        source_quantity_context
    ),
    CONSTRAINT supply_product_unit_bridge_multiplier_chk
        CHECK (base_unit_multiplier > 0),
    CONSTRAINT supply_product_unit_bridge_status_chk
        CHECK (
            rule_status IN (
                'valid',
                'valid_with_warning'
            )
        ),
    CONSTRAINT supply_product_unit_bridge_gate_chk
        CHECK (
            decision_gate_id IS NULL
            OR rule_status = 'valid_with_warning'
        )
);

INSERT INTO supply_work.supply_product_unit_bridge (
    source_system,
    source_category_value,
    source_quantity_context,
    product_key,
    product_family,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier,
    rule_status,
    rule_status_reason,
    decision_gate_id,
    contract_reference,
    evidence_reference
)
VALUES
    (
        'datarun_public',
        'MRDT25',
        'movement_quantity',
        'mrdt',
        'mRDT',
        'pack_25_cassettes',
        'cassette',
        25,
        'valid',
        'reviewed_category_unit_rule',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'mrdt_cassette',
        'stocktake_balance',
        'mrdt',
        'mRDT',
        'cassette',
        'cassette',
        1,
        'valid',
        'reviewed_category_unit_rule',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'DRDT10',
        'movement_quantity',
        'drdt',
        'dRDT',
        'pack_10_cassettes',
        'cassette',
        10,
        'valid',
        'reviewed_category_unit_rule',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'drdt_cassette',
        'stocktake_balance',
        'drdt',
        'dRDT',
        'cassette',
        'cassette',
        1,
        'valid',
        'reviewed_category_unit_rule',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'ARTINJ',
        'movement_quantity',
        'artesunate_injection',
        'artesunate_injection',
        'ampoule',
        'ampoule',
        1,
        'valid',
        'reviewed_category_unit_rule',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'Artesunate_60_mg_ampoule',
        'stocktake_balance',
        'artesunate_injection',
        'artesunate_injection',
        'ampoule',
        'ampoule',
        1,
        'valid',
        'reviewed_category_unit_rule',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'ACT20',
        'movement_quantity',
        'act20',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'act20_tape',
        'stocktake_balance',
        'act20',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'ACT40',
        'movement_quantity',
        'act40',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'act40_tape',
        'stocktake_balance',
        'act40',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'ACT60',
        'movement_quantity',
        'act60',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'act60_tape',
        'stocktake_balance',
        'act60',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'ACT80',
        'movement_quantity',
        'act80',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'act80_tape',
        'stocktake_balance',
        'act80',
        'ACT',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'PMQ15MGTape10Tablets',
        'movement_quantity',
        'primaquine_15mg',
        'primaquine',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'Primaquin_15_mg_tablet',
        'stocktake_balance',
        'primaquine_15mg',
        'primaquine',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'PMQTape10Tablets',
        'movement_quantity',
        'primaquine_7_5mg',
        'primaquine',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    ),
    (
        'datarun_public',
        'Primaquin_7.5_mg_tablet',
        'stocktake_balance',
        'primaquine_7_5mg',
        'primaquine',
        'current_convention_unit',
        'current_convention_unit',
        1,
        'valid',
        'current_convention_unit',
        NULL,
        'scripts/supply/contracts/SUPPLY_PRODUCT_UNIT_BRIDGE_CONTRACT.md',
        'scripts/supply/provenance/task21_supply_product_unit_conventions_2026-07-03.md'
    );

COMMENT ON TABLE supply_work.supply_product_unit_bridge IS
    'Supply product/unit bridge for profiled routine and AMDD category/source-quantity-context rules; not a product master.';
