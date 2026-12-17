-- Check work-schema object disposition against the live database.
--
-- This is read-only. It does not drop or create objects.

\pset null 'NULL'

\echo '1) Disposition registry coverage'
WITH disposition AS (
    SELECT *
    FROM (
        VALUES
            ('supply_work', 'supply_routine_stock_movement_observed_detail', 'candidate', 'observed_work_candidate'),
            ('supply_work', 'supply_routine_authority_exception', 'candidate', 'reference_candidate'),
            ('supply_work', 'supply_routine_authority_exception_active', 'candidate', 'reference_candidate'),
            ('supply_work', 'supply_product_unit_bridge', 'candidate', 'reference_candidate'),
            ('supply_work', 'supply_routine_stock_movement_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_routine_stock_product_quantity_projection', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_routine_stocktake_snapshot_selection', 'candidate', 'inventory_ledger_candidate'),
            ('supply_work', 'supply_routine_inventory_movement_handoff', 'candidate', 'inventory_ledger_candidate'),
            ('supply_work', 'supply_routine_inventory_period_inference', 'candidate', 'inventory_ledger_candidate'),
            ('supply_work', 'supply_campaign_team_movement_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_campaign_team_movement_product_quantity_projection', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_amdd_campaign_observed_detail', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_amdd_campaign_observed_submission_status', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_amdd_inventory_accountability_handoff', 'candidate', 'inventory_ledger_candidate'),
            ('supply_work', 'supply_hf_reporting_observed_overlay', 'candidate', 'downstream_contract_candidate'),
            ('supply_work', 'supply_hf_reporting_completeness_month_mvp', 'candidate', 'downstream_contract_candidate'),
            ('supply_work', 'supply_routine_stock_event_fact_canonical', 'removal_bound', 'removal_bound'),
            ('supply_work', 'routine_stock_canonical_value_projection_stage', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_regular_assignment_roster', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_regular_stock_canonical_value_projection', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_regular_stock_event_fact_canonical_trial', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_regular_stock_event_fact', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_routine_mu_authority_input', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_routine_ledger_join_trial_canonical', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_routine_ledger_join_trial', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_routine_hf_bridge_review', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_hf_reporting_scope_input', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_facility_commodity_period_fact', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_stocktake_completeness_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'iccm_chv_scope_input', 'candidate', 'reference_candidate'),
            ('iccm_work', 'iccm_tfc_chv_authority_input', 'candidate', 'reference_candidate'),
            ('iccm_work', 'iccm_chv_admin_district_input', 'candidate', 'reference_candidate'),
            ('iccm_work', 'iccm_observed_participation', 'candidate', 'observed_work_candidate'),
            ('iccm_work', 'iccm_observed_participation_context', 'candidate', 'domain_projection_candidate'),
            ('iccm_work', 'iccm_service_metric_period', 'candidate', 'service_metric_candidate'),
            ('iccm_work', 'iccm_tfc_monthly_support_metric_period', 'candidate', 'support_reconciliation_candidate'),
            ('iccm_work', 'iccm_chv_tfc_monthly_service_comparison', 'candidate', 'support_reconciliation_candidate'),
            ('iccm_work', 'iccm_scope_quality_summary', 'candidate', 'downstream_contract_candidate'),
            ('iccm_work', 'iccm_observed_work_overlay', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_observed_submission', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_observed_value', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_field_work_observed_detail', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_supervision_observed_detail', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_larvicide_movement_observed_detail', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_entomology_observed_detail', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_scope_readiness_projection', 'candidate', 'domain_projection_candidate'),
            ('lsm_work', 'lsm_field_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('lsm_work', 'lsm_supervision_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('lsm_work', 'lsm_larvicide_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('lsm_work', 'lsm_entomology_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('lsm_work', 'lsm_submission_status_workday', 'candidate', 'downstream_contract_candidate'),
            ('lsm_work', 'lsm_field_progress_workday', 'candidate', 'service_metric_candidate'),
            ('lsm_work', 'lsm_field_risk_response_workday', 'candidate', 'service_metric_candidate'),
            ('lsm_work', 'lsm_supervision_progress_workday', 'candidate', 'support_reconciliation_candidate'),
            ('lsm_work', 'lsm_larvicide_reported_workday', 'candidate', 'support_reconciliation_candidate'),
            ('lsm_work', 'lsm_entomology_observation_summary', 'candidate', 'service_metric_candidate'),
            ('lsm_work', 'lsm_data_quality_issue', 'candidate', 'downstream_contract_candidate'),
            ('iccm_work', 'chv_assignment_roster', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_submitted_work_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_service_volume_month_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_stock_pressure_month_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_reporting_readiness_month_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_supervision_visit_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_monthly_tfc_support_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_hf_catchment_support_slice', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_admin_context', 'removal_bound', 'removal_bound'),
            ('itn_work', 'itn_parameter', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_officer_team', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_column_description', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_column_text', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_submission', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_submission_row', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_submission_value', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_distribution_day', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_assignment_context', 'candidate', 'domain_projection_candidate'),
            ('itn_work', 'itn_refresh_log', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_visit_fact', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_household_fact', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_fact_check', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_locality_progress', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_team_progress', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_household_fact_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_locality_progress_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_team_progress_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_list_entry', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_list_entry_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_visit_fact_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_stock_pile', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_stock_pile_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_household_pair', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_household_pair_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_stock_movement_fact', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_stock_team_day', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_stock_warehouse_day', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_stock_transfer', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_past_locality', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_list_household', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_locality_lineage', 'candidate', 'downstream_contract_candidate')
    ) AS v(schema_name, object_name, disposition, surface_lane)
),
live_object AS (
    SELECT
        n.nspname AS schema_name,
        c.relname AS object_name,
        CASE c.relkind
            WHEN 'r' THEN 'table'
            WHEN 'v' THEN 'view'
            WHEN 'm' THEN 'materialized_view'
            WHEN 'p' THEN 'partitioned_table'
            ELSE c.relkind::text
        END AS object_type,
        pg_total_relation_size(c.oid) AS bytes
    FROM pg_class c
    JOIN pg_namespace n
        ON n.oid = c.relnamespace
    WHERE n.nspname IN ('supply_work', 'iccm_work', 'lsm_work', 'itn_work')
      AND c.relkind IN ('r', 'v', 'm', 'p')
)
SELECT
    COALESCE(l.schema_name, d.schema_name) AS schema_name,
    COALESCE(l.object_name, d.object_name) AS object_name,
    COALESCE(l.object_type, 'missing_from_db') AS object_type,
    COALESCE(d.disposition, 'unclassified_live_object') AS disposition,
    COALESCE(d.surface_lane, 'unclassified') AS surface_lane,
    l.bytes
FROM live_object l
FULL JOIN disposition d
    ON d.schema_name = l.schema_name
   AND d.object_name = l.object_name
WHERE d.object_name IS NULL
   OR (
       l.object_name IS NULL
       AND d.disposition = 'candidate'
   )
ORDER BY schema_name, object_name;

\echo '2) Size by disposition'
WITH disposition AS (
    SELECT *
    FROM (
        VALUES
            ('supply_work', 'supply_routine_stock_movement_observed_detail', 'candidate', 'observed_work_candidate'),
            ('supply_work', 'supply_routine_authority_exception', 'candidate', 'reference_candidate'),
            ('supply_work', 'supply_routine_authority_exception_active', 'candidate', 'reference_candidate'),
            ('supply_work', 'supply_product_unit_bridge', 'candidate', 'reference_candidate'),
            ('supply_work', 'supply_routine_stock_movement_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_routine_stock_product_quantity_projection', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_routine_stocktake_snapshot_selection', 'candidate', 'inventory_ledger_candidate'),
            ('supply_work', 'supply_routine_inventory_movement_handoff', 'candidate', 'inventory_ledger_candidate'),
            ('supply_work', 'supply_routine_inventory_period_inference', 'candidate', 'inventory_ledger_candidate'),
            ('supply_work', 'supply_campaign_team_movement_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_campaign_team_movement_product_quantity_projection', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_amdd_campaign_observed_detail', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_amdd_campaign_observed_submission_status', 'candidate', 'domain_projection_candidate'),
            ('supply_work', 'supply_amdd_inventory_accountability_handoff', 'candidate', 'inventory_ledger_candidate'),
            ('supply_work', 'supply_hf_reporting_observed_overlay', 'candidate', 'downstream_contract_candidate'),
            ('supply_work', 'supply_hf_reporting_completeness_month_mvp', 'candidate', 'downstream_contract_candidate'),
            ('supply_work', 'supply_routine_stock_event_fact_canonical', 'removal_bound', 'removal_bound'),
            ('supply_work', 'routine_stock_canonical_value_projection_stage', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_regular_assignment_roster', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_regular_stock_canonical_value_projection', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_regular_stock_event_fact_canonical_trial', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_regular_stock_event_fact', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_routine_mu_authority_input', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_routine_ledger_join_trial_canonical', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_routine_ledger_join_trial', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_routine_hf_bridge_review', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_hf_reporting_scope_input', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_facility_commodity_period_fact', 'removal_bound', 'removal_bound'),
            ('supply_work', 'supply_stocktake_completeness_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'iccm_chv_scope_input', 'candidate', 'reference_candidate'),
            ('iccm_work', 'iccm_tfc_chv_authority_input', 'candidate', 'reference_candidate'),
            ('iccm_work', 'iccm_chv_admin_district_input', 'candidate', 'reference_candidate'),
            ('iccm_work', 'iccm_observed_participation', 'candidate', 'observed_work_candidate'),
            ('iccm_work', 'iccm_observed_participation_context', 'candidate', 'domain_projection_candidate'),
            ('iccm_work', 'iccm_service_metric_period', 'candidate', 'service_metric_candidate'),
            ('iccm_work', 'iccm_tfc_monthly_support_metric_period', 'candidate', 'support_reconciliation_candidate'),
            ('iccm_work', 'iccm_chv_tfc_monthly_service_comparison', 'candidate', 'support_reconciliation_candidate'),
            ('iccm_work', 'iccm_scope_quality_summary', 'candidate', 'downstream_contract_candidate'),
            ('iccm_work', 'iccm_observed_work_overlay', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_observed_submission', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_observed_value', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_field_work_observed_detail', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_supervision_observed_detail', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_larvicide_movement_observed_detail', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_entomology_observed_detail', 'candidate', 'observed_work_candidate'),
            ('lsm_work', 'lsm_scope_readiness_projection', 'candidate', 'domain_projection_candidate'),
            ('lsm_work', 'lsm_field_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('lsm_work', 'lsm_supervision_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('lsm_work', 'lsm_larvicide_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('lsm_work', 'lsm_entomology_authority_projection', 'candidate', 'domain_projection_candidate'),
            ('lsm_work', 'lsm_submission_status_workday', 'candidate', 'downstream_contract_candidate'),
            ('lsm_work', 'lsm_field_progress_workday', 'candidate', 'service_metric_candidate'),
            ('lsm_work', 'lsm_field_risk_response_workday', 'candidate', 'service_metric_candidate'),
            ('lsm_work', 'lsm_supervision_progress_workday', 'candidate', 'support_reconciliation_candidate'),
            ('lsm_work', 'lsm_larvicide_reported_workday', 'candidate', 'support_reconciliation_candidate'),
            ('lsm_work', 'lsm_entomology_observation_summary', 'candidate', 'service_metric_candidate'),
            ('lsm_work', 'lsm_data_quality_issue', 'candidate', 'downstream_contract_candidate'),
            ('iccm_work', 'chv_assignment_roster', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_submitted_work_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_service_volume_month_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_stock_pressure_month_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_reporting_readiness_month_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_supervision_visit_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_monthly_tfc_support_fact', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_hf_catchment_support_slice', 'removal_bound', 'removal_bound'),
            ('iccm_work', 'chv_admin_context', 'removal_bound', 'removal_bound'),
            ('itn_work', 'itn_parameter', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_officer_team', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_column_description', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_column_text', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_submission', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_submission_row', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_submission_value', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_distribution_day', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_assignment_context', 'candidate', 'domain_projection_candidate'),
            ('itn_work', 'itn_refresh_log', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_visit_fact', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_household_fact', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_fact_check', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_locality_progress', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_team_progress', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_household_fact_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_locality_progress_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_team_progress_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_list_entry', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_list_entry_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_visit_fact_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_stock_pile', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_stock_pile_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_household_pair', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_household_pair_v', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_stock_movement_fact', 'candidate', 'observed_work_candidate'),
            ('itn_work', 'itn_stock_team_day', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_stock_warehouse_day', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_stock_transfer', 'candidate', 'downstream_contract_candidate'),
            ('itn_work', 'itn_past_locality', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_list_household', 'candidate', 'reference_candidate'),
            ('itn_work', 'itn_locality_lineage', 'candidate', 'downstream_contract_candidate')
    ) AS v(schema_name, object_name, disposition, surface_lane)
),
live_object AS (
    SELECT
        n.nspname AS schema_name,
        c.relname AS object_name,
        pg_total_relation_size(c.oid) AS bytes
    FROM pg_class c
    JOIN pg_namespace n
        ON n.oid = c.relnamespace
    WHERE n.nspname IN ('supply_work', 'iccm_work', 'lsm_work', 'itn_work')
      AND c.relkind IN ('r', 'v', 'm', 'p')
)
SELECT
    d.disposition,
    d.surface_lane,
    count(*) AS objects,
    pg_size_pretty(sum(l.bytes)) AS total_size
FROM disposition d
JOIN live_object l
    ON l.schema_name = d.schema_name
   AND l.object_name = d.object_name
GROUP BY d.disposition, d.surface_lane
ORDER BY d.disposition, d.surface_lane;

\echo '3) Database dependencies on removal-bound objects'
WITH disposition AS (
    SELECT *
    FROM (
        VALUES
            ('supply_work', 'supply_routine_stock_event_fact_canonical'),
            ('supply_work', 'routine_stock_canonical_value_projection_stage'),
            ('supply_work', 'supply_regular_assignment_roster'),
            ('supply_work', 'supply_regular_stock_canonical_value_projection'),
            ('supply_work', 'supply_regular_stock_event_fact_canonical_trial'),
            ('supply_work', 'supply_regular_stock_event_fact'),
            ('supply_work', 'supply_routine_mu_authority_input'),
            ('supply_work', 'supply_routine_ledger_join_trial_canonical'),
            ('supply_work', 'supply_routine_ledger_join_trial'),
            ('supply_work', 'supply_routine_hf_bridge_review'),
            ('supply_work', 'supply_hf_reporting_scope_input'),
            ('supply_work', 'supply_facility_commodity_period_fact'),
            ('supply_work', 'supply_stocktake_completeness_fact'),
            ('iccm_work', 'chv_assignment_roster'),
            ('iccm_work', 'chv_submitted_work_fact'),
            ('iccm_work', 'chv_service_volume_month_fact'),
            ('iccm_work', 'chv_stock_pressure_month_fact'),
            ('iccm_work', 'chv_reporting_readiness_month_fact'),
            ('iccm_work', 'chv_supervision_visit_fact'),
            ('iccm_work', 'chv_monthly_tfc_support_fact'),
            ('iccm_work', 'chv_hf_catchment_support_slice'),
            ('iccm_work', 'chv_admin_context')
    ) AS v(schema_name, object_name)
),
removal_object AS (
    SELECT
        c.oid,
        n.nspname AS schema_name,
        c.relname AS object_name
    FROM pg_class c
    JOIN pg_namespace n
        ON n.oid = c.relnamespace
    JOIN disposition d
        ON d.schema_name = n.nspname
       AND d.object_name = c.relname
),
dependent_object AS (
    SELECT DISTINCT
        ro.schema_name AS removal_schema,
        ro.object_name AS removal_object,
        dep_ns.nspname AS dependent_schema,
        dep_cls.relname AS dependent_object,
        CASE dep_cls.relkind
            WHEN 'r' THEN 'table'
            WHEN 'v' THEN 'view'
            WHEN 'm' THEN 'materialized_view'
            WHEN 'p' THEN 'partitioned_table'
            ELSE dep_cls.relkind::text
        END AS dependent_type
    FROM removal_object ro
    JOIN pg_depend dep
        ON dep.refobjid = ro.oid
    JOIN pg_rewrite rw
        ON rw.oid = dep.objid
    JOIN pg_class dep_cls
        ON dep_cls.oid = rw.ev_class
    JOIN pg_namespace dep_ns
        ON dep_ns.oid = dep_cls.relnamespace
    WHERE dep_cls.oid <> ro.oid
)
SELECT *
FROM dependent_object
ORDER BY removal_schema, removal_object, dependent_schema, dependent_object;
