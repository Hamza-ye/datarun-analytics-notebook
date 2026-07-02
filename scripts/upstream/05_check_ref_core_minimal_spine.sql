-- Check the first minimal ref_core spine.
--
-- This is read-only. It verifies that the generic views exist and that the
-- assignment-scope relationship can reproduce the current candidate MVP scope
-- counts without reading removal-bound work-schema objects.

\pset null 'NULL'

DROP TABLE IF EXISTS ref_core_supply_target_list_check_stage;

CREATE TEMP TABLE ref_core_supply_target_list_check_stage AS
SELECT *
FROM ref_core.target_list
WHERE domain_area = 'supply';

CREATE INDEX ref_core_supply_target_list_check_stage_key_idx
    ON ref_core_supply_target_list_check_stage (source_authority_key);

CREATE INDEX ref_core_supply_target_list_check_stage_assignment_idx
    ON ref_core_supply_target_list_check_stage (assignment_uid);

ANALYZE ref_core_supply_target_list_check_stage;

\echo '1) ref_core objects'
SELECT
    n.nspname AS schema_name,
    c.relname AS object_name,
    CASE c.relkind
        WHEN 'v' THEN 'view'
        WHEN 'r' THEN 'table'
        WHEN 'm' THEN 'materialized_view'
        ELSE c.relkind::text
    END AS object_type
FROM pg_class c
JOIN pg_namespace n
    ON n.oid = c.relnamespace
WHERE n.nspname = 'ref_core'
  AND c.relkind IN ('r', 'v', 'm', 'p')
ORDER BY c.relname;

\echo '2) row counts'
SELECT 'source_authority_registry' AS object_name, count(*) AS rows
FROM ref_core.source_authority_registry
UNION ALL
SELECT 'activity', count(*) FROM ref_core.activity
UNION ALL
SELECT 'app_user', count(*) FROM ref_core.app_user
UNION ALL
SELECT 'team_position', count(*) FROM ref_core.team_position
UNION ALL
SELECT 'team_user_occupancy', count(*) FROM ref_core.team_user_occupancy
UNION ALL
SELECT 'platform_org_unit', count(*) FROM ref_core.platform_org_unit
UNION ALL
SELECT 'admin_area', count(*) FROM ref_core.admin_area
UNION ALL
SELECT 'health_facility', count(*) FROM ref_core.health_facility
UNION ALL
SELECT 'identifier_bridge', count(*) FROM ref_core.identifier_bridge
UNION ALL
SELECT 'relationship', count(*) FROM ref_core.relationship
UNION ALL
SELECT 'target_list', count(*) FROM ref_core.target_list
ORDER BY object_name;

\echo '3) source authority declarations'
SELECT
    source_authority_key,
    domain_area,
    authority_slice,
    layer_role,
    target_entity_type,
    relationship_type,
    implementation_status
FROM ref_core.source_authority_registry
ORDER BY domain_area, source_authority_key;

