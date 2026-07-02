-- Build the canonical-backed routine stock movement authority projection.
--
-- Grain:
-- - one detail row from supply_routine_stock_event_fact_canonical.
--
-- Separation of concerns:
-- - observed work comes from canonical event/value projections.
-- - planned receipt target HF comes from ref_core.target_list.
-- - receipt source MU comes from ref_core.relationship.
-- - receipt route/group context comes from ref_core.relationship.
-- - stocktake target HF identity still comes from the stock org unit bridge.
--   That code bridge remains warning-status MVP evidence, not a durable
--   platform selector.
--
-- This is an MVP authority projection, not a final inventory ledger.

CREATE SCHEMA IF NOT EXISTS supply_work;

DROP TABLE IF EXISTS supply_work.supply_routine_stock_movement_authority_projection;
DROP TABLE IF EXISTS supply_work.supply_routine_ledger_join_trial_canonical;

CREATE TABLE supply_work.supply_routine_stock_movement_authority_projection AS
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
    FROM supply_work.supply_routine_stock_event_fact_canonical f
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
        tl.target_org_unit_uid,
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
),
receipt_target_mu_route_group AS (
    SELECT
        r.left_entity_key AS target_org_unit_uid,
        count(DISTINCT r.right_entity_key) FILTER (
            WHERE r.right_entity_key IS NOT NULL
        ) AS target_mu_route_group_count,
        min(r.relationship_key) FILTER (WHERE r.right_entity_key IS NOT NULL)
            AS route_group_relationship_key,
        min(r.source_authority) FILTER (WHERE r.right_entity_key IS NOT NULL)
            AS route_group_source_authority_key,
        min(r.target_org_unit_uid) FILTER (WHERE r.right_entity_key IS NOT NULL)
            AS target_route_mu_org_unit_uid,
        min(r.target_org_unit_code) FILTER (
            WHERE r.right_entity_key IS NOT NULL
        ) AS target_route_mu_org_unit_code,
        min(r.target_org_unit_name) FILTER (
            WHERE r.right_entity_key IS NOT NULL
        ) AS target_route_mu_org_unit_name
    FROM ref_core.relationship r
    WHERE r.relationship_type = 'target_org_unit_mu_route_group_context'
      AND r.source_authority = 'supply_routine_receipt_target_mu_route_group'
      AND r.activity_uid = 'OKP7MWeEEZe'
      AND r.template_uid = 'z0xxGWenaov'
      AND r.quality_status = 'valid'
    GROUP BY r.left_entity_key
)
SELECT
    f.source_row_id AS movement_projection_key,
    'supply_routine_stock_event_fact_canonical'::text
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
    CASE WHEN f.movement_type = 'receipt' THEN rtmg.route_group_relationship_key END
        AS route_group_relationship_key,
    CASE WHEN f.movement_type = 'receipt' THEN rtmg.route_group_source_authority_key END
        AS route_group_source_authority_key,
    CASE WHEN f.movement_type = 'receipt' THEN rtmg.target_route_mu_org_unit_uid END
        AS target_route_mu_org_unit_uid,
    CASE WHEN f.movement_type = 'receipt' THEN rtmg.target_route_mu_org_unit_code END
        AS target_route_mu_org_unit_code,
    CASE WHEN f.movement_type = 'receipt' THEN rtmg.target_route_mu_org_unit_name END
        AS target_route_mu_org_unit_name,
    CASE
        WHEN f.movement_type <> 'receipt' THEN NULL
        WHEN COALESCE(rtmg.target_mu_route_group_count, 0) > 1
            THEN 'ambiguous_target_mu_route_group'
        WHEN rtmg.target_route_mu_org_unit_uid IS NULL
            THEN 'no_target_mu_route_group'
        WHEN rsm.source_mu_org_unit_uid IS NULL
            THEN 'no_team_mu_context'
        WHEN rtmg.target_route_mu_org_unit_uid = rsm.source_mu_org_unit_uid
            THEN 'same_mu'
        ELSE 'cross_mu_route'
    END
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
         AND (
             CASE
                 WHEN f.movement_type <> 'receipt' THEN NULL
                 WHEN COALESCE(rtmg.target_mu_route_group_count, 0) > 1
                     THEN 'ambiguous_target_mu_route_group'
                 WHEN rtmg.target_route_mu_org_unit_uid IS NULL
                     THEN 'no_target_mu_route_group'
                 WHEN rsm.source_mu_org_unit_uid IS NULL
                     THEN 'no_team_mu_context'
                 WHEN rtmg.target_route_mu_org_unit_uid
                    = rsm.source_mu_org_unit_uid THEN 'same_mu'
                 ELSE 'cross_mu_route'
             END
         ) = 'same_mu' THEN 'valid'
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
            THEN 'ref_core.target_list + ref_core.relationship'
        WHEN f.movement_type = 'stocktake'
            THEN 'stocktake_assignment_org_unit_hf_bridge'
    END AS authority_source,
    CASE
        WHEN f.movement_type = 'receipt'
            THEN 'planned_scope:ref_core_target_list_and_mu_context'
        WHEN f.movement_type = 'stocktake'
            THEN 'planned_scope:stocktake_assignment_target_only'
    END AS planned_scope_policy,
    now() AS projection_build_timestamp
FROM supply_work.supply_routine_stock_event_fact_canonical f
LEFT JOIN receipt_target rt
    ON rt.assignment_uid = f.assigned_assignment_uid
   AND f.movement_type = 'receipt'
LEFT JOIN receipt_source_mu rsm
    ON rsm.team_uid = f.assigned_team_uid
   AND f.movement_type = 'receipt'
LEFT JOIN receipt_target_mu_route_group rtmg
    ON rtmg.target_org_unit_uid = rt.target_org_unit_uid
   AND f.movement_type = 'receipt'
LEFT JOIN stocktake_target st
    ON st.source_row_id = f.source_row_id
WHERE f.row_role = 'detail';

CREATE UNIQUE INDEX supply_routine_stock_move_auth_proj_key_idx
    ON supply_work.supply_routine_stock_movement_authority_projection (movement_projection_key);

CREATE INDEX supply_routine_stock_move_auth_proj_status_idx
    ON supply_work.supply_routine_stock_movement_authority_projection (
        movement_type,
        authority_status
    );

CREATE INDEX supply_routine_stock_move_auth_proj_hf_commodity_idx
    ON supply_work.supply_routine_stock_movement_authority_projection (
        target_hf_code,
        commodity_key
    );

COMMENT ON TABLE supply_work.supply_routine_stock_movement_authority_projection IS
    'Active canonical-backed MVP projection from observed routine stock movement rows to routine authority context. Detail rows only; not a final inventory ledger.';
