-- Build the first routine ledger join trial.
--
-- LEGACY / REMOVAL-BOUND:
-- This build depends on the JSON-backed supply_regular_stock_event_fact.
-- Keep this script only as historical evidence of the pre-canonical join
-- trial. Do not run it for active MVP work.
--
-- Grain:
-- - one detail row from supply_regular_stock_event_fact.
--
-- Purpose:
-- - receipt rows inherit source MU, target HF, route, and authority status from
--   supply_routine_mu_authority_input.
-- - stocktake rows only test target HF bridging from their assignment org unit.
--   They do not infer MU custody.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_routine_ledger_join_trial;

CREATE TABLE supply_work.supply_routine_ledger_join_trial AS
WITH hf_registry AS (
    SELECT
        hf_code::text AS hf_code,
        min(hf_name) AS hf_name
    FROM dims.dim_health_facilities
    GROUP BY hf_code::text
),
stocktake_target AS (
    SELECT
        f.source_row_id,
        COALESCE(hf.hf_code, f.stock_org_unit_code::text) AS target_hf_code,
        COALESCE(hf.hf_name, f.stock_org_unit_name) AS target_hf_name,
        CASE
            WHEN hf.hf_code IS NOT NULL THEN 'dims_hf_code'
            WHEN f.stock_org_unit_code IS NOT NULL
                THEN 'platform_org_unit_code_mvp_bridge'
            ELSE 'unresolved'
        END AS target_hf_match_method,
        CASE
            WHEN hf.hf_code IS NOT NULL THEN 'valid'
            WHEN f.stock_org_unit_code IS NOT NULL THEN 'valid_with_warning'
            ELSE 'unresolved'
        END AS target_hf_status
    FROM supply_work.supply_regular_stock_event_fact f
    LEFT JOIN hf_registry hf
        ON hf.hf_code = f.stock_org_unit_code::text
    WHERE f.movement_type = 'stocktake'
      AND f.row_role = 'detail'
)
SELECT
    f.source_row_id AS ledger_trial_key,
    f.movement_type,
    f.event_id,
    f.parent_event_id,
    f.submission_uid,
    f.assigned_assignment_uid AS assignment_uid,
    f.assigned_team_uid AS team_uid,
    f.actor_team_code,
    f.stock_org_unit_uid,
    f.stock_org_unit_code,
    f.stock_org_unit_name,
    CASE WHEN f.movement_type = 'receipt' THEN a.mu_org_unit_uid END
        AS source_mu_org_unit_uid,
    CASE WHEN f.movement_type = 'receipt' THEN a.mu_org_unit_code END
        AS source_mu_org_unit_code,
    CASE WHEN f.movement_type = 'receipt' THEN a.mu_org_unit_name END
        AS source_mu_org_unit_name,
    CASE
        WHEN f.movement_type = 'receipt' THEN a.target_hf_code
        WHEN f.movement_type = 'stocktake' THEN st.target_hf_code
    END AS target_hf_code,
    CASE
        WHEN f.movement_type = 'receipt' THEN a.target_hf_name
        WHEN f.movement_type = 'stocktake' THEN st.target_hf_name
    END AS target_hf_name,
    CASE
        WHEN f.movement_type = 'receipt' THEN a.target_hf_match_method
        WHEN f.movement_type = 'stocktake' THEN st.target_hf_match_method
    END AS target_hf_match_method,
    CASE
        WHEN f.movement_type = 'receipt' THEN a.target_hf_status
        WHEN f.movement_type = 'stocktake' THEN st.target_hf_status
    END AS target_hf_status,
    CASE WHEN f.movement_type = 'receipt' THEN a.mu_context_status END
        AS source_mu_context_status,
    CASE WHEN f.movement_type = 'receipt' THEN a.route_context_status END
        AS route_context_status,
    f.business_date,
    f.business_month,
    f.commodity_key,
    f.commodity_family,
    CASE
        WHEN f.movement_type = 'receipt' THEN f.receipt_quantity_convention_units
        WHEN f.movement_type = 'stocktake' THEN f.stocktake_balance_convention_units
    END AS quantity_convention_units,
    f.quantity_metric_eligible_flag,
    CASE
        WHEN f.movement_type = 'receipt' THEN COALESCE(a.authority_status, 'unresolved')
        WHEN f.movement_type = 'stocktake'
         AND st.target_hf_status = 'valid' THEN 'valid'
        WHEN f.movement_type = 'stocktake'
         AND st.target_hf_status = 'valid_with_warning' THEN 'valid_with_warning'
        ELSE 'unresolved'
    END AS authority_status,
    CASE
        WHEN f.movement_type = 'receipt'
            THEN 'supply_routine_mu_authority_input'
        WHEN f.movement_type = 'stocktake'
            THEN 'stocktake_assignment_org_unit_hf_bridge'
    END AS authority_source
FROM supply_work.supply_regular_stock_event_fact f
LEFT JOIN supply_work.supply_routine_mu_authority_input a
    ON a.assignment_uid = f.assigned_assignment_uid
   AND f.movement_type = 'receipt'
LEFT JOIN stocktake_target st
    ON st.source_row_id = f.source_row_id
WHERE f.row_role = 'detail';

CREATE UNIQUE INDEX supply_routine_ledger_join_trial_key_idx
    ON supply_work.supply_routine_ledger_join_trial (ledger_trial_key);

CREATE INDEX supply_routine_ledger_join_trial_status_idx
    ON supply_work.supply_routine_ledger_join_trial (
        movement_type,
        authority_status
    );

CREATE INDEX supply_routine_ledger_join_trial_hf_commodity_idx
    ON supply_work.supply_routine_ledger_join_trial (
        target_hf_code,
        commodity_key
    );

COMMENT ON TABLE supply_work.supply_routine_ledger_join_trial IS
    'Legacy ledger join trial over the JSON-backed regular stock fact. Removal-bound historical artifact; use supply_routine_ledger_join_trial_canonical for active MVP work.';