\echo '4) assignment-scope parity with current candidate MVP surfaces'
WITH form_eligible_ref_scope AS (
    SELECT
        s.slice_name,
        r.relationship_key,
        r.assignment_uid,
        r.target_org_unit_uid
    FROM (
        VALUES
            (
                'supply_routine_receipt_scope',
                'OKP7MWeEEZe',
                'z0xxGWenaov'
            ),
            (
                'supply_hf_stocktake_reporting_scope',
                'c1bnCUk9Ywi',
                'eKCIxhng48k'
            ),
            (
                'iccm_tfc_chv_target_scope',
                'XOfojOXGhhn',
                'uTociSCWOiK'
            )
    ) AS s(slice_name, activity_uid, template_uid)
    JOIN ref_core.relationship r
        ON r.relationship_type = 'assignment_scope'
       AND r.current_flag
       AND r.activity_uid = s.activity_uid
       AND COALESCE(r.assignment_forms_json, '[]'::jsonb) ? s.template_uid
       AND EXISTS (
           SELECT 1
           FROM jsonb_array_elements(
               COALESCE(r.team_form_permissions_json, '[]'::jsonb)
           ) AS fp(form_permission)
           WHERE fp.form_permission ->> 'form' = s.template_uid
             AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                 ? 'ADD_SUBMISSIONS'
       )
),
chv_catchment_ref_scope AS (
    SELECT
        'iccm_chv_catchment_scope'::text AS slice_name,
        r.relationship_key,
        r.assignment_uid,
        r.target_org_unit_uid
    FROM ref_core.relationship r
    WHERE r.relationship_type = 'assignment_scope'
      AND r.current_flag
      AND r.activity_uid = 'ukOZze4TzAU'
),
ref_counts AS (
    SELECT
        slice_name,
        count(*) AS ref_core_rows,
        count(DISTINCT assignment_uid) AS ref_core_assignments,
        count(DISTINCT target_org_unit_uid) AS ref_core_target_org_units
    FROM (
        SELECT * FROM form_eligible_ref_scope
        UNION ALL
        SELECT * FROM chv_catchment_ref_scope
    ) scoped
    GROUP BY slice_name
),
candidate_counts AS (
    SELECT
        'supply_routine_receipt_scope'::text AS slice_name,
        count(*) AS candidate_rows,
        count(DISTINCT assignment_uid) AS candidate_assignments,
        count(DISTINCT target_org_unit_uid) AS candidate_target_org_units
    FROM supply_work.supply_routine_mu_authority_input
    UNION ALL
    SELECT
        'supply_hf_stocktake_reporting_scope',
        count(*),
        count(DISTINCT assignment_uid),
        count(DISTINCT target_org_unit_uid)
    FROM ref_core_supply_target_list_check_stage
    WHERE source_authority_key = 'supply_hf_stocktake_reporting_scope'
    UNION ALL
    SELECT
        'iccm_tfc_chv_target_scope',
        count(*),
        count(DISTINCT tfc_assignment_uid),
        count(DISTINCT target_chv_org_unit_uid)
    FROM iccm_work.iccm_tfc_chv_authority_input
    UNION ALL
    SELECT
        'iccm_chv_catchment_scope',
        count(*),
        count(DISTINCT assignment_uid),
        count(DISTINCT catchment_org_unit_uid)
    FROM iccm_work.iccm_chv_scope_input
    WHERE scope_row_type = 'catchment_assignment'
)
SELECT
    COALESCE(r.slice_name, c.slice_name) AS slice_name,
    r.ref_core_rows,
    c.candidate_rows,
    r.ref_core_assignments,
    c.candidate_assignments,
    r.ref_core_target_org_units,
    c.candidate_target_org_units,
    CASE
        WHEN r.ref_core_rows = c.candidate_rows
         AND r.ref_core_assignments = c.candidate_assignments
         AND r.ref_core_target_org_units = c.candidate_target_org_units
            THEN 'pass'
        ELSE 'review'
    END AS parity_status
FROM ref_counts r
FULL JOIN candidate_counts c
    ON c.slice_name = r.slice_name
ORDER BY slice_name;

\echo '5) supply HF bridge coverage through ref_core.identifier_bridge'
WITH supply_target_scope AS (
    SELECT
        s.slice_name,
        r.assignment_uid,
        r.target_org_unit_uid,
        r.target_org_unit_code
    FROM (
        VALUES
            (
                'supply_routine_receipt_scope',
                'OKP7MWeEEZe',
                'z0xxGWenaov'
            ),
            (
                'supply_hf_stocktake_reporting_scope',
                'c1bnCUk9Ywi',
                'eKCIxhng48k'
            )
    ) AS s(slice_name, activity_uid, template_uid)
    JOIN ref_core.relationship r
        ON r.relationship_type = 'assignment_scope'
       AND r.current_flag
       AND r.activity_uid = s.activity_uid
       AND COALESCE(r.assignment_forms_json, '[]'::jsonb) ? s.template_uid
       AND EXISTS (
           SELECT 1
           FROM jsonb_array_elements(
               COALESCE(r.team_form_permissions_json, '[]'::jsonb)
           ) AS fp(form_permission)
           WHERE fp.form_permission ->> 'form' = s.template_uid
             AND COALESCE(fp.form_permission -> 'permissions', '[]'::jsonb)
                 ? 'ADD_SUBMISSIONS'
       )
)
SELECT
    sts.slice_name,
    count(*) AS target_assignment_rows,
    count(*) FILTER (WHERE ib.bridge_key IS NOT NULL) AS exact_hf_bridge_rows,
    count(*) FILTER (WHERE ib.bridge_key IS NULL) AS missing_exact_hf_bridge_rows,
    count(DISTINCT sts.target_org_unit_uid)
        FILTER (WHERE ib.bridge_key IS NULL) AS missing_exact_hf_bridge_org_units
FROM supply_target_scope sts
LEFT JOIN ref_core.identifier_bridge ib
    ON ib.entity_type = 'health_facility'
   AND ib.source_table = 'public.org_unit'
   AND ib.source_identifier_type = 'org_unit_uid'
   AND ib.source_identifier_value = sts.target_org_unit_uid
