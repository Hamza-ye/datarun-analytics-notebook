-- Build the canonical-backed routine ledger join trial.
--
-- Grain:
-- - one detail row from supply_regular_stock_event_fact_canonical_trial.
--
-- Separation of concerns:
-- - observed work comes from canonical event/value projections.
-- - planned receipt target HF comes from ref_core.target_list.
-- - receipt source MU comes from ref_core.relationship.
-- - receipt route/catchment context still comes from
--   supply_routine_mu_authority_input until promoted separately.
-- - stocktake target HF identity still comes from the stock org unit bridge.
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
),
receipt_target AS (
    SELECT
        tl.target_list_key,
        tl.source_authority_key,
        tl.assignment_uid,
        tl.target_entity_code AS target_hf_code,
        tl.target_entity_name AS target_hf_name,
        tl.target_bridge_method AS target_hf_match_method,
        tl.quality_status AS target_hf_status
    FROM ref_core.target_list tl
    WHERE tl.source_authority_key = 'supply_routine_receipt_scope'
),
receipt_source_mu AS (
    SELECT
        r.relationship_key,
        r.source_authority,
        r.team_uid,
        r.target_org_unit_uid AS source_mu_org_unit_uid,
        r.target_org_unit_code AS source_mu_org_unit_code,
        r.target_org_unit_name AS source_mu_org_unit_name,
        CASE
            WHEN r.quality_status = 'valid' THEN 'valid'
            WHEN r.quality_status = 'ambiguous' THEN 'ambiguous'
            WHEN r.notes = 'no_team_user' THEN 'no_team_user'
            WHEN r.notes = 'no_mu_user_group' THEN 'no_mu_user_group'
            ELSE 'unresolved'
        END AS source_mu_context_status
    FROM ref_core.relationship r
    WHERE r.relationship_type = 'team_position_source_mu_context'
      AND r.activity_uid = 'OKP7MWeEEZe'
      AND r.template_uid = 'z0xxGWenaov'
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
    CASE WHEN f.movement_type = 'receipt' THEN rsm.source_mu_org_unit_uid END
        AS source_mu_org_unit_uid,
    CASE WHEN f.movement_type = 'receipt' THEN rsm.source_mu_org_unit_code END
        AS source_mu_org_unit_code,
    CASE WHEN f.movement_type = 'receipt' THEN rsm.source_mu_org_unit_name END
        AS source_mu_org_unit_name,
    CASE
        WHEN f.movement_type = 'receipt' THEN rt.target_hf_code
        WHEN f.movement_type = 'stocktake' THEN st.target_hf_code
    END AS target_hf_code,
    CASE
        WHEN f.movement_type = 'receipt' THEN rt.target_hf_name
        WHEN f.movement_type = 'stocktake' THEN st.target_hf_name
    END AS target_hf_name,
    CASE
        WHEN f.movement_type = 'receipt' THEN rt.target_hf_match_method
        WHEN f.movement_type = 'stocktake' THEN st.target_hf_match_method
    END AS target_hf_match_method,
    CASE
        WHEN f.movement_type = 'receipt' THEN rt.target_hf_status
        WHEN f.movement_type = 'stocktake' THEN st.target_hf_status
    END AS target_hf_status,
    CASE WHEN f.movement_type = 'receipt' THEN rt.target_list_key END
        AS target_list_key,
    CASE WHEN f.movement_type = 'receipt' THEN rt.source_authority_key END
        AS target_list_source_authority_key,
    CASE WHEN f.movement_type = 'receipt' THEN rsm.relationship_key END
        AS source_mu_relationship_key,
    CASE WHEN f.movement_type = 'receipt' THEN rsm.source_authority END
        AS source_mu_source_authority_key,
    CASE WHEN f.movement_type = 'receipt' THEN rsm.source_mu_context_status END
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
        WHEN f.movement_type = 'receipt'
         AND COALESCE(rsm.source_mu_context_status, 'unresolved') = 'valid'
         AND COALESCE(rt.target_hf_status, 'unresolved') = 'valid'
         AND a.route_context_status = 'same_mu' THEN 'valid'
        WHEN f.movement_type = 'receipt'
         AND COALESCE(rsm.source_mu_context_status, 'unresolved') = 'valid'
         AND COALESCE(rt.target_hf_status, 'unresolved') IN (
             'valid',
             'valid_with_warning'
         ) THEN 'valid_with_warning'
        WHEN f.movement_type = 'receipt' THEN 'unresolved'
        WHEN f.movement_type = 'stocktake'
         AND st.target_hf_status = 'valid' THEN 'valid'
        WHEN f.movement_type = 'stocktake'
         AND st.target_hf_status = 'valid_with_warning' THEN 'valid_with_warning'
        ELSE 'unresolved'
    END AS authority_status,
    CASE
        WHEN f.movement_type = 'receipt'
            THEN 'ref_core.target_list + ref_core.relationship + supply_routine_mu_authority_input_route_context'
        WHEN f.movement_type = 'stocktake'
            THEN 'stocktake_assignment_org_unit_hf_bridge'
    END AS authority_source,
    CASE
        WHEN f.movement_type = 'receipt'
            THEN 'planned_scope:ref_core_target_list_and_mu_context'
        WHEN f.movement_type = 'stocktake'
            THEN 'planned_scope:stocktake_assignment_target_only'
    END AS planned_scope_policy,
    now() AS trial_build_timestamp
FROM supply_work.supply_regular_stock_event_fact_canonical_trial f
LEFT JOIN supply_work.supply_routine_mu_authority_input a
    ON a.assignment_uid = f.assigned_assignment_uid
   AND f.movement_type = 'receipt'
LEFT JOIN receipt_target rt
    ON rt.assignment_uid = f.assigned_assignment_uid
   AND f.movement_type = 'receipt'
LEFT JOIN receipt_source_mu rsm
    ON rsm.team_uid = f.assigned_team_uid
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
