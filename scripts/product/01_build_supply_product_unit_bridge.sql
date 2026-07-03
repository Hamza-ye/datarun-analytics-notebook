-- Build the supply product/unit bridge for the accepted product slice.
--
-- Current scope: routine RDT category/value-role rules only.
--
-- This table does not define observed event extraction, authority scope,
-- inventory consumption, completeness, or BI metrics.

CREATE SCHEMA IF NOT EXISTS product_work;

DROP TABLE IF EXISTS product_work.supply_product_unit_bridge;

CREATE TABLE product_work.supply_product_unit_bridge (
    source_system text NOT NULL,
    source_category_value text NOT NULL,
    accepted_value_role text NOT NULL,
    product_key text NOT NULL,
    product_family text NOT NULL,
    submitted_unit_key text NOT NULL,
    base_unit_key text NOT NULL,
    base_unit_multiplier numeric NOT NULL,
    rule_status text NOT NULL,
    decision_gate_id text,
    contract_reference text NOT NULL,
    evidence_reference text NOT NULL,
    loaded_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT supply_product_unit_bridge_pk PRIMARY KEY (
        source_system,
        source_category_value,
        accepted_value_role
    ),
    CONSTRAINT supply_product_unit_bridge_multiplier_chk
        CHECK (base_unit_multiplier > 0),
    CONSTRAINT supply_product_unit_bridge_status_chk
        CHECK (rule_status IN ('accepted', 'provisional'))
);

INSERT INTO product_work.supply_product_unit_bridge (
    source_system,
    source_category_value,
    accepted_value_role,
    product_key,
    product_family,
    submitted_unit_key,
    base_unit_key,
    base_unit_multiplier,
    rule_status,
    decision_gate_id,
    contract_reference,
    evidence_reference
)
VALUES
    (
        'datarun_public',
        'MRDT25',
        'receipt_quantity',
        'mrdt',
        'mRDT',
        'pack_25_cassettes',
        'cassette',
        25,
        'accepted',
        NULL,
        'scripts/product/SUPPLY_PRODUCT_UNIT_CONTRACT.md',
        'scripts/product/task01_rdt_product_value_role_profile_2026-07-03.md'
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
        'accepted',
        NULL,
        'scripts/product/SUPPLY_PRODUCT_UNIT_CONTRACT.md',
        'scripts/product/task01_rdt_product_value_role_profile_2026-07-03.md'
    ),
    (
        'datarun_public',
        'DRDT10',
        'receipt_quantity',
        'drdt',
        'dRDT',
        'pack_10_cassettes',
        'cassette',
        10,
        'accepted',
        NULL,
        'scripts/product/SUPPLY_PRODUCT_UNIT_CONTRACT.md',
        'scripts/product/task01_rdt_product_value_role_profile_2026-07-03.md'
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
        'accepted',
        NULL,
        'scripts/product/SUPPLY_PRODUCT_UNIT_CONTRACT.md',
        'scripts/product/task01_rdt_product_value_role_profile_2026-07-03.md'
    );

COMMENT ON TABLE product_work.supply_product_unit_bridge IS
    'MVP supply product/unit bridge. Current accepted scope is routine RDT source category/value-role rules only.';
