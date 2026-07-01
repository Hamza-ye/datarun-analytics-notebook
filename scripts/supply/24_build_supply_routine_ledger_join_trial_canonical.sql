-- Build the canonical-backed routine ledger join trial.
--
-- Grain:
-- - one detail row from supply_regular_stock_event_fact_canonical_trial.
--
-- Separation of concerns:
-- - observed work comes from canonical event/value projections.
-- - planned receipt authority comes from supply_routine_mu_authority_input.
-- - target HF identity comes from the HF registry or the explicit MVP bridge.
--
-- This is still an MVP join trial, not a final ledger.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_routine_ledger_join_trial_canonical;

CREATE TABLE supply_work.supply_routine_ledger_join_trial_canonical AS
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
    FROM supply_work.supply_regular_stock_event_fact_canonical_trial f
    LEFT JOIN hf_registry hf
        ON hf.hf_code = f.stock_org_unit_code::text
    WHERE f.movement_type = 'stocktake'
      AND f.row_role = 'detail'
)
SELECT
    f.source_row_id AS ledger_trial_key,
    'supply_regular_stock_event_fact_canonical_trial'::text
        AS observed_work_source_surface,
    f.source_layer AS observed_work_source_layer,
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
    END AS authority_source,
    CASE
        WHEN f.movement_type = 'receipt'
            THEN 'planned_scope:assignment_form_permission_and_mu_authority'
        WHEN f.movement_type = 'stocktake'
            THEN 'planned_scope:stocktake_assignment_target_only'
    END AS planned_scope_policy,
    now() AS trial_build_timestamp
FROM supply_work.supply_regular_stock_event_fact_canonical_trial f
LEFT JOIN supply_work.supply_routine_mu_authority_input a
    ON a.assignment_uid = f.assigned_assignment_uid
   AND f.movement_type = 'receipt'
LEFT JOIN stocktake_target st
    ON st.source_row_id = f.source_row_id
WHERE f.row_role = 'detail';

CREATE UNIQUE INDEX supply_routine_ledger_join_trial_canon_key_idx
    ON supply_work.supply_routine_ledger_join_trial_canonical (ledger_trial_key);

CREATE INDEX supply_routine_ledger_join_trial_canon_status_idx
    ON supply_work.supply_routine_ledger_join_trial_canonical (
        movement_type,
        authority_status
    );

CREATE INDEX supply_routine_ledger_join_trial_canon_hf_commodity_idx
    ON supply_work.supply_routine_ledger_join_trial_canonical (
        target_hf_code,
        commodity_key
    );

COMMENT ON TABLE supply_work.supply_routine_ledger_join_trial_canonical IS
    'Active canonical-backed MVP join surface from observed regular stock events to routine authority context. Detail rows only; not a final ledger.';