GROUP BY sts.slice_name
ORDER BY sts.slice_name;

\echo '6) unresolved generic relationship keys'
SELECT
    relationship_type,
    quality_status,
    count(*) AS rows
FROM ref_core.relationship
WHERE quality_status <> 'valid'
GROUP BY relationship_type, quality_status
ORDER BY relationship_type, quality_status;

\echo '7) ref_core.target_list supply scope summary'
SELECT
    source_authority_key,
    target_list_name,
    count(*) AS target_list_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(DISTINCT target_entity_code) AS target_entity_codes,
    count(*) FILTER (WHERE target_bridge_method = 'dims_hf_code')
        AS exact_hf_bridge_rows,
    count(*) FILTER (
        WHERE target_bridge_method = 'platform_org_unit_code_mvp_bridge'
    ) AS platform_code_bridge_warning_rows,
    count(*) FILTER (WHERE target_bridge_method = 'unresolved')
        AS unresolved_rows
FROM ref_core_supply_target_list_check_stage
GROUP BY source_authority_key, target_list_name
ORDER BY source_authority_key, target_list_name;

\echo '8) ref_core.target_list parity with remaining supply candidate scope input'
WITH ref_counts AS (
    SELECT
        source_authority_key,
        target_list_name,
        count(*) AS ref_rows,
        count(DISTINCT assignment_uid) AS ref_assignments,
        count(DISTINCT target_org_unit_uid) AS ref_target_org_units,
        count(DISTINCT target_entity_code) AS ref_target_entity_codes,
        count(*) FILTER (WHERE target_bridge_method = 'dims_hf_code')
            AS ref_exact_hf_bridge_rows,
        count(*) FILTER (
            WHERE target_bridge_method = 'platform_org_unit_code_mvp_bridge'
        ) AS ref_platform_bridge_rows,
        count(*) FILTER (WHERE target_bridge_method = 'unresolved')
            AS ref_unresolved_rows
    FROM ref_core_supply_target_list_check_stage
    WHERE source_authority_key = 'supply_routine_receipt_scope'
    GROUP BY source_authority_key, target_list_name
),
candidate_counts AS (
    SELECT
        'supply_routine_receipt_scope'::text AS source_authority_key,
        'supply_routine_receipt_hf_target'::text AS target_list_name,
        count(*) AS candidate_rows,
        count(DISTINCT assignment_uid) AS candidate_assignments,
        count(DISTINCT target_org_unit_uid) AS candidate_target_org_units,
        count(DISTINCT target_hf_code) AS candidate_target_entity_codes,
        count(*) FILTER (WHERE target_hf_match_method = 'dims_hf_code')
            AS candidate_exact_hf_bridge_rows,
        count(*) FILTER (
            WHERE target_hf_match_method = 'platform_org_unit_code_mvp_bridge'
        ) AS candidate_platform_bridge_rows,
        count(*) FILTER (WHERE target_hf_match_method = 'unresolved')
            AS candidate_unresolved_rows
    FROM supply_work.supply_routine_mu_authority_input
)
SELECT
    COALESCE(r.source_authority_key, c.source_authority_key)
        AS source_authority_key,
    COALESCE(r.target_list_name, c.target_list_name) AS target_list_name,
    r.ref_rows,
    c.candidate_rows,
    r.ref_assignments,
    c.candidate_assignments,
    r.ref_target_org_units,
    c.candidate_target_org_units,
    r.ref_target_entity_codes,
    c.candidate_target_entity_codes,
    r.ref_exact_hf_bridge_rows,
    c.candidate_exact_hf_bridge_rows,
    r.ref_platform_bridge_rows,
    c.candidate_platform_bridge_rows,
    r.ref_unresolved_rows,
    c.candidate_unresolved_rows,
    CASE
        WHEN r.ref_rows = c.candidate_rows
         AND r.ref_assignments = c.candidate_assignments
         AND r.ref_target_org_units = c.candidate_target_org_units
         AND r.ref_target_entity_codes = c.candidate_target_entity_codes
         AND r.ref_exact_hf_bridge_rows = c.candidate_exact_hf_bridge_rows
         AND r.ref_platform_bridge_rows = c.candidate_platform_bridge_rows
         AND r.ref_unresolved_rows = c.candidate_unresolved_rows
            THEN 'pass'
        ELSE 'review'
    END AS parity_status
FROM ref_counts r
FULL JOIN candidate_counts c
    ON c.source_authority_key = r.source_authority_key
   AND c.target_list_name = r.target_list_name
ORDER BY source_authority_key, target_list_name;

\echo '9) ref_core.target_list promoted stocktake scope'
SELECT
    source_authority_key,
    target_list_name,
    count(*) AS ref_rows,
    count(DISTINCT assignment_uid) AS assignments,
    count(DISTINCT target_org_unit_uid) AS target_org_units,
    count(DISTINCT target_entity_code) AS target_entity_codes,
    count(*) FILTER (WHERE target_bridge_method = 'dims_hf_code')
        AS exact_hf_bridge_rows,
    count(*) FILTER (
        WHERE target_bridge_method = 'platform_org_unit_code_mvp_bridge'
    ) AS platform_bridge_rows,
    count(*) FILTER (WHERE target_bridge_method = 'unresolved')
        AS unresolved_rows
FROM ref_core_supply_target_list_check_stage
WHERE source_authority_key = 'supply_hf_stocktake_reporting_scope'
GROUP BY source_authority_key, target_list_name;

\echo '10) source-MU relationship summary'
SELECT
    relationship_type,
    source_authority,
    activity_uid,
    template_uid,
    quality_status,
    notes,
    count(*) AS rows,
    count(DISTINCT team_uid) AS teams,
    count(DISTINCT target_org_unit_uid) AS source_mu_org_units
FROM ref_core.relationship
WHERE relationship_type = 'team_position_source_mu_context'
GROUP BY
    relationship_type,
    source_authority,
    activity_uid,
    template_uid,
    quality_status,
    notes
ORDER BY rows DESC;

\echo '11) source-MU relationship parity with current routine MU candidate'
WITH ref_rows AS (
    SELECT
        team_uid,
        target_org_unit_uid AS mu_org_unit_uid,
        target_org_unit_code AS mu_org_unit_code,
        target_org_unit_name AS mu_org_unit_name,
        CASE
            WHEN quality_status = 'valid' THEN 'valid'
            WHEN quality_status = 'ambiguous' THEN 'ambiguous'
            WHEN notes = 'no_team_user' THEN 'no_team_user'
            WHEN notes = 'no_mu_user_group' THEN 'no_mu_user_group'
            ELSE 'unresolved'
        END AS mu_context_status
    FROM ref_core.relationship
    WHERE relationship_type = 'team_position_source_mu_context'
      AND source_authority = 'supply_routine_receipt_source_mu_context'
),
candidate_rows AS (
    SELECT DISTINCT
        team_uid,
        mu_org_unit_uid,
        mu_org_unit_code,
        mu_org_unit_name,
        mu_context_status
    FROM supply_work.supply_routine_mu_authority_input
)
SELECT
    count(*) AS candidate_team_rows,
    count(*) FILTER (WHERE r.team_uid IS NOT NULL)
        AS rows_with_ref_relationship,
    count(*) FILTER (WHERE r.team_uid IS NULL)
        AS rows_missing_ref_relationship,
    count(*) FILTER (
        WHERE r.mu_org_unit_uid IS DISTINCT FROM c.mu_org_unit_uid
    ) AS mu_org_unit_uid_mismatches,
    count(*) FILTER (
        WHERE r.mu_org_unit_code IS DISTINCT FROM c.mu_org_unit_code
    ) AS mu_org_unit_code_mismatches,
    count(*) FILTER (
        WHERE r.mu_org_unit_name IS DISTINCT FROM c.mu_org_unit_name
    ) AS mu_org_unit_name_mismatches,
    count(*) FILTER (
        WHERE r.mu_context_status IS DISTINCT FROM c.mu_context_status
    ) AS mu_context_status_mismatches,
    CASE
        WHEN count(*) FILTER (WHERE r.team_uid IS NULL) = 0
         AND count(*) FILTER (
             WHERE r.mu_org_unit_uid IS DISTINCT FROM c.mu_org_unit_uid
         ) = 0
         AND count(*) FILTER (
             WHERE r.mu_org_unit_code IS DISTINCT FROM c.mu_org_unit_code
         ) = 0
         AND count(*) FILTER (
             WHERE r.mu_org_unit_name IS DISTINCT FROM c.mu_org_unit_name
         ) = 0
         AND count(*) FILTER (
             WHERE r.mu_context_status IS DISTINCT FROM c.mu_context_status
         ) = 0
            THEN 'pass'
        ELSE 'review'
    END AS parity_status
FROM candidate_rows c
LEFT JOIN ref_rows r
    ON r.team_uid = c.team_uid;
